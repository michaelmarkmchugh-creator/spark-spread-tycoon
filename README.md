# Spark Spread Tycoon: Every Megawatt Counts

One combined-cycle plant. You offer its megawatts into a power market, run the unit through a compressed day, and post your best market-day profit.

This build is the Early Access candidate: a full day you can finish, three alarms with real in-game choices, a leaderboard, and no Robux repairs.

## Playtest

From this folder, once:

```bash
rokit install
```

Serve the place (port **34873**, set in `default.project.json`):

```bash
rojo serve
```

In Roblox Studio, install the Rojo plugin, connect to `localhost:34873`, and press Play. Solo is enough. The HMI is on screen; the block and the best-day board are in the yard in front of spawn.

Checks that don't need Studio:

```bash
lune run tests/run.luau
selene src
stylua --check src tests
rojo build -o test.rbxl
```

## How to play

A round is 15 minutes: one market day.

1. **Day-ahead (90 seconds).** Four parts of the day — Overnight, Morning, Afternoon Peak, Evening — are already set from the forecast. Each is Off, Low, Medium, or Max. Press **Run this plan**. The hourly grid stays behind **Advanced bidding**, which opens after the first day.
2. **Real-time (24 hours, 32.5 seconds each).** The market sets an actual price, which can drift and sometimes spike. Profit that hour is price × your MW, minus fuel. Fuel gets worse at low load and in the heat. Past hours lock. You can still change hours that have not cleared.
3. **Summary.** Your best positive full day posts to the board. The next day-ahead starts on its own.

The gold tag on the HMI says **EARLY ACCESS**. The shift lead sits in the control room with coffee and slippers. Feet up when the unit is behaving, sitting up when an alarm is in. A bypass that damages the unit gets an incident-report line.

Alarm buttons are the action only (`Swap filter`, `Restart`). The cost sits beside the button in big type: **FREE** in green today, or a dollar amount if a later choice has a price.

Alarms are free:

- **Clogged fuel gas filter** — the gas turbine is derated until you swap the filter.
- **Heat wave** — inlet air is hot (the block derates) and the clearing price jumps. Acknowledge it, and trim offers if you are above what the unit can still make.
- **Unit trip** — output goes to 0. Restart is free and takes the startup window, then the unit ramps.

Nothing on the HMI spends Robux. A supporter pass, once its id is set, is a badge and a nameplate only.

## Studio debug

These work in Studio play mode. They do nothing in a published server.

| Input | Effect |
| --- | --- |
| `/force filter` | Clogged fuel gas filter |
| `/force heat` | Heat wave |
| `/force trip` | Unit trip |
| `/skip` | End the current window or hour |
| `/timescale 8` | Run the current phase faster. `/timescale 1` is the real 15-minute day |

The HMI shows the same three force buttons while you are in Studio.

Server command bar (one-shot, cleared after it fires):

```lua
game:GetService("ServerScriptService"):SetAttribute("ForceScenario", "UnitTrip")
```

`HeatWave` and `CloggedFuelGasFilter` work the same way, and so do the short names `heat`, `filter`, and `trip`.

A forced event hits the alarm banner now and the dispatch on the next hour that clears.

If DataStores are off you will see one output line, not an error. The yard board still updates for this server. Game Settings → Security → **Enable Studio Access to API Services** turns on saves.

## Tunables

All of them live in [`src/shared/Config.luau`](src/shared/Config.luau). Look here first:

- `Market.PriceFloorPerMwh` and `Market.ForecastPricePerMwh` — the day-ahead shape and the floor that keeps a clumsy first day from sinking
- `Plant.DefaultOfferMW`, `Plant.FuelPriceDollarsPerMmBtu`, `Plant.FullLoadHeatRateBtuPerKwh`, `Plant.RampRateMWPerHour`, `Plant.StartupHours`
- `Round.DayAheadSeconds` and `Round.HourSeconds` — keep `DayAhead + HourSeconds × 24 + Summary` at 900 if the day should stay 15 minutes
- `ScenarioList` — weights, derate, heat-wave adder, alarm text, and the choice on each button
- `Decisions` — in-game dollar effects. `BypassDamagePercent` is the chance a DCS bypass was a real trip (keep it near 50–60). `BypassRepairDollars` and `BypassNextDayLateHours` are the damage.
- `GamePassIds.Live.Supporter` — leave `0` until the live pass exists. The test place reads `GamePassIds.Test`.

`tests/run.luau` locks the promise that the suggested schedule finishes in the green, including a trip-and-restart day and a price-floor day.

## Launch checklist

Do these on the Creator Dashboard and in Studio before the public Early Access open (Dec 12–13). The in-game **EARLY ACCESS** tag is already on.

1. **Publish the place.** File → Publish to Roblox, and set this place as the experience's start place. DataStores in live servers need a published universe.
2. **Maturity questionnaire.** Finish the experience questionnaire / content maturity so the public page can go live.
3. **Icon and thumbnails.** This repo has no image assets. Upload a 512×512 icon and thumbnails on the dashboard. The yard is a code-built 1x1 at dusk (GT, HRSG, stack, steam turbine, ACC, switchyard, control room). Screenshot that, and don't promise Toolbox models that aren't in the build.
4. **Description.** Say it's Early Access, one plant, a 15-minute market day, and that alarms are free to clear.
5. **Visibility.** Set the experience to public when you want it open. Private until then.
6. **Supporter pass (optional, cosmetic).** Create one Game Pass on **this** experience. Do not attach it to any stat. Copy the pass id into `GamePassIds.Live.Supporter` in `src/shared/Config.luau` and publish again. `0` ships with the check skipped. Ownership only shows the HMI chip and the nameplate. The test experience uses `GamePassIds.Test`, which stays `0` until that place has its own pass.
7. **Studio API access.** Game Settings → Security → Enable Studio Access to API Services, or playtest scores stay on the in-server board only.
8. **Do not add developer products** for repairs, restarts, skips, or filters. Those responses are free on purpose. Battery backup and premium fuel are disabled hooks in `FutureModifiers` for later; they are not for sale in this build.
9. **Play a day.** `rojo serve`, connect, Play. Spawn faces the control-room glass. Finish a day or use `/timescale 12` plus `/skip`. Force each alarm and read the two numbers. On the unit trip, try Bypass trip in DCS once: the meter climbs, then the next hour either damages the unit or says you got away with it. A bad one keeps the next day's first hours at 0 MW. Confirm the yard board changes at the summary.
10. **Leave voice, camera, and other dashboard toggles** wherever you want them. This build doesn't depend on them.

## Layout

Rojo 7.7.1. `servePort` is 34873.

- `src/shared` → `ReplicatedStorage.Shared`
- `src/server` → `ServerScriptService.Server`
- `src/client` → `StarterPlayerScripts`

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the loop, the plant formula, and how to add a scenario.

ThinkPad use is booked through the Roblox Game Dev Director bot.
