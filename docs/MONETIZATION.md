# Monetization

Approved plan. Nothing here is for sale at Early Access launch. Pass ids in this repo stay `0`. Do not paste a live pass id here.

The audience is older. Income centers on time in the plant, new challenges, and status. Cosmetics stay minor. A purchase never sells a better forecast, a better price, or a restart.

## Principle

Roblox Premium Payouts pay for session time. That is the base. Players who stay for a full market day are the business.

What we sell sits on top of that:

- Scenario packs are new challenges, 100–300 R$. A winter storm, a heat dome, a peaker, or a battery plant. They add a problem. They do not reveal the next day's price.
- Private servers are for coworker crews who want their own room.
- The supporter pass puts a name on the control-room wall. Status, not a skin.
- Skins stay small: a mug, slippers, a console theme. They are not the offer.

Pay-for-power is off the table. No paid forecast, no paid market wire, no paid alarm answer, no paid restart, no loot box.

Someone who never pays can play every ordinary day, see every price the market prints, and reach every rank.

## AI Analyst

Earned, not sold. It unlocks at Shift Supervisor, 4,500 XP, and it is the same tool for everyone who gets there. It helps read the forecast the player already has. It does not sell a better one.

At Early Access launch, Dec 12–13, the rank list shows it locked. It goes live in the first update, about 1–2 weeks after launch, when the first players are approaching that rank.

## After-Action Coach

Paid, January. After a day has cleared, it shows what the ideal bid would have been and why. Hindsight only. It never names tomorrow's price, tomorrow's day type, or a bid the player has not yet made.

The first 3 reports are free, during the onboarding days. After that, the coach is a purchase.

## AI Dispatcher

Paid, January, and it launches with the supporter pass. It is a hands-off time saver. It runs the plant at the block-suggestion level for that day, never better than the suggestion a player could have picked by hand.

Days it runs still pay cash. They do not post to the leaderboard, and they do not move rank.

## Cosmetics, kept small

These are looks only. They are not built. Suggested prices, for when a TEST pass exists:

| Item | What they see | Suggested price |
| --- | --- | --- |
| Plain mug | White mug on the shift lead's desk | 50 R$ |
| Plant mug | Green mug, same desk, same coffee | 50 R$ |
| Plaid slippers | The pair by the door | 50 R$ |
| Solid slippers | A single-color pair by the door | 50 R$ |
| Night consoles | Darker screen chrome. The numbers do not change | 100 R$ |
| Paper consoles | Lighter screen chrome. The numbers do not change | 100 R$ |
| Brass nameplate | A color on the supporter name | 80 R$ |
| Steel nameplate | A color on the supporter name | 80 R$ |
| Desk set | Mug, slippers, console theme, and nameplate together | 200 R$ |

The first mug, the plaid slippers already in the room, and the current console colors stay free. The supporter name on the wall is the status item. These skins are the minor ones beside it.

## Roadmap

Launch, Dec 12–13, sells nothing. The Analyst is visible and locked on the rank list. Premium Payouts are the only income, and they depend on people staying.

Then a small event every 1–2 weeks. Each event ships with one scenario pack or one limited cosmetic, not both as a bundle that gates the day. The ordinary market day stays free.

| When | What ships |
| --- | --- |
| Dec 12–13 | Early Access. No paid items. Analyst shown locked at Shift Supervisor. |
| About 1–2 weeks later | First update. Analyst goes live for anyone at that rank. Same tool for everyone. |
| Every 1–2 weeks after | A small event, paired with a scenario pack (100–300 R$) or a limited cosmetic. |
| January | After-Action Coach, hindsight only, first 3 reports free. AI Dispatcher with the supporter pass. Dispatcher days pay cash and do not count for the board or for rank. |

## Rules for a later build

1. Create passes on the TEST experience only. Paste those ids into `GamePassIds.Test`. Live stays at supporter `0` until a separate decision.
2. `Config.canPromptSupporter` stays limited to the TEST place. New prompts use the same gate.
3. `RoundService` must not grant MW, price, fuel, or a restart from a pass. A dispatcher run uses the block suggestion and is flagged off the leaderboard and off rank.
4. The Analyst is a rank unlock. Do not put a product id on it.
5. The Coach may explain a day that has already cleared. It may not describe a future day.
6. If an item would tell the player a price they have not earned, do not sell it.
