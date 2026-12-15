# Goals and pacing

## Sub-features

Today's chips for Personal best and Clean day: `NOT YET`, `AT RISK`, `BEHIND`, `ON TRACK`. `GoalChips.mark` in `src/shared/GoalChips.luau` is what `DesktopFace.paint` uses. A saved lifetime achievement does not mark today on track. Negative profit is `BEHIND`. A positive day behind `best * hour / 24` is `AT RISK`. No cleared megawatts is `NOT YET`. A bypass sets `hadTrip`, so Clean day stays `BEHIND`.

## How to get to it (user POV)

The right column of the desktop board, under the alarm card. The header is `TODAY'S GOALS`.

## Driving it with the verify harness

The tutorial evidence snapshot includes `goals` from `Progression.view` for a brand-new profile: Personal best `done: false`, mark `When you want`. `outputByHour` for hours 1 and 2 is 0 on the default overnight-off plan, so `GoalChips.mark("personal_best", { produced = false, ... })` is `NOT YET`. The harness does not screenshot the chip. `lune run tests/run.luau` asserts the three chip states.

## Gotchas

The state remote's `mark` field is the lifetime aim copy (`When you want` / `Later`), not the chip text. Reading `goal.mark == "Done"` and calling the day on track is the old bug. If `outputByHour` never arrives, do not invent `produced = true` to make a chip look on track; fail the journey.
