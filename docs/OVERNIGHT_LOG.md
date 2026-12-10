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

## Round 2

The seven drafts stay open. This stack sits on the integration branch so each diff is only that item. Play the integration build for the whole first night, then these on top.

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Integration | `cursor/overnight-integration-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/10 | Merges the seven drafts in order and resolves `tests/run.luau`. 40 tests passed. Always-Max no longer expects an A. | This is the one build to open in the morning. The seven drafts are unchanged. |
| Authority | `cursor/overnight-authority-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/11 | Every remote is type-checked, length-capped, and rate-limited. A client cannot set profit, output, or a grade. No RemoteFunctions. Stacked on #10. | None. |
| Performance | `cursor/overnight-performance-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/13 | Plant is 1,833 parts and 12 SurfaceGuis. Flow dots and profit text stop when the faceplate is closed. Console labels write only when the text changes. See `docs/PERFORMANCE.md`. Stacked on #11. | Frame time on a handset was not measured in this environment. |
| Retention | `cursor/overnight-retention-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/14 | Goals card invites one aim at a time: personal best, clean day, afternoon Max, offline overnight, 95% of offered MW, five shifts. Done stays done. Stacked on #13. | Psychology: these are competence goals. The next aim says When you want. There is no streak, no timer, and no penalty for a skipped day, so missing a session cannot break anything. Recommendation: keep it this gentle. |
| End-of-day report | `cursor/overnight-eod-report-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/15 | Summary bars for price, output, and profit. Grade is one sentence. Best call names the richest hour. One tip names a single hour to change. Stacked on #14. | None. |
| Accessibility | `cursor/overnight-accessibility-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/16 | Status pairs clear 4.5:1. Off and tripped fills are darker. Body text is at least 13 px. Skip and Advanced view are 44 px. Stacked on #15. | None. |
| Control room mockup | `cursor/overnight-control-room-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/8 | Extra commit on the existing draft. Cream door, gold frame, plant-side window, three screens plus a video wall, slippers, coffee, plant, ceiling lights. Parts only. Speech box unchanged. | The footprint stayed so the ticker and the speech volume still line up. The integration build does not include this restyle until #8 is brought in again. A wider room is a follow-up if it still feels small next to the mockup. |
| Variant B mockup | `cursor/overnight-variant-b-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/7 | Extra commit on the existing draft. Advanced view, still off, shows gas turbine, HRSG, steam turbine, and grid export with Online or Off, plus fuel gas in MMBtu/h. | Not a pixel drawing of the pipes. Child branches and the integration build still have the earlier four-box graphic until they are restacked. |

## Round 3

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Boot smoke and CI | `cursor/overnight-ci-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/17 | Rojo builds the place, then Lune boots the server. A runtime Lighting.Technology write fails the check. Actions runs tests, the smoke check, Selene, and StyLua on pull requests. Stacked on #16. | None. The workflow does not publish. |
| Strings | `cursor/overnight-strings-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/18 | Faceplate, coach, status, ticker, goals, and the day report read from `Strings.luau`. Wording is unchanged. Yard plaques stay in `Yard.luau`. Stacked on #17. | None. |
| Integration 2 | `cursor/overnight-integration-2-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/19 | The branch to play. Round 2 (#11, #13–#16), the boot smoke and strings, plus the control-room and Variant B mockups. 45 tests and the smoke check passed. #10 is unchanged. Stacked on #18. | Open this branch in the morning, not #10. |
| Morning review | `cursor/overnight-morning-review-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/20 | `docs/MORNING_REVIEW.md`: which branch to open, a ten-minute play, and a recommendation on fuel, rejoin, settings, the control room, and Advanced view. Stacked on #19. | Read this page first. Recommendations are in the file. |
| Room in the smoke test | `cursor/overnight-smoke-room-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/21 | The boot smoke fails if the control-room door or the faceplate screen is missing. Stacked on #20. | None. |

## Round 4

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Review tip | `cursor/overnight-review-tip-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/22 | Morning review now says to open the tip of the stack. Stacked on #21. | Superseded by the next tip. |
| Day types | `cursor/overnight-day-variety-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/23 | Six day types, no new screen. Morning ticker is a word plus a subline. First day stays Ordinary. Numbers are in `docs/BALANCE.md`. Hour-by-hour beats always-Max on every special day. Stacked on #22. | On a shoulder day the block buttons lose money and always-Max finishes slightly green. Recommendation: leave it. The coarse buttons are the lesson. |
| Alarms | `cursor/overnight-alarm-variety-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/24 | Drum level, lube oil, fuel pressure, and inlet filter. Three free choices each. Holding load is the worst bet and can trip. Stacked on #23. | None. |
| First hints | `cursor/overnight-first-hints-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/25 | One dismissable hint at a time for a special day, a negative price, a derate, or a trip. Saved after dismiss. Stacked on #24. | None. |
| Monetization notes | `cursor/overnight-monetization-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/26 | `docs/MONETIZATION.md` proposes mugs, slippers, console themes, and nameplate colors. TEST ids are 0. No gameplay edge. Stacked on #25. | Prices are suggestions. |

