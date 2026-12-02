# Small Games

A family of small, calm mobile puzzle games built with [Flutter](https://flutter.dev).
**Sudoku** is the first one. Minesweeper, nonograms, 2048, word puzzles and
solitaire can follow, reusing the same shared building blocks.

The games run offline. There are no accounts, no paid services and no
secrets. On phones the games show ads from Google AdMob (for now only
Google's harmless **test ads**, which earn nothing). The web playtest shows
labeled placeholders instead. Purchases are still a fake version behind a
clean interface, so the real one can be plugged in later.

---

## Playtest link (no install needed)

**<https://skiles6389.github.io/Small-games-/>** (works in any modern phone or desktop browser)

Open it in your phone's browser. To make it feel like an app, use *Share →
Add to Home Screen* (iPhone, Safari) or *⋮ → Add to Home screen* (Android,
Chrome). Your games, stats and streak are saved in that browser.

Every push to `main` rebuilds and republishes it automatically. The workflow
is `.github/workflows/deploy-pages.yml`, and you can also run it by hand from
the repo's *Actions* tab → *Deploy playtest to GitHub Pages* → *Run workflow*.
After a deploy, a page that is already open may need a refresh to show the
new version.

**One-time setup (repo owner):** on GitHub, go to *Settings → Pages →
Build and deployment → Source* and choose **GitHub Actions**. Then re-run
the workflow once from the *Actions* tab. Until this is switched on, the
deploy step fails with a "Pages not enabled"-style error.

---

## Folder layout

```
Small-games-/
├── pubspec.yaml              ← lists every package in the repo (a "pub workspace")
├── packages/
│   └── game_core/            ← shared code every game can use
│       ├── lib/src/theme/          the four calm color themes + theme picker
│       ├── lib/src/settings/       settings, saved automatically
│       ├── lib/src/storage/        saving data + auto-save slots
│       ├── lib/src/stats/          games played / won, best times
│       ├── lib/src/daily/          daily puzzle seeds, streak + calendar screen
│       ├── lib/src/rewards/        streak milestones, rewards screen, streak counter
│       ├── lib/src/feedback/       light vibration + soft sound effects
│       ├── lib/src/widgets/        confetti, results card, tutorial cards, text size
│       ├── lib/src/monetization/   ads (AdMob on phones, placeholders on web) + purchases
│       ├── lib/src/random/         random numbers that match on every device
│       ├── lib/src/services/       bundles all of the above for an app
│       ├── assets/sounds/          the three sound effects (tiny WAV files)
│       ├── tool/                   script that generates the sounds
│       └── test/
└── apps/
    └── sudoku/               ← the Sudoku app
        ├── lib/
        │   ├── main.dart           app start-up
        │   ├── app.dart            theme + first screen
        │   ├── engine/             puzzle generator, solver, difficulty grading
        │   ├── game/               game rules, undo, notes, timer, saving
        │   ├── screens/            home, game, win, stats, settings, tutorial
        │   └── widgets/            board, number pad, action buttons
        ├── test/                   unit + widget tests
        ├── web/  android/  ios/    platform folders made by Flutter
```

Rule of thumb: if a future game could use it, it goes in `game_core`.
If only Sudoku needs it, it stays in `apps/sudoku`.

---

## One-time setup

1. Install Flutter by following the
   [official guide](https://docs.flutter.dev/get-started/install) for your
   computer. This project was built with **Flutter 3.50 (Dart 3.14)**. Check
   your version with `flutter --version`.
2. Install Google Chrome. You'll use it to playtest in a browser.
3. From the top folder of this repo, download the dependencies for every
   package at once:

   ```bash
   flutter pub get
   ```

---

## Play it in a browser

The quickest way to try changes:

```bash
cd apps/sudoku
flutter run -d chrome
```

A Chrome window opens with the game. While it runs, press `r` in the terminal
to reload your code changes instantly, or `q` to quit.

Tip: in Chrome, open DevTools (F12), click the phone icon, and pick a phone
size to see the game in portrait, the way it looks on a phone.

**Keyboard shortcuts (browser):** `1`–`9` enter a number, arrow keys move,
`Backspace` erases, `N` toggles notes, `Z` undoes.

### Make a web build you can share

```bash
cd apps/sudoku
flutter build web
cd build/web
python3 -m http.server 8080
```

Then open <http://localhost:8080>. You can upload the `build/web` folder to
any free static host (GitHub Pages, Netlify, Cloudflare Pages, and so on).

---

## Play it on a phone

### Android (works from Windows, macOS or Linux)

1. Install [Android Studio](https://developer.android.com/studio). It brings
   the Android SDK. Run `flutter doctor` and follow any instructions it prints.
2. On the phone, turn on **Developer options**: go to *Settings → About
   phone* and tap *Build number* 7 times. Then turn on **USB debugging** in
   *Developer options*.
3. Plug the phone in with USB and accept the "Allow USB debugging?" prompt.
4. Run:

   ```bash
   cd apps/sudoku
   flutter devices      # your phone should be listed
   flutter run          # installs and starts the game on the phone
   ```

To build an installable file instead, run `flutter build apk`. The file ends
up in `build/app/outputs/flutter-apk/app-release.apk`.

### iPhone (needs a Mac)

1. Install Xcode from the Mac App Store and run `flutter doctor`.
2. Open `apps/sudoku/ios/Runner.xcworkspace` in Xcode. Select *Runner* →
   *Signing & Capabilities*, then choose your (free) Apple ID as the *Team*.
3. Plug in the iPhone, trust the computer, then run `flutter run` from
   `apps/sudoku`. The first time, you may need to trust the developer on the
   phone under *Settings → General → VPN & Device Management*.

---

## Check that everything still works

Run these before committing:

```bash
# Shared package
cd packages/game_core
flutter analyze
flutter test

# Sudoku app
cd ../../apps/sudoku
flutter analyze
flutter test
```

The tests check that every generated puzzle has **exactly one solution**,
follows the rules, and matches its difficulty. They also check that the daily
puzzle is the same for everyone, and cover gameplay (notes, undo, hints,
mistake limit, winning), saving and resuming, stats, streaks (missed days,
freezes, midnight and clock changes), streak rewards (each given exactly
once), color themes, the calendar, settings, vibration and sound, the
tutorial, ads (the extra life, the banner never overlapping the game, the
consent order), and that every screen still fits small phones with larger
text switched on.

To check that the phone builds still compile (CI does this too):

```bash
cd apps/sudoku
flutter build apk --debug                 # Android
flutter build ios --debug --no-codesign   # iPhone, on a Mac
```

To confirm the web version generates the same daily puzzle as phones, run the
engine tests inside Chrome:
`flutter test --platform chrome test/engine_test.dart`.

---

## What's in version 1

- **Puzzle generator and solver.** Every puzzle has exactly one solution.
  There are 4 levels: Easy (about 40 starting numbers), Medium (about 32),
  Hard (about 27) and Expert (about 23–26). Easy and Medium can always be
  solved with the two basic techniques. Expert puzzles are picked to need
  more than that.
- **Gameplay.** Tap a cell and use the number pad. You also get pencil notes,
  undo, erase, highlighting of the same number and of the row/column/box,
  an optional "show mistakes" setting, a timer, pause, and a win screen.
- **Hints.** A hint reveals one cell, after watching a rewarded video.
- **Daily puzzle.** It's the same for everyone on the same date, and it comes
  with a streak counter.
- **Stats.** You get games played and won, plus best and average times for
  each difficulty and for daily puzzles.
- **Auto-save.** Your game is saved after every move and when you leave the
  app, so you can resume with "Continue".

## What the polish round added

- **Feedback.** A light vibration when you place a number, make a mistake or
  finish (on by default), and soft sound effects (off by default). Each has
  its own switch in Settings. Browsers on iPhone can't vibrate, so there it
  simply does nothing.
- **Win celebration.** A ripple runs across the board from your last move,
  then a results card shows your time, mistakes, hints, a "New best time"
  badge and, for daily puzzles, your streak. A little confetti drifts down.
  If the phone is set to reduce motion, the animations are skipped.
- **Smart notes.** Placing a number removes it from the notes in the same
  row, column and box (switch in Settings, on by default). The new
  **Auto notes** button pencils in every possible number for you. It is free
  and does not count as a hint.
- **Mistake limit.** On from the start: the third mistake ends the game,
  in every mode including the daily puzzle. You can watch a video for an
  **extra life** (see "Ads" below) or **restart the puzzle**. It can be
  switched off under Settings → Mistake limit (*Off* or *3 mistakes*).
  A wrong number stays on the board in red and counts as one mistake;
  erasing or undoing it does not take the mistake back.
  The setting applies straight away, also to a game already started.
  Mistakes made so far count, but switching the limit on never ends a game
  on the spot: there is always at least one mistake left. Switching it off
  does not bring back a game that has already ended.
- **Daily streak calendar.** A month view of the daily puzzles you solved,
  with your current streak, best streak and total. Open it from the calendar
  icon on the home screen, the stats screen, or after a daily win.
- **How to play.** Four swipeable cards the first time the game opens. You
  can read them again from Settings → How to play.
- **Clearer board.** The selected cell has an outline, matching numbers
  light up, and a number that repeats in a row, column or box is marked in
  red. The number pad shows how many of each number are left and greys out
  finished ones. Pausing covers the whole board.
- **Larger text.** Settings → Larger text makes the numbers, notes and all
  other text bigger.

## Daily streak and rewards

Solving the daily puzzle day after day builds a **streak**, shown big on the
home screen with a soft flame ("7 day streak"). When a daily win makes it
longer, the number counts up with a short animation. Tap it to open the
**Streak rewards** screen: a progress bar to the next reward, what you own,
every milestone, and the rules.

All rewards are free and stay inside the game. No real money is involved.

| Streak | Reward |
| --- | --- |
| Day 3 | A free hint (no ad) |
| Day 7 | The **Forest** color theme |
| Day 14 | A streak freeze |
| Day 21 | The **Dusk** color theme |
| Day 30 | The **Ember** color theme and the "Steady flame" badge |
| After that | A free hint every 7 days, a streak freeze every 28 days |

The win screen shows a "Reward unlocked!" banner on the day a reward is
earned. Free hints are used before any ad is shown (the Hint button says
"1 FREE"). Themes are chosen in *Settings → Color theme*; locked ones show
the day that unlocks them.

**The streak rules**

- A day is a date on the phone's calendar. Solving that day's puzzle counts
  once, whatever the time and however often. A puzzle finished just after
  midnight counts for the date it belongs to.
- The streak is the number of days solved in a row. It waits for today's
  puzzle until the day is over.
- Miss a day and the streak starts again at 1, unless you own a **streak
  freeze**. A freeze is used by itself to cover one missed day, at the
  moment you solve the next puzzle. The covered day keeps the streak alive
  but is not counted (it shows as a snowflake on the calendar).
- Missing two days in a row always starts the streak again. Freezes are
  not wasted on it.
- Everything earned is kept for good, even when the streak starts again or
  statistics are reset. A reward is never given twice for the same day.
- In a later streak, reaching a day whose reward you already have (say
  day 7 again) gives a free hint instead.
- Players who already had a streak before this feature get the rewards
  for the days they had reached, the first time the game opens.

To change the milestones, edit `StreakRewardPlan.standard` in
`packages/game_core/lib/src/rewards/streak_reward_plan.dart`. To add or
recolor a theme, edit `CalmColors` and `CalmThemes` in
`packages/game_core/lib/src/theme/calm_theme.dart`.

### Changing the sounds

The three sounds are made by a small script from plain tones (no recordings,
so nothing to license). To retune them, edit the numbers in
`packages/game_core/tool/generate_sounds.dart` and run:

```bash
cd packages/game_core
dart run tool/generate_sounds.dart
```

## Ads

What players see:

- **A small banner** in its own strip at the top of the game screen. It
  never covers the board, the number pad or the buttons, and it sits away
  from the number pad so it is hard to tap by accident. The strip is the
  right height before the ad arrives, so nothing moves when it appears. If
  no ad can be loaded, the strip folds away. There is no banner on the home
  screen, the tutorial, the win screen or in Settings.
- **An extra life.** When the mistake limit ends a game, the main button is
  "Watch a video for an extra life". Watching to the end allows one more
  mistake and the same board carries on. There is **one extra life per
  puzzle** (the panel says so). If the video is closed early, or none is
  available, no life is given and the panel says why. "Restart puzzle" and
  "New game" are always there too. Restarting a puzzle starts it over, with
  a fresh extra life.
- **Hints** cost a video too, unless there is a free hint from the daily
  streak, which is always used first.
- **A full-screen ad** after every third win, shown when leaving the results
  screen. Never during a puzzle and never over the celebration.
- **Remove Ads** (in Settings) switches all of it off: no banner, no
  full-screen ads, and hints and the extra life need no video.

Where the ads come from:

| Where the game runs | What shows |
| --- | --- |
| Android phone, iPhone | Real ads from Google AdMob. **Right now: Google's test ads only** |
| Web playtest | Labeled placeholders: a "Banner ad placeholder" strip, a "Video ad placeholder" that counts down 5 seconds (with buttons to try "closed early" and "no video"), and a full-screen placeholder |
| Automated tests | Instant fakes |

Privacy, on phones:

- At start-up the game asks Google's consent service (UMP) what applies to
  the player. Where the law requires it (for example the EU and UK), Google's
  consent form is shown. Settings then gets a "Privacy choices" entry so the
  answer can be changed later.
- On iPhones, Apple's "Allow tracking?" prompt is shown once, with a plain
  explanation.
- Ads are only personalized when consent is in place and tracking was not
  refused. Otherwise only non-personalized ads are requested. If consent is
  required and was not given, no ads are requested at all.
- None of this delays the game: it starts straight away and ads appear once
  the questions are answered.

### Ads: what to do before release

Until these steps are done the phone apps only show Google's test ads and
earn nothing. Everything here is free.

1. **Create an AdMob account** at <https://admob.google.com> with a Google
   account.
2. **Add the app twice** in AdMob (*Apps → Add app*): once for Android, once
   for iOS. You can do this before the app is in a store. Each gets an
   **app id** (it has a `~` in it).
3. **Create three ad units for each app**: one *Banner*, one *Interstitial*
   and one *Rewarded*. Each gets an **ad unit id** (it has a `/` in it).
4. **Paste the ids** over the test ids in **`apps/sudoku/lib/ad_config.dart`**.
   That is the one file for all eight ids. The two app ids must also go in
   `apps/sudoku/android/app/src/main/AndroidManifest.xml` and
   `apps/sudoku/ios/Runner/Info.plist` (both are marked with a comment).
   Then delete the test named "for now, only Google's official test ids" in
   `apps/sudoku/test/ad_config_test.dart` and run `flutter test`: the other
   tests in that file fail if the three files disagree.
5. **Set up the consent message** in AdMob under *Privacy & messaging*:
   create and publish the *European regulations* message (and the *US
   states* one if you want it). Until a message is published, no consent
   form can appear, so do this before releasing in Europe. For iPhone you
   can also add the *IDFA explainer* there.
6. **Write a privacy policy** (a simple web page) saying the game shows ads
   through Google AdMob, which uses device identifiers, and link it in both
   store listings. The stores also ask about this directly: Google Play's
   *Data safety* form and "contains ads" declaration, and the App Store's
   *App Privacy* questions (answer that data is used for third-party
   advertising).
7. **Publish an `app-ads.txt` file.** AdMob shows you the one line to put in
   it (*Apps → View all apps → app-ads.txt*). It must be at the top of the
   developer website named in your store listings, for example
   `https://yourdomain.com/app-ads.txt`. The playtest link will not do,
   because it lives in a sub-folder.
8. **Finish the AdMob payment setup** (address check by post, tax details).
   AdMob pays out once the balance passes its threshold.
9. **Decide what "Remove ads" does.** In Settings it is still a free test
   switch. Before release it has to become a real purchase, or be hidden,
   or every player can switch ads off for nothing.

Two things to never do: do not tap your own real ads (AdMob closes accounts
for that), and do not ship with the test ids. To test safely on your own
phone, put its id in `testDeviceIds` in `ad_config.dart`. Debug builds
always use test ads, whatever ids are filled in.

### How the ad code is organised

Everything is in `packages/game_core/lib/src/monetization/`, so the next
game gets it by passing its own `AdConfig` to `GameServices.create`.

| Piece | What it is |
| --- | --- |
| `AdService` | The interface games talk to: a banner, a rewarded video, a full-screen ad, privacy choices |
| `AdMobAdService` | The decisions for real ads: consent first, then tracking, then load; when a video counts as earned; what happens when nothing loads |
| `GoogleAdsSdk` | The only file that touches Google's SDK. It is left out of web builds |
| `FakeAdService` | The placeholders for the web and the fakes for tests |
| `BannerStrip`, `AdBannerSlot` | The reserved strip a banner lives in |
| `AdConfig`, `AdUnitIds` | The ids, with Google's test ids built in |
| `PurchaseService` | "Remove Ads". Still fake: "buying" is free and instant |

---

## Adding the next game

1. From `apps/`, run
   `flutter create --platforms android,ios,web --empty minesweeper`.
2. Add `apps/minesweeper` to the `workspace:` list in the top-level
   `pubspec.yaml`.
3. In `apps/minesweeper/pubspec.yaml`, add `resolution: workspace`, and add
   `game_core: {path: ../../packages/game_core}` under `dependencies`.
4. In `main.dart`, call `GameServices.create(gameId: 'minesweeper')` (add
   `adConfig:` with the game's own AdMob ids to get real ads on phones, and
   copy the AdMob entries from Sudoku's `AndroidManifest.xml` and
   `Info.plist`) and wrap
   the app in `GameServicesScope` and `CalmTheme.build()`, just like
   `apps/sudoku/lib/main.dart` and `app.dart` do.

Settings, stats, streaks, saves, ads and the look then work the same way.
These ready-made pieces can be dropped into the new game too:

| Want | Use |
| --- | --- |
| Ads | `GameServices.create(gameId: ..., adConfig: ...)`, `AdBannerSlot(placement: ...)` in a `Column` beside the game, `services.earnReward(context, placement: ...)` for a rewarded video |
| Vibration and sounds | `GameServices.of(context).feedback.play(FeedbackEvent.place)` (also `error`, `complete`, `select`) |
| A win screen | `CalmConfetti()` on top, `ResultsCard(stats: [...])` for the numbers |
| A streak calendar | `DailyStreakScreen(today: DateTime.now())` |
| Streak rewards | Call `services.completeDaily(date)` when the daily puzzle is solved; it returns the new streak and any rewards |
| The streak on the home screen | `StreakCounter(today: ..., onTap: ...)`, opening `StreakRewardsScreen(today: ...)` |
| A "Reward unlocked!" moment | `ResultsCard(footer: RewardUnlockedBanner(rewards: ...))` |
| Free hints before ads | `services.earnHint(context)` instead of `earnReward` |
| Color themes | `CalmTheme.build(services.theme.colors)` and `ThemePicker()` in settings |
| A first-run tutorial | `HowToPlayScreen(pages: [...], onDone: ...)` with `settings.tutorialSeen` |
| Larger text | `CalmTextScale` in `MaterialApp.builder` (see `apps/sudoku/lib/app.dart`) |
| A mistake limit setting | `settings.mistakeLimit` (3 unless the player changes it; 0 means off) |

---

## Good to know

- In this Flutter version, Material widgets come from the `material_ui`
  package. Import them with `import 'package:material_ui/material_ui.dart';`.
- Daily puzzles use the phone's local calendar date, so everyone who plays on
  "November 24" gets the same puzzle, whatever their time zone.
- Changing the generator changes every future puzzle, including the daily
  one. A test in `apps/sudoku/test/engine_test.dart` pins one daily puzzle,
  so this can't happen by accident.
