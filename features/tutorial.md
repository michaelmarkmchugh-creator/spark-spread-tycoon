# Guided tutorial

## Sub-features

Coach steps 1 through 6 in `Strings.Coach.steps`: open Bidding, accept the default plan, run the plan, watch hour 1 clear, answer the practice trip, finish. `TutorialGate.advance` is what those clicks call. Step 4 also accepts `Next` (`Strings.Coach.next`) so a finished day cannot soft-lock.

## How to get to it (user POV)

A new profile has `tutorialSeen == false`. The first state snapshot sets `tutorial` true and the client opens step 1. The gold coach says `Step 1 of 6`.

## Driving it with the verify harness

`lune run scripts/verify/drive.luau` while launch is running. Clicks, in order: `Bidding`, `Looks good`, `Run this plan`, wait for the clock, `Hot restart`, `Finish`.

## Gotchas

The practice card is client-only. If `ScenarioResponse` increments, the journey fails: a practice choice must not hit `onResponse`. The coach label can still read `Step 6 of 6` after Finish; the proof is `parentVisible == false` plus `tutorial == false` on the next snapshot. The 3D yard does not build here (`YardDetail` divides a Vector3). That does not block this journey. Rendering, hit-testing, and the published TEST place are not proven.
