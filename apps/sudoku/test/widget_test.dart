import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/sudoku_solver.dart';
import 'package:sudoku/game/game_controller.dart';
import 'package:sudoku/game/sudoku_game.dart';
import 'package:sudoku/game/sudoku_settings.dart';
import 'package:sudoku/screens/win_screen.dart';
import 'package:sudoku/widgets/sudoku_board.dart';

import 'sudoku_services.dart';

void usePhoneScreen(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Services for a player who has already seen the first-run tutorial.
Future<GameServices> returningPlayer({KeyValueStore? store}) async {
  final services = sudokuServices(store: store);
  await services.settings.setTutorialSeen(true);
  return services;
}

/// Unmounts the app so the game timer is cancelled before the test ends.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> startGame(WidgetTester tester, String difficulty) async {
  // On small screens the home screen scrolls.
  await tester.ensureVisible(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(difficulty));
  await tester.pumpAndSettle();
}

Finder cell(int i) => find.byKey(ValueKey('cell-$i'));
Finder pad(int d) => find.byKey(ValueKey('pad-$d'));

/// The background color the board paints behind cell [i].
Color cellColor(WidgetTester tester, int i) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: cell(i), matching: find.byType(AnimatedContainer)),
  );
  return (box.decoration! as BoxDecoration).color!;
}

/// Colors that are the same apart from tiny rounding differences.
Matcher sameColor(Color expected) => predicate<Color>(
  (c) =>
      (c.a - expected.a).abs() < 0.002 &&
      (c.r - expected.r).abs() < 0.002 &&
      (c.g - expected.g).abs() < 0.002 &&
      (c.b - expected.b).abs() < 0.002,
  'is the color $expected',
);

/// Scrolls a settings row fully into view.
Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// The [digit] drawn in cell [i].
Text cellText(WidgetTester tester, int i, int digit) => tester.widget<Text>(
  find.descendant(of: cell(i), matching: find.text('$digit')),
);

Future<void> enter(WidgetTester tester, int i, int digit) async {
  await tester.tap(cell(i));
  await tester.pump();
  await tester.tap(pad(digit));
  await tester.pump(const Duration(milliseconds: 250));
}

/// A wrong digit for cell [i] whose pad key is still enabled.
int wrongDigitFor(SudokuGame game, int i) => [
  for (var d = 1; d <= 9; d++)
    if (d != game.solution[i] && game.correctCount(d) < 9) d,
].first;

/// Saves a game with every cell but one filled in. Returns that cell.
Future<int> saveAlmostSolved(GameServices services, {DateTime? daily}) async {
  final c = daily == null
      ? await GameController.newGame(services, Difficulty.easy, seed: 8)
      : await GameController.daily(services, daily);
  final empties = [
    for (var i = 0; i < 81; i++)
      if (c.game.values[i] == 0) i,
  ];
  for (final i in empties.skip(1)) {
    c.game.enterDigit(i, c.game.solution[i]);
  }
  c.game.elapsedSeconds = 245;
  await c.save();
  c.dispose();
  return empties.first;
}

final today = DateTime(2026, 11, 24, 10);

/// Opens a game made from a fixed seed (through "Continue"), so a test that
/// depends on what is on the board always sees the same puzzle. "New game"
/// in the app picks a random one.
Future<SudokuGame> openSeededGame(
  WidgetTester tester,
  GameServices services, {
  int seed = 11,
}) async {
  final c = await GameController.newGame(services, Difficulty.easy, seed: seed);
  c.dispose();
  await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  return GameController.peekSavedGame(services)!;
}

