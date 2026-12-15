# Player features

These are the journeys the verify skill drives or refuses. Commands assume `lune run scripts/verify/launch.luau` is already up on port 8791.

| Feature | File | Drive |
| --- | --- | --- |
| Guided tutorial, all 6 steps | `features/tutorial.md` | `lune run scripts/verify/drive.luau` |
| Bidding and the first cleared hour | `features/bidding.md` | included in the tutorial drive |
| Unit trip decision card, including the practice trip | `features/trip.md` | included in the tutorial drive |
| Goal chips NOT YET / AT RISK / BEHIND | `features/goals.md` | snapshot fields in the tutorial evidence; chip text is `GoalChips` |
| Board state STARTING / online / offline | `features/starting.md` | `lune run scripts/verify/drive-starting.luau` on a fresh launch |
