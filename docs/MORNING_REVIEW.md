# Morning review

One page. Nothing here publishes or merges.

## Open this first

Open the tip of the stack, not an earlier snapshot.

Branch `cursor/overnight-copy-cd8b`.

Pull request: https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/35

That branch is the tip. It is the round 6 stack: fuel-aware buttons, the bid invariant, the day-report line, and the copy pass. Leave pull request 10, 19, and 34 as earlier snapshots.

`rojo serve`, connect the plugin to `localhost:34873`, press Play. Studio shows the red TEST banner. That is expected. It is not the live place.

## Ten-minute play

1. You should be standing on the ground with the plant in front of you. An empty dark baseplate means the boot failed. Stop and look at the server output.
2. The faceplate says Standby, hour ending 01, and every number has a unit. The day-ahead line names the day type, a word plus a subline. The first day should say Ordinary. Open Bidding. Set a plan that is not Max all day. Run this plan. The faceplate stays up.
3. Press H, or Walk the yard. The bottom of the screen stays clear for the thumbstick. Walk in the cream door. The shift lead speaks only inside the room. The desk has Bidding, Faceplate, and Trends. Step back outside. The speech goes away.
4. Settings. Turn on Reduced motion, then Colorblind shapes. The status word gains a mark. Turn them off. They reset when you leave.
5. Advanced view is off. Turn it on. You should see gas turbine, HRSG, steam turbine, and grid export. Turn it off. The short train and the trends come back.
6. If a hint card appears, only one shows. Dismiss it. It should not come back.
7. If you have time, finish the day. The summary has three bars, a one-line grade, a best call, and one thing to try tomorrow. The goals card invites one aim and does not mention a streak.

In Studio you can type `/skip` to move the phase. `/force trip`, `/force drum`, `/force lube`, `/force pressure`, and `/force inlet` open an alarm card. Those commands are Studio only.

## Decisions

**Fuel at $8.10/MMBtu.** A cheap hour loses money. Over 400 days, always-Max averaged $81,867 and was the best habit on 71 days. The block suggestion averaged $103,373. A naive Medium-all-day still finished at $14,313. Recommendation: keep $8.10. The block buttons now pick the level that makes money, so a shoulder day finishes green. If a day feels harsh, say so before changing the fuel price.

**Cross-server rejoin.** Leaving and coming back on the same server keeps the live plan. A different server starts fresh. Recommendation: leave that. Saving a half-finished day is worse than a clean start.

**Settings persistence.** Reduced motion and colorblind shapes last for the session only. Recommendation: leave them unpersisted until a player asks for them to stick.

**Control room look.** Cream door, gold frame, plant-side window, three screens, video wall, slippers, coffee. The footprint is the original shell so the outdoor ticker and the speech box still match. Recommendation: play it against views A, B, and C. Say if the room should get wider. Do not add more props until the size feels right.

**Advanced view.** Off until the player turns it on. Four stations and a fuel-gas line, not a drawing of every pipe. Recommendation: keep it off by default. Say if the four stations are enough.

**Gas-spike buttons.** The buttons now score that day's fuel, so a gas spike suggestion finishes about $1,108 instead of -$17,610. Hour-by-hour still makes about $9,600. Recommendation: leave this. The remaining gap is the thin hour inside a block.

## Round 7 stopped

No round 7 branch was opened. The tip is still pull request 35. Nothing below is in the build.

- Naive is not defined beyond the one-line habit in `docs/BALANCE.md`.
- An untouched plan is not labeled as the suggested plan, and the table has no untouched-default column.
- The first three days are not limited to Ordinary or Heat wave.
- A projected-loss warning is not on the live plan estimate.
- Tests for that default and that onboarding window were not added.
