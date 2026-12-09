import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/sudoku_generator.dart';
import 'package:sudoku/engine/sudoku_solver.dart';
import 'package:sudoku/game/game_controller.dart';
import 'package:sudoku/game/sudoku_game.dart';
import 'package:sudoku/game/sudoku_settings.dart';
import 'package:sudoku/widgets/number_pad.dart';

import 'sudoku_services.dart';

SudokuGame newGame() =>
    SudokuGame(SudokuGenerator.generate(Difficulty.easy, seed: 99));

int firstEmpty(SudokuGame g) => g.values.indexOf(0);

/// A digit that is *not* the answer for cell [i].
int wrongDigit(SudokuGame g, int i) => g.solution[i] % 9 + 1;

void main() {
  group('SudokuGame', () {
    test('entering digits counts mistakes and ignores givens', () {
      final g = newGame();
      final given = g.values.indexWhere((v) => v != 0);
      expect(g.enterDigit(given, 1), isFalse);

      final i = firstEmpty(g);
      expect(g.enterDigit(i, wrongDigit(g, i)), isTrue);
      expect(g.isWrong(i), isTrue);
      expect(g.mistakes, 1);
      expect(g.enterDigit(i, g.solution[i]), isTrue);
      expect(g.isWrong(i), isFalse);
      expect(g.mistakes, 1);
    });

    test('notes toggle and are cleared from peers when a digit is placed', () {
      final g = newGame();
      final i = firstEmpty(g);
      final digit = g.solution[i];
      final peer = SudokuSolver.peers[i].firstWhere((p) => g.values[p] == 0);

      expect(g.toggleNote(peer, digit), isTrue);
      expect(g.toggleNote(peer, 5 == digit ? 6 : 5), isTrue);
      expect(g.hasNote(peer, digit), isTrue);

      g.enterDigit(i, digit);
      expect(g.hasNote(peer, digit), isFalse, reason: 'auto-removed');

      expect(g.undo(), isTrue);
      expect(g.values[i], 0);
      expect(g.hasNote(peer, digit), isTrue, reason: 'undo brings notes back');

      expect(g.toggleNote(peer, digit), isTrue);
      expect(g.hasNote(peer, digit), isFalse);
    });

    test('notes cannot be added to a filled cell', () {
      final g = newGame();
      final i = firstEmpty(g);
      g.enterDigit(i, g.solution[i]);
      expect(g.toggleNote(i, 3), isFalse);
    });

    test('erase and undo', () {
      final g = newGame();
      final i = firstEmpty(g);
      expect(g.erase(i), isFalse, reason: 'nothing to erase');
      g.enterDigit(i, 4);
      expect(g.erase(i), isTrue);
      expect(g.values[i], 0);
      g.undo();
      expect(g.values[i], 4);
      g.undo();
      expect(g.values[i], 0);
      expect(g.canUndo, isFalse);
      expect(g.undo(), isFalse);
    });

    test('hints reveal and lock a cell, even against undo', () {
      final g = newGame();
      final i = firstEmpty(g);
      g.enterDigit(i, wrongDigit(g, i));
      expect(g.hintTarget(i), i, reason: 'prefers the selected wrong cell');
      g.reveal(i);
      expect(g.values[i], g.solution[i]);
      expect(g.isRevealed(i), isTrue);
      expect(g.hintsUsed, 1);
      expect(g.enterDigit(i, 1), isFalse);
      g.undo();
      expect(g.values[i], g.solution[i]);
      expect(g.hintTarget(i), isNot(i), reason: 'falls back to another cell');
    });

    test('filling every cell solves the puzzle', () {
      final g = newGame();
      expect(g.isSolved, isFalse);
      for (var i = 0; i < 81; i++) {
        if (g.values[i] == 0) g.enterDigit(i, g.solution[i]);
      }
      expect(g.isSolved, isTrue);
      expect(g.hintTarget(null), isNull);
      expect(g.correctCount(5), 9);
    });

    test('save and load keep progress', () {
      final g = newGame();
      final a = firstEmpty(g);
      g.enterDigit(a, wrongDigit(g, a));
      final b = g.values.indexOf(0);
      g.toggleNote(b, 2);
      g.toggleNote(b, 7);
      final c = g.values.indexOf(0, b + 1);
      g.reveal(c);
      g.elapsedSeconds = 321;

      final loaded = SudokuGame.fromJson(g.toJson())!;
      expect(loaded.values, g.values);
      expect(loaded.notes, g.notes);
      expect(loaded.fixed, g.fixed);
      expect(loaded.elapsedSeconds, 321);
      expect(loaded.mistakes, 1);
      expect(loaded.hintsUsed, 1);
      expect(SudokuGame.fromJson({'version': 99}), isNull);
      expect(SudokuGame.fromJson({'version': 1, 'puzzle': 'bad'}), isNull);
    });

    test('auto-fill notes pencils up to four random empty cells', () {
      final g = newGame();
      final empties = [
        for (var i = 0; i < 81; i++)
          if (g.values[i] == 0) i,
      ];
      expect(empties.length, greaterThanOrEqualTo(SudokuGame.autoNotesCount));
      final noted = empties.first;
      g.toggleNote(noted, wrongDigit(g, noted));

      expect(g.autoFillNotes(random: math.Random(1)), isTrue);
      final filled = [
        for (var i = 0; i < 81; i++)
          if (i != noted && g.notes[i] != 0) i,
      ];
      // The pre-noted cell stays in the "other" pool; with plenty of blank
      // empties, the four picks should all come from those.
      expect(
        filled,
        isNot(contains(noted)),
        reason: 'prefers cells with no notes',
      );
      expect(filled, hasLength(SudokuGame.autoNotesCount));
      expect(g.hasNote(noted, wrongDigit(g, noted)), isTrue);
      for (final c in filled) {
        expect(g.values[c], 0);
        expect(g.hasNote(c, g.solution[c]), isTrue, reason: 'answer is kept');
        for (var d = 1; d <= 9; d++) {
          final blocked = SudokuSolver.peers[c].any((p) => g.values[p] == d);
          expect(g.hasNote(c, d), !blocked, reason: 'cell $c digit $d');
        }
      }
      expect(g.hintsUsed, 0, reason: 'board fill alone does not spend a hint');
      expect(g.canAutoFillNotes, isTrue, reason: 'more empty cells remain');
      expect(g.mistakes, 0);

      // One undo takes the random fill back; the earlier pencil mark stays.
      expect(g.undo(), isTrue);
      expect(g.hasNote(noted, wrongDigit(g, noted)), isTrue);
      expect(
        filled.every((i) => g.notes[i] == 0),
        isTrue,
        reason: 'filled cells are cleared',
      );
    });

    test(
      'auto-fill notes uses fewer than four when that is all that is left',
      () {
        final g = newGame();
        final empties = [
          for (var i = 0; i < 81; i++)
            if (g.values[i] == 0) i,
        ];
        for (final i in empties.skip(2)) {
          g.enterDigit(i, g.solution[i]);
        }
        expect(g.autoFillNotes(random: math.Random(0)), isTrue);
        expect([
          for (var i = 0; i < 81; i++)
            if (g.notes[i] != 0) i,
        ], hasLength(2));
        expect(g.canAutoFillNotes, isFalse);
        expect(g.autoFillNotes(), isFalse);
      },
    );

    test('smart notes: placing clears the digit from peer notes', () {
      final g = newGame();
      final i = firstEmpty(g);
      final digit = g.solution[i];
      final peer = SudokuSolver.peers[i].firstWhere((p) => g.values[p] == 0);
      expect(g.toggleNote(peer, digit), isTrue);

      g.enterDigit(i, digit);
      expect(g.hasNote(peer, digit), isFalse);

      // With the option off, the notes are left alone.
      final plain = newGame()..toggleNote(peer, digit);
      plain.enterDigit(i, digit, autoRemoveNotes: false);
      expect(plain.hasNote(peer, digit), isTrue);
    });

    test('conflicts are digits repeated in a row, column or box', () {
      final g = newGame();
      expect(g.conflicts(), isEmpty);

      final i = firstEmpty(g);
      final peer = SudokuSolver.peers[i].firstWhere((p) => g.values[p] != 0);
      g.enterDigit(i, g.values[peer]);
      expect(g.conflicts(), containsAll([i, peer]));
      expect(g.placedCount(g.values[peer]), g.correctCount(g.values[peer]) + 1);

      g.erase(i);
      expect(g.conflicts(), isEmpty);
    });

    test('a mistake limit ends the game; one extra life per puzzle', () {
      final g = SudokuGame(
        SudokuGenerator.generate(Difficulty.easy, seed: 99),
        mistakeLimit: 3,
      );
      final cells = [
        for (var i = 0; i < 81; i++)
          if (g.values[i] == 0) i,
      ];
      expect(g.mistakesLeft, 3);
      g.enterDigit(cells[0], wrongDigit(g, cells[0]));
      g.enterDigit(cells[1], wrongDigit(g, cells[1]));
      expect(g.isFailed, isFalse);
      expect(g.mistakesLeft, 1);
      g.enterDigit(cells[2], wrongDigit(g, cells[2]));
      expect(g.isFailed, isTrue);
      expect(g.mistakesLeft, 0);

      expect(g.canUseExtraLife, isTrue);
      expect(g.mistakesAllowed, 3);

      // The extra life: one more mistake, same board.
      final board = g.values.join();
      expect(g.useExtraLife(), isTrue);
      expect(g.isFailed, isFalse);
      expect(g.mistakesLeft, 1);
      expect(g.mistakesAllowed, 4);
      expect(g.mistakes, 3, reason: 'mistakes made are not forgotten');
      expect(g.values.join(), board, reason: 'nothing on the board changes');
      expect(g.extraLivesUsed, 1);

      // It can not be used while the game is still going.
      expect(g.canUseExtraLife, isFalse);
      expect(g.useExtraLife(), isFalse);
      expect(g.extraLivesUsed, 1);

      final loaded = SudokuGame.fromJson(g.toJson())!;
      expect(loaded.mistakeLimit, 3);
      expect(loaded.extraLivesUsed, 1);
      expect(loaded.mistakesLeft, 1);

      // The next mistake ends the game for good: no second extra life.
      g.enterDigit(cells[3], wrongDigit(g, cells[3]));
      expect(g.isFailed, isTrue);
      expect(g.canUseExtraLife, isFalse);
      expect(g.useExtraLife(), isFalse);
      expect(g.isFailed, isTrue);
      expect(g.extraLivesUsed, SudokuGame.maxExtraLives);
      final over = SudokuGame.fromJson(g.toJson())!;
      expect(over.isFailed, isTrue);
      expect(over.canUseExtraLife, isFalse, reason: 'also after a restart');

      // Starting the puzzle again is a fresh attempt, extra life included.
      g.restart();
      expect(g.extraLivesUsed, 0);
      expect(g.mistakesAllowed, 3);
      for (final i in cells.take(3)) {
        g.enterDigit(i, wrongDigit(g, i));
      }
      expect(g.canUseExtraLife, isTrue);
    });

    test('there is no extra life without a mistake limit', () {
      final g = newGame();
      final i = firstEmpty(g);
      g.enterDigit(i, wrongDigit(g, i));
      expect(g.canUseExtraLife, isFalse);
      expect(g.useExtraLife(), isFalse);
      expect(g.extraLivesUsed, 0);
    });

    test('a save from the "second chance" days keeps its extra mistakes', () {
      // The old version allowed any number of second chances and saved
      // them under the same key.
      final g = SudokuGame(
        SudokuGenerator.generate(Difficulty.easy, seed: 99),
        mistakeLimit: 3,
      );
      final cells = [
        for (var i = 0; i < 81; i++)
          if (g.values[i] == 0) i,
      ];
      for (final i in cells.take(4)) {
        g.enterDigit(i, wrongDigit(g, i));
      }
      final json = g.toJson()
        ..['chances'] = 2
        ..remove('allowed');
      final loaded = SudokuGame.fromJson(json)!;
      expect(loaded.mistakesAllowed, 5);
      expect(loaded.isFailed, isFalse, reason: 'not ended by the update');
      loaded.enterDigit(cells[4], wrongDigit(loaded, cells[4]));
      expect(loaded.isFailed, isTrue);
      expect(loaded.canUseExtraLife, isFalse);
    });

    test('without a limit mistakes never end the game', () {
      final g = newGame();
      for (final i in [
        for (var i = 0; i < 81; i++)
          if (g.values[i] == 0) i,
      ].take(6)) {
        g.enterDigit(i, wrongDigit(g, i));
      }
      expect(g.mistakes, 6);
      expect(g.isFailed, isFalse);
      expect(g.mistakesLeft, isNull);
    });

    test('restart goes back to the starting numbers', () {
      final g = SudokuGame(
        SudokuGenerator.generate(Difficulty.easy, seed: 99),
        mistakeLimit: 3,
      );
      final a = firstEmpty(g);
      g.enterDigit(a, wrongDigit(g, a));
      final b = g.values.indexOf(0);
      g.toggleNote(b, 4);
      final c = g.values.indexOf(0, b + 1);
      g.reveal(c);
      g.elapsedSeconds = 200;

      g.restart();
      expect(g.values, g.puzzle.givens);
      expect(g.notes.every((n) => n == 0), isTrue);
      expect(g.isRevealed(c), isFalse);
      expect(g.enterDigit(c, g.solution[c]), isTrue, reason: 'unlocked again');
      expect(g.mistakes, 0);
      expect(g.hintsUsed, 0);
      expect(g.elapsedSeconds, 0);
      expect(g.mistakeLimit, 3, reason: 'same rules as before');
    });

    test('saves made before mistake limits existed still load', () {
      final json = newGame().toJson()
        ..remove('limit')
        ..remove('chances');
      final loaded = SudokuGame.fromJson(json)!;
      expect(loaded.mistakeLimit, 0);
      expect(loaded.extraLivesUsed, 0);
    });
  });

  group('GameController', () {
    Future<void> solveWithHints(GameController c) async {
      while (c.hintTarget != null) {
        c.applyHint(c.hintTarget!);
      }
      // Let the async win bookkeeping finish.
      for (var k = 0; k < 10 && c.outcome == null; k++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    RecordingHaptics hapticsOf(GameServices services) =>
        services.feedback.haptics as RecordingHaptics;
    RecordingSoundPlayer soundsOf(GameServices services) =>
        services.feedback.sounds as RecordingSoundPlayer;
    List<int> emptyCells(GameController c) => [
      for (var i = 0; i < 81; i++)
        if (c.game.values[i] == 0) i,
    ];

    /// Enters a wrong digit in the next empty cell.
    void blunder(GameController c) {
      final i = c.game.values.indexOf(0);
      c.select(i);
      c.input(wrongDigit(c.game, i));
    }

    test('gives light feedback for moves, mistakes and the win', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 4,
      );
      c.resumeTimer();
      final haptics = hapticsOf(services);
      final cells = emptyCells(c);

      c.select(cells[0]);
      expect(haptics.played, [FeedbackEvent.select]);
      c.input(c.game.solution[cells[0]]);
      expect(haptics.played.last, FeedbackEvent.place);

      c.select(cells[1]);
      c.input(wrongDigit(c.game, cells[1]));
      expect(haptics.played.last, FeedbackEvent.error);
      c.erase();
      expect(haptics.played.last, FeedbackEvent.select);

      c.toggleNotesMode();
      c.input(5);
      expect(haptics.played.last, FeedbackEvent.select);
      c.toggleNotesMode();
      expect(soundsOf(services).played, isEmpty, reason: 'sound is off');

      // Fill in the rest by hand; the last digit is the "complete" moment.
      for (final i in emptyCells(c)) {
        c.select(i);
        c.input(c.game.solution[i]);
      }
      expect(c.isSolved, isTrue);
      expect(haptics.played.last, FeedbackEvent.complete);
      expect(
        haptics.played.where((e) => e == FeedbackEvent.complete),
        hasLength(1),
      );
      expect(c.lastMoveCell, isNotNull);
      c.dispose();
    });

    test('sounds follow the sound setting', () async {
      final services = sudokuServices();
      await services.settings.setSoundEnabled(true);
      await services.settings.setHapticsEnabled(false);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 4,
      );
      c.resumeTimer();
      final cells = emptyCells(c);

      c.select(cells[0]);
      c.input(c.game.solution[cells[0]]);
      c.select(cells[1]);
      c.input(wrongDigit(c.game, cells[1]));
      expect(soundsOf(services).played, [GameSounds.place, GameSounds.error]);
      expect(hapticsOf(services).played, isEmpty);

      await solveWithHints(c);
      expect(soundsOf(services).played.last, GameSounds.complete);
      c.dispose();
    });

    test('hidden mistakes get no error feedback', () async {
      final services = sudokuServices();
      // Mistakes can only be hidden with the mistake limit off.
      await services.settings.setMistakeLimit(0);
      await services.settings.setShowMistakes(false);
      await services.settings.setHighlightConflicts(false);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 4,
      );
      c.resumeTimer();
      expect(c.mistakesVisible, isFalse);
      blunder(c);
      expect(hapticsOf(services).played.last, FeedbackEvent.place);

      // A visible clash still buzzes once conflicts are highlighted.
      await services.settings.setHighlightConflicts(true);
      final i = c.game.values.indexOf(0);
      final peer = SudokuSolver.peers[i].firstWhere(
        (p) => c.game.values[p] != 0 && c.game.values[p] != c.game.solution[i],
      );
      c.select(i);
      c.input(c.game.values[peer]);
      expect(hapticsOf(services).played.last, FeedbackEvent.error);
      c.dispose();
    });

    test(
      'number pad counts what is left without giving answers away',
      () async {
        final services = sudokuServices();
        await services.settings.setMistakeLimit(0);
        final c = await GameController.newGame(
          services,
          Difficulty.easy,
          seed: 4,
        );
        c.resumeTimer();
        final i = c.game.values.indexOf(0);
        final wrong = wrongDigit(c.game, i);
        final before = NumberPad.remaining(c, wrong);
        c.select(i);
        c.input(wrong);

        expect(
          NumberPad.remaining(c, wrong),
          before,
          reason: 'wrong ones shown',
        );
        await services.settings.setShowMistakes(false);
        expect(
          NumberPad.remaining(c, wrong),
          before - 1,
          reason: 'hidden mistakes count like any other digit',
        );
        for (var d = 1; d <= 9; d++) {
          expect(NumberPad.remaining(c, d), inInclusiveRange(0, 9));
        }
        c.dispose();
      },
    );

    test('notes mode never overwrites a placed digit', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 1,
      );
      c.resumeTimer();
      final i = c.game.values.indexOf(0);
      c.select(i);
      c.input(c.game.solution[i]);
      c.toggleNotesMode();
      c.input(c.game.solution[i] % 9 + 1);
      expect(c.game.values[i], c.game.solution[i]);
      expect(c.game.mistakes, 0);
      c.dispose();
    });

    test('auto-fill notes costs a hint and can be undone', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 1,
      );
      expect(c.autoFillNotes(), isFalse, reason: 'paused');
      expect(c.game.notes.every((n) => n == 0), isTrue);
      expect(c.game.hintsUsed, 0);

      c.resumeTimer();
      expect(c.canAutoFillNotes, isTrue);
      expect(c.autoFillNotes(random: math.Random(2)), isTrue);
      final filled = [
        for (var i = 0; i < 81; i++)
          if (c.game.notes[i] != 0) i,
      ];
      expect(filled, hasLength(SudokuGame.autoNotesCount));
      expect(c.game.hintsUsed, 1, reason: 'counts like the Hint button');
      await Future<void>.delayed(Duration.zero);
      expect(GameController.resume(services)!.game.notes, c.game.notes);
      expect(GameController.peekSavedGame(services)!.hintsUsed, 1);

      c.undo();
      expect(c.game.notes.every((n) => n == 0), isTrue);
      expect(c.game.hintsUsed, 1, reason: 'undo does not refund the hint');
      expect(c.autoFillNotes(random: math.Random(2)), isTrue);
      expect(c.game.hintsUsed, 2);
      c.dispose();
    });

    test('mistake limit: game over, extra life, then restart', () async {
      final services = sudokuServices();
      await services.settings.setMistakeLimit(3);
      await services.settings.setShowMistakes(false);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 6,
      );
      c.resumeTimer();
      expect(c.game.mistakeLimit, 3);
      expect(c.mistakesVisible, isTrue, reason: 'a limit always shows them');

      blunder(c);
      blunder(c);
      expect(c.isFailed, isFalse);
      blunder(c);
      expect(c.isFailed, isTrue);
      expect(c.isPaused, isTrue, reason: 'the clock stops');

      // Nothing can be played while the game is over.
      final filled = c.game.values.join();
      final i = c.game.values.indexOf(0);
      c.select(i);
      c.input(c.game.solution[i]);
      c.autoFillNotes();
      c.undo();
      c.resumeTimer();
      expect(c.game.values.join(), filled);
      expect(c.isPaused, isTrue);

      // The failed game survives leaving and coming back.
      await Future<void>.delayed(Duration.zero);
      final reopened = GameController.resume(services)!;
      expect(reopened.isFailed, isTrue);
      reopened.dispose();

      expect(c.canUseExtraLife, isTrue);
      expect(c.useExtraLife(), isTrue);
      expect(c.isFailed, isFalse);
      expect(c.isPaused, isFalse, reason: 'the clock runs again');
      expect(c.game.mistakesLeft, 1);
      expect(c.game.values.join(), filled, reason: 'the same board');
      c.select(i);
      c.input(c.game.solution[i]);
      expect(c.game.values[i], c.game.solution[i]);

      // The extra life is saved with the game.
      await Future<void>.delayed(Duration.zero);
      final saved = GameController.resume(services)!;
      expect(saved.game.extraLivesUsed, 1);
      saved.dispose();

      // One more mistake and it is over, with no second extra life.
      blunder(c);
      expect(c.isFailed, isTrue);
      expect(c.canUseExtraLife, isFalse);
      expect(c.useExtraLife(), isFalse);
      expect(c.isFailed, isTrue);
      expect(c.isPaused, isTrue);
      c.game.elapsedSeconds = 75;
      await c.restart();
      expect(c.isFailed, isFalse);
      expect(c.isPaused, isFalse);
      expect(c.game.values, c.game.puzzle.givens);
      expect(c.game.mistakes, 0);
      expect(c.game.elapsedSeconds, 0);
      expect(
        services.stats.statsFor('easy').played,
        2,
        reason: 'a restart is a new attempt',
      );
      c.dispose();
    });

    test('a later win reports the best time it had to beat', () async {
      final services = sudokuServices();
      final first = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 2,
      );
      first.resumeTimer();
      first.game.elapsedSeconds = 90;
      await solveWithHints(first);
      expect(first.outcome!.isNewBest, isTrue);
      expect(first.outcome!.previousBestSeconds, isNull);
      first.dispose();

      final second = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 3,
      );
      second.resumeTimer();
      second.game.elapsedSeconds = 120;
      await solveWithHints(second);
      expect(second.outcome!.isNewBest, isFalse);
      expect(second.outcome!.previousBestSeconds, 90);
      second.dispose();
    });

    test('new game records stats, auto-saves and resumes', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.medium,
        seed: 5,
      );
      expect(services.stats.statsFor('medium').played, 1);

      c.selected = c.game.values.indexOf(0);
      c.resumeTimer();
      c.input(c.game.solution[c.selected!]);
      c.tickForTesting();
      c.pauseTimer();
      await Future<void>.delayed(Duration.zero);

      final resumed = GameController.resume(services)!;
      expect(resumed.game.values, c.game.values);
      expect(resumed.game.elapsedSeconds, 1);
      c.dispose();
      resumed.dispose();
    });

    test('notes mode adds pencil marks instead of digits', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 1,
      );
      c.resumeTimer();
      final i = c.game.values.indexOf(0);
      c.select(i);
      c.toggleNotesMode();
      c.input(3);
      c.input(8);
      expect(c.game.values[i], 0);
      expect(c.game.hasNote(i, 3) && c.game.hasNote(i, 8), isTrue);
      c.erase();
      expect(c.game.notes[i], 0);
      c.undo();
      expect(c.game.hasNote(i, 8), isTrue);
      c.dispose();
    });

    test('winning records the result and clears the save', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 2,
      );
      c.resumeTimer();
      c.game.elapsedSeconds = 90;
      await solveWithHints(c);

      expect(c.isSolved, isTrue);
      expect(c.outcome, isNotNull);
      expect(c.outcome!.seconds, 90);
      expect(c.outcome!.isNewBest, isTrue);
      expect(c.outcome!.dailyStreak, isNull);
      expect(services.stats.statsFor('easy').won, 1);
      expect(services.stats.statsFor('easy').bestSeconds, 90);
      expect(GameController.resume(services), isNull);
      c.dispose();
    });

    test('daily puzzle resumes the same day and builds a streak', () async {
      final services = sudokuServices();
      final day1 = DateTime(2026, 11, 24, 9);

      final first = await GameController.daily(services, day1);
      final i = first.game.values.indexOf(0);
      first.game.enterDigit(i, first.game.solution[i]);
      await first.save();
      first.dispose();

      expect(
        GameController.peekDailyGame(services, day1)!.values[i],
        first.game.solution[i],
      );
      expect(
        GameController.peekDailyGame(services, DateTime(2026, 11, 25)),
        isNull,
        reason: "yesterday's unfinished puzzle is not today's",
      );

      final again = await GameController.daily(services, day1);
      expect(again.game.values[i], again.game.solution[i]);
      expect(services.stats.statsFor('daily').played, 1);
      await solveWithHints(again);
      expect(again.outcome!.dailyStreak, 1);
      expect(GameController.peekDailyGame(services, day1), isNull);
      again.dispose();

      final day2 = await GameController.daily(services, DateTime(2026, 11, 25));
      expect(day2.game.puzzle.dailyKey, '2026-11-25');
      await solveWithHints(day2);
      expect(day2.outcome!.dailyStreak, 2);
      expect(services.streak.bestStreak, 2);
      day2.dispose();
    });
  });
}
