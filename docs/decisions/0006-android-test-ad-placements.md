# 0006: Android AdMob test placements

- Status: approved by the Product Owner on 2026-12-31 for Android testing
- Date: 2026-12-31

## Context

The Product Owner wants to test two ad placements on Android. A player can choose to watch a rewarded ad for an earlier hint. An interstitial can occasionally appear between completed levels. Test inventory lets the team check these flows on a device before any live rollout.

## Alternatives

- **Local preview.** A simulated ad checks the result card and hint wording offline. AdMob test inventory also exercises loading, full-screen callbacks and Android lifecycle changes.
- **Rewarded hints alone.** This exercises the optional hint. A between-level interstitial test also measures the interruption at a natural break in play.

## Decision

Use only the official [AdMob Android test app and ad unit IDs](https://developers.google.com/admob/android/test-ads). Enable test mode only when the Android export includes a dedicated feature flag. Ordinary exports remain playable without initializing the ad SDK. The experiment has no banner placement.

### Rewarded hint

- After the first completed failed rush-hour test on a campaign level with an available hint, offer an early hint in exchange for an optional rewarded ad. The opening tutorial, a refused or abandoned test, and Free Play never present this offer.
- A player can leave the result or continue editing. If the ad is unavailable or fails, return control to the same result immediately. If they dismiss it without earning the reward, return to that result. The SDK's earned-reward event authorizes the existing hint once for that result. A dismissal event alone grants nothing.
- Keep the ordinary hint free from the second completed failed test. The ad leaves roads, costs, stars and campaign progress unchanged.

### Between levels

- Only the **Next level** action on a win result can show an interstitial. At least four distinct first wins must have accumulated in the current session since the last shown interstitial. Replays and repeated actions on one result do not count as first wins.
- Leave at least three minutes between interstitial displays in the same session. Use elapsed time. Reset the counter and start the cooldown on a confirmed display. Failed or unavailable attempts leave the count intact.
- The next level opens immediately if a cached ad is unavailable or the show fails. After a successful display, dismissal continues to the next level. The transition happens once, including if callbacks repeat or arrive late.

### Boundaries

- The Godot app owns placement eligibility, the in-session counter and elapsed time, the current result, reward granting and navigation. The existing progress state establishes whether a win is the player's first on that level. Ad state does not persist in a save.
- The Android SDK adapter owns asynchronous initialization, loading and displaying test ads. It reports whether an ad is ready and sends shown, reward, dismissal and failure events. The app starts and plays while initialization or loading is pending. A placement only attempts to show a cached ad.
- Tie every show to its result or transition, accept only one active show, and handle each reward and continuation at most once. Late callbacks for an expired result have no effect. Ads appear only on results or between levels, outside traffic play.
- The C++ traffic core and level data remain independent of the ad adapter. The Android test APK uses Poing Studios AdMob v5.1.0 with its Godot 4.8 Android archive and the Google Mobile Ads SDK. Vendor binaries are staged for that export. [Android export setup](../../app/README.md#android-admob-playtest-export)

## Consequences

- Automated app tests can use a fake adapter and clock to cover tutorial exclusion, the first and second loss, four distinct first wins, the three-minute cooldown, unavailable ads, late or duplicate events, and exactly-once continuation. Check feature-disabled exports and the core dependency boundary separately.
- Verify a feature-enabled Android build with test inventory, including successful shows, no fill, dismissal and returning from a full-screen ad.
- Live rollout, production signing, and privacy and consent requirements remain open. This approval covers only the Android test experiment.
