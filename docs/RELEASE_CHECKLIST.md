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
8. Paste the live pass id into `GamePassIds.Live.Supporter` in `src/shared/Config.luau` only when you are ready for the live experience. Leave `GamePassIds.Test.Supporter` at `0` until the TEST experience has its own pass. `0` skips the check. The thanks button prompts a purchase only when the server is the TEST place and the test id is set. It never prompts a live id. Do not put a live place id in the repo.

## Done in this build

- Settings has Reduced motion (flow dots stay at one speed, profit does not roll up, trip flash and camera shake stay off) and Colorblind shapes (a mark next to the status word).
- The tutorial funnel logs `TutorialFunnel` through `AnalyticsService:LogCustomEvent` when a step is reached, skipped, or finished. A bad step is dropped.
- Supporter stays a badge and a nameplate. There is still no paid restart and no pay-for-power item.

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

- One faceplate: profit, 2×2 readout, status word plus subline, and seven sections (bidding with an advanced tab, alarms, summary, leaderboard, how to play, supporter, settings).
- Trip card with hot restart, investigate, and the high-risk DCS bypass. No Robux.
- Career ranks from XP, three optional goals, achievements, and cosmetic plume/mug/accent colors by rank.
- Quiet shift callout when a day has no unit alarm and no heat wave.

## TEST vs LIVE

The live experience and the private TEST experience are different places. The test place is `Config.TEST_PLACE_ID` (`130060428867324`) in universe `Config.TEST_UNIVERSE_ID` (`10783573649`). Live place and universe ids are not in this repo. A published server shows the red "TEST BUILD - NOT LIVE" banner, uses `TEST_` DataStore names, and resolves pass and product ids from the Test tables only when `game.PlaceId` equals `TEST_PLACE_ID`. Studio also shows the banner so a local playtest is obvious. Studio does not use the test DataStores or the test pass table, because its PlaceId is 0.

1. Publish a build to that test place. Do not paste the live place id anywhere in the repo. The publish script still requires the environment variables below, and they must be this test universe and place.
2. Create an Open Cloud API key that can publish the test universe, and a separate key that can publish the live universe. Keep them in the environment, not in git.
3. Test publish, from the repo root:

```bash
export ROBLOX_TEST_PUBLISH_KEY=...
export SST_TEST_UNIVERSE_ID=...
export SST_TEST_PLACE_ID=...
./scripts/publish-test.sh
```

The script takes no arguments. It builds with rojo, writes `builds/sst-test-<utc timestamp>-<git sha>.rbxl`, and uploads that file only to `SST_TEST_PLACE_ID`. It refuses to run if any of those three variables is missing. `builds/*.rbxl` is gitignored.

4. Play the test place. The banner is pinned at the top. The server output line is `[SST] TEST BUILD - running in TEST place` plus the place id. Scores go to stores named `TEST_SST_...`, not the live stores.
5. When that exact file is the one you want on live, promote it. This does not rebuild.

```bash
export ROBLOX_LIVE_PUBLISH_KEY=...
export SST_LIVE_UNIVERSE_ID=...
export SST_LIVE_PLACE_ID=...
./scripts/promote-to-live.sh --file builds/sst-test-<timestamp>-<sha>.rbxl
```

The script asks you to type `PUBLISH LIVE`. Anything else cancels. There are no default ids and no default key. Neither script prints the API key.