void main() {
  // The game's own look (the first of its themes).
  const colors = CalmColors.rain;

  testWidgets('home screen shows daily puzzle and new game', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));

    expect(find.text('Sudoku'), findsOneWidget);
    expect(find.text('Daily puzzle'), findsOneWidget);
    expect(find.text('Tuesday, Nov 24'), findsOneWidget);
    expect(find.text('New game'), findsOneWidget);
    expect(find.textContaining('Continue'), findsNothing);
  });

  group('how to play', () {
    testWidgets('the first launch starts with the tutorial, once', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final store = MemoryStore();
      final services = sudokuServices(store: store);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );

      expect(find.text('Fill the grid'), findsOneWidget);
      expect(find.text('New game'), findsNothing);

      await tester.fling(
        find.text('Fill the grid'),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Tap a cell, then a number'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Pencil in your ideas'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Play your way'), findsOneWidget);
      await tester.tap(find.text('Start playing'));
      await tester.pumpAndSettle();

      expect(find.text('New game'), findsOneWidget);
      expect(find.text('Play your way'), findsNothing);
      expect(services.settings.tutorialSeen, isTrue);

      // The next launch (same saved data) goes straight to the home screen.
      await closeApp(tester);
      await tester.pumpWidget(
        SudokuApp(
          services: sudokuServices(store: store),
          clock: () => today,
        ),
      );
      expect(find.text('New game'), findsOneWidget);
      expect(find.text('Fill the grid'), findsNothing);
    });

    testWidgets('skip works, and Settings can open it again', (tester) async {
      usePhoneScreen(tester);
      final services = sudokuServices();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('New game'), findsOneWidget);
      expect(services.settings.tutorialSeen, isTrue);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('How to play'));
      await tester.tap(find.text('How to play'));
      await tester.pumpAndSettle();
      expect(find.text('Fill the grid'), findsOneWidget);
      for (var k = 0; k < 3; k++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Play your way'), findsNothing);
    });
  });

  testWidgets('start a game, enter digits, notes, undo and hint', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await startGame(tester, 'Easy');

    expect(find.text('Easy'), findsOneWidget, reason: 'app bar title');
    expect(find.text('Banner ad placeholder'), findsOneWidget);
    expect(find.text('AD'), findsNWidgets(2), reason: 'hint + auto notes');

    final empty = GameController.peekSavedGame(services)!.values.indexOf(0);

    await tester.tap(cell(empty));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('action-notes')));
    await tester.pump();
    expect(find.text('ON'), findsOneWidget);
    await tester.tap(pad(1));
    await tester.tap(pad(2));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: cell(empty), matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cell(empty), matching: find.text('2')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('action-undo')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: cell(empty), matching: find.text('2')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('action-hint')));
    await tester.pumpAndSettle();
    final saved = GameController.peekSavedGame(services)!;
    expect(saved.isRevealed(empty), isTrue);
    expect(saved.hintsUsed, 1);

    await closeApp(tester);
  });

  testWidgets('auto notes confirms, spends a hint, then fills one box', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    final seeded = await openSeededGame(tester, services);
    final target = seeded.values.indexOf(0);

    expect(find.text('AD'), findsNWidgets(2), reason: 'hint + auto notes');
    expect(find.text('1 HINT'), findsNothing);

    // No selection yet: ask the player to pick a cell.
    await tester.tap(find.byKey(const ValueKey('action-auto-notes')));
    await tester.pump(); // keep the snackbar; settle would dismiss it
    expect(find.text('Select a cell first.'), findsOneWidget);
    expect(find.text('Fill notes for this box?'), findsNothing);
    expect(GameController.peekSavedGame(services)!.hintsUsed, 0);
    // Clear the snackbar so it does not cover the number pad later.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(cell(target));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('action-auto-notes')));
    await tester.pumpAndSettle();
    expect(find.text('Fill notes for this box?'), findsOneWidget);
    expect(find.text('Uses 1 hint.'), findsOneWidget);

    // Cancel must not spend a hint or fill notes.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(GameController.peekSavedGame(services)!.hintsUsed, 0);
    expect(
      GameController.peekSavedGame(services)!.notes.every((n) => n == 0),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('action-auto-notes')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('auto-notes-confirm')));
    await tester.pumpAndSettle();

    final game = GameController.peekSavedGame(services)!;
    final box = game.boxCells(target);
    final empty = box.firstWhere((i) => game.values[i] == 0);
    expect(game.notes[empty], isNot(0));
    expect(game.hintsUsed, 1, reason: 'counts on the win card like Hint');
    for (var c = 0; c < 81; c++) {
      if (box.contains(c)) continue;
      expect(game.notes[c], 0, reason: 'only the selected box is filled');
    }
    for (var d = 1; d <= 9; d++) {
      expect(
        find.descendant(of: cell(empty), matching: find.text('$d')),
        game.hasNote(empty, d) ? findsOneWidget : findsNothing,
      );
    }

    // One undo clears the whole box fill; the hint spend stays.
    await tester.tap(find.byKey(const ValueKey('action-undo')));
    await tester.pumpAndSettle();
    expect(
      GameController.peekSavedGame(services)!.notes.every((n) => n == 0),
      isTrue,
    );
    expect(
      GameController.peekSavedGame(services)!.hintsUsed,
      1,
      reason: 'undo does not refund the hint',
    );
    await closeApp(tester);
  });

  testWidgets('same numbers and conflicts are highlighted', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    final game = await openSeededGame(tester, services);

    // Selecting a given lights up every other cell with that digit.
    final given = [
      for (var i = 0; i < 81; i++)
        if (game.values[i] != 0 && game.placedCount(game.values[i]) > 1) i,
    ].first;
    final digit = game.values[given];
    final twin = game.values.indexWhere((v) => v == digit, given + 1);
    final other = [
      for (var i = 0; i < 81; i++)
        if (game.values[i] != 0 &&
            game.values[i] != digit &&
            !SudokuSolver.peers[given].contains(i))
          i,
    ].first;
    await tester.tap(cell(given));
    await tester.pumpAndSettle();
    expect(
      cellColor(tester, given),
      sameColor(colors.accent.withValues(alpha: 0.34)),
    );
    expect(
      cellColor(tester, twin),
      sameColor(colors.accent.withValues(alpha: 0.20)),
    );
    expect(cellText(tester, twin, digit).style!.fontWeight, FontWeight.w600);
    expect(cellColor(tester, other).a, 0);

    // Repeat a digit that is already in the row: both cells are marked.
    final empty = game.values.indexOf(0);
    final clash = SudokuSolver.peers[empty].firstWhere(
      (p) => game.values[p] != 0 && game.values[p] != game.solution[empty],
    );
    final repeated = game.values[clash];
    await enter(tester, empty, repeated);
    await tester.pumpAndSettle();
    expect(cellText(tester, empty, repeated).style!.color, colors.error);
    expect(
      cellText(tester, clash, repeated).style!.color,
      colors.text,
      reason: 'starting numbers keep their color',
    );
    // Select a cell away from both so only the conflict tint is left.
    final far = [
      for (var i = 0; i < 81; i++)
        if (i != empty &&
            i != clash &&
            game.values[i] != repeated &&
            !SudokuSolver.peers[empty].contains(i) &&
            !SudokuSolver.peers[clash].contains(i))
          i,
    ].first;
    await tester.tap(cell(far));
    await tester.pumpAndSettle();
    final tint = colors.error.withValues(alpha: 0.24);
    expect(cellColor(tester, empty), sameColor(tint));
    expect(cellColor(tester, clash), sameColor(tint));

    // With the options off, the clash is no longer tinted. (Mistakes can
    // only be hidden with the mistake limit off.)
    await services.settings.setHighlightConflicts(false);
    await services.settings.setMistakeLimit(0);
    await services.settings.setShowMistakes(false);
    await tester.pumpAndSettle();
    expect(cellColor(tester, clash).a, 0);
    expect(cellColor(tester, empty).a, 0);
    await closeApp(tester);
  });

  testWidgets('number pad shows what is left and greys out finished digits', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    final c = await GameController.newGame(services, Difficulty.easy, seed: 3);
    // Place every missing 5, so that digit is complete.
    for (var i = 0; i < 81; i++) {
      if (c.game.solution[i] == 5 && c.game.values[i] == 0) {
        c.game.enterDigit(i, 5);
      }
    }
    final missingOnes = 9 - c.game.correctCount(1);
    expect(missingOnes, greaterThan(0));
    final spot = [
      for (var i = 0; i < 81; i++)
        if (c.game.solution[i] == 1 && c.game.values[i] == 0) i,
    ].first;
    await c.save();
    c.dispose();

    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await tester.tap(find.textContaining('Continue'));
    await tester.pumpAndSettle();

    Text left(int d) =>
        tester.widget<Text>(find.byKey(ValueKey('pad-left-$d')));
    double opacity(int d) => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(of: pad(d), matching: find.byType(AnimatedOpacity))
              .first,
        )
        .opacity;

    expect(left(1).data, '$missingOnes');
    expect(opacity(1), 1);
    expect(left(5).data, '');
    expect(opacity(5), 0.25);
    expect(tester.widget<InkWell>(pad(5)).onTap, isNull);

    // Placing a 1 counts it down.
    await enter(tester, spot, 1);
    expect(left(1).data, missingOnes == 1 ? '' : '${missingOnes - 1}');
    await closeApp(tester);
  });

  testWidgets('pause hides the board and blocks play', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await startGame(tester, 'Easy');
    final game = GameController.peekSavedGame(services)!;
    final empty = game.values.indexOf(0);
    final boardRect = tester.getRect(find.byType(SudokuBoard));

    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();

    // An opaque panel covers the whole board.
    expect(find.text('Paused'), findsOneWidget);
    final cover = find.ancestor(
      of: find.text('Paused'),
      matching: find.byType(Container),
    );
    expect(tester.getRect(cover.last), boardRect);
    final decoration =
        tester.widget<Container>(cover.last).decoration! as BoxDecoration;
    expect(decoration.color!.a, 1, reason: 'nothing shows through');

    // Taps on the board and the number pad do nothing, and the clock waits.
    await tester.tapAt(tester.getCenter(cell(empty)));
    await tester.tap(pad(game.solution[empty]), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 5));
    final paused = GameController.peekSavedGame(services)!;
    expect(paused.values[empty], 0);
    expect(paused.elapsedSeconds, 2);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsNothing);
    await enter(tester, empty, game.solution[empty]);
    expect(
      GameController.peekSavedGame(services)!.values[empty],
      game.solution[empty],
    );
    await closeApp(tester);
  });

  testWidgets('a game in progress survives closing the app', (tester) async {
    usePhoneScreen(tester);
    final store = MemoryStore();
    final services = await returningPlayer(store: store);
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await startGame(tester, 'Medium');
    final game = GameController.peekSavedGame(services)!;
    final empty = game.values.indexOf(0);
    final noted = game.values.indexOf(0, empty + 1);
    await enter(tester, empty, game.solution[empty]);
    await tester.tap(cell(noted));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('action-notes')));
    await tester.pump();
    await tester.tap(pad(4));
    await tester.pump(const Duration(seconds: 3));

    // The phone sends the app to the background, then it is closed. (The
    // test framework only rebuilds widgets while the app is "resumed".)
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 30));
    expect(
      GameController.peekSavedGame(services)!.values[empty],
      game.solution[empty],
      reason: 'saved when the app went to the background',
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await closeApp(tester);

    // A fresh start reads the same storage.
    final reopened = await returningPlayer(store: store);
    await tester.pumpWidget(SudokuApp(services: reopened, clock: () => today));
    final seconds = GameController.peekSavedGame(reopened)!.elapsedSeconds;
    expect(seconds, inInclusiveRange(3, 5), reason: 'the wait did not count');
    expect(
      find.textContaining('Medium  ${formatDuration(seconds)}'),
      findsOneWidget,
    );
    await tester.tap(find.textContaining('Continue'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: cell(empty),
        matching: find.text('${game.solution[empty]}'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cell(noted), matching: find.text('4')),
      findsOneWidget,
    );
    await closeApp(tester);
  });

  testWidgets('leaving a game shows its time on the continue button', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await startGame(tester, 'Medium');
    await tester.pump(const Duration(seconds: 3));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Continue'), findsOneWidget);
    expect(find.textContaining('Medium  0:03'), findsOneWidget);
  });

  testWidgets('continue button appears for a saved game', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    final c = await GameController.newGame(services, Difficulty.hard, seed: 3);
    c.dispose();
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    expect(find.textContaining('Continue'), findsOneWidget);
    expect(find.textContaining('Hard'), findsOneWidget);
  });

  group('mistake limit', () {
    testWidgets('three mistakes end the game; extra life or restart', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await services.settings.setMistakeLimit(3);
      final game = await openSeededGame(tester, services);
      final empties = [
        for (var i = 0; i < 81; i++)
          if (game.values[i] == 0) i,
      ];
      Text mistakes() =>
          tester.widget<Text>(find.byKey(const ValueKey('mistakes')));

      expect(mistakes().data, 'Mistakes  0/3');
      await enter(tester, empties[0], wrongDigitFor(game, empties[0]));
      await enter(tester, empties[1], wrongDigitFor(game, empties[1]));
      expect(mistakes().data, 'Mistakes  2/3');
      expect(find.text('Out of mistakes'), findsNothing);

      await enter(tester, empties[2], wrongDigitFor(game, empties[2]));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(mistakes().data, 'Mistakes  3/3');
      expect(find.text('Watch a video for an extra life'), findsOneWidget);

      // The clock is stopped and the pad is locked.
      final time = GameController.peekSavedGame(services)!.elapsedSeconds;
      await tester.tap(pad(game.solution[empties[3]]), warnIfMissed: false);
      await tester.pump(const Duration(seconds: 4));
      expect(GameController.peekSavedGame(services)!.elapsedSeconds, time);
      expect(GameController.peekSavedGame(services)!.values[empties[3]], 0);

      // Extra life: watch the (instant, fake) video and carry on.
      await tester.tap(find.byKey(const ValueKey('extra-life')));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes().data, 'Mistakes  3/4');
      await enter(tester, empties[3], game.solution[empties[3]]);
      expect(
        GameController.peekSavedGame(services)!.values[empties[3]],
        game.solution[empties[3]],
      );

      // One more mistake ends it again; this time restart the puzzle.
      await enter(tester, empties[4], wrongDigitFor(game, empties[4]));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('restart-puzzle')));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes().data, 'Mistakes  0/3');
      final restarted = GameController.peekSavedGame(services)!;
      expect(restarted.values, game.puzzle.givens);
      await closeApp(tester);
    });

    testWidgets('a game that ended is still over after coming back', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await services.settings.setMistakeLimit(3);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 5,
      );
      final empties = [
        for (var i = 0; i < 81; i++)
          if (c.game.values[i] == 0) i,
      ];
      for (final i in empties.take(3)) {
        c.game.enterDigit(i, wrongDigitFor(c.game, i));
      }
      await c.save();
      c.dispose();

      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(GameController.peekSavedGame(services)!.elapsedSeconds, 0);
      await closeApp(tester);
    });
  });

  group('winning', () {
    testWidgets('the board ripples, then the results card appears', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final last = await saveAlmostSolved(services);
      final answer = GameController.peekSavedGame(services)!.solution[last];
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();

      await tester.tap(cell(last));
      await tester.pump();
      await tester.tap(pad(answer));
      await tester.pump();

      // Celebration: still on the board while the ripple plays.
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SudokuBoard), findsOneWidget);
      expect(find.byType(WinScreen), findsNothing);
      expect(
        tester.widget<SudokuBoard>(find.byType(SudokuBoard)).wave,
        isNotNull,
      );
      expect(tester.binding.hasScheduledFrame, isTrue);
      final haptics = services.feedback.haptics as RecordingHaptics;
      expect(haptics.played.last, FeedbackEvent.complete);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(WinScreen), findsOneWidget);
      expect(find.byType(CalmConfetti), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('Solved!'), findsOneWidget);
      expect(find.byType(ResultsCard), findsOneWidget);
      expect(find.text('New best time'), findsOneWidget);
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('4:05'), findsOneWidget);
      expect(find.text('Mistakes'), findsOneWidget);
      expect(find.text('Hints'), findsOneWidget);
      expect(find.text('Day streak'), findsNothing);
      expect(find.text('Streak rewards'), findsNothing);
      expect(find.text('Reward unlocked!'), findsNothing);
      expect(services.stats.statsFor('easy').won, 1);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('New game'), findsOneWidget);
      expect(find.textContaining('Continue'), findsNothing);
    });

    testWidgets('with "reduce motion" on, the result shows without the show', (
      tester,
    ) async {
      usePhoneScreen(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final services = await returningPlayer();
      final last = await saveAlmostSolved(services);
      final answer = GameController.peekSavedGame(services)!.solution[last];
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();

      await enter(tester, last, answer);
      // No ripple (that takes over a second): the results screen is
      // already on its way in.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.byType(WinScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Solved!'), findsOneWidget);
      expect(
        tester.binding.hasScheduledFrame,
        isFalse,
        reason: 'no confetti or entrance animation is running',
      );
      expect(find.text('4:05'), findsOneWidget);
    });

    testWidgets('a daily win shows the streak and leads to the calendar', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await services.streak.recordCompletion(DateTime(2026, 11, 22));
      await services.streak.recordCompletion(DateTime(2026, 11, 23));
      final last = await saveAlmostSolved(services, daily: today);
      final answer = GameController.peekDailyGame(
        services,
        today,
      )!.solution[last];

      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(find.text('In progress · 4:05'), findsOneWidget);
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      await enter(tester, last, answer);
      await tester.pumpAndSettle();

      expect(find.text('Daily puzzle solved'), findsOneWidget);
      final streak = find.ancestor(
        of: find.text('Day streak'),
        matching: find.byType(Column),
      );
      expect(
        find.descendant(of: streak.first, matching: find.text('3')),
        findsOneWidget,
      );

      // Day 3 of a streak earns the first reward.
      expect(find.text('Reward unlocked!'), findsOneWidget);

      await tester.tap(find.text('Streak rewards'));
      await tester.pumpAndSettle();
      expect(find.text('Next: Forest theme'), findsOneWidget);
      await tester.tap(find.byTooltip('Streak calendar'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.bySemanticsLabel('24, solved, today'), findsOneWidget);
      expect(find.bySemanticsLabel('23, solved'), findsOneWidget);
      expect(find.bySemanticsLabel('21'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Solved today · come back tomorrow'), findsOneWidget);

      // A solved daily is not replayed: the card opens the calendar.
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      expect(find.text('Daily streak'), findsOneWidget);
      expect(services.stats.statsFor('daily').played, 1);
    });

    testWidgets('win screen shows the result', (tester) async {
      usePhoneScreen(tester);
      final services = sudokuServices();
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(),
            home: WinScreen(
              isDaily: false,
              today: today,
              outcome: const GameOutcome(
                seconds: 245,
                difficulty: Difficulty.medium,
                isNewBest: false,
                previousBestSeconds: 190,
                mistakes: 1,
                hintsUsed: 2,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Solved!'), findsOneWidget);
      expect(find.text('4:05'), findsOneWidget);
      expect(find.text('New best time'), findsNothing);
      expect(find.text('Your best: 3:10'), findsOneWidget);
      expect(find.text('New Medium game'), findsOneWidget);
    });
  });

  testWidgets('home opens the streak calendar', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await services.streak.recordCompletion(DateTime(2026, 11, 23));
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));

    await tester.tap(find.byTooltip('Daily streak'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Current streak'), findsOneWidget);
    expect(find.bySemanticsLabel('23, solved'), findsOneWidget);
    expect(find.bySemanticsLabel('24, today'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Statistics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily streak'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('settings and stats screens open', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    // "Show mistakes" is only a free choice with the mistake limit off.
    await services.settings.setMistakeLimit(0);
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Show mistakes'), findsOneWidget);
    await tester.tap(find.text('Show mistakes'));
    await tester.pump();
    expect(services.settings.showMistakes, isFalse);
    await reveal(tester, find.text('Remove ads'));
    await tester.tap(find.text('Remove ads'));
    await tester.pump();
    expect(services.purchases.adsRemoved, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Statistics'));
    await tester.pumpAndSettle();
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Expert'), findsOneWidget);
  });

  testWidgets('settings: mistake limit, feedback and larger text', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    final settings = services.settings;
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    // Mistake limit: Off / 3 mistakes, and it starts on. A limit forces
    // mistakes to be shown.
    expect(settings.mistakeLimit, 3);
    expect(find.textContaining('third mistake ends the game'), findsOneWidget);
    expect(find.textContaining('one extra life per puzzle'), findsOneWidget);
    expect(find.text('Always on with a mistake limit'), findsOneWidget);
    await tester.tap(find.text('Show mistakes'));
    await tester.pump();
    expect(settings.showMistakes, isTrue, reason: 'locked by the limit');
    await tester.tap(find.text('Off'));
    await tester.pump();
    expect(settings.mistakeLimit, 0);
    expect(find.textContaining('mistakes never end the game'), findsOneWidget);
    expect(find.text('Always on with a mistake limit'), findsNothing);
    await tester.tap(find.text('3 mistakes'));
    await tester.pump();
    expect(settings.mistakeLimit, 3);
    await tester.tap(find.text('Off'));
    await tester.pump();
    expect(settings.mistakeLimit, 0);

    // Feedback: vibration starts on, sound starts off.
    await reveal(tester, find.text('Sound effects'));
    expect(settings.hapticsEnabled, isTrue);
    expect(settings.soundEnabled, isFalse);
    final sounds = services.feedback.sounds as RecordingSoundPlayer;
    await tester.tap(find.text('Sound effects'));
    await tester.pump();
    expect(settings.soundEnabled, isTrue);
    expect(sounds.played, [GameSounds.place], reason: 'a sample plays');
    // (It is the tile just above, scrolled out of view by now.)
    await tester.ensureVisible(find.text('Vibration', skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vibration'));
    await tester.pump();
    expect(settings.hapticsEnabled, isFalse);

    // Accessibility: larger text really is larger.
    await reveal(tester, find.text('Larger text'));
    final before = tester.getSize(find.text('Larger text'));
    await tester.tap(find.text('Larger text'));
    await tester.pumpAndSettle();
    expect(settings.largerText, isTrue);
    final after = tester.getSize(find.text('Larger text'));
    expect(after.height, greaterThan(before.height));
  });

  group('larger text', () {
    testWidgets('the board and pad use bigger digits', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await startGame(tester, 'Easy');
      final game = GameController.peekSavedGame(services)!;
      final given = game.values.indexWhere((v) => v != 0);
      double boardDigit() =>
          cellText(tester, given, game.values[given]).style!.fontSize!;
      double left() => tester
          .widget<Text>(find.byKey(const ValueKey('pad-left-1')))
          .style!
          .fontSize!;

      final normalDigit = boardDigit();
      final normalLeft = left();
      final boardSize = tester.getSize(find.byType(SudokuBoard));
      await services.settings.setLargerText(true);
      await tester.pumpAndSettle();
      expect(boardDigit(), greaterThan(normalDigit));
      expect(left(), greaterThan(normalLeft));
      expect(
        boardDigit(),
        lessThan(boardSize.width / 9),
        reason: 'still fits its cell',
      );
      await closeApp(tester);
    });

    for (final size in const [Size(390, 844), Size(360, 640), Size(320, 568)]) {
      testWidgets('every screen fits ${size.width.toInt()}x'
          '${size.height.toInt()} with larger text', (tester) async {
        // Layout overflows fail the test, so walking through is enough.
        usePhoneScreen(tester, size: size);
        final services = sudokuServices();
        await services.settings.setLargerText(true);
        await services.settings.setMistakeLimit(3);
        await services.streak.recordCompletion(DateTime(2026, 11, 23));
        await tester.pumpWidget(
          SudokuApp(services: services, clock: () => today),
        );

        // Tutorial cards.
        for (var k = 0; k < 3; k++) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Start playing'));
        await tester.pumpAndSettle();

        // Home, calendar, streak rewards, settings (with the theme picker).
        await tester.tap(find.byTooltip('Daily streak'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(StreakCounter));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(StreakCounter));
        await tester.pumpAndSettle();
        expect(find.text('Streak rewards'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('HOW STREAKS WORK'), 300);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        expect(find.byType(ThemePicker), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Game: notes, pause, game over.
        await startGame(tester, 'Easy');
        final autoTarget = GameController.peekSavedGame(services)!.values
            .indexOf(0);
        await tester.tap(cell(autoTarget));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('action-auto-notes')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('auto-notes-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Pause'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Resume'));
        await tester.pumpAndSettle();
        final game = GameController.peekSavedGame(services)!;
        final empties = [
          for (var i = 0; i < 81; i++)
            if (game.values[i] == 0) i,
        ];
        for (final i in empties.take(3)) {
          await enter(tester, i, wrongDigitFor(game, i));
        }
        await tester.pumpAndSettle();
        expect(find.text('Out of mistakes'), findsOneWidget);
        await closeApp(tester);

        // Win screen with every optional part showing.
        await tester.pumpWidget(
          GameServicesScope(
            services: services,
            child: MaterialApp(
              theme: CalmTheme.build(),
              builder: (context, child) =>
                  CalmTextScale(settings: services.settings, child: child!),
              home: WinScreen(
                isDaily: true,
                today: today,
                outcome: const GameOutcome(
                  seconds: 3725,
                  difficulty: Difficulty.expert,
                  isNewBest: true,
                  mistakes: 12,
                  hintsUsed: 10,
                  dailyStreak: 120,
                  streakFreezeUsed: true,
                  rewards: [
                    GrantedReward(day: 30, reward: StreakReward.theme('ember')),
                    GrantedReward(
                      day: 30,
                      reward: StreakReward.badge(
                        'streak30',
                        name: 'Steady flame',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('New best time'), findsOneWidget);
        expect(find.text('Reward unlocked!'), findsOneWidget);
        expect(
          find.textContaining('A streak freeze covered the day you missed.'),
          findsOneWidget,
        );
      });
    }
  });
}
