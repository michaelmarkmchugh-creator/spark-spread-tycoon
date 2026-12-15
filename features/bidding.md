# Bidding and the first cleared hour

## Sub-features

Four day-parts (Overnight, Morning, Afternoon, Evening), levels Off / Low / Medium / Max, `Run this plan` sending `{ kind = "blocks", levels }` on `SetSchedule`, then `waitPhase` moving `DayAhead` to `RealTime` and filling `outputByHour`.

## How to get to it (user POV)

Day-ahead is on screen. Open Bidding. The suggested plan is already highlighted. Run this plan. Wait for hour 1.

## Driving it with the verify harness

The tutorial drive clicks `Run this plan` and then `session.pump(130)`, which is day-ahead (90s) plus one hour (32.5s) on the virtual clock inside `waitPhase`. Evidence `serverCalls.SetSchedule` is 1 and `market.phase` is `RealTime` with `hourIndex >= 1`.

## Gotchas

On a heat-wave suggestion the overnight block is Off, so hours 1 and 2 stay `statusKind == "off"` after this drive. That is the plan, not a lost bid. To see STARTING, use the starting drive on a fresh launch. If `/drive/tutorial` is posted twice on one session, the second run is no longer in day-ahead and the first assert fails. Launch again.
