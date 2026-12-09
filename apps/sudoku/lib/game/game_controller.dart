import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/difficulty.dart';
import '../engine/sudoku_generator.dart';
import 'sudoku_game.dart';
import 'sudoku_settings.dart';

/// Shown on the win screen.
class GameOutcome {
  const GameOutcome({
    required this.seconds,
    required this.difficulty,
    required this.isNewBest,
    required this.mistakes,
    required this.hintsUsed,
    this.previousBestSeconds,
    this.dailyStreak,
    this.rewards = const [],
    this.streakFreezeUsed = false,
  });

  final int seconds;
  final Difficulty difficulty;
  final bool isNewBest;
  final int mistakes;
  final int hintsUsed;

  /// The best time before this win (null if this was the first win).
  final int? previousBestSeconds;

  /// Set only for daily puzzles.
  final int? dailyStreak;

  /// Streak rewards this win unlocked (daily puzzles only, usually none).
  final List<GrantedReward> rewards;

  /// True if a streak freeze covered a missed day to keep the streak.
  final bool streakFreezeUsed;
}

/// Runs one game on screen: selection, input modes, timer, auto-save and
/// recording the result. Widgets listen to it and rebuild on changes.
class GameController extends ChangeNotifier {
  GameController._(this.game, this._services, this._slot, {this.today}) {
    // A game picked up again plays by today's setting, not the one from
    // the day it was started.
    _followMistakeLimit();
    _services.settings.addListener(_followMistakeLimit);
  }

  static const _currentSlot = 'current';
  static const _dailySlot = 'daily';
  static const _saveEverySeconds = 5;

  final SudokuGame game;
  final GameServices _services;
  final SaveSlot _slot;

  /// The date a daily puzzle counts towards (defaults to now).
  final DateTime? today;

  int? selected;
  bool notesMode = false;
  bool _paused = true;
  bool _disposed = false;
  bool _abandoned = false;
  Timer? _timer;
  GameOutcome? outcome;

  /// The cell of the winning move, where the celebration wave starts.
  int? lastMoveCell;

  bool get isPaused => _paused;
  bool get isSolved => game.isSolved;

  /// Out of mistakes: waiting for an extra life, a restart or a new game.
  bool get isFailed => game.isFailed;
  bool get isDaily => game.puzzle.isDaily;
  String get statsMode => isDaily ? 'daily' : game.puzzle.difficulty.name;
  SettingsController get settings => _services.settings;

  /// Wrong digits are always shown while a mistake limit is counting them.
  bool get mistakesVisible => settings.showMistakes || game.mistakeLimit > 0;

  // ---- Starting and resuming ----------------------------------------------

