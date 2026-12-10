# Test coverage

`lune run tests/run.luau` covers the pure modules. It cannot boot Roblox services, so the server scripts are checked by `lune run tests/smoke.luau` instead: Rojo builds the place, then the world starts even when DataStores and Marketplace throw.

## Covered by the unit tests

Config, MarketModel, PlantModel, DayType, DayReport, BalanceSim, Career, Decisions, Scenarios, ProfileRecord, RemoteGuard, OfferWindow, StatusKind, FirstHint, Progression, TickerBoard, Tutorial, TutorialGate, TutorialPointer, PlanEstimate, ControlRoom, Format, Rng, Modifiers, HudPolicy, YardGrade, DebugCommands, Settings, ViewMode, UiBudget, Contrast, TutorialAnalytics, Strings.

## Not loaded by Lune

These call `game:GetService` or build instances, so they are not required from `tests/run.luau`.

- `src/server/Persistence.luau` — the merge rules it relies on are in ProfileRecord, which is tested. The DataStore calls themselves are not.
- `src/server/RoundService.luau` — dispatch, the day loop, and alarm application. The choice math is tested in Decisions. The live trip after "ride the alarm" is not.
- `src/server/World.luau`, `Yard.luau`, `YardDetail.luau`, `Boot.luau`, `Operator.luau` — the smoke test builds them.
- `src/client/Hmi.luau`, `Main.client.luau`, `ConsoleHmi.client.luau` — faceplate behavior is not executed headless.

`src/shared/Types.luau` and `src/shared/Net.luau` are types and remote names. They have no logic to assert.
