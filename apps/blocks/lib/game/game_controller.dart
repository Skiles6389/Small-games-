import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/board.dart';
import 'block_game.dart';
import 'high_scores.dart';

/// Shown on the game-over card.
class GameOutcome {
  const GameOutcome({
    required this.score,
    required this.bestScore,
    required this.isNewBest,
    this.dailyStreak,
    this.rewards = const [],
    this.streakFreezeUsed = false,
  });

  final int score;
  final int bestScore;
  final bool isNewBest;
  final int? dailyStreak;
  final List<GrantedReward> rewards;
  final bool streakFreezeUsed;
}

/// Something that just happened, for the screen to animate.
class BoardEvent {
  const BoardEvent(this.serial, this.kind, {this.placement});

  final int serial;
  final BoardEventKind kind;
  final PlacementResult? placement;
}

enum BoardEventKind {
  placed,
  cleared,
  gameOver,
  continued,
  restarted,
}

/// Runs one game on screen: tray, drops, scoring, auto-save and recording
/// the result. Widgets listen to it and rebuild on changes.
class GameController extends ChangeNotifier {
  GameController._(this.game, this._services, this._slot, this.highScores, {this.today});

  static const _currentSlot = 'current';
  static const _dailySlot = 'daily';

  BlockGame game;
  final GameServices _services;
  final SaveSlot _slot;
  final HighScores highScores;

  /// The date a daily game counts towards.
  final DateTime? today;

  bool _disposed = false;
  bool _abandoned = false;
  bool _finished = false;
  GameOutcome? outcome;
  BoardEvent? lastEvent;
  int _serial = 0;

  bool get isDaily => game.isDaily;
  bool get isGameOver => game.isGameOver;
  bool get canContinue => game.canContinue;
  String get statsMode => isDaily ? 'daily' : 'classic';

  // ---- Starting and resuming ----------------------------------------------

  static HighScores scoresOf(GameServices services) =>
      HighScores(services.store, gameId: BlockGame.gameId);

  static Future<GameController> newGame(GameServices services, {int? seed}) async {
    final highScores = scoresOf(services);
    final controller = GameController._(
      BlockGame.classic(seed: seed),
      services,
      services.saveSlot(_currentSlot),
      highScores,
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  static GameController? resume(GameServices services) {
    final slot = services.saveSlot(_currentSlot);
    final game = BlockGame.fromJson(slot.load());
    if (game == null || game.isDaily) return null;
    return GameController._(game, services, slot, scoresOf(services));
  }

  static BlockGame? peekSavedGame(GameServices services) {
    final game = BlockGame.fromJson(services.saveSlot(_currentSlot).load());
    if (game == null || game.isDaily) return null;
    return game;
  }

  static BlockGame? peekDailyGame(GameServices services, DateTime today) {
    final saved = BlockGame.fromJson(services.saveSlot(_dailySlot).load());
    if (saved == null) return null;
    return saved.dailyKey == DailyPuzzle.dateKey(today) ? saved : null;
  }

  static Future<GameController> daily(
    GameServices services,
    DateTime today,
  ) async {
    final slot = services.saveSlot(_dailySlot);
    final saved = peekDailyGame(services, today);
    if (saved != null) {
      return GameController._(
        saved,
        services,
        slot,
        scoresOf(services),
        today: today,
      );
    }
    final controller = GameController._(
      BlockGame.daily(today),
      services,
      slot,
      scoresOf(services),
      today: today,
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  // ---- Player actions -----------------------------------------------------

  /// Drops tray piece [trayIndex] at ([row], [col]). Returns the result, or
  /// null if the drop was illegal (caller should snap the piece back).
  PlacementResult? place(int trayIndex, int row, int col) {
    if (game.isGameOver || _finished) return null;
    final result = game.placePiece(trayIndex, row, col);
    if (result == null) return null;

    final kind = result.linesCleared > 0
        ? BoardEventKind.cleared
        : BoardEventKind.placed;
    lastEvent = BoardEvent(++_serial, kind, placement: result);

    if (result.linesCleared > 0) {
      _feedback(FeedbackEvent.complete);
    } else {
      _feedback(FeedbackEvent.place);
    }

    if (game.isGameOver) {
      lastEvent = BoardEvent(++_serial, BoardEventKind.gameOver, placement: result);
      // Record the best score now so the game-over card can show it, but
      // leave the save slot until the player leaves (they may continue).
      unawaited(_recordBestOnly());
    }
    unawaited(save());
    notifyListeners();
    return result;
  }

  /// Watched-video continue: clears some blocks and deals a new tray.
  bool useContinue() {
    if (!game.useContinue()) return false;
    lastEvent = BoardEvent(++_serial, BoardEventKind.continued);
    outcome = null;
    unawaited(save());
    notifyListeners();
    return true;
  }

  void abandon() {
    _abandoned = true;
  }

  Future<void> restart() async {
    game = game.isDaily && today != null
        ? BlockGame.daily(today!)
        : BlockGame.classic();
    lastEvent = BoardEvent(++_serial, BoardEventKind.restarted);
    _finished = false;
    outcome = null;
    notifyListeners();
    await _services.stats.recordStart(statsMode);
    await save();
  }

  void _feedback(FeedbackEvent event) => _services.feedback.play(event);

  Future<void> _recordBestOnly() async {
    final previousBest = highScores.bestFor(isDaily: isDaily);
    final isBest = await highScores.record(game.score, isDaily: isDaily);
    outcome = GameOutcome(
      score: game.score,
      bestScore: isBest ? game.score : previousBest,
      isNewBest: isBest,
    );
    if (!_disposed) notifyListeners();
  }

  /// Clears the save and records stats once the player leaves a finished game.
  Future<void> finalizeGameOver() async {
    if (_finished || !game.isGameOver) return;
    _finished = true;
    final previousBest = highScores.bestFor(isDaily: isDaily);
    final isBest = await highScores.record(game.score, isDaily: isDaily);
    await _services.stats.recordWin(statsMode, 0);
    await _slot.clear();

    int? streak;
    var rewards = const <GrantedReward>[];
    var freezeUsed = false;
    if (isDaily) {
      final day =
          DailyPuzzle.parseKey(game.dailyKey) ?? today ?? DateTime.now();
      final result = await _services.completeDaily(day);
      streak = result.streak.streak;
      rewards = result.rewards;
      freezeUsed = result.streak.freezeUsed;
    }

    outcome = GameOutcome(
      score: game.score,
      bestScore: isBest ? game.score : previousBest,
      isNewBest: isBest,
      dailyStreak: streak,
      rewards: rewards,
      streakFreezeUsed: freezeUsed,
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> save() async {
    if (_abandoned || _finished) return;
    await _slot.save(game.toJson());
  }

  @override
  void dispose() {
    _disposed = true;
    // Popping home after game over still counts as finishing the run.
    if (game.isGameOver && !_finished && !_abandoned) {
      unawaited(finalizeGameOver());
    } else if (!_finished && !_abandoned) {
      unawaited(save());
    }
    super.dispose();
  }
}
