# Small Games

A family of small, calm mobile puzzle games built with [Flutter](https://flutter.dev).
There are five so far, built from the same shared building blocks:

- **Sudoku**
- **Minefield: Naval Sweep** (a working title): minesweeper at sea. Your
  ship sits in the middle of a minefield; mark every mine with a buoy to
  keep it safe.
- **Block Drop** (a working title): an 8×8 block-placement puzzle. Fit
  colorful pieces, clear rows and columns, and chase a high score.
- **2048: Gem Merge**: a jewelry-box take on 2048 with swipe merges and a
  daily board.
- **Solitaire: Classic Klondike**: vintage-casino Klondike with a Daily
  Deal, Draw 1 / Draw 3, unlimited undo, and a win cascade.

Nonograms and word puzzles can follow the same way.

The games run offline. There are no accounts, no paid services and no
secrets. On phones the games show ads from Google AdMob (for now only
Google's harmless **test ads**, which earn nothing). The web playtest shows
labeled placeholders instead.

**Sudoku is set up for the iPhone App Store**: its own bundle id, icon and
launch screen, a real one-time "Remove Ads" purchase, a privacy policy and
support page, a draft store listing with screenshots, and a workflow that
sends a build to TestFlight. What is left for the account holder to do is
listed under [Sudoku: getting it into the App Store](#sudoku-getting-it-into-the-app-store).

---

## Playtest links (no install needed)

| Game | Link |
| --- | --- |
| Sudoku | **<https://skiles6389.github.io/Small-games-/>** |
| Minefield: Naval Sweep | **<https://skiles6389.github.io/Small-games-/minesweeper/>** |
| Block Drop | **<https://skiles6389.github.io/Small-games-/blocks/>** |
| 2048: Gem Merge | **<https://skiles6389.github.io/Small-games-/2048/>** |
| Solitaire: Classic Klondike | **<https://skiles6389.github.io/Small-games-/solitaire/>** |

They work in any modern phone or desktop browser. Open one in your phone's
browser. To make it feel like an app, use *Share → Add to Home Screen*
(iPhone, Safari) or *⋮ → Add to Home screen* (Android, Chrome). Your games,
stats and streak are saved in that browser, separately for each game.

Sudoku keeps the address it has always had. Each further game is published
in a folder of its own next to it.

Every push to `main` rebuilds and republishes them automatically. The workflow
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
│       ├── lib/src/theme/          the color themes (four shared ones and the rainy
│       │                           one, with its rain) + theme picker
│       ├── lib/src/settings/       settings, saved automatically
│       ├── lib/src/storage/        saving data + auto-save slots
│       ├── lib/src/stats/          games played / won, best times
│       ├── lib/src/daily/          daily puzzle seeds, streak + calendar screen
│       ├── lib/src/rewards/        streak milestones, rewards screen, streak counter
│       ├── lib/src/feedback/       light vibration, soft sound effects, and the quiet
│       │                           sound behind a game (rain)
│       ├── lib/src/app/            the app shell: theme, text size, first-run tutorial
│       ├── lib/src/screens/        home, settings, statistics and "you won" screens
│       ├── lib/src/widgets/        confetti, results card, tutorial cards, text size,
│       │                           pause and game-over panels, round buttons
│       ├── lib/src/monetization/   ads (AdMob on phones, placeholders on web) and the
│       │                           "Remove Ads" purchase (App Store on iPhones)
│       ├── lib/src/branding/       the studio's opening screen (logo on black)
│       ├── lib/src/random/         random numbers that match on every device
│       ├── lib/src/services/       bundles all of the above for an app
│       ├── assets/sounds/          the five sound effects (tiny WAV files)
│       ├── lib/ambience/           the rain sound (only games that ask for it carry it)
│       ├── assets/branding/        the CnG Productions logo (SVG and PNG)
│       ├── tool/                   scripts that generate the sounds and the logo
│       └── test/
└── apps/
    ├── sudoku/               ← the Sudoku app
    │   ├── lib/
    │   │   ├── main.dart           app start-up
    │   │   ├── app.dart            Sudoku inside the shared app shell
    │   │   ├── store_config.dart   who publishes it, under what names and ids
    │   │   │                       (the one place to change them)
    │   │   ├── ad_config.dart      its ad unit ids (test ids for now)
    │   │   ├── engine/             puzzle generator, solver, difficulty grading
    │   │   ├── game/               game rules, undo, notes, timer, saving
    │   │   ├── screens/            game screen, tutorial cards, and thin wrappers
    │   │   │                       around the shared home/settings/stats/win screens
    │   │   └── widgets/            board, number pad, action buttons
    │   ├── store/                  for the App Store: the draft listing, the icon,
    │   │                           and the privacy and support pages
    │   ├── tool/                   copies store_config.dart into the platform
    │   │                           files; makes the icons, the store screenshots;
    │   │                           helpers of the TestFlight workflow
    │   ├── test/                   unit + widget tests
    │   └── web/  android/  ios/    platform folders made by Flutter
    ├── minesweeper/          ← Minefield: Naval Sweep
    │   ├── lib/
    │   │   ├── branding.dart       the game's name (the one place to rename it)
    │   │   ├── ad_config.dart      its ad ids (test ids for now)
    │   │   ├── engine/             board sizes, mine laying, the no-guess solver
    │   │   ├── game/               game rules, buoys, extra life, timer, saving
    │   │   ├── scenery/            the islands round the minefield
    │   │   ├── screens/            game screen, tutorial cards, and thin wrappers
    │   │   │                       around the shared home/settings/stats/win screens
    │   │   └── widgets/            the sea, the ship, mines, buoys, explosions,
    │   │                           the home picture, hull-plate panels and buttons
    │   ├── test/                   unit + widget tests
    │   ├── tool/                   copies the game's name into the platform files
    │   └── web/  android/  ios/    platform folders made by Flutter
    ├── blocks/               ← Block Drop (working title)
    │   ├── lib/
    │   │   ├── branding.dart       the game's name (the one place to rename it)
    │   │   ├── ad_config.dart      its ad ids (test ids for now)
    │   │   ├── engine/             pieces, 8×8 board, line clears, scoring
    │   │   ├── game/               tray, continue, high scores, saving
    │   │   ├── screens/            game screen, tutorial, home/settings/stats wrappers
    │   │   └── widgets/            board, tray, drag preview, home mark
    ├── merge2048/            ← 2048: Gem Merge
    │   ├── lib/
    │   │   ├── branding.dart       the game's name (the one place to rename it)
    │   │   ├── ad_config.dart      its ad ids (test ids for now)
    │   │   ├── engine/             4×4 / 5×5 merge rules
    │   │   ├── game/               swipes, undo, high scores, saving
    │   │   ├── screens/            game screen, tutorial, home/settings/stats wrappers
    │   │   └── widgets/            jewelry-box board, faceted gem tiles
    │   ├── test/                   unit + widget tests
    │   ├── tool/                   copies the game's name into the platform files
    │   └── web/  android/  ios/    platform folders made by Flutter
    └── solitaire/            ← Solitaire: Classic Klondike
        ├── lib/
        │   ├── branding.dart       the game's name (the one place to rename it)
        │   ├── ad_config.dart      its ad ids (test ids for now)
        │   ├── engine/             Klondike deal, moves, hints, daily seeds
        │   ├── game/               undo, timer, high scores, saving
        │   ├── screens/            table, tutorial, home/settings/stats wrappers
        │   └── widgets/            cards, felt table, home mark
        ├── test/                   unit + widget tests
        ├── tool/                   copies the game's name into the platform files
        └── web/  android/  ios/    platform folders made by Flutter

Rule of thumb: if a future game could use it, it goes in `game_core`.
If only one game needs it, it stays in that game's folder.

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
cd apps/sudoku          # or: cd apps/minesweeper / apps/blocks
flutter run -d chrome
```

A Chrome window opens with the game. While it runs, press `r` in the terminal
to reload your code changes instantly, or `q` to quit.

Tip: in Chrome, open DevTools (F12), click the phone icon, and pick a phone
size to see the game in portrait, the way it looks on a phone.

**Keyboard shortcuts (browser), Sudoku:** `1`–`9` enter a number, arrow keys
move, `Backspace` erases, `N` toggles notes, `Z` undoes.
**Minefield:** `F` (or `B`) switches between sweeping and dropping buoys, `P`
pauses. With a mouse, click to sweep and click-and-hold to drop a buoy.

### Make a web build you can share

```bash
cd apps/sudoku          # or: cd apps/minesweeper / apps/blocks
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
   cd apps/sudoku       # or: cd apps/minesweeper
   flutter devices      # your phone should be listed
   flutter run          # installs and starts the game on the phone
   ```

The two games are separate apps (`com.smallgames.sudoku` and
`com.smallgames.minesweeper`), so both can be installed side by side.

To build an installable file instead, run `flutter build apk`. The file ends
up in `build/app/outputs/flutter-apk/app-release.apk`.

### iPhone without a Mac (TestFlight)

Sudoku, Minefield, and Block Drop can be built in the cloud and installed
through Apple's TestFlight app: see
[Sudoku: getting it into the App Store](#sudoku-getting-it-into-the-app-store),
[Minefield: getting it into TestFlight](#minefield-getting-it-into-testflight),
and
[Block Drop: getting it into TestFlight](#block-drop-getting-it-into-testflight).

### iPhone (needs a Mac)

1. Install Xcode from the Mac App Store and run `flutter doctor`.
2. Open `apps/sudoku/ios/Runner.xcworkspace` (or the one in
   `apps/minesweeper`) in Xcode. Select *Runner* →
   *Signing & Capabilities*, then choose your (free) Apple ID as the *Team*.
3. Plug in the iPhone, trust the computer, then run `flutter run` from
   the game's folder. The first time, you may need to trust the developer on the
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

# Minefield app
cd ../minesweeper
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

The Minefield tests check that every board has the right number of mines,
that nothing is ever mined next to the ship, that every board can be
finished from the ship without guessing, and that the daily board is the
same for everyone. They cover the rules (open water flooding, buoys,
sweeping around a number, both ways to win, hitting a mine, the one extra
life), saving and resuming, stats and the daily streak, and the screens: a
brand-new player who has touched no setting, the banner never overlapping
the sea or the buttons, the full-screen ad after every third finished game,
and small phones. For the big seas they check that sixty Expert and sixty
Admiral boards in a row need no guess and keep their mines evenly spread;
that Easy, Medium and Hard boards are the ones they always were; that a
tap sweeps, a hold marks, and a drag or a pinch does neither (however
slowly the pinch starts); that the button shows the whole sea and goes
back to the ship; that a far-off sea is zoomed, not swept, by a tap; that
the explosion shows the whole field and the extra life goes back to where
the player was; that the picture of the sea is not made again for every
frame; that no more than 48 explosions are drawn in full at a time; and
that it all fits six sizes of screen. For the islands they check, on nine
sizes of screen from a small phone to a desktop window and on every size
of board, that no
island touches the banner, the counter, the sea, the text or the buttons
(also with a notch, with larger text, with the banner gone, during an
explosion and under the game-over panel), that a board always gets the
same islands, and that the picture of them is drawn once and not every
frame.

To check that the phone builds still compile (CI does this too), in either
game's folder:

```bash
flutter build apk --debug                 # Android
flutter build ios --debug --no-codesign   # iPhone, on a Mac
```

To confirm the web version generates the same daily puzzle as phones, run the
engine tests inside Chrome (CI does this for Minefield, together with the
test that the islands come out the same):
`flutter test --platform chrome test/engine_test.dart`.

---

## Sudoku: what's in version 1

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

## Sudoku: what the polish round added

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
  **Auto notes** button pencils in every possible number in four random
  empty squares (preferring ones with no notes yet). Each use costs one
  hint (same budget as the Hint button) after a short confirm.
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

## Sudoku: the rainy look

Sudoku is a game for a rainy day. A new player gets the **Rainy** theme:

- **A soft blue-grey look.** The board and the cards are a shade darker
  than the page, and the numbers are near white on them. Everything drawn
  on the board (the puzzle's numbers, your own, notes, wrong numbers, the
  lines) has at least the contrast it has in Midnight; a test compares the
  two themes, also on highlighted cells.
- **Rain behind the game.** Every screen is a window: far-off lights out of
  focus, drops that gather on the glass and run down it, and fine rain
  falling. It is drawn *behind* the screen and never over it. The board is
  one solid panel on top of it, and in this theme each key of the number
  pad is a tile of its own, so nothing moves behind a number.
- **Easy on the phone.** The window is drawn once and kept; only the rain
  is redrawn, about thirty times a second. It rests while another screen
  covers it and while the game is in the background.
- **Reduce motion** stops it: the drops sit on the glass and no rain
  falls. Either the phone's own setting or *Settings → Reduce motion* in
  the game does it.
- **Soft rain to listen to.** *Settings → Rain sound*, on from the start
  and quiet. It plays under your own music and never stops it, is silent
  when an iPhone is switched to silent, stops when the game is put away,
  and makes way for video ads. (In a browser it starts with the first tap:
  browsers play nothing before that.)
- **The other themes are still there.** Midnight is free to pick in
  *Settings → Color theme*; Forest, Dusk and Ember are streak rewards, as
  before. A player who picked a theme keeps it. Those four are plain: no
  rain behind them. The rain sound is its own switch and plays in any
  theme.

Where it is: the colors are `CalmColors.rain` in
`packages/game_core/lib/src/theme/calm_theme.dart`, the rain is
`rain_backdrop.dart` beside it, the sound is `AmbienceSound.rain` in
`packages/game_core/lib/src/feedback/ambience.dart`. Sudoku asks for them
in `apps/sudoku/lib/app.dart` (`sudokuThemes`, `sudokuAmbience`). Minefield
does not, and is unchanged.

The rain sound is not a recording. It is made by the same script as the
sound effects (see "Changing the sounds"), so there is nothing to license;
`packages/game_core/lib/ambience/README.md` says so next to the file. **It
has been measured but not listened to by a person:** it was made on a
machine with no loudspeaker. Its loudness, its balance of low and high, and
the join where it repeats are checked by tests. Whether it sounds like
rain you want to hear is for the first person with a phone in hand to say.
If it does not, the numbers in the script are there to change, and the
switch is in Settings.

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

The five sound effects (a tick, a mistake, a win chime, a far-off boom and
a ship's horn) and Sudoku's rain are made by a small script from plain
tones and filtered noise (no recordings, so nothing to license). To retune
them, edit the numbers in `packages/game_core/tool/generate_sounds.dart`
and run:

```bash
cd packages/game_core
dart run tool/generate_sounds.dart
```

## Minefield: Naval Sweep

Minesweeper, at sea. "Minefield: Naval Sweep" is a working title (see
"Renaming the game" below). All the art is drawn by the game itself from
simple shapes, and the sounds are generated, so there is nothing to license.
The look is described under "How Minefield looks and moves" below.

**The aim:** your ship sits in the middle of a minefield. Find every mine
and mark it with a buoy, so the ship is safe from the blast.

- **The ship starts in clear water.** There is never a mine under the ship
  or touching it, and the water around it is already open when the game
  starts (it spreads out from the ship). So there is no unlucky first move.
- **Sonar numbers.** A number on clear water says how many mines touch that
  tile.
- **Sweep and mark.** Tap deep water to sweep it. Hold a tile to drop a
  buoy, or switch on **Buoy** (the button under the sea) and tap. Tap a
  buoy the same way to lift it. Tap a number that has all its buoys in place
  to sweep the rest around it.
- **Mines marked X / N** at the top counts the buoys. There are exactly as
  many buoys as mines.
- **Winning.** The sea is cleared as soon as *either* every mine carries a
  buoy (and no buoy is in the wrong place) *or* every safe tile is swept.
  Buoys in the wrong place do not count. On a win the game puts the missing
  buoys out itself, and the screen says "Waters cleared".
- **Hitting a mine** sets off the whole field: a chain of explosions ripples
  out across every mine, the screen shakes, the phone thumps (and booms, if
  sound is on) and the ship is lost. The panel that follows offers **"Watch
  a video for an extra life"**: the ship is repaired, the mine that went off
  gets a buoy, and the same board carries on. There is **one extra life per
  board**. "Try again" starts the same board over; "New game" deals a new
  one.
- **Sonar scan** (the third button) clears one safe tile. It uses a free
  hint from the daily streak if there is one, otherwise a video.
- **No guessing.** Every board is checked by a solver before it is handed
  out: it can be finished from the ship by reasoning alone. Easy boards
  never need more than one number looked at; the other sizes sometimes need
  two neighbouring numbers compared.
- **Daily minefield.** The same Medium board for everyone each day. It uses
  the same streak, rewards, calendar and color themes as Sudoku (each game
  keeps its own streak).
- Statistics and a best time for each size, pause (which covers the sea),
  and the game in progress is saved and can be continued.

| Size | Sea | Tiles | Mines | Mines in 100 tiles |
| --- | --- | --- | --- | --- |
| Easy | 9 × 9 | 81 | 10 | 12 |
| Medium | 11 × 15 | 165 | 24 | 15 |
| Hard | 13 × 17 | 221 | 40 | 18 |
| Expert | 17 × 29 | 493 | 99 | 20 |
| Admiral | 25 × 39 | 975 | 200 | 21 |

The sides are odd numbers so the ship can sit exactly in the middle.
Expert and Admiral have the share of mines of the classic "expert" board
(99 mines in 16 × 30, which is 21 in 100); Admiral is twice the size of
Expert and more than four times the size of Hard.

On a normal phone Easy, Medium and Hard are shown whole. Expert and
Admiral are far too big for that, and are seas to move around in (see "Big
seas" below). So is any size that would not fit with tiles big enough to
tap, such as Hard on a very small phone.

Round the minefield lies a chain of tropical islands (see "The islands"
below). They are scenery only: they never cover a tile or a button, and
nothing about them can be tapped.

### Big seas: zooming and moving around

Expert and Admiral open with the ship in the middle of the screen and
tiles at a comfortable 34 points, the same as Easy. From there:

- **Drag** to move the sea. **Pinch** (or turn the mouse wheel) to zoom:
  in as far as 54-point tiles, out as far as the whole sea with its
  islands round it.
- **The small button** at the end of the line under the sea shows the
  whole sea; pressed again, it goes back to the ship. It lives under the
  sea so that it can never cover a tile.
- **A tap is a tap and a drag is a drag.** A finger that moves more than a
  few points drags the sea and sweeps nothing; one that stays put taps.
  The two fingers of a pinch never sweep or mark anything, however slowly
  the pinch starts. A hold has to last a third of a second on a sea that
  is dragged about (a quarter elsewhere), so that a finger resting before
  a drag does not leave a buoy behind.
- **Zoomed far out, a tap zooms in.** Where the tiles are smaller on screen
  than 22 points (10 for a mouse, which can point at less), a tap does not
  sweep: it brings the view in to that spot. On a sea of two hundred mines
  a tap that lands one tile off should not be possible.
- **The view follows the game.** When a mine goes off it glides out to
  show the whole field going up; after an extra life it goes back to
  where the player was. "Try again" starts at the ship. When the sea is
  cleared it glides out for the all-clear. A sonar scan that clears water
  out of view takes the view there.
- **Hard** is shown whole as before, but its tiles are on the small side
  on a phone (28 points), so it can now be pinched larger and then dragged
  about; the button puts it back.

The islands lie round the edge of a big sea and are part of what is zoomed
and dragged.

**How a big board is made.** Laying mines at random until a layout
happens to need no guess is how Easy, Medium and Hard are made, and it is
hopeless at this size. So a big board is laid at random and then played
through by the solver. Wherever the solver is stuck (a player would have
to guess), the tiles round one number at the edge of the clear water are
emptied of mines, or filled, and the mines are swapped with tiles further
out that no number can see yet. That number then says all there is to
say, and the solver gets on. Moving a mine changes the numbers next to
it, so the board is played through again from the ship until a whole pass
needs no mine moved: that pass is the proof that no guess is needed. On
average three of Expert's 99 mines and five of Admiral's 200 are moved,
and the mines stay evenly spread. (This is the method of Simon Tatham's
"Mines".)

It takes about a thousandth of a second (measured in a release build in
Chrome on the development machine: Expert half a millisecond, Admiral one;
the slowest of 500 Admiral boards took five). It is capped all the same
(12 layouts of 40 passes), it is done in steps that stop to let a frame be
drawn if they have been going for 8 milliseconds, and the game shows
**"Charting the minefield…"** if a board is not ready after a quarter of a
second. In practice nobody will see it.

Easy, Medium and Hard boards, and with them the daily board, are made
exactly as before; a test pins them.

### How Minefield looks and moves

- **The ship** is a modern destroyer seen from above, in naval grey: a
  sharp bow, a gun on the foredeck, missile hatches, a stepped
  superstructure with bridge windows, a mast with aerials and a radar that
  turns, two funnels, orange boats amidships, and a flight deck aft with
  its landing circle and her number, 71. She throws a soft shadow on the
  water, a bow wave and a wake, and bobs gently. Lost, she is broken in
  two, burning and smoking; after the extra life she carries a
  primer-colored repair plate. (She is about four and a half times as long
  as she is wide. A real destroyer is nearer nine, but she has three tiles
  to fill and has to stay readable on the smallest board.)
  The "ship is lost" panel shows the wreck too, wherever it has room for
  the picture without crowding its buttons (on the smallest phones it is
  left out).
- **The sea** is blue: deep blue where it is unswept, with small wave
  marks, and a lighter blue-green where it is swept, with a pale edge of
  foam where the two meet. It keeps a tint of the player's color theme. It
  moves: slow wave crests, a band of light drifting across and the odd
  glint on clear water. A sonar pulse spreads from the ship every few
  seconds and on every sweep.
- **Sonar numbers** are each lightened as far as it takes to stand out
  from the brightest swept water by at least 3.6 to 1 (the usual measure
  of contrast; 3 to 1 is the accepted minimum for large bold text), and
  carry a dark edge. `test/palette_test.dart` checks this, and that buoys,
  mines and the ship stand out too, in every color theme.
- **Mines** are steel balls with horns and a mooring chain; **buoys** are
  red and white with a lamp and a small flag, and bob.
- **The explosion** takes just under two seconds: a flash, then each mine
  goes up in turn (fireball, shock ring, spray, debris, smoke) and last of
  all the ship. On a big sea the view glides out so that the whole field
  is seen going up.
- **Waters cleared:** a wide sonar sweep, signal flares from the ship as
  she gets under way, and (with sound on) her horn. The results screen
  shows her firing flares with a buoy floating over every mine.
- **Navy styling:** stencilled headings, a top bar, counter and buttons
  that look like riveted hull plate, and a home-screen picture of the ship
  at night from the side (raked bow, her number on the hull, a black band
  at the waterline, rails, boats, bow wave and wake) with moored mines
  below her.

### The islands

The minefield is open sea in the middle of an archipelago, seen from above:
small islands with pale sand beaches, palms and jungle, each in its own
turquoise lagoon that deepens in steps to the blue of the open sea, with
reef specks, a line of surf, and here and there a lighthouse or a hut with
a jetty and a boat. Gulls circle the bigger islands and foam laps the
beaches. Like everything else, it is drawn by the game from simple shapes
(`apps/minesweeper/lib/scenery/`).

- **Where they go.** The islands fill whatever room the screen has left
  over: above and below the sea, at its sides, and beside the line of text
  under it. The game marks the things that must stay clear (the banner,
  the counter, the sea, the line of text, the buttons) and the islands are
  planned in the gaps between them, at least 3 points away, whatever the
  screen. So folding the banner away, switching on larger text, a notch or
  a browser window of any shape all just move the islands. Islands at the
  screen's edge may run off it.
- **Easy stands back.** Where the tiles would be bigger than they need to
  be, the sea gives up to 28 points on each side to the islands, as long
  as its tiles stay at least 34 points across. On an ordinary phone that is
  Easy (tiles of about 34 instead of 41); Medium and Hard are exactly as
  big as before, with a row of small cays above and below.
- **Small phones.** Where there is no room, there are no islands, and no
  tile gets smaller for them: Easy on the very smallest phones fills its
  space as before. A sea that is dragged around (see above) has its
  islands round its own edge instead, so they come into view at the ends
  of a drag.
- **Tablets and computers.** The game keeps its phone-shaped column, and
  bigger islands fill the window either side of it, on every screen.
- **The same for everyone.** The islands are worked out from the board
  (and the screen's size), with the same web-safe random numbers as the
  mines. So every board has its own islands, they stay put when the game
  is saved and continued, and the daily minefield has the same ones for
  everybody with the same size of screen.
- **Home and results pictures** keep their night view from the side, now
  with palm islands and a lighthouse (its lamp flashing) on the horizon.

**Reduce motion.** Settings → Accessibility → *Reduce motion* gives a still
sea with no shaking, flashing or flares; a mine then simply ends the game.
The surf and the gulls hold still too.
The phone's own "reduce motion" setting does the same without being asked.

**Keeping it quick.** A moving sea must not make the game sluggish:

- The sea itself (hundreds of tiles and numbers, a thousand on Admiral)
  is drawn into one picture, and only drawn again when its water changes:
  once for a sweep, never for a buoy, a drag or a tick of the clock. Water
  that is opening is drawn on top of the picture, a handful of tiles a
  frame, until it is clear. Each frame is that picture plus the few things
  that move. The picture is as sharp as the screen and the zoom call for,
  up to 8 million pixels: that is as sharp as the screen for every size
  except Admiral on the sharpest phones (nine tenths there), and softer
  when a big sea is zoomed far in.
- On a big sea only what is in view is drawn on top of the picture: waves,
  glints, buoys, mines, explosions.
- Two hundred mines are not two hundred explosions to draw. At most 48 are
  drawn in full at a time; the rest, and all of them when the sea is
  zoomed out too far to tell the difference, are drawn from ready-made
  pictures of fire, ring, smoke and spray, all in a single call. Mines,
  and buoys on a sea that is zoomed far out, are drawn the same way.
- The ship is some eighty shapes. She is drawn once into a picture as
  well (another for the wreck), and each frame moves that picture; only
  her radar, her lights and the foam round her are drawn live.
- Waves are drawn about thirty times a second, not sixty. Explosions and
  other short animations run at full speed.
- The islands are planned and drawn once into a picture, which is kept
  until the screen, the board or the color theme changes
  (`test/scenery_test.dart` counts the drawings). The part of it hidden
  behind the sea is not shown at all. Each frame adds only the surf flecks
  and the gulls, all of them in a single drawing call, on the same frames
  as the waves. The still part of the home picture is kept the same way.
- Nothing moves that can not be seen: the sea and the surf rest while the
  game is paused or over, and the home picture rests under another screen.
- If a phone still can not keep up (fewer than about twenty pictures a
  second for a few seconds), the sea stops moving for that game, so taps
  stay quick.

The automated tests switch the endless motion off
(`apps/minesweeper/test/flutter_test_config.dart`), because tests wait for
everything to come to rest. `test/sea_motion_test.dart` switches it back on
and checks when it runs and when it stops.

### Renaming the game

The name is in one place: **`apps/minesweeper/lib/branding.dart`**. Change
it there, then run this once from `apps/minesweeper`:

```bash
dart run tool/apply_branding.dart
```

That copies the name into the four files phones and browsers read before
the game starts (the Android and iOS app name, the web page title and the
web "add to home screen" name). A test fails if they are left behind. The
folder name, the package name and the app ids do not contain the title, so
they never have to change.

### What Minefield shares with Sudoku

Everything except the game itself comes from `game_core`: the app shell and
color themes, the home screen with the daily card and streak counter, the
settings, statistics and "you won" screens, the pause and game-over panels,
the tutorial cards, streaks and rewards, stats, saving, vibration and sound,
and all of the ads. Minefield's own code is the board generator and solver,
the rules, the game screen and the drawing of the sea.

## Ads

What players see (the examples are from Sudoku; Minefield is noted where it
differs):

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
  screen. Never during a puzzle and never over the celebration. In
  Minefield a lost game counts as a finished game too, so there it is every
  third finished game, shown when moving on from the results or from the
  "ship is lost" panel.
- **Remove Ads** (in Settings) switches all of it off: no banner, no
  full-screen ads, and hints and the extra life need no video. In Sudoku on
  iPhones it is a real one-time purchase through the App Store, with
  "Restore purchases" under it. Once it is bought, the ad software is not
  even started. (On Android, on the web and in Minefield it is still a
  free test switch, labelled as one.)
- **In Minefield** the extra life is offered when a mine goes off (it
  repairs the ship), and the video-or-free-hint button is the sonar scan.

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
  explanation. It waits until the game is really on screen (asked while an
  app is still launching, iOS shows nothing).
- Ads are only personalized when consent is in place and tracking was not
  refused. Otherwise only non-personalized ads are requested. If consent is
  required and was not given, no ads are requested at all.
- None of this delays the game: it starts straight away and ads appear once
  the questions are answered.

### Ads: what to do before release

Until these steps are done the phone apps only show Google's test ads and
earn nothing. Everything here is free.

Sudoku and Minefield are two separate apps, so steps 2 to 4 are done once
for each game. One AdMob account covers both.

1. **Create an AdMob account** at <https://admob.google.com> with a Google
   account.
2. **Add the app twice** in AdMob (*Apps → Add app*): once for Android, once
   for iOS. You can do this before the app is in a store. Each gets an
   **app id** (it has a `~` in it).
3. **Create three ad units for each app**: one *Banner*, one *Interstitial*
   and one *Rewarded*. Each gets an **ad unit id** (it has a `/` in it).
4. **Paste the ids** over the test ids. For Sudoku: the six ad unit ids
   (with a `/`) go in **`apps/sudoku/lib/ad_config.dart`**, and the two app
   ids (with a `~`) in **`apps/sudoku/lib/store_config.dart`**. Then run
   `dart run tool/apply_store_config.dart` in `apps/sudoku`, which copies
   the app ids to where the phones look for them. Delete the test named
   "for now, only Google's official test ids" in
   `apps/sudoku/test/ad_config_test.dart` and run `flutter test`: the other
   tests fail if the files disagree.
   For Minefield all eight ids are in `apps/minesweeper/lib/ad_config.dart`,
   and the two app ids must also be pasted into
   `apps/minesweeper/android/app/src/main/AndroidManifest.xml` and
   `apps/minesweeper/ios/Runner/Info.plist` (both are marked with a
   comment); the same test is under `apps/minesweeper/`.
5. **Set up the consent message** in AdMob under *Privacy & messaging*:
   create and publish the *European regulations* message (and the *US
   states* one if you want it). Until a message is published, no consent
   form can appear, so do this before releasing in Europe. For iPhone you
   can also add the *IDFA explainer* there.
6. **A privacy policy** (a simple web page) saying the game shows ads
   through Google AdMob, which uses device identifiers, linked in both
   store listings. Sudoku has one (see below). The stores also ask about
   this directly: Google Play's *Data safety* form and "contains ads"
   declaration, and the App Store's *App Privacy* questions (Sudoku's
   answers are in `apps/sudoku/store/listing.md`).
7. **Publish an `app-ads.txt` file.** AdMob shows you the one line to put in
   it (*Apps → View all apps → app-ads.txt*). It must be at the top of the
   developer website named in your store listings, for example
   `https://yourdomain.com/app-ads.txt`. The playtest link will not do,
   because it lives in a sub-folder.
8. **Finish the AdMob payment setup** (address check by post, tax details).
   AdMob pays out once the balance passes its threshold.
9. **"Remove ads".** In Sudoku on iPhones it is a real purchase (see
   below). Everywhere else it is still a free test switch: before
   Minefield, or Sudoku on Android, is released it has to become a real
   purchase there too, or be hidden, or every player can switch ads off for
   nothing.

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
| `PurchaseService` | "Remove Ads", as games see it: is it owned, what does it cost, buy, restore |
| `StorePurchaseService` | The decisions for the real store: the purchase is remembered on the phone, nothing waits for the store, and every way it can fail has a plain answer |
| `InAppPurchaseStore` | The only file that touches the `in_app_purchase` plugin. It is left out of web builds |
| `FakePurchaseService` | The free test switch for the web, Android and the tests |

---

## Sudoku: getting it into the App Store

Everything that can be done in this repository is done. What follows is
what it is, where it is, and the list of things only the holder of the
Apple and AdMob accounts can do.

### What is set up

| What | Where |
| --- | --- |
| Who publishes the game: the name under the icon, the studio (CnG Productions), the legal seller (Chris Skiles), the contact address, the bundle id, the "Remove Ads" product id, the AdMob app ids, where the pages are | **`apps/sudoku/lib/store_config.dart`**, the one file to edit. After a change, run `dart run tool/apply_store_config.dart` in `apps/sudoku`; a test fails if that was forgotten |
| Bundle id `com.cngproductions.sudoku`, version 1.0.0, build 1 | `store_config.dart` and `apps/sudoku/pubspec.yaml` (`version: 1.0.0+1`) |
| App icon: the game's own mark (a small board with a raindrop on its lit tile) on a rainy sky, in every size iOS asks for, with no transparency | `apps/sudoku/ios/Runner/Assets.xcassets/AppIcon.appiconset/`, made by `tool/make_icons.py` |
| Launch screen: the CnG Productions logo on black, then the same logo for a moment in the app before the home screen | `LaunchScreen.storyboard`, `StudioIntro` in `game_core` |
| The CnG Productions logo itself | `packages/game_core/assets/branding/` (its README says how it was made) |
| Ads: Apple's tracking prompt with its explanation, Google's consent form, the list of ad networks (`SKAdNetworkItems`), the AdMob app id read from the config | `apps/sudoku/ios/Runner/Info.plist`, `game_core` |
| "Remove Ads" as a one-time purchase, with "Restore purchases" | `game_core` (`StorePurchaseService`); product id in `store_config.dart` |
| Privacy policy, support page and a small landing page | Templates in `apps/sudoku/store/pages/`, written into `apps/sudoku/store/site/`, published by the Pages deploy at <https://skiles6389.github.io/Small-games-/sudoku/privacy/> and <https://skiles6389.github.io/Small-games-/sudoku/support/>. Linked in the game's Settings |
| The draft store listing: chosen App Store name (`Rainfall Sudoku: Calm Daily`), subtitle, promotional text, description, keywords, category, in-app purchase, age rating answers, App Privacy answers, notes for the reviewer | **`apps/sudoku/store/listing.md`** |
| Store screenshots, six each at 1320 × 2868 and 1284 × 2778 | Made by `apps/sudoku/tool/store_screenshots/` (its README says how). Not kept in the repository |
| A workflow that builds, signs and uploads to TestFlight | `.github/workflows/sudoku-testflight.yml` |

The app is for iPhone only (on an iPad it runs the way iPhone apps do), so
Apple asks for no iPad screenshots. It is played upright.

### What the account holder has to do

In this order. Steps 1 to 5 get a build onto your own iPhone through
TestFlight; the rest is for the App Store itself.

1. **Register the bundle id.** <https://developer.apple.com/account> →
   *Certificates, Identifiers & Profiles* → *Identifiers* → **+** → *App
   IDs* → *App*. Description: `Sudoku`. Bundle ID: *Explicit*,
   `com.cngproductions.sudoku`. Nothing needs ticking under Capabilities
   (In-App Purchase is on by itself).
2. **Create the app in App Store Connect.** <https://appstoreconnect.apple.com>
   → *Apps* → **+** → *New App*. Platform iOS; name:
   `Rainfall Sudoku: Calm Daily` (the chosen name in
   `apps/sudoku/store/listing.md`; if Apple says it is taken, try the next
   backup listed there); primary language English (U.S.); bundle ID: the
   one from step 1; SKU: `cng-sudoku-ios`; full access.
3. **Make an API key for the workflow.** App Store Connect → *Users and
   Access* → *Integrations* → *App Store Connect API* → *Team Keys* → **+**.
   Name: `GitHub`. Access: **Admin**. Download the `.p8` file (Apple lets
   you download it once) and note the **Key ID** next to the key and the
   **Issuer ID** above the list.
4. **Give GitHub the API key.** In this repository: *Settings* → *Secrets
   and variables* → *Actions* → *New repository secret*, three times:

   | Secret | What to paste |
   | --- | --- |
   | `ASC_KEY_ID` | the Key ID |
   | `ASC_ISSUER_ID` | the Issuer ID |
   | `ASC_KEY_P8` | the whole text of the `.p8` file, from `-----BEGIN PRIVATE KEY-----` to `-----END PRIVATE KEY-----` (open it in a text editor) |

5. **Make the distribution certificate once** (needed because this team
   has no registered devices, so automatic Development signing cannot
   work). On any Linux or Mac with Python 3 and openssl, follow
   `apps/sudoku/tool/testflight/README.md` (`create_distribution_cert.py`),
   then add two more secrets:

   | Secret | What to paste |
   | --- | --- |
   | `IOS_DIST_P12_BASE64` | base64 of the `.p12` the script wrote |
   | `IOS_DIST_P12_PASSWORD` | the password you chose for that `.p12` |

6. **Send a build to TestFlight.** GitHub → *Actions* → *Sudoku to
   TestFlight* → *Run workflow*. About a quarter of an hour later Apple
   emails that the build is ready. In App Store Connect → the app →
   *TestFlight*, add yourself under *Internal Testing*, install the
   TestFlight app on the iPhone and try the game. Run the workflow again
   for every new build; each gets the next build number by itself.
7. **AdMob.** Follow [Ads: what to do before release](#ads-what-to-do-before-release)
   for the iOS app: create the app and its three ad units in AdMob, put the
   ids in, and publish the consent message. Until then the game shows
   Google's test ads, which is fine for TestFlight **but not for review**:
   Apple rejects apps that show test ads.
8. **A real contact address.** Put it in `apps/sudoku/lib/store_config.dart`
   (`contactEmail`) in place of the placeholder. The privacy and support
   pages show it, and Apple wants a way to reach the developer.
9. **Agreements and tax.** App Store Connect → *Business* (or *Agreements,
   Tax, and Banking*): accept the **Paid Apps** agreement and fill in bank
   and tax details. Without it, in-app purchases do not work, not even in
   testing.
10. **Create the in-app purchase.** App Store Connect → the app →
    *Monetization* → *In-App Purchases* → **+**, with the values under
    "In-app purchase" in `listing.md`. The product id must be exactly
    `com.cngproductions.sudoku.removeads`. Try it from the TestFlight build
    (TestFlight purchases cost nothing), and take the screenshot Apple asks
    for there.
11. **Fill in the store page**, from `listing.md`: subtitle, promotional
    text, description, keywords, support and privacy URLs, category, age
    rating, App Privacy, copyright, price (free), and the twelve
    screenshots.
12. **Send it for review**: choose the build, add the in-app purchase to the
    version (the first one has to be reviewed together with the app), paste
    the reviewer notes from `listing.md`, and submit.

### The TestFlight workflow

`.github/workflows/sudoku-testflight.yml` only runs when started by hand. If
any of the five secrets is missing it ends in a few seconds, without an
error, and says which.

It writes the release configs (including the build number), imports an
Apple Distribution certificate from a `.p12` secret, creates or reuses an
App Store provisioning profile over the API (no registered devices
needed), archives and exports with manual signing on the Runner target
only, then uploads. An unsigned archive (`--no-codesign`) leaves vendor
frameworks (GoogleMobileAds, UserMessagingPlatform) with an ad-hoc
signature that App Store Connect rejects (error 90035). Automatic signing
at archive time is not used: it asks for an iOS Development profile, which
Apple will not create when the team has zero devices.

**One-time setup for the distribution certificate** (in addition to the
three API-key secrets): run
`apps/sudoku/tool/testflight/create_distribution_cert.py` on any Linux or
Mac box, then set repository secrets `IOS_DIST_P12_BASE64` and
`IOS_DIST_P12_PASSWORD`. Details: `apps/sudoku/tool/testflight/README.md`.
Do not create a new distribution certificate on every run — Apple caps
them, and the private key cannot be downloaded again.

Unticking "Upload to TestFlight" when starting it is a rehearsal: it builds
and signs, and uploads nothing. Each run uses `github.run_number` as the
build number unless you type a higher one.

CI still builds an unsigned release archive on every pull request only to
check what is inside it (id, name, version, AdMob id); that path is not
what gets uploaded. If a TestFlight run fails, the step that failed and its
message say where; the likely ones:

| Message | Meaning |
| --- | --- |
| "did not accept the API key (401)" | The API-key secrets are not from the same key, or the key was revoked |
| "is not registered in this Apple Developer account" | Step 1 above has not been done |
| Missing `IOS_DIST_P12_*` | Create the `.p12` once (see `tool/testflight/README.md`) and add the two secrets |
| "no devices from which to generate a provisioning profile" | The workflow must use manual App Store signing, not automatic Development |
| "Invalid Signature" / code 90035 naming a `.framework` | The archive was built unsigned; it must be signed during `xcodebuild archive` |
| An error naming the app or its bundle id at the upload | Step 2 above has not been done |
| "The bundle version must be higher than the previously uploaded version" | Run it again with a higher build number |

A repository *variable* (not a secret) named `APPLE_TEAM_ID` overrides the
team the workflow finds by itself. It should not be needed.

### Changing who the seller is

`sellerName` in `store_config.dart` is the legal seller, which for an
individual Apple Developer account is a person's name (Apple shows it on
the store page). If the account is turned into a company's, change that one
line, run the tool, and change the copyright in App Store Connect. The
studio name, CnG Productions, is separate and stays.

### Not done, on purpose

- **iPad.** Supporting it properly means a layout for the wide screen and
  five more screenshots.
- **Android.** Its app id is still `com.smallgames.sudoku`, and "Remove
  ads" there is still the free test switch. Both want settling before a
  Google Play release; the purchase code is ready for it.
- **An `app-ads.txt` file** (step 7 of the ads list). It has to be at the
  top of a web site, and GitHub Pages puts this site in a sub-folder. Ads
  work without it; AdMob only nags.

## Minefield: getting it into TestFlight

Mirrors the Sudoku pipeline. Shared Apple team secrets; separate bundle id
and App Store Connect app.

### What is set up

| What | Where |
| --- | --- |
| Bundle id `com.cngproductions.minefield`, display name `Minefield`, version `1.0.0` | `apps/minesweeper/lib/store_config.dart`, `pubspec.yaml`, `ios/` |
| Manual App Store signing for archives (Runner has no target-level Automatic style; `Signing.xcconfig` sets Manual on the TestFlight run) | Same pattern as Sudoku |
| Export compliance `ITSAppUsesNonExemptEncryption=false`, AdMob test app id, tracking / SKAdNetwork | `ios/Runner/Info.plist` + `ios/Flutter/Store.xcconfig` |
| App icons | Existing set under `ios/Runner/Assets.xcassets/AppIcon.appiconset/` |
| Workflow | `.github/workflows/minesweeper-testflight.yml` (`macos-15-intel`, Xcode 26.3) |
| Profile name | `MinefieldAppStore` (created/reused via ASC API; bundle id registered by the helpers if missing) |

Uses the **same five secrets** as Sudoku (`ASC_*`, `IOS_DIST_P12_*`). Do not mint another distribution certificate.

### What Chris still does in App Store Connect

1. **Create the app record** (the workflow registers the bundle id and
   profile, but not the Connect *app*): Apps → **+** → New App → iOS,
   name e.g. `Minefield: Naval Sweep`, bundle id
   `com.cngproductions.minefield`, SKU e.g. `cng-minefield-ios`.
2. Run **Actions → Minefield to TestFlight → Run workflow** (upload on).
3. Wait for processing, then add yourself as an internal tester.
4. Before App Review: real AdMob ids, contact email in `store_config.dart`,
   listing / privacy / screenshots (Sudoku's fuller checklist is the
   template).

Android package id remains `com.smallgames.minesweeper` for now.

## Block Drop: getting it into TestFlight

Mirrors the Minefield pipeline. Shared Apple team secrets; separate bundle id
and App Store Connect app. Bundle id and profile are already registered in ASC.

### What is set up

| What | Where |
| --- | --- |
| Bundle id `com.cngproductions.blocks`, display name `Block Drop`, version `1.0.0` | `apps/blocks/lib/store_config.dart`, `pubspec.yaml`, `ios/` |
| Manual App Store signing for archives (`Signing.xcconfig` sets Manual on the TestFlight run) | Same pattern as Minefield |
| Export compliance `ITSAppUsesNonExemptEncryption=false`, AdMob test app id, tracking / SKAdNetwork | `ios/Runner/Info.plist` + `ios/Flutter/Store.xcconfig` |
| App icons (from existing web icon, no redesign) | `ios/Runner/Assets.xcassets/AppIcon.appiconset/` (`tool/make_app_icons.py`) |
| Studio launch logo (native + StudioIntro) | `tool/make_launch_logo.py`, LaunchScreen storyboard |
| Workflow | `.github/workflows/blocks-testflight.yml` (`macos-15-intel`, Xcode 26.3) |
| Profile name | `BlockDropAppStore` |

Uses the **same five secrets** as Sudoku / Minefield (`ASC_*`, `IOS_DIST_P12_*`). Do not mint another distribution certificate. Team id `72T756RF3X` (or `vars.APPLE_TEAM_ID`).

### What Chris still does

1. Run **Actions → Block Drop to TestFlight → Run workflow** (upload on). Build numbers default to the GitHub run number.
2. Wait for processing, then add yourself as an internal tester.
3. Before App Review: real AdMob ids, contact email in `store_config.dart`, listing / privacy / screenshots.

Android package id remains `com.smallgames.blocks` for now.

## Adding the next game

Minefield was added this way; `apps/minesweeper` is the example to copy from.

1. From `apps/`, run
   `flutter create --platforms android,ios,web --empty <game>`.
2. Add `apps/<game>` to the `workspace:` list in the top-level
   `pubspec.yaml`.
3. In `apps/<game>/pubspec.yaml`, add `resolution: workspace`, and add
   `game_core: {path: ../../packages/game_core}` under `dependencies`.
4. In `main.dart`, call
   `GameServices.create(gameId: '<game>', ownSettings: true, adConfig: ...)`.
   **`ownSettings: true` matters:** on the web all the games are served from
   one site and share its storage, so each game after Sudoku keeps its
   settings under its own name. (Sudoku passes `false`, to keep reading the
   settings its players already have.) Copy the AdMob entries from
   Minefield's `AndroidManifest.xml` and `Info.plist`.
5. Build the app from the shared pieces: `CalmGameApp` (theme, text size,
   first-run tutorial) with a `GameHomeScreen`, and thin wrappers around
   `GameSettingsScreen`, `GameStatsScreen` and `WinCelebrationScreen`.
   What is left to write is the game: its rules, its board and its game
   screen.
6. Publish it: in `.github/workflows/deploy-pages.yml` add a build step with
   `--base-href "/<repo>/<game>/"` and copy its `build/web` into
   `site/<game>`. In `.github/workflows/ci.yml` add its analyze, test and
   build steps.

Settings, stats, streaks, saves, ads and the look then work the same way.
These ready-made pieces can be dropped into the new game too:

| Want | Use |
| --- | --- |
| The app shell | `CalmGameApp(services:, title:, tutorialPages:, homeBuilder:)` |
| A home screen | `GameHomeScreen(...)`, with `showDifficultySheet` and `confirmReplaceUnfinishedGame` for "New game" |
| Settings | `GameSettingsScreen(...)`; the game's own switches go in `gameplay:` as `SettingsToggle`s |
| Statistics | `GameStatsScreen(modes: [StatsMode(key:, label:), ...])` |
| A win screen | `WinCelebrationScreen(title:, subtitle:, stats:, ...)`. It also shows the full-screen ad when the player leaves |
| Pause and game over | `BoardCover(visible:, child: PausedOverlay(...))` and `GameOverPanel(texts: GameOverTexts(...), ...)` laid over the board |
| A row of round buttons | `RoundActionButton(icon:, label:, ...)` with an `ActionBadge` |
| The gentle page change | `calmPageRoute(builder: ...)` |
| Ads | `GameServices.create(gameId: ..., adConfig: ...)`, `AdBannerSlot(placement: ...)` in a `Column` beside the game, `services.earnReward(context, placement: ...)` for a rewarded video |
| Vibration and sounds | `GameServices.of(context).feedback.play(FeedbackEvent.place)` (also `error`, `complete`, `select`, `explode`). A game can swap a sound with `GameServices.create(feedbackSounds: ...)` |
| Reduce motion | `GameSettingsScreen(reduceMotionToggle: true)` adds the switch; widgets ask `MediaQuery.disableAnimationsOf(context)`, which `CalmGameApp` turns on for the setting or the phone's own |
| Your own results layout | `CalmConfetti()` on top, `ResultsCard(stats: [...])` for the numbers |
| A streak calendar | `DailyStreakScreen(today: DateTime.now())` |
| Streak rewards | Call `services.completeDaily(date)` when the daily puzzle is solved; it returns the new streak and any rewards |
| The streak on the home screen | `StreakCounter(today: ..., onTap: ...)`, opening `StreakRewardsScreen(today: ...)` |
| A "Reward unlocked!" moment | `ResultsCard(footer: RewardUnlockedBanner(rewards: ...))` |
| Free hints before ads | `services.earnHint(context)` instead of `earnReward` |
| Color themes | `ThemePicker()` in settings (the shared settings screen has it). `GameServices.create(themes: ...)` gives a game its own list, its own look first |
| A picture behind every screen | A theme with a `backdrop` (see `CalmThemes.rain`), and `CalmScaffold` instead of `Scaffold` for the game's own screens |
| A quiet background sound | `GameServices.create(ambienceSound: AmbienceSound.rain)`, and the sound's file named in the game's `pubspec.yaml` |
| A first-run tutorial | Give `CalmGameApp` the `TutorialPage`s; `openHowToPlay(context, pages)` shows them again from Settings |
| Larger text | Built into `CalmGameApp`. A board that draws its own text can ask `CalmTextScale.isLarger(context)` |
| A mistake limit setting | `settings.mistakeLimit` (3 unless the player changes it; 0 means off) |

---

## Good to know

- In this Flutter version, Material widgets come from the `material_ui`
  package. Import them with `import 'package:material_ui/material_ui.dart';`.
- Daily puzzles use the phone's local calendar date, so everyone who plays on
  "November 24" gets the same puzzle, whatever their time zone.
- Changing the generator changes every future puzzle, including the daily
  one. A test in `apps/sudoku/test/engine_test.dart` pins one daily puzzle,
  so this can't happen by accident. `apps/minesweeper/test/engine_test.dart`
  does the same for the daily minefield.
- The two games are separate apps with separate saved data. On the web they
  share one site, so each keeps its data under its own name there too.
- The picture of the sea in Minefield is deliberately one picture, however
  big the sea. Cutting it into pieces (to make only the part in view, at
  full sharpness) worked in the browser, but on the Android emulator it
  crashed the emulator's own software renderer as soon as an Expert or
  Admiral board opened, with Flutter's default renderer for Android
  (Impeller on OpenGL ES). A real phone draws with a real graphics chip
  and may well not mind, but that has not been tried; the single picture
  has been in the game since its first version.
