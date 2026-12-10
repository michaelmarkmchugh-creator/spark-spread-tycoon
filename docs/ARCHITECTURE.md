# Architecture

Spark Spread Tycoon is a server-authoritative market-day sim. One round is one compressed day: a day-ahead window, 24 real-time hours, then a short summary. The server owns money, dispatch, alarms, and saves. The client only draws the HMI and sends offers and alarm responses.

## Loop

At timescale 1 the day is 15 minutes:

| Phase | Config | What the player does |
| --- | --- | --- |
| Day-ahead | `Round.DayAheadSeconds` (90s) | Edit 24 hourly MW offers. Prices on the grid are a forecast. |
| Real-time | `Round.HourSeconds` × 24 (32.5s each) | Each hour clears a shared price. Profit = price × actual MW − fuel. Past hours lock. |
| Summary | `Round.SummarySeconds` (30s) | Shows the day. A new personal best posts to the board. |

The plant is assumed already online at the first hour's offer (`holdSetpoint`). Ramp limits apply when the offer changes, when the unit comes back from offline, and after a restart.

## Authority

Clients never send profit, MW output, or prices. They send:

- `SetSchedule` — one hour, or a named preset
- `ScenarioResponse` — scenario id + response id, looked up in the scenario table
- `DismissTutorial`
- `DebugForce` — ignored unless Studio (or `Debug.AllowOutsideStudio`)

The server pushes a snapshot on `State` about four times a second. Offers are clamped with `PlantModel.sanitizeOffer`: `0` is offline, anything between 1 and minimum load runs at minimum load, anything above nameplate caps.

The first screen does not show 24 hours. `Config.DayBlocks` maps four parts of the day (Overnight, Morning, Afternoon Peak, Evening) to Off, Low, Medium, or Max. `PlantModel.recommendBlocks` pre-fills those from the forecast. `scheduleFromBlocks` expands them to the hourly offers the plant model already understands. The hourly grid is an advanced toggle, off by default, and the server only tells the client it is unlocked after `roundsCompleted > 0`. Round 1 (`simpleHud`) shows output, price, the profit meter, the timer, the alarm banner, and the four-part plan during day-ahead. `HudPolicy` opens that panel for the day-ahead window and closes it when the player presses Run this plan, or when the window ends on its own. Hour ticks, alarm changes, and the real-time phase do not open it again. H, Tab, or the HMI button toggles it. While it is closed, only a compact bar is on screen, and full-screen frames are `Active = false` so the mouse and the mobile thumbstick reach the yard. Studio debug buttons are sent only when `debug` is true, which is Studio (or `Debug.AllowOutsideStudio`).

## Modules

| Path | Role |
| --- | --- |
| `src/shared/Config.luau` | Every tunable number, the scenario list, pass id, future modifiers |
| `src/shared/PlantModel.luau` | One-hour dispatch, heat rate, fuel, presets |
| `src/shared/MarketModel.luau` | Forecast and real-time clear |
| `src/shared/Scenarios.luau` | Normalize, plan, and stack scenario effects |
| `src/shared/Modifiers.luau` | Disabled hooks for a battery and a fuel blend |
| `src/server/RoundService.luau` | The day loop, remotes, snapshots |
| `src/server/Persistence.luau` | Profile DataStore and OrderedDataStore |
| `src/server/Leaderboard.luau` | Yard board |
| `src/server/Supporter.luau` | Cosmetic nameplate |
| `src/server/World.luau` | Block model, ticker, heat-wave light |
| `src/client/Hmi.luau` | ScreenGui |

`tests/run.luau` drives the shared modules with Lune. It does not boot a Roblox client.

## Plant math

One 1×1 combined cycle. Gas turbine and steam turbine split net MW by their nameplate share (200 / 100).

Heat rate rises linearly from `FullLoadHeatRateBtuPerKwh` at full load to that value times `PartLoadHeatRateMultiplier` at minimum load. It also rises with ambient temperature above `AmbientReferenceF`. Capacity falls above `AmbientDerateStartF`.

```
MMBtu     = MW × heatRate(Btu/kWh) / 1000
fuel      = MMBtu × FuelPriceDollarsPerMmBtu
profit    = pricePerMwh × MW − fuel
```

A trip hour is 0 MW and 0 fuel. A restart burns `StartupFuelCostDollars` split across `StartupHours`, still at 0 MW, then the unit ramps. Choosing 0 MW is instant offline and burns nothing (`InstantOffline`).

`PriceFloorPerMwh` is set above part-load fuel cost at normal ambient so the suggested schedule cannot sink a first day. The default day is covered by `tests/run.luau`.

## Market

The plant is a price taker. The player offers megawatts, not a bid stack. Day-ahead shows `ForecastPricePerMwh` plus a small wobble. Real-time is that forecast plus noise, an occasional spike, and any active market price adder. The clear is shared by everyone in the server. Unit events do not change anyone else's price.

