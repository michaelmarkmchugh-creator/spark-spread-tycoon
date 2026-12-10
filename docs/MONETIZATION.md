# Monetization

Cosmetic only. A purchase never changes megawatts, price, fuel, heat rate, alarms, or restarts. There is no paid restart, no paid repair, and no loot box.

The supporter pass that already exists is a thanks badge and a nameplate. These ideas sit beside it. They are not built. The TEST pass ids in `GamePassIds.Test` are `0`, so nothing can be prompted. Live has no ids for them.

Prices are suggestions in Robux for when Mike creates the passes on the TEST experience. Change them before they exist. Do not paste a live pass id into this repo.

## What a player can buy

| Item | What they see | Suggested price |
| --- | --- | --- |
| Plain mug | White mug on the shift lead's desk | 50 R$ |
| Plant mug | Green mug, same desk, same coffee | 50 R$ |
| Plaid slippers | The pair by the door | 50 R$ |
| Solid slippers | A single-color pair by the door | 50 R$ |
| Night consoles | Darker screen chrome. The numbers do not change | 100 R$ |
| Paper consoles | Lighter screen chrome. The numbers do not change | 100 R$ |
| Brass nameplate | Nameplate color on the supporter badge | 80 R$ |
| Steel nameplate | Nameplate color on the supporter badge | 80 R$ |
| Desk set | Mug, slippers, console theme, and nameplate together | 200 R$ |

200 R$ for the set is less than buying the pieces one by one. It is still only looks.

## What stays free

- Every alarm choice, including the restart and the bypass
- Bidding, the day types, and the grade
- Reduced motion and colorblind shapes
- The first mug, the plaid slippers already in the room, and the current console colors

Someone who never pays can finish every day the paying player can.

## Rules for a later build

1. Create the passes on the TEST experience only.
2. Paste those TEST ids into `GamePassIds.Test`. Leave Live at supporter `0` until a separate decision.
3. `Config.canPromptSupporter` stays limited to the TEST place. New prompts use the same gate.
4. The server may read ownership only to set a color or a model. `RoundService` must not read these ids.
5. If an item would change MW, price, fuel, or a restart, do not sell it.
