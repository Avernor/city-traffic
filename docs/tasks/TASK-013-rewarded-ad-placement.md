---
id: TASK-013
status: in-progress
owner: Codex
---
# TASK-013: Android AdMob test placements

## Objective
Test an opt-in rewarded hint and an occasional ad between campaign levels on Android.

## Context
The Product Owner reported better gameplay and road building in the Android playtest and chose both placements with Google's AdMob test ads. [Decision 0006](../decisions/0006-android-test-ad-placements.md)

## Scope
Offer an early hint after the first completed failed rush-hour test on an eligible campaign map. Give the existing hint when the player earns the reward and returns. Preserve the free hint from the second failed test. On **Next level**, offer an interstitial after four distinct first wins since the last shown ad, with a three-minute cooldown in the session.

## Non-goals
Live inventory, paid rewards, banners, ad mediation, and iOS ads.

## Constraints
Only Android exports with the `admob_test` feature use the SDK. Use the official sample app ID and demo ad unit IDs. Continue playing when an ad is unavailable. Each ad can grant at most one reward or trigger one level transition.

## Dependencies
The existing rush-hour results and hint flow, plus the Poing v5.1.0 Android bridge for Godot 4.8 and the Google Mobile Ads SDK in the test APK.

## Files
`app/ads.gd`, `app/admob_test.gd`, `app/main.gd`, `app/level.gd`, `app/test.gd`, the Android test build setup, and this task file.

## Tools and skills
Ponytail, Godot GDScript, headless testing, and Godot Android export.

## Acceptance criteria
- [ ] A suitable first loss offers a rewarded ad when one is loaded. The opening tutorial, an ordinary build, a win, and a refused test have no offer.
- [ ] Dismissal without a reward keeps the result. An earned reward opens the existing hint once and the free hint remains available from the second loss.
- [ ] An interstitial only appears after an eligible Next level tap. Its absence, failure or dismissal lets the player advance once.
- [ ] The feature-tagged APK is signed as a City Traffic Test update and contains the Google demo app ID and the SDK.

## Verification
Run the Godot and repository checks. Check the export feature tag, APK signature and alignment.

## Deliverables
The two placements, automated tests, and an AdMob Android playtest APK.

## Results
Review pending. Verification pending.