## Round 5

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Shoulder buttons | `cursor/overnight-shoulder-fix-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/27 | Block buttons simulate each level and keep the one that makes money. Shoulder goes from -$7,346 to $16,159. Hour-by-hour stays at $24,111. Stacked on #26. | None. |
| Day type in Bidding | `cursor/overnight-bid-daytype-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/28 | Bidding leads with the day word and a subline that includes the unit, before Run this plan. Stacked on #27. | None. |
| Rank curve | `cursor/overnight-rank-curve-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/29 | `docs/RANKS.md`. A loss still grants XP. No step is more than about 2× the one before. Thresholds unchanged. Stacked on #28. | Leave the numbers. If the top should arrive sooner, move only Plant Manager from 9,000 toward 6,000. |
| Test coverage | `cursor/overnight-test-coverage-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/30 | Tests for profile merge, windy floors, emergency caps, and alarm outcomes. `docs/TEST_COVERAGE.md` lists what Lune cannot load. Stacked on #29. | None. |
| Cleanup | `cursor/overnight-cleanup-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/31 | Removed unused `Career.nextRank`, `Career.goals`, and the old block price-band cutoffs. No behavior change. No TODO markers were in the tree. Stacked on #30. | None. |

## Round 6

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| Gas-spike buttons | `cursor/overnight-gas-buttons-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/32 | Buttons score the day's fuel, windy floor, and emergency cap. Gas spike suggestion goes from -$17,610 to $1,108. Hour-by-hour stays $9,600. Full table in `docs/BALANCE.md`. Stacked on #31. | A short sample of seeds can still settle a few hundred dollars red from real-time noise. The forecast bid itself does not lose. |
| Bid invariant | `cursor/overnight-bid-invariant-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/33 | For 12 seeds of every day type, the block suggestion does not lose money on the forecast, and hour-by-hour is at least as good. Stacked on #32. | None. |
| Day report | `cursor/overnight-day-report-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/34 | One line when a gas spike, windy night, or shoulder day lost money, or when a heat wave or grid emergency was a large win. Stacked on #33. | None. |
| Copy | `cursor/overnight-copy-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/35 | Units and capitalization tightened. Windy nights clear below $0/MWh. The three locked tutorial sentences are unchanged. Stacked on #34. | None. |

## Round 7

| Item | Branch | PR | Summary | Needs Mike |
| --- | --- | --- | --- | --- |
| New-player protection | `cursor/overnight-newplayer-protection-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/36 | Naive is Medium at 210 MW all day. An unsubmitted window closes on the block suggestion. The first three days are Ordinary or Heat wave. A projected loss shows the dollar figure and Use suggested plan. 56 tests. Stacked on #35. | None. |
| Auto plan | `cursor/overnight-autoplan-tune-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/37 | Days 1–3 still get the suggestion. From day 4 an empty bid runs softer, near 85% of that margin, in real MW. One dismissible card names the gap. `AUTO_PLAN_EFFICIENCY` is 0.85. 57 tests. Stacked on #36. | None. |
| Monetization plan | `cursor/overnight-monetization-plan-cd8b` | https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/38 | Approved plan in `docs/MONETIZATION.md`. Launch sells nothing. Analyst is earned. Coach and Dispatcher wait until January. No paid forecast. Stacked on #37. | None. |

## Launch candidate

Branch `cursor/launch-candidate-cd8b`. Draft pull request: https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/39 . Not merged. Not published.

Every overnight head from #2 through #38 is already in this branch. Nothing was missing and nothing conflicted. The only new behavior is a locked line on the rank list: "Locked  AI Analyst. Unlocks at Shift Supervisor." It does not forecast.

Day-1 snapshot fix, `45c9c7a`, is on the launch candidate and on pull request 39. A fresh player has no personal best. Comparing that nil aborted the HMI push, so the faceplate stayed on Standby. The goals line now treats a missing best as unset, and one bad field warns instead of dropping the snapshot.

What's in the build: the market day, tutorial, bidding, six day types, fuel-aware block buttons, the day-4 auto plan, alarms and free responses, the end-of-day report, hints, goals, the control room, settings, the process graphic, and the monetization plan on paper. Pass ids stay 0. No paid items.


## Check workflow

From about 3:02 AM ET, Check failed on every overnight pull request that contains the workflow. The installer was run as `bash -s -- --no-modify-path`. Rokit's script reads that first argument as a release tag, asked GitHub for `v--no-modify-path`, and got a 404. Tests, smoke, Selene, and StyLua never started.

The fix is on `cursor/overnight-ci-cd8b` (pull request 17), which is where the workflow was added, and it was merged forward through pull request 36. CI also skips the trust prompt (`rokit install --no-trust-check`) and retries a download that GitHub answers with 403 when many jobs start together. Tool versions stay pinned in `rokit.toml`.

Pull requests 2–5, 7–11, and 13–16 do not contain the workflow, so Check does not run there. There is no open pull request 6 or 12. After the retry landed, Check on pull requests 17–36 was green.

Yard board, `62e3099`, is on pull request 39. The day sign sat across the control-room door. It now mounts on the left pier, in Builder Sans and the faceplate palette, and it does not collide with the walk.
