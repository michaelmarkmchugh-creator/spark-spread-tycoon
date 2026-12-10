# Performance

Counted with `lune run tests/perf.luau` against the yard the server builds. This is the plant model only. It does not include the player character or the faceplate, which is a ScreenGui created on the client.

| What | Count |
| --- | --- |
| BaseParts | 1,833 |
| All instances under the plant | 1,903 |
| SurfaceGuis | 12 |
| TextLabels on those boards | 23 |
| PointLights | 8 |
| Models | 12 |

Parts stay inside the 1,500–3,000 budget the density test enforces. Twelve SurfaceGuis is the outdoor ticker, the equipment plates, and the two control-room consoles. Eight flow dots sit on the faceplate, not in the world.

## What was updating too often

The server pushes a snapshot about four times a second (`task.wait` clamped to 0.25s) for as long as a phase is running.

The faceplate Heartbeat was moving all eight flow dots every frame, even while the board was closed and the player was walking the yard. That is about 480 position writes a second at 60 fps, on top of a profit string rewrite every frame.

The console script walked every descendant of the plant (about 1,900 instances) on every snapshot, then wrote four labels on each screen even when the numbers had not changed.

## What changed

- Flow dots move only while the faceplate is open and the short plant train is visible. Advanced view and Walk the yard both stop them.
- The profit text is written only when the formatted dollar string changes. A closed faceplate snaps the number and skips the roll-up, the status flash, and the price pulse.
- Console screens are found once. A label is set only when its text changes, so a quiet hour does not dirty the SurfaceGui.
- Camera shake still runs in the yard. It is a short trip reaction, not a loop.

## Phone target

The expensive walk is the yard, with the faceplate closed. That path no longer animates dots or rewrites the profit label. The plant is one Atomic-streamed model with `StreamingMinRadius` 220, and Future lighting is set in the place file rather than every frame.

This environment cannot measure a handset frame time. The check that can run here is the instance budget plus the rules in `UiBudget`: hidden work stays off, and an unchanged string is not written. `tests/run.luau` covers those rules.
