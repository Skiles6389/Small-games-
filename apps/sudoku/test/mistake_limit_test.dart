// Regression tests for "the mistake limit is not enforced".
//
// The limit used to be off unless the player switched it on in Settings,
// and every older test switched it on first, so nothing noticed that a
// brand-new player could make any number of mistakes. These tests never
// touch the setting unless the test is about changing it.

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/sudoku_generator.dart';
import 'package:sudoku/game/game_controller.dart';
import 'package:sudoku/game/sudoku_game.dart';

final today = DateTime(2026, 12, 2, 10);

List<int> emptyCells(SudokuGame game) => [
  for (var i = 0; i < 81; i++)
    if (game.values[i] == 0) i,
];

int wrongDigit(SudokuGame game, int i) => game.solution[i] % 9 + 1;

/// A wrong number in the next empty cell.
void blunder(GameController c) {
  final i = c.game.values.indexOf(0);
  c.select(i);
  c.input(wrongDigit(c.game, i));
}

/// What the live build saved for a game started without a limit: no limit,
/// and none of the fields added since.
Future<void> saveGameFromOldVersion(
  GameServices services,
  String slot,
  SudokuGame game, {
  required int mistakes,
}) async {
  for (final i in emptyCells(game).take(mistakes)) {
    game.enterDigit(i, wrongDigit(game, i));
  }
  final json = game.toJson()
    ..['limit'] = 0
    ..['chances'] = 0
    ..remove('allowed');
  await services.saveSlot(slot).save(json);
}

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Finder cell(int i) => find.byKey(ValueKey('cell-$i'));
Finder pad(int d) => find.byKey(ValueKey('pad-$d'));
final extraLifeButton = find.byKey(const ValueKey('extra-life'));
final restartButton = find.byKey(const ValueKey('restart-puzzle'));
final newGameButton = find.byKey(const ValueKey('new-game'));

String mistakesLabel(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('mistakes'))).data!;

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Taps a wrong number into each of [cells] on the game screen.
Future<void> enterWrong(
  WidgetTester tester,
  SudokuGame game,
  Iterable<int> cells,
) async {
  for (final i in cells) {
    await tester.tap(cell(i));
    await tester.pump();
    await tester.tap(pad(wrongDigit(game, i)));
    await tester.pumpAndSettle();
  }
}

