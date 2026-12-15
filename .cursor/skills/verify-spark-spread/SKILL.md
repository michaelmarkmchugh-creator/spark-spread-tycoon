---
name: verify-spark-spread
description: >-
  Play-test Spark Spread Tycoon (the combined-cycle market-day HMI) before
  every merge. Use when changing the tutorial, bidding, alarms, goals, or the
  control-room board, or when a pull request is about to merge.
---

# Verify Spark Spread Tycoon

Run this from the repo root before merging. The harness boots `src/server/Main.server.luau` and `src/client/Main.client.luau` on a fake DataModel and clicks the same buttons the HMI connects to `MouseButton1Click`. Those clicks call `RemoteEvent:FireServer` with the same payloads as `Hmi.luau` (`SetSchedule` `{ kind = "blocks", levels }`, `DismissTutorial`). Roblox prepends the player; the harness does too.

Headless Linux cannot prove real Roblox rendering, UIScale, hit targets, the topbar outline, Studio chat, a published TEST place, or a successful DataStore write. Those stay unverified until someone plays the TEST place.

## Launch

From an empty DataStore (the fake `GetDataStore` errors, which is the same "DataStores are off" path as Studio with API access disabled):

```bash
lune run scripts/verify/launch.luau
```

Ready when stdout contains `verify session ready on 127.0.0.1:8791` and `GET /health` returns `"ok": true`, `"phase": "DayAhead"`, and remotes `State` and `SetSchedule`. Override the port with `VERIFY_PORT`.

## Doctor

Read-only. Does not click and does not pump the clock.

```bash
lune run scripts/verify/doctor.luau
```

It fails if `/health` is down, `sha` is not `git rev-parse HEAD`, or `SparkRemotes` is missing `State` or `SetSchedule`.

## Drive

With launch still running:

```bash
lune run scripts/verify/drive.luau
```

That POSTs `/drive/tutorial`. The journey is `scripts/verify/journey.luau`:

1. Wait for a DayAhead snapshot with `tutorial == true` (new profile, `tutorialSeen` false).
2. Click the button whose text is `Bidding` or `BIDDING` (`openBidding`).
3. Click `Looks good` (`Strings.Button.looksGood`). No level pill is clicked.
4. Click `Run this plan`, which fires `SetSchedule`.
5. Pump the virtual clock 130 seconds so `waitPhase` finishes day-ahead and hour 1.
6. Click `Hot restart` on the practice card. `ScenarioResponse` must stay 0 and `profit` must not change.
7. Click `Finish`. `DismissTutorial` fires and the next snapshot has `tutorial == false`.

A fresh launch can also prove a cold start:

```bash
# new launch, then:
lune run scripts/verify/drive-starting.luau
```

That clicks `Max` (the first pill, Overnight) and `Run this plan`, then expects `statusKind == "starting"` and hour-1 offer `300`.

If day-ahead is already over, `/drive/starting` returns 500 and writes the reason. Do not soften the assert.

## Evidence

`verify-evidence/tutorial-journey.json` and, when the starting drive ran, `verify-evidence/starting-journey.json`.

Each step records the click and the resulting snapshot fields (`phase`, `hourIndex`, `profit`, `statusKind`, remote counts). A step with `"ok": false` fails the process. Side effects that must hold: one `SetSchedule`, zero `ScenarioResponse` from the practice choice, `profit` unchanged across that click, `DismissTutorial` once, `tutorial` false afterward. The DataStore warning is recorded; a successful save is not claimed.

## Cleanup

```bash
lune run scripts/verify/cleanup.luau
```

This POSTs `/shutdown` and kills the listener on port 8791. It does not delete `verify-evidence/`.

## Helpers

| Script | Invocation |
| --- | --- |
| Session boot and HTTP | `lune run scripts/verify/launch.luau` |
| Read-only health | `lune run scripts/verify/doctor.luau` |
| Tutorial journey | `lune run scripts/verify/drive.luau` |
| Cold-start journey | `lune run scripts/verify/drive-starting.luau` |
| Stop the process | `lune run scripts/verify/cleanup.luau` |
| Regression guards | `lune run scripts/verify/guards.luau` |
| Prove guards fail on old mistakes | `lune run scripts/verify/prove-guards.luau` |

Feature notes: `features/README.md` and one file per feature under `features/`.