## Scenarios

Add a weekly event by appending one object to `Config.ScenarioList`. No other file needs a change if the event uses the existing effect kinds:

- `CapacityDerateFraction` — unit capability
- `AmbientTempF` — capacity and heat rate, and the yard tint above `HeatVisualAboveF`
- `PriceAdderPerMwh` — added at the real-time clear (use `Scope = "Market"` so every player sees the same price)
- `Trip` — output forced to 0 until a `StartsStartup` response

`Scope` is `Unit` (this player's block) or `Market` (shared weather). `UntilResolved` ignores `DurationHours`. Each response `Label` is only the action. `Cost` stays `0` — nothing on an alarm charges Robux. The number beside the button is an in-game estimate from `Decisions.impact` (`-$18k est.` or `FREE`). `Detail` is one consequence line under the button. A `Badge` such as `HIGH RISK` replaces the estimate. Do not add a paid restart.

The first completed day queues `FirstRoundUnitEvents` (1) unit event. Later days roll `MinUnitEvents`–`MaxUnitEvents`. A market event is queued with `MarketEventChance`.

Shipped events:

| Id | What the player does |
| --- | --- |
| `CloggedFuelGasFilter` | Swap the filter (about an hour offline) or run derated until it trips. Both are in-game dollars, not Robux. |
| `HeatWave` | Fog the inlet (water and O&M) or ride the derate. The weather still runs its hours. |
| `UnitTrip` | Hot restart, or investigate first. A third button, Bypass trip in DCS, returns the unit immediately. About 60% of the time (`BypassDamagePercent`) the protection was real: a repair bill, the rest of the day offline, and a late start the next day. The expected value is worse than either restart. |

The day summary repeats the choice (`Clogged fuel gas filter: Swap filter now, about -$18k est.`). A bad bypass adds `Bypassing the trip cost you $X`. A lucky one adds `Got away with it this time.` A bad bypass is also saved as `lateStartHours` so the next day starts late even if the player leaves. The shift lead in the control room says the line out loud.

## Modifiers

`Modifiers.fromEntitlements` is called with an empty list. `FutureModifiers.BatteryBackup` and `PremiumFuelBlend` are `Enabled = false`, so naming them does nothing.

- Battery backup, when enabled later, should set `TripRevenueCushionFraction` (capped at `ModifierCaps.MaxTripRevenueCushionFraction`, which is 1). It credits a fraction of offered MW × price while the unit is tripped or starting. It does not buy a restart.
- A premium fuel blend, when enabled later, should set `HeatRateMultiplier` and `FuelPriceMultiplier`.

The supporter pass is not a modifier. `RoundService` does not read it.

## Persistence and the board

| Store | Name | Key | Value |
| --- | --- | --- | --- |
| DataStore | `SST_PlayerProfile_v1` | `u{userId}` | best profit, tutorial seen, rounds completed, display name |
| OrderedDataStore | `SST_BestDayProfit_v1` | `u{userId}` | integer dollars, best positive day |

Only a full day (the player was here for day-ahead) can post. Only a positive new personal best is written to the ordered store. Partial days still play; they do not post.

Every call is inside `pcall`. If Studio API access is off, the server prints one line and keeps going. `Leaderboard.record` paints the yard board from this server immediately, then tries the global list. A fresh score is merged back in so the board does not wait on eventual consistency.

Renaming either store starts a new board. Don't rename them casually after launch.

## Supporter pass

`GamePassIds.Live.Supporter` and `GamePassIds.Test.Supporter` default to `0`. The test place reads the Test table. `0` does not call `MarketplaceService`. When the id is a real pass on that experience, the server checks `UserOwnsGamePassAsync` and, if owned, sets a `Supporter` attribute, an HMI chip, and a nameplate. Nothing in dispatch reads that attribute.

## Debug (Studio)

Allowed when `RunService:IsStudio()` or `Debug.AllowOutsideStudio` (leave that false for the public build).

Chat, as the whole message:

- `/force filter`, `/force heat`, `/force trip`
- `/skip` — end the current day-ahead window, hour, or summary
- `/timescale 8` — speed the current phase. `/timescale 1` is the real 15-minute day

Or the server command bar:

```lua
game:GetService("ServerScriptService"):SetAttribute("ForceScenario", "UnitTrip")
```

The HMI also shows Force filter / heat / trip while debug is allowed. A forced event shows on the banner immediately and changes dispatch on the next hour that clears.

## Out of scope

No developer products. No paid repair, paid restart, or paid skip. No second plant, no bid stack, no custom art beyond parts and the ScreenGui. The operator mascot is a text slot (`Ui.MascotCalm` / `Ui.MascotAlert`) so a character can replace it later without moving the layout.
