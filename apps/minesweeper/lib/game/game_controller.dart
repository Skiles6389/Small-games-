import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/board_generator.dart';
import '../engine/difficulty.dart';
import 'mine_game.dart';

/// Shown on the win screen.
class GameOutcome {
  const GameOutcome({
    required this.seconds,
    required this.difficulty,
    required this.isNewBest,
    required this.mines,
    required this.hintsUsed,
    this.previousBestSeconds,
    this.dailyStreak,
    this.rewards = const [],
    this.streakFreezeUsed = false,
  });

  final int seconds;
  final Difficulty difficulty;
  final bool isNewBest;
  final int mines;
  final int hintsUsed;

  /// The best time before this win (null if this was the first win).
  final int? previousBestSeconds;

  /// Set only for daily boards.
  final int? dailyStreak;

  /// Streak rewards this win unlocked (daily boards only, usually none).
  final List<GrantedReward> rewards;

  /// True if a streak freeze covered a missed day to keep the streak.
  final bool streakFreezeUsed;
}

/// Something that just happened on the board, for the screen to animate.
/// Each one has a new [serial], so a listener can tell it has not played
/// it yet.
class BoardEvent {
  const BoardEvent(
    this.serial,
    this.kind, {
    this.origin,
    this.cells = const [],
  });

  final int serial;
  final BoardEventKind kind;

  /// Where it started (the tapped cell).
  final int? origin;

  /// The cells it touched: opened water, or the mines that went off first.
  final List<int> cells;
}

enum BoardEventKind {
  /// Water was cleared.
  opened,

  /// A mine went off and the game is lost.
  exploded,

  /// The extra life was used: the ship is repaired.
  repaired,

  /// The board was won.
  won,

  /// The same board was started again.
  restarted,
}

/// Runs one game on screen: sweep/buoy mode, timer, auto-save and recording
/// the result. Widgets listen to it and rebuild on changes.
class GameController extends ChangeNotifier {
  GameController._(this.game, this._services, this._slot, {this.today});

  static const _currentSlot = 'current';
  static const _dailySlot = 'daily';
  static const _saveEverySeconds = 5;

  final MineGame game;
  final GameServices _services;
  final SaveSlot _slot;

  /// The date a daily board counts towards (defaults to now).
  final DateTime? today;

  /// True while taps drop buoys instead of sweeping.
  bool flagMode = false;
  bool _paused = true;
  bool _disposed = false;
  bool _abandoned = false;
  Timer? _timer;
  GameOutcome? outcome;

  /// The last thing that happened on the board (see [BoardEvent]).
  BoardEvent? lastEvent;
  int _serial = 0;

  /// Set for a moment when the player tried to drop one buoy too many.
  bool outOfBuoysNudge = false;

  bool get isPaused => _paused;
  bool get isWon => game.isWon;

  /// A mine went off: waiting for an extra life, a restart or a new game.
  bool get isLost => game.isLost;
  bool get isDaily => game.board.isDaily;
  String get statsMode => isDaily ? 'daily' : game.board.difficulty.name;

  // ---- Starting and resuming ----------------------------------------------

