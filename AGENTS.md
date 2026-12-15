# Agent rules

These are the repeat mistakes. The check named in the last column is the thing that fails the build. `lune run scripts/verify/guards.luau` runs all of them. `lune run scripts/verify/prove-guards.luau` replays the old tree and expects each check to reject it.

| Rule | What to do instead | Enforced by |
| --- | --- | --- |
| Do not bring back the full-screen Trip frame or the "Unit status" screen. | The trip UI is `CriticalAlarm`. | `Guards.legacyChrome` |
| A transparent faceplate must not keep its stroke. | Set `faceStroke.Transparency = 1` whenever the face background is transparent. | `Guards.legacyChrome` |
| Do not drop the plant-train pipes or the trend axes while polishing layout. | Keep `DesktopFlow` dots, the `12a` ticks, and `placeSteps` for the bid. | `Guards.boardMarkers` |
| A tutorial step must be finishable without a random alarm or a forced edit of every bid. | `TutorialGate.completes` names the action. Step 2 accepts `looksGood`. Step 5 resolves `TutorialPractice` on the client. | `Guards.tutorial` and `lune run tests/run.luau` |
| Do not create a TextButton that only sets `Enum.Font`. | Use `metalButton`, or set `FontFace` to Builder Sans (`SANS` / `SANS_BOLD`). | `Guards.buttonFont` |
| Status is a word plus a subline, and the word is uppercase. Numbers that are megawatts say MW. | `Strings.Status.starting = "STARTING"` and `offDetail = "By plan · 0 MW"`. | `Guards.statusWords` |
| Do not let bypass look like the dominant choice. | Show `If it fails:` from `Decisions.bypassFailureCost`. Keep `BypassRepairDollars` at least 650000. The expected value stays worse than hot restart. | `Guards.bypass` and the bypass test in `tests/run.luau` |
| Play the HMI before merging. | `lune run scripts/verify/launch.luau`, then doctor, drive, cleanup. See `.cursor/skills/verify-spark-spread/SKILL.md`. | Check workflow, Verify playtest |

Headless runs do not prove Roblox rendering, the topbar line on a real screen, Studio chat, or a live DataStore save. Those stay for the TEST place.
