# Early Access release checklist

Do these in Roblox before the public open (Friday–Saturday, Dec 12–13). This repo does not publish or merge for you.

## Place

1. Publish the place from Studio (File → Publish to Roblox) and set it as the experience start place. Live DataStores need a published universe.
2. Complete the maturity questionnaire. The soft launch is 16+. The in-game content is written for 13+ (no gore, no paid power, slippers-and-coffee shift lead).
3. Set the genre to Simulation or Tycoon.
4. Check the title reads Spark Spread Tycoon.
5. Upload a 512×512 icon and thumbnails. The yard is a code-built 1×1 at dusk. Screenshot that. Do not promise Toolbox models.

## Data and the supporter pass

6. Game Settings → Security → Enable Studio Access to API Services, or playtest scores stay on the in-server board.
7. Create one Game Pass on this experience. It is a thank-you only: a badge and a nameplate. Do not attach it to MW, price, fuel, restarts, or repairs.
8. Paste the pass id into `GamePassIds.Supporter` in `src/shared/Config.luau` and publish again. `0` skips the check.

## Do not add

9. Do not add developer products for repairs, restarts, skips, filters, or the DCS bypass. Those choices are free on purpose. The bypass is a bad bet in in-game dollars.
10. Do not add sounds. Voiceover is recorded separately. There is no audio in this build.
11. Do not add loot boxes, countdown offers, or streak penalties.

## Play a day in Studio

12. `rojo serve`, connect the plugin to `localhost:34873`, press Play.
13. Confirm you stand on the ground and the unit is not buried. The control-room sign shows dashes, then H.E., Load, real-time price, and MW.
14. Run a plan. The faceplate stays. Walk the yard with the yard button or H. The bottom of the screen stays clear for the thumbstick.
15. Force a filter alarm and open the radio panel from the yellow status box. Force a trip and confirm the alarm card, the three choices, and the shift lead's line.
16. Finish a day. The summary shows a grade, a perfect-bid line, one tip, and tomorrow's forecast. About one later day in six should be a quiet shift.
17. Confirm a new best appears on the yard board and in the leaderboard panel (today, best day, lifetime).

## What ships in this build

- One faceplate: profit, 2×2 readout, status word plus subline, and six sections (bidding with an advanced tab, alarms, summary, leaderboard, how to play, supporter).
- Trip card with hot restart, investigate, and the high-risk DCS bypass. No Robux.
- Career ranks from XP, three optional goals, achievements, and cosmetic plume/mug/accent colors by rank.
- Quiet shift callout when a day has no unit alarm and no heat wave.
