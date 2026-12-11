# Morning review

One page. Nothing here publishes or merges.

## Open this first

This is the Early Access launch candidate. It is not merged and it is not published.

Branch `cursor/launch-candidate-cd8b`.

Pull request: https://github.com/michaelmarkmchugh-creator/spark-spread-tycoon/pull/39

`rojo serve`, connect the plugin to `localhost:34873`, press Play. Studio shows the red TEST banner. That is expected. It is not the live place. Publish to TEST from your own machine. Do not use a live place.

## What's in the launch build

- Market day, tutorial, and bidding, with the day type named before you commit.
- Six day types. The first three days are Ordinary or Heat wave.
- Block buttons that use that day's fuel, floor, and cap. Days 1–3, an empty bid is the suggestion. From day 4 it is the auto plan, near 85% of that margin.
- Alarms with free responses, first-time hints, and week aims with no streak.
- End-of-day report: bars, grade, best call, one tip, and a day-type line when it explains the result.
- Control room, settings, and the optional process graphic.
- Rank list shows "Locked  AI Analyst. Unlocks at Shift Supervisor." No forecast from it yet.
- Monetization is a written plan only. Nothing is for sale. Pass ids stay 0.

## Play-test checklist

1. First session. You are on the ground, the plant is in front of you, and the faceplate says Standby. Every number has a unit. An empty dark baseplate means the boot failed.
2. Tutorial. The six notes can be skipped. Show the notes from How to play plays them again. The bubble stays on the screen.
3. Bidding. The day word and subline come before Run this plan. Set a plan, or leave the suggestion. The faceplate stays up.
4. Day types. Finish or skip into an Ordinary day and a Heat wave during the first three days. Later, look for a shoulder, a gas spike, a windy night, and a grid emergency. Each one names itself with a unit in the subline.
5. Alarms. Answer one. The choice is free. `/force trip`, `/force drum`, `/force lube`, `/force pressure`, and `/force inlet` are Studio only.
6. End-of-day report. Three bars, a grade, a best call, and one thing to try tomorrow.
7. Auto plan on day 4 or later. Do not submit a bid. The card says you could have earned about some dollars more. Dismiss it. It stays gone for that day. Days 1–3 still say we used the suggested plan.
8. Control room. Press H, or Walk the yard. The thumbstick stays clear. The shift lead speaks only inside the cream door.
9. Settings. Reduced motion and Colorblind shapes work, then reset when you leave. Advanced view is off until you turn it on.
10. Ranks. Open How to play or the market day summary. Shift Supervisor lists the locked AI Analyst. It does not offer a forecast.

In Studio, `/skip` moves the phase.

## Ten-minute play

1. You should be standing on the ground with the plant in front of you. An empty dark baseplate means the boot failed. Stop and look at the server output.
2. The faceplate says Standby, hour ending 01, and every number has a unit. The day-ahead line names the day type, a word plus a subline. The first three days say Ordinary or Heat wave. Open Bidding. The plan is already the suggestion. Set a different plan, or leave it. Run this plan. The faceplate stays up. If you never bid on days 1–3, the next phase says we used the suggested plan. From day 4 the same empty bid says you could have earned about some dollars more, and Dismiss clears that card for the day.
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

**New players.** Naive is Medium at 210 MW all day, and it loses on a shoulder, a gas spike, and a windy night. Days 1–3, an empty bid still gets the block suggestion. From day 4 it gets the auto plan, about 85% of that margin, in real megawatts. The card says what bidding yourself was worth, once, and Dismiss clears it. Recommendation: play day 1 without bidding, then a later day the same way, and confirm the two sentences.