void main() {
  group('counting mistakes', () {
    test('every wrong entry is one mistake, and only wrong entries', () {
      final g = SudokuGame(SudokuGenerator.generate(Difficulty.easy, seed: 5));
      final cells = emptyCells(g);
      final a = cells[0];
      final wrong = wrongDigit(g, a);
      final otherWrong = [
        for (var d = 1; d <= 9; d++)
          if (d != g.solution[a] && d != wrong) d,
      ].first;

      g.toggleNote(a, wrong);
      expect(g.mistakes, 0, reason: 'pencil marks are never mistakes');
      g.autoFillNotes();
      expect(g.mistakes, 0);

      g.enterDigit(a, wrong);
      expect(g.mistakes, 1);
      expect(g.values[a], wrong, reason: 'the wrong number stays on the board');
      expect(g.isWrong(a), isTrue);

      expect(g.enterDigit(a, wrong), isFalse);
      expect(g.mistakes, 1, reason: 'the same number again changes nothing');

      g.enterDigit(a, otherWrong);
      expect(g.mistakes, 2, reason: 'a different wrong number is a new entry');

      g.enterDigit(a, g.solution[a]);
      expect(g.mistakes, 2, reason: 'the right number is not a mistake');

      g.erase(a);
      g.undo();
      g.undo();
      expect(g.mistakes, 2, reason: 'erase and undo do not take mistakes back');

      g.enterDigit(cells[1], g.solution[cells[1]]);
      g.reveal(cells[2]);
      expect(g.mistakes, 2);

      g.enterDigit(cells[3], wrongDigit(g, cells[3]));
      expect(g.mistakes, 3);
    });

    test('the same wrong number all over the board counts once per cell', () {
      // What Chris did: 3s everywhere.
      final g = SudokuGame(SudokuGenerator.daily(today));
      final cells = [
        for (final i in emptyCells(g))
          if (g.solution[i] != 3) i,
      ].take(16).toList();
      for (final i in cells) {
        g.enterDigit(i, 3);
      }
      expect(g.mistakes, 16);
    });
  });

  group('switching the limit during a game', () {
    SudokuGame gameWith(int mistakes, {int limit = 0}) {
      final g = SudokuGame(
        SudokuGenerator.generate(Difficulty.easy, seed: 5),
        mistakeLimit: limit,
      );
      for (final i in emptyCells(g).take(mistakes)) {
        g.enterDigit(i, wrongDigit(g, i));
      }
      return g;
    }

    void oneMore(SudokuGame g) {
      final i = g.values.indexOf(0);
      g.enterDigit(i, wrongDigit(g, i));
    }

    test('mistakes already made count towards it', () {
      final g = gameWith(2);
      expect(g.setMistakeLimit(3), isTrue);
      expect(g.mistakeLimit, 3);
      expect(g.mistakesAllowed, 3);
      expect(g.isFailed, isFalse);
      oneMore(g);
      expect(g.isFailed, isTrue);
      expect(g.canUseExtraLife, isTrue);
    });

    test('it never ends the game on the spot: one mistake is left', () {
      for (final made in [3, 4, 16]) {
        final g = gameWith(made);
        g.setMistakeLimit(3);
        expect(g.isFailed, isFalse, reason: '$made mistakes before the limit');
        expect(g.mistakesAllowed, made + 1);
        expect(g.mistakesLeft, 1);
        oneMore(g);
        expect(g.isFailed, isTrue);

        // The extra life still works, once.
        expect(g.useExtraLife(), isTrue);
        expect(g.isFailed, isFalse);
        expect(g.mistakesAllowed, made + 2);
        oneMore(g);
        expect(g.isFailed, isTrue);
        expect(g.canUseExtraLife, isFalse);
      }
    });

    test('switching it off lifts it; on again gives nothing back', () {
      final g = gameWith(2, limit: 3);
      expect(g.setMistakeLimit(0), isTrue);
      expect(g.mistakesAllowed, 0);
      expect(g.mistakesLeft, isNull);
      expect(g.setMistakeLimit(3), isTrue);
      expect(g.mistakesAllowed, 3, reason: 'still 2 of 3, not a fresh 3');
      oneMore(g);
      expect(g.isFailed, isTrue);
    });

    test('a used extra life is not handed out twice', () {
      final g = gameWith(3, limit: 3);
      g.useExtraLife();
      expect(g.mistakesAllowed, 4);
      g.setMistakeLimit(0);
      g.setMistakeLimit(3);
      expect(g.mistakesAllowed, 4);
      expect(g.extraLivesUsed, 1);
      oneMore(g);
      expect(g.isFailed, isTrue);
      expect(g.canUseExtraLife, isFalse);
    });

    test('a game that is already over stays over', () {
      final g = gameWith(3, limit: 3);
      expect(g.isFailed, isTrue);
      expect(g.setMistakeLimit(0), isFalse);
      expect(g.isFailed, isTrue);
      expect(g.mistakeLimit, 3);
    });

    test('the same limit again changes nothing', () {
      final g = gameWith(1, limit: 3);
      expect(g.setMistakeLimit(3), isFalse);
      expect(g.mistakesAllowed, 3);
    });

    test('it is saved with the game', () {
      final g = gameWith(16)..setMistakeLimit(3);
      final loaded = SudokuGame.fromJson(g.toJson())!;
      expect(loaded.mistakeLimit, 3);
      expect(loaded.mistakesAllowed, 17);
      expect(loaded.isFailed, isFalse);
      oneMore(loaded);
      expect(loaded.isFailed, isTrue);
      expect(SudokuGame.fromJson(loaded.toJson())!.isFailed, isTrue);
    });

    test('restart plays by the limit it is given', () {
      final g = gameWith(16)..setMistakeLimit(3);
      g.restart();
      expect(g.mistakesAllowed, 3, reason: 'a clean start');

      final off = gameWith(3, limit: 3);
      off.restart(mistakeLimit: 0);
      expect(off.mistakeLimit, 0);
      expect(off.isFailed, isFalse);

      final on = gameWith(5);
      on.restart(mistakeLimit: 3);
      expect(on.mistakeLimit, 3);
      expect(on.mistakesAllowed, 3);
    });
  });

  group('a player who never opened Settings', () {
    Future<GameController> start(GameServices services, String mode) =>
        mode == 'daily'
        ? GameController.daily(services, today)
        : GameController.newGame(
            services,
            Difficulty.values.byName(mode),
            seed: 7,
          );

    for (final mode in ['daily', ...Difficulty.values.map((d) => d.name)]) {
      test('$mode: the third mistake ends the game', () async {
        final services = GameServices.inMemory(gameId: 'sudoku');
        final c = await start(services, mode);
        c.resumeTimer();
        expect(c.game.mistakeLimit, 3);

        blunder(c);
        blunder(c);
        expect(c.isFailed, isFalse);
        blunder(c);
        expect(c.game.mistakes, 3);
        expect(c.isFailed, isTrue);
        expect(c.canUseExtraLife, isTrue);

        // Nothing more goes on the board.
        final board = c.game.values.join();
        blunder(c);
        expect(c.game.mistakes, 3);
        expect(c.game.values.join(), board);

        // One extra life, then it is over for good.
        expect(c.useExtraLife(), isTrue);
        expect(c.isFailed, isFalse);
        blunder(c);
        expect(c.game.mistakes, 4);
        expect(c.isFailed, isTrue);
        expect(c.canUseExtraLife, isFalse);
        expect(c.useExtraLife(), isFalse);
        c.dispose();
      });
    }

    test('a game that is over takes no input of any kind', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      blunder(c);
      blunder(c);
      // Leaves a pencil mark and an undo step to try afterwards.
      final noted = emptyCells(c.game).last;
      c.select(noted);
      c.toggleNotesMode();
      c.input(5);
      c.toggleNotesMode();
      blunder(c);
      expect(c.isFailed, isTrue);
      final board = c.game.values.join();
      final notes = List.of(c.game.notes);

      c.resumeTimer();
      expect(c.isPaused, isTrue);
      final i = c.game.values.indexOf(0);
      c.select(i);
      c.input(c.game.solution[i]);
      c.toggleNotesMode();
      c.input(4);
      c.autoFillNotes();
      c.select(noted);
      c.erase();
      c.undo();
      expect(c.game.values.join(), board);
      expect(c.game.notes, notes);
      expect(c.game.mistakes, 3);
      c.dispose();
    });
  });

  group('games started before the limit applied', () {
    test('today\'s daily from the old version picks the limit up', () async {
      // Chris's game: the Dec 2 daily with 16 mistakes and no limit.
      final services = GameServices.inMemory(gameId: 'sudoku');
      await saveGameFromOldVersion(
        services,
        'daily',
        SudokuGame(SudokuGenerator.daily(today)),
        mistakes: 16,
      );

      final c = await GameController.daily(services, today);
      c.resumeTimer();
      expect(c.game.mistakes, 16, reason: 'the same game, not a new one');
      expect(c.game.mistakeLimit, 3);
      expect(c.isFailed, isFalse, reason: 'not ended just by updating');
      expect(c.game.mistakesAllowed, 17);

      blunder(c);
      expect(c.isFailed, isTrue);
      expect(c.canUseExtraLife, isTrue);

      // And it stays that way after leaving and coming back.
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      await Future<void>.delayed(Duration.zero);
      final back = await GameController.daily(services, today);
      expect(back.isFailed, isTrue);
      expect(back.canUseExtraLife, isTrue);
      back.dispose();
    });

    test('a saved game from the old version picks the limit up', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await saveGameFromOldVersion(
        services,
        'current',
        SudokuGame(SudokuGenerator.generate(Difficulty.medium, seed: 3)),
        mistakes: 1,
      );
      final c = GameController.resume(services)!;
      c.resumeTimer();
      expect(c.game.mistakeLimit, 3);
      expect(c.game.mistakesAllowed, 3);
      blunder(c);
      expect(c.isFailed, isFalse);
      blunder(c);
      expect(c.isFailed, isTrue);
      c.dispose();
    });

    test('a daily started with the limit off gets it when it is switched '
        'on', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setMistakeLimit(0);
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      blunder(c);
      expect(c.game.mistakeLimit, 0);

      // Switched on while the game is open (Settings opens over it).
      await services.settings.setMistakeLimit(3);
      expect(c.game.mistakeLimit, 3);
      expect(c.mistakesVisible, isTrue);
      blunder(c);
      expect(c.isFailed, isFalse);
      blunder(c);
      expect(c.isFailed, isTrue);
      expect(c.canUseExtraLife, isTrue);
      c.dispose();
    });

    test('it also applies when switched on from the home screen', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setMistakeLimit(0);
      final first = await GameController.daily(services, today);
      first.resumeTimer();
      blunder(first);
      await Future<void>.delayed(Duration.zero);
      first.dispose();
      await Future<void>.delayed(Duration.zero);

      await services.settings.setMistakeLimit(3);
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      expect(c.game.mistakeLimit, 3);
      blunder(c);
      blunder(c);
      expect(c.isFailed, isTrue);
      c.dispose();
    });
  });

  group('a player who switched the limit off', () {
    test('plays without one, in every mode', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setMistakeLimit(0);
      for (final c in [
        await GameController.daily(services, today),
        await GameController.newGame(services, Difficulty.easy, seed: 7),
      ]) {
        c.resumeTimer();
        for (var k = 0; k < 6; k++) {
          blunder(c);
        }
        expect(c.game.mistakes, 6);
        expect(c.isFailed, isFalse);
        expect(c.canUseExtraLife, isFalse);
        c.dispose();
      }
    });

    test('switching it off part-way lifts it from the game in play', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 7,
      );
      c.resumeTimer();
      blunder(c);
      blunder(c);
      await services.settings.setMistakeLimit(0);
      blunder(c);
      blunder(c);
      expect(c.isFailed, isFalse);
      c.dispose();
    });

    test('switching it off does not bring a lost game back', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 7,
      );
      c.resumeTimer();
      blunder(c);
      blunder(c);
      blunder(c);
      expect(c.isFailed, isTrue);

      await services.settings.setMistakeLimit(0);
      expect(c.isFailed, isTrue);
      await Future<void>.delayed(Duration.zero);
      final reopened = GameController.resume(services)!;
      expect(reopened.isFailed, isTrue);
      reopened.dispose();

      // Starting it again is a new attempt, by the setting as it is now.
      await c.restart();
      expect(c.game.mistakeLimit, 0);
      for (var k = 0; k < 5; k++) {
        blunder(c);
      }
      expect(c.isFailed, isFalse);
      c.dispose();
    });

    test('restart picks up a limit switched on since', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setMistakeLimit(0);
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      for (var k = 0; k < 5; k++) {
        blunder(c);
      }
      await services.settings.setMistakeLimit(3);
      expect(c.game.mistakesAllowed, 6);
      await c.restart();
      expect(c.game.mistakesAllowed, 3);
      blunder(c);
      blunder(c);
      blunder(c);
      expect(c.isFailed, isTrue);
      c.dispose();
    });

    test('a finished controller stops following the setting', () async {
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setMistakeLimit(0);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 7,
      );
      c.dispose();
      await services.settings.setMistakeLimit(3);
      expect(c.game.mistakeLimit, 0);
    });
  });

  group('on screen, straight after installing', () {
    testWidgets('daily puzzle: three wrong numbers end the game, with the '
        'video for an extra life', (tester) async {
      usePhoneScreen(tester);
      // Nothing saved at all: not even "tutorial seen".
      final services = GameServices.inMemory(gameId: 'sudoku');
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      final daily = GameController.peekDailyGame(services, today)!;
      final cells = emptyCells(daily);
      expect(mistakesLabel(tester), 'Mistakes  0/3');

      await enterWrong(tester, daily, cells.take(2));
      expect(mistakesLabel(tester), 'Mistakes  2/3');
      expect(find.text('Out of mistakes'), findsNothing);

      await enterWrong(tester, daily, [cells[2]]);
      expect(mistakesLabel(tester), 'Mistakes  3/3');
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsOneWidget);
      expect(find.text('One extra life per puzzle'), findsOneWidget);
      expect(restartButton, findsOneWidget);
      expect(newGameButton, findsNothing, reason: 'there is one daily a day');

      // The board is locked behind the game-over panel.
      await tester.tap(pad(5), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(GameController.peekDailyGame(services, today)!.mistakes, 3);

      // The video gives one more mistake on the same board...
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect((services.ads as FakeAdService).rewardedShown, ['extra_life']);
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakesLabel(tester), 'Mistakes  3/4');

      // ...and only one: the next mistake ends it for good.
      await enterWrong(tester, daily, [cells[3]]);
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(extraLifeButton, findsNothing);
      expect(find.byKey(const ValueKey('extra-life-used')), findsOneWidget);
      expect(
        find.text(
          "You've used this puzzle's extra life. You can start it again.",
        ),
        findsOneWidget,
        reason: 'no "try a new one": there is no other daily today',
      );
      expect(restartButton, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('new game: three wrong numbers end the game too', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory(gameId: 'sudoku');
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Easy'));
      await tester.pumpAndSettle();

      final game = GameController.peekSavedGame(services)!;
      await enterWrong(tester, game, emptyCells(game).take(3));
      expect(mistakesLabel(tester), 'Mistakes  3/3');
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsOneWidget);
      expect(restartButton, findsOneWidget);
      expect(newGameButton, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('the unfinished daily from the old version is limited when '
        'it is opened again', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setTutorialSeen(true);
      final old = SudokuGame(SudokuGenerator.daily(today));
      await saveGameFromOldVersion(services, 'daily', old, mistakes: 16);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();

      expect(mistakesLabel(tester), 'Mistakes  16/17');
      expect(find.text('Out of mistakes'), findsNothing);
      final daily = GameController.peekDailyGame(services, today)!;
      await enterWrong(tester, daily, [daily.values.indexOf(0)]);
      expect(mistakesLabel(tester), 'Mistakes  17/17');
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(extraLifeButton, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('switching the limit on in Settings during a game applies '
        'to that game', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory(gameId: 'sudoku');
      await services.settings.setTutorialSeen(true);
      await services.settings.setMistakeLimit(0);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      final daily = GameController.peekDailyGame(services, today)!;
      final cells = emptyCells(daily);
      await enterWrong(tester, daily, [cells[0]]);
      expect(mistakesLabel(tester), 'Mistakes  1');

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 mistakes'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(mistakesLabel(tester), 'Mistakes  1/3');
      await enterWrong(tester, daily, cells.skip(1).take(2));
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(extraLifeButton, findsOneWidget);
      await closeApp(tester);
    });
  });
}
