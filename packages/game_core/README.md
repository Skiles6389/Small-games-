# game_core

Shared building blocks for every game in this repo. Import everything with:

```dart
import 'package:game_core/game_core.dart';
```

| Piece | What it does |
| --- | --- |
| `CalmGameApp` | The app shell every game uses: the theme, larger text, reduced motion, a phone-like column on wide screens (`columnWidth`) and the tutorial on first launch. A game may give a `surroundBuilder` to draw something of its own behind and beside that column (Minefield draws islands) |
| `GameHomeScreen`, `DailyCard`, `showDifficultySheet` | The home screen (logo, name, streak counter, daily card, Continue / New game) and the sheet for picking a difficulty |
| `GameSettingsScreen`, `SettingsToggle` | The settings screen: theme, vibration, sound, larger text, how to play, Remove Ads, privacy choices, reset. A game adds its own switches |
| `GameStatsScreen`, `StatsMode` | Played, won, streak, and a row of wins and times per mode |
| `WinCelebrationScreen` | The "you won" screen: badge (or a picture of the game's own), confetti, results card, buttons. Counts the finished game and shows the full-screen ad on the way out |
| `BoardCover`, `PausedOverlay`, `GameOverPanel` | Panels laid over a board: paused, and game over with "Watch a video for an extra life" (and a small picture, shown only where it leaves room for every button) |
| `RoundActionButton`, `ActionBadge` | A round button with a label and a small tag ("ON", "AD", "3 FREE") for a row of game controls |
| `calmPageRoute`, `fadeSlide` | The gentle page change between screens |
| `CalmTheme`, `CalmColors` | The calm dark-mode look. Use `CalmColors.of(context)` in widgets |
| `CalmThemes`, `ThemePicker` | The four color themes the family shares (Midnight, Forest, Dusk, Ember), the Rainy one, and a picker that only lets unlocked ones be chosen. A game hands `GameServices` its list (`themes:`); the first is the look its players start with. `CalmThemes.rainy` is the list with Rainy first |
| `CalmScaffold`, `CalmBackdrop` | A page of the game. If the theme has a picture to go behind every page (the rainy one has), the page is see-through and the picture shows wherever the page draws nothing |
| `RainBackdrop`, `AmbientMotion` | The rainy theme's picture: a blue-grey window with far-off lights, drops on the glass and fine rain falling. Thirty frames a second, at rest while covered or in the background, still with "Reduce motion". Tests switch the endless motion off with `AmbientMotion.enabled = false` (see `test/flutter_test_config.dart`) |
| `GameServices`, `GameServicesScope` | Creates and shares everything below. Use `GameServices.of(context)`. `completeDaily(date)` records a daily win and hands out rewards; `earnReward(context, ...)` shows a rewarded video and `earnHint(context)` uses a free hint first; `showInterstitialIfDue(context)` shows the occasional full-screen ad between games |
| `SettingsController` | Settings saved automatically (vibration, sound, larger text, mistake limit, tutorial seen). Games can add their own keys. Every game after the first passes `ownSettings: true` to `GameServices.create`, so games sharing one web site do not share settings |
| `KeyValueStore`, `SaveSlot` | Saving data (device storage, or memory in tests) and auto-save slots |
| `StatsRepository` | Games played and won, plus best and average times for each mode |
| `DailyPuzzle`, `StreakTracker` | Daily seeds that match for everyone on the same date, the streak (with streak freezes) and the list of solved days |
| `StreakRewardPlan`, `StreakRewards` | Which streak days earn which rewards, and what the player owns (free hints, themes, badges). Each reward is given once |
| `StreakCounter`, `StreakRewardsScreen` | The streak for a home screen (animates when it grows) and the screen with milestones, progress and rules |
| `RewardUnlockedBanner` | The "Reward unlocked!" panel for the bottom of a `ResultsCard` |
| `DailyStreakScreen`, `MonthCalendar` | A month-view calendar of solved daily puzzles with current and best streak |
| `GameFeedback`, `FeedbackEvent` | Light vibration and soft sounds for "place", "error", "complete" and "explode", each behind its own setting. A game can pick its own sound for a moment (Minefield sounds a ship's horn for a win) |
| `SoundPlayer`, `GameSounds` | Plays the bundled sound effects in `assets/sounds/` (made by `tool/generate_sounds.dart`) |
| `Ambience`, `AmbienceSound`, `AmbiencePlayer` | A quiet sound that plays on and on behind a game (`AmbienceSound.rain`), with its own switch in Settings (on until the player turns it off). It plays under the player's own music, is silent when an iPhone is switched to silent, stops in the background and during video ads. The file is in `lib/ambience/` (its README says where it comes from); a game that wants it names it in its own `pubspec.yaml` |
| `CalmConfetti`, `ResultsCard` | A quiet win celebration and the card with time, mistakes and so on |
| `HowToPlayScreen`, `TutorialPage` | Swipeable first-run tutorial cards |
| `CalmTextScale` | Applies the "Larger text" setting to a whole app |
| `SeededRandom`, `stableHash` | Random numbers that come out the same on phones and on the web |
| `AdService` | What games ask of ads: a banner, a rewarded video, a full-screen ad, privacy choices |
| `AdMobAdService`, `AdsSdk` | Real Google AdMob ads on Android and iOS: consent (UMP), Apple's tracking prompt, loading and showing. The decisions are testable; `GoogleAdsSdk` holds the SDK calls and is left out of web builds |
| `FakeAdService` | Labeled placeholder ads for the web, instant fakes for tests |
| `AdConfig`, `AdUnitIds`, `createAdService` | A game's AdMob ids (Google's test ids built in) and the right ad service for the device |
| `BannerStrip`, `AdBannerSlot` | The strip a banner lives in: reserved while loading, folds away if nothing loads, gone after "Remove Ads" |
| `PurchaseService` | In-app purchase interface, with a fake version |

Run the tests with `flutter test`. Add `--platform chrome` to run them in a
browser.
