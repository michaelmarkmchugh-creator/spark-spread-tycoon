# Board state STARTING, online, and offline

## Sub-features

`StatusKind.kind` returns `starting` when the hour's offer is above 0 and output is 0 (cold spool, `Plant.StartupHours`). `off` is only when the offer is 0. `running` is output above 0 with no trip and no derate. The HMI word comes from `Strings.Status` (`STARTING`, `OFF`, `RUNNING`) plus a subline.

## How to get to it (user POV)

Bid Max for the overnight block, run the plan, and watch hour 1. The banner says STARTING and the GT spool line, not OFF / By plan.

## Driving it with the verify harness

On a fresh launch (day-ahead, no hour cleared):

```bash
lune run scripts/verify/drive-starting.luau
```

That POSTs `/drive/starting`, clicks `Bidding`, the first `Max` pill (Overnight), and `Run this plan`, then pumps 130 seconds. Pass requires `statusKind == "starting"`, `outputMW == 0`, and `schedule[1] == 300`.

## Gotchas

Reusing the tutorial session fails: day-ahead is over. The journey writes `verify-evidence/starting-journey.json` and returns 500 with that reason. Do not change the assert to accept `off`. `statusLine` can still read the older offline sentence while `statusKind` is `starting`; the board word uses `statusKind`. This harness does not draw the banner, so the word on screen is unverified. The default heat-wave suggestion leaves overnight Off, which is `off`, not a failed start.