  /// A fresh random puzzle.
  static Future<GameController> newGame(
    GameServices services,
    Difficulty difficulty, {
    int? seed,
  }) async {
    final s = seed ?? _randomSeed();
    final puzzle = SudokuGenerator.generate(difficulty, seed: s);
    final controller = GameController._(
      SudokuGame(puzzle, mistakeLimit: services.settings.mistakeLimit),
      services,
      services.saveSlot(_currentSlot),
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  /// The saved non-daily game, if any.
  static GameController? resume(GameServices services) {
    final slot = services.saveSlot(_currentSlot);
    final game = SudokuGame.fromJson(slot.load());
    if (game == null || game.isSolved) return null;
    return GameController._(game, services, slot);
  }

  /// Summary of the saved game for the home screen ("Medium · 4:12").
  static SudokuGame? peekSavedGame(GameServices services) =>
      SudokuGame.fromJson(services.saveSlot(_currentSlot).load());

  /// Today's unfinished daily puzzle, if the player already started it.
  static SudokuGame? peekDailyGame(GameServices services, DateTime today) {
    final saved = SudokuGame.fromJson(services.saveSlot(_dailySlot).load());
    if (saved == null || saved.isSolved) return null;
    return saved.puzzle.dailyKey == DailyPuzzle.dateKey(today) ? saved : null;
  }

  /// Today's daily puzzle, resuming progress made earlier today.
  static Future<GameController> daily(
    GameServices services,
    DateTime today,
  ) async {
    final slot = services.saveSlot(_dailySlot);
    final saved = peekDailyGame(services, today);
    if (saved != null) {
      return GameController._(saved, services, slot, today: today);
    }
    final controller = GameController._(
      SudokuGame(
        SudokuGenerator.daily(today),
        mistakeLimit: services.settings.mistakeLimit,
      ),
      services,
      slot,
      today: today,
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  static int _randomSeed() =>
      math.Random().nextInt(0x7FFFFFFF) ^ DateTime.now().microsecondsSinceEpoch;

  // ---- Timer --------------------------------------------------------------

  void resumeTimer() {
    if (!_paused || _disposed || isSolved || isFailed) return;
    _paused = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void pauseTimer() {
    if (_paused) return;
    _paused = true;
    _timer?.cancel();
    _timer = null;
    unawaited(save());
    notifyListeners();
  }

  void _tick() {
    game.elapsedSeconds++;
    if (game.elapsedSeconds % _saveEverySeconds == 0) unawaited(save());
    notifyListeners();
  }

  // ---- Player actions -----------------------------------------------------

  void select(int index) {
    if (_paused) return;
    selected = index;
    _feedback(FeedbackEvent.select);
    notifyListeners();
  }

  void toggleNotesMode() {
    notesMode = !notesMode;
    _feedback(FeedbackEvent.select);
    notifyListeners();
  }

  /// Number pad press: a digit or a pencil mark depending on [notesMode].
  void input(int digit) {
    final i = selected;
    if (i == null || _paused || isSolved || isFailed) return;
    if (notesMode) {
      // Pencil marks only go in empty cells; a filled cell is left alone
      // rather than being overwritten by surprise.
      if (game.toggleNote(i, digit)) {
        _feedback(FeedbackEvent.select);
        _afterMove();
      }
      return;
    }
    final mistakesBefore = game.mistakes;
    if (!game.enterDigit(i, digit, autoRemoveNotes: settings.autoRemoveNotes)) {
      return;
    }
    lastMoveCell = i;
    final wrong = game.mistakes > mistakesBefore && mistakesVisible;
    final clash = settings.highlightConflicts && game.conflicts().contains(i);
    if (game.isSolved) {
      _feedback(FeedbackEvent.complete);
    } else {
      _feedback(wrong || clash ? FeedbackEvent.error : FeedbackEvent.place);
    }
    _afterMove();
  }

  void erase() {
    final i = selected;
    if (i == null || _paused || isFailed) return;
    if (game.erase(i)) {
      _feedback(FeedbackEvent.select);
      _afterMove();
    }
  }

  void undo() {
    if (_paused || isFailed) return;
    if (game.undo()) {
      _feedback(FeedbackEvent.select);
      _afterMove();
    }
  }

  /// True when a cell is selected and its 3×3 box still has notes to fill.
  bool get canAutoFillNotes {
    final i = selected;
    return i != null &&
        !_paused &&
        !isSolved &&
        !isFailed &&
        game.canAutoFillNotes(i);
  }

  /// One-shot fill of pencil marks in the selected cell's 3×3 box. Call
  /// after the player has spent a hint (or watched the hint ad). Counts as
  /// a hint use. Returns false if nothing was filled.
  bool autoFillNotes() {
    final i = selected;
    if (i == null || _paused || isSolved || isFailed) return false;
    if (!game.autoFillNotes(i)) return false;
    game.hintsUsed++;
    _feedback(FeedbackEvent.place);
    _afterMove();
    return true;
  }

  /// The cell a hint would fill right now.
  int? get hintTarget => game.hintTarget(selected);

  /// Reveals [index]. Call after the player has earned the hint.
  void applyHint(int index) {
    if (isSolved || isFailed) return;
    game.reveal(index);
    selected = index;
    lastMoveCell = index;
    _feedback(game.isSolved ? FeedbackEvent.complete : FeedbackEvent.place);
    _afterMove();
  }

  /// True if the game is over and this puzzle's one extra life is unused.
  bool get canUseExtraLife => game.canUseExtraLife;

  /// Carries on with the same board after running out of mistakes, with
  /// one more mistake allowed. Call after the player has earned it (by
  /// watching a video). Only works once per puzzle. Returns true if the
  /// game carried on.
  bool useExtraLife() {
    if (!game.useExtraLife()) return false;
    unawaited(save());
    _paused = true;
    resumeTimer();
    return true;
  }

  /// Gives this game up for good (the player chose "New game" instead).
  /// It stops the clock and never saves again, so it can not overwrite the
  /// game that replaces it in the same save slot.
  void abandon() {
    _abandoned = true;
    _stopTimer();
  }

  /// The mistake limit in Settings applies straight away, also to a game
  /// already under way (a daily puzzle started before the limit was
  /// switched on, or a game saved by an older version). The game decides
  /// the details: see [SudokuGame.setMistakeLimit].
  void _followMistakeLimit() {
    if (_disposed || _abandoned || game.isSolved) return;
    if (!game.setMistakeLimit(settings.mistakeLimit)) return;
    notifyListeners();
    unawaited(save());
  }

  /// Starts the same puzzle again from the beginning, with the mistake
  /// limit as it is set now.
  Future<void> restart() async {
    game.restart(mistakeLimit: settings.mistakeLimit);
    notesMode = false;
    lastMoveCell = null;
    _stopTimer();
    notifyListeners();
    await _services.stats.recordStart(statsMode);
    await save();
    resumeTimer();
  }

  void _feedback(FeedbackEvent event) => _services.feedback.play(event);

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _paused = true;
  }

  void _afterMove() {
    if (game.isSolved) {
      // Runs up to its first save before returning, so listeners already
      // see the stopped clock and cleared selection.
      unawaited(_finish());
      notifyListeners();
      return;
    }
    // Out of mistakes: stop the clock until the player decides what to do.
    if (game.isFailed) _stopTimer();
    notifyListeners();
    unawaited(save());
  }

  Future<void> _finish() async {
    _stopTimer();
    selected = null;
    await _slot.clear();
    final previousBest = _services.stats.statsFor(statsMode).bestSeconds;
    final isBest = await _services.stats.recordWin(
      statsMode,
      game.elapsedSeconds,
    );
    int? streak;
    var rewards = const <GrantedReward>[];
    var freezeUsed = false;
    if (isDaily) {
      // The win counts for the puzzle's own date, even if it was finished
      // a little after midnight.
      final day =
          DailyPuzzle.parseKey(game.puzzle.dailyKey) ?? today ?? DateTime.now();
      final result = await _services.completeDaily(day);
      streak = result.streak.streak;
      rewards = result.rewards;
      freezeUsed = result.streak.freezeUsed;
    }
    outcome = GameOutcome(
      seconds: game.elapsedSeconds,
      difficulty: game.puzzle.difficulty,
      isNewBest: isBest,
      mistakes: game.mistakes,
      hintsUsed: game.hintsUsed,
      previousBestSeconds: previousBest,
      dailyStreak: streak,
      rewards: rewards,
      streakFreezeUsed: freezeUsed,
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> save() async {
    if (game.isSolved || _abandoned) return;
    await _slot.save(game.toJson());
  }

  @override
  void dispose() {
    _disposed = true;
    _services.settings.removeListener(_followMistakeLimit);
    _timer?.cancel();
    if (!game.isSolved) unawaited(save());
    super.dispose();
  }

  @visibleForTesting
  void tickForTesting() => _tick();
}