  /// A fresh random board.
  static Future<GameController> newGame(
    GameServices services,
    Difficulty difficulty, {
    int? seed,
  }) async {
    // (In steps, so that a big sea on a slow phone can not hold the
    // screen up while its mines are laid.)
    final board = await MineBoardGenerator.generateInSteps(
      difficulty,
      seed: seed ?? _randomSeed(),
    );
    final controller = GameController._(
      MineGame(board),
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
    final game = MineGame.fromJson(slot.load());
    if (game == null || game.isWon) return null;
    return GameController._(game, services, slot);
  }

  /// The saved game for the home screen's "Continue" button.
  static MineGame? peekSavedGame(GameServices services) {
    final game = MineGame.fromJson(services.saveSlot(_currentSlot).load());
    return game == null || game.isWon ? null : game;
  }

  /// Today's unfinished daily board, if the player already started it.
  static MineGame? peekDailyGame(GameServices services, DateTime today) {
    final saved = MineGame.fromJson(services.saveSlot(_dailySlot).load());
    if (saved == null || saved.isWon) return null;
    return saved.board.dailyKey == DailyPuzzle.dateKey(today) ? saved : null;
  }

  /// Today's daily board, resuming progress made earlier today.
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
      MineGame(MineBoardGenerator.daily(today)),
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
    if (!_paused || _disposed || game.isOver) return;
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

  void setFlagMode(bool on) {
    if (flagMode == on) return;
    flagMode = on;
    outOfBuoysNudge = false;
    _feedback(FeedbackEvent.select);
    notifyListeners();
  }

  /// A tap on cell [i]. On closed water it sweeps the cell, or drops/lifts
  /// a buoy in buoy mode. On a cleared number it sweeps around it if its
  /// buoys are all in place.
  void tap(int i) {
    if (_paused || game.isOver) return;
    if (game.revealed[i]) {
      _afterMove(game.chord(i));
    } else if (flagMode) {
      toggleFlag(i);
    } else if (!game.flagged[i]) {
      _afterMove(game.reveal(i));
    }
  }

  /// A long press on cell [i]: drops or lifts a buoy, whatever the mode.
  void longPress(int i) {
    if (_paused || game.isOver || game.revealed[i]) return;
    toggleFlag(i);
  }

  void toggleFlag(int i) {
    if (_paused || game.isOver || game.revealed[i]) return;
    if (!game.toggleFlag(i)) {
      // Every buoy is out: say so instead of doing nothing.
      outOfBuoysNudge = true;
      _feedback(FeedbackEvent.error);
      notifyListeners();
      return;
    }
    outOfBuoysNudge = false;
    if (game.isWon) {
      _won();
      return;
    }
    _feedback(FeedbackEvent.select);
    notifyListeners();
    unawaited(save());
  }

  /// The cell a sonar scan would clear right now.
  int? get hintTarget => game.hintTarget();

  /// Clears [index] as a sonar scan. Call after the player has earned it.
  void applyHint(int index) {
    if (game.isOver) return;
    _afterMove(game.revealHint(index));
  }

  /// True if a mine went off and this board's one extra life is unused.
  bool get canUseExtraLife => game.canUseExtraLife;

  /// Carries on with the same board after a mine went off: the ship is
  /// repaired and the mine gets a buoy. Call after the player has earned
  /// it (by watching a video). Only works once per board. Returns true if
  /// the game carried on.
  bool useExtraLife() {
    if (!game.useExtraLife()) return false;
    if (game.isWon) {
      // The repaired mine was the last one left to mark.
      _won();
      return true;
    }
    lastEvent = BoardEvent(++_serial, BoardEventKind.repaired);
    unawaited(save());
    _paused = true;
    resumeTimer();
    notifyListeners();
    return true;
  }

  /// Gives this game up for good (the player chose "New game" instead).
  /// It stops the clock and never saves again, so it can not overwrite the
  /// game that replaces it in the same save slot.
  void abandon() {
    _abandoned = true;
    _stopTimer();
  }

  /// Starts the same board again from the beginning.
  Future<void> restart() async {
    game.restart();
    flagMode = false;
    outOfBuoysNudge = false;
    lastEvent = BoardEvent(++_serial, BoardEventKind.restarted);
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

  void _afterMove(MoveResult move) {
    if (!move.changed) return;
    outOfBuoysNudge = false;
    if (move.exploded) {
      // The whole field goes up: stop the clock until the player decides
      // what to do.
      lastEvent = BoardEvent(
        ++_serial,
        BoardEventKind.exploded,
        origin: move.hitMines.first,
        cells: move.hitMines,
      );
      _stopTimer();
      _feedback(FeedbackEvent.explode);
      notifyListeners();
      unawaited(save());
      return;
    }
    if (game.isWon) {
      _won(origin: move.origin);
      return;
    }
    lastEvent = BoardEvent(
      ++_serial,
      BoardEventKind.opened,
      origin: move.origin,
      cells: move.opened,
    );
    _feedback(FeedbackEvent.place);
    notifyListeners();
    unawaited(save());
  }

  void _won({int? origin}) {
    lastEvent = BoardEvent(++_serial, BoardEventKind.won, origin: origin);
    _feedback(FeedbackEvent.complete);
    // Runs up to its first save before returning, so listeners already
    // see the stopped clock.
    unawaited(_finish());
    notifyListeners();
  }

  Future<void> _finish() async {
    _stopTimer();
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
      // The win counts for the board's own date, even if it was finished
      // a little after midnight.
      final day =
          DailyPuzzle.parseKey(game.board.dailyKey) ?? today ?? DateTime.now();
      final result = await _services.completeDaily(day);
      streak = result.streak.streak;
      rewards = result.rewards;
      freezeUsed = result.streak.freezeUsed;
    }
    outcome = GameOutcome(
      seconds: game.elapsedSeconds,
      difficulty: game.board.difficulty,
      isNewBest: isBest,
      mines: game.mineCount,
      hintsUsed: game.hintsUsed,
      previousBestSeconds: previousBest,
      dailyStreak: streak,
      rewards: rewards,
      streakFreezeUsed: freezeUsed,
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> save() async {
    if (game.isWon || _abandoned) return;
    await _slot.save(game.toJson());
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    if (!game.isWon) unawaited(save());
    super.dispose();
  }

  @visibleForTesting
  void tickForTesting() => _tick();
}
