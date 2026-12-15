# Unit trip and the practice card

## Sub-features

A real `UnitTrip` opens `CriticalAlarm` over the dimmer (`Hmi.luau`, ZIndex 42 over the dimmer at 40). Tutorial step 5 opens the same card with title `ALARM · PRACTICE TRIP` and the subline from `TutorialPractice.card`. Choices are Hot restart, Investigate first, and Bypass trip in DCS. Practice resolution never calls `choose`.

## How to get to it (user POV)

Finish the plan and let hour 1 clear during the tutorial. The coach says `Step 5 of 6` and the card is in front of the board. Pick any choice. The coach then explains that choice in one line. Profit and Clean day do not move.

## Driving it with the verify harness

Included in `lune run scripts/verify/drive.luau`. It clicks `Hot restart` and records `scenarioResponses == 0` and equal profit before and after.

## Gotchas

A real trip is not forced on this path. `/force trip` is Studio-or-TEST chat, and `debug` is false when `PlaceId` is 0, so this harness cannot open a live trip without pretending to be Studio. The journey fails closed if the practice button is missing. Do not call `TutorialPractice.resolve` from the drive as a substitute for the click; the click is the proof. The dollar line on a real bypass (`If it fails: about …`) is not rendered here because no real trip is active.
