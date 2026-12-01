# game_core

Shared building blocks for every game in this repo. Import everything with:

```dart
import 'package:game_core/game_core.dart';
```

| Piece | What it does |
| --- | --- |
| `CalmTheme`, `CalmColors` | The calm dark-mode look. Use `CalmColors.of(context)` in widgets |
| `GameServices`, `GameServicesScope` | Creates and shares everything below. Use `GameServices.of(context)` |
| `SettingsController` | Settings saved automatically (vibration, sound, larger text, mistake limit, tutorial seen). Games can add their own keys |
| `KeyValueStore`, `SaveSlot` | Saving data (device storage, or memory in tests) and auto-save slots |
| `StatsRepository` | Games played and won, plus best and average times for each mode |
| `DailyPuzzle`, `StreakTracker` | Daily seeds that match for everyone on the same date, the streak counter and the list of solved days |
| `DailyStreakScreen`, `MonthCalendar` | A month-view calendar of solved daily puzzles with current and best streak |
| `GameFeedback`, `FeedbackEvent` | Light vibration and soft sounds for "place", "error" and "complete", each behind its own setting |
| `SoundPlayer`, `GameSounds` | Plays the bundled sound effects in `assets/sounds/` (made by `tool/generate_sounds.dart`) |
| `CalmConfetti`, `ResultsCard` | A quiet win celebration and the card with time, mistakes and so on |
| `HowToPlayScreen`, `TutorialPage` | Swipeable first-run tutorial cards |
| `CalmTextScale` | Applies the "Larger text" setting to a whole app |
| `SeededRandom`, `stableHash` | Random numbers that come out the same on phones and on the web |
| `AdService`, `PurchaseService` | Ad and in-app purchase interfaces, with fake versions |
| `AdBannerSlot` | A banner placeholder that hides itself after "Remove Ads" |

Run the tests with `flutter test`. Add `--platform chrome` to run them in a
browser.
