# Overnight log

Work is staged as draft pull requests. Nothing is published and nothing is merged.

The faceplate line is a stack. Each later pull request is based on the one above it, so the diff is only that item:

1. Tutorial arrow — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/3
2. Settings and analytics — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/5 (stacked on #3)
3. Process graphic — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/7 (stacked on #5)
4. Docs — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/9 (stacked on #7)

These three open into `cursor/early-access-core-loop-cd8b` on their own:

- Bug sweep — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/2
- Balance — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/4
- Control room — https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/8

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Bug sweep | `cursor/overnight-bug-sweep-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/2 | A simulated day covers standby, running, derated, tripped, restarting, and a grade. Closed bidding is refused. Score writes retry. Leaving and rejoining the same server keeps the live run. Phone and 4:3 callout placement is tested. | A rejoin on a different server still starts a fresh plan. Saving the live schedule would need a new profile field. Recommendation: leave it. A half-saved day is worse than a clean one. |
| Tutorial | `cursor/overnight-tutorial-robust-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/3 | A hidden or closed target falls back to a visible control. Closing Bidding points back at the Bidding button. How to play starts the six steps over. The callout stays inside a phone and a 4:3 tablet. | None. |
| Balance | `cursor/overnight-balance-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/4 | Fuel is $8.10/MMBtu, about $57/MWh at full load. 400 days: naive $14,313, block suggestion $103,373, hour-by-hour $108,738, always-Max $81,867 (best on 71 of 400 days). Numbers are in `docs/BALANCE.md` on that branch. | Gas moved from $3.25 to $8.10. If that feels harsh, move `BlockLowAtOrAbove` (52) before putting the price floor back above fuel cost. Recommendation: keep $8.10 so Max is not the winning habit. |
| Release checklist | `cursor/overnight-release-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/5 | Reduced motion stops the profit roll-up and the flow-dot speedup. Colorblind shapes add a mark beside the status word. The thanks button prompts only in the TEST place, and only after a test pass id is set. Both pass ids stay 0. Tutorial steps, skips, and finishes log `TutorialFunnel`. | Settings last for the session. Recommendation: leave them unpersisted until someone asks. |
| Process graphic | `cursor/overnight-variant-b-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/7 | Advanced view is off by default. It replaces the short train and the trends with fuel, gas turbine, HRSG, and steam turbine. | Draft. The B mockup is not in the repo, so this is a stand-in. Compare it with the art and say whether to keep the boxes. |
| Control room | `cursor/overnight-control-room-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/8 | Walk-in shell: door toward spawn, desk, two SurfaceGui consoles. Speech shows only inside the room. | Draft. Compare the proportions with the 2D mockups before any more interior detail. |
| Docs | `cursor/overnight-docs-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/9 | Architecture matches the faceplate, boot order, and the TEST place. How to play keeps the three locked sentences and adds seven guide lines under them. | None. The guide does not mention the new fuel price, because that change is on the balance branch. |

Tests, Selene, and StyLua were green on every branch before it was pushed. No Open Cloud calls and no publish scripts were run.
