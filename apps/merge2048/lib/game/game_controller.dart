import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/board_size.dart';
import '../engine/direction.dart';
import '../engine/tile.dart';
import 'high_scores.dart';
import 'merge_game.dart';

class GameOutcome {
  const GameOutcome({
    required this.score,
    required this.bestScore,
    required this.isNewBest,
    required this.bestTile,
  });

  final int score;
  final int bestScore;
  final bool isNewBest;
  final int bestTile;
}

class BoardEvent {
  const BoardEvent(this.serial, this.kind, {this.move});

  final int serial;
  final BoardEventKind kind;
  final MoveResult? move;
}

enum BoardEventKind {
  moved,
  merged,
  won,
  gameOver,
  undone,
  restarted,
  keepGoing,
}

/// Runs one game on screen: swipes, score, undo, auto-save.
class GameController extends ChangeNotifier {
  GameController._(
    this.game,
    this._services,
    this._slot,
    this.highScores, {
    this.today,
  });

  static const _currentSlot = 'current';
  static const _dailySlot = 'daily';

  MergeGame game;
  final GameServices _services;
  final SaveSlot _slot;
  final HighScores highScores;
  final DateTime? today;

  bool _disposed = false;
  bool _abandoned = false;
  bool _finished = false;
  GameOutcome? outcome;
  BoardEvent? lastEvent;
  int _serial = 0;

  bool get isGameOver => game.isGameOver;
  bool get showWinPrompt => game.showWinPrompt;
  bool get isDaily => game.isDaily;
  String get statsMode {
    if (isDaily) return 'daily';
    return game.size == BoardSize.large ? 'large' : 'classic';
  }

  static HighScores scoresOf(GameServices services) =>
      HighScores(services.store, gameId: MergeGame.gameId);

  static Future<GameController> newGame(
    GameServices services, {
    BoardSize size = BoardSize.classic,
    int? seed,
  }) async {
    final highScores = scoresOf(services);
    final controller = GameController._(
      MergeGame.newGame(size: size, seed: seed),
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
    final game = MergeGame.fromJson(slot.load());
    if (game == null || game.isDaily) return null;
    return GameController._(game, services, slot, scoresOf(services));
  }

  static MergeGame? peekSavedGame(GameServices services) {
    final game = MergeGame.fromJson(services.saveSlot(_currentSlot).load());
    if (game == null || game.isDaily) return null;
    return game;
  }

  static MergeGame? peekDailyGame(GameServices services, DateTime today) {
    final saved = MergeGame.fromJson(services.saveSlot(_dailySlot).load());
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
      MergeGame.daily(today),
      services,
      slot,
      scoresOf(services),
      today: today,
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  MoveResult? swipe(Direction direction) {
    if (_finished || game.isGameOver || game.showWinPrompt) return null;
    final result = game.swipe(direction);
    if (result == null) return null;

    final kind = result.mergedValues.isNotEmpty
        ? BoardEventKind.merged
        : BoardEventKind.moved;
    lastEvent = BoardEvent(++_serial, kind, move: result);

    if (result.mergedValues.isNotEmpty) {
      _feedback(FeedbackEvent.complete);
    } else {
      _feedback(FeedbackEvent.place);
    }

    if (result.reached2048) {
      lastEvent = BoardEvent(++_serial, BoardEventKind.won, move: result);
      _feedback(FeedbackEvent.complete);
    } else if (game.isGameOver) {
      lastEvent = BoardEvent(++_serial, BoardEventKind.gameOver, move: result);
      unawaited(_recordBestOnly());
    }

    unawaited(save());
    notifyListeners();
    return result;
  }

  void keepGoing() {
    game.acceptWin();
    lastEvent = BoardEvent(++_serial, BoardEventKind.keepGoing);
    if (isDaily) {
      final day =
          DailyPuzzle.parseKey(game.dailyKey) ?? today ?? DateTime.now();
      unawaited(_services.completeDaily(day));
    }
    unawaited(save());
    notifyListeners();
  }

  /// Free undo when available; otherwise the caller should show a rewarded ad
  /// and call [undoAfterReward].
  bool undoFree() {
    if (!game.canUndoFree) return false;
    if (!game.undo(spendFree: true)) return false;
    lastEvent = BoardEvent(++_serial, BoardEventKind.undone);
    _feedback(FeedbackEvent.place);
    unawaited(save());
    notifyListeners();
    return true;
  }

  bool undoAfterReward() {
    if (!game.canUndoWithReward) return false;
    if (!game.undo(spendFree: false)) return false;
    lastEvent = BoardEvent(++_serial, BoardEventKind.undone);
    _feedback(FeedbackEvent.place);
    unawaited(save());
    notifyListeners();
    return true;
  }

  void abandon() {
    _abandoned = true;
  }

  Future<void> restart() async {
    game = isDaily && today != null
        ? MergeGame.daily(today!)
        : MergeGame.newGame(size: game.size);
    lastEvent = BoardEvent(++_serial, BoardEventKind.restarted);
    _finished = false;
    outcome = null;
    notifyListeners();
    await _services.stats.recordStart(statsMode);
    await save();
  }

  void _feedback(FeedbackEvent event) => _services.feedback.play(event);

  Future<void> _recordBestOnly() async {
    final previousBest = highScores.bestFor(game.size);
    final isBest = await highScores.record(game.score, game.size);
    outcome = GameOutcome(
      score: game.score,
      bestScore: isBest ? game.score : previousBest,
      isNewBest: isBest,
      bestTile: game.bestTile,
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> finalizeGameOver() async {
    if (_finished || !game.isGameOver) return;
    _finished = true;
    final previousBest = highScores.bestFor(game.size);
    final isBest = await highScores.record(game.score, game.size);
    await _services.stats.recordWin(statsMode, 0);
    await _slot.clear();

    if (isDaily) {
      final day =
          DailyPuzzle.parseKey(game.dailyKey) ?? today ?? DateTime.now();
      await _services.completeDaily(day);
    }

    outcome = GameOutcome(
      score: game.score,
      bestScore: isBest ? game.score : previousBest,
      isNewBest: isBest,
      bestTile: game.bestTile,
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
    if (game.isGameOver && !_finished && !_abandoned) {
      unawaited(finalizeGameOver());
    } else if (!_finished && !_abandoned) {
      unawaited(save());
    }
    super.dispose();
  }
}
