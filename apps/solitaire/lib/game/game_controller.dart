import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/card.dart';
import '../engine/klondike.dart';
import '../engine/solver.dart';
import 'high_scores.dart';
import 'solitaire_settings.dart';

/// Shown on the win celebration screen.
class GameOutcome {
  const GameOutcome({
    required this.score,
    required this.moves,
    required this.seconds,
    required this.hintsUsed,
    required this.isNewBest,
    this.previousBest,
    this.dailyStreak,
    this.rewards = const [],
    this.streakFreezeUsed = false,
  });

  final int score;
  final int moves;
  final int seconds;
  final int hintsUsed;
  final bool isNewBest;
  final int? previousBest;
  final int? dailyStreak;
  final List<GrantedReward> rewards;
  final bool streakFreezeUsed;
}

/// Selection on the table (a card or face-up run).
class TableSelection {
  const TableSelection(this.ref, this.count);

  final CardRef ref;
  final int count;
}

/// Runs one Klondike game on screen: moves, undo, timer, save, win.
class GameController extends ChangeNotifier {
  GameController._(this.game, this._services, this._slot, this.highScores, {this.today}) {
    _history.add(game.copy());
  }

  static const _currentSlot = 'current';
  static const _dailySlot = 'daily';
  static const _saveEverySeconds = 5;
  static const _maxUndo = 500;

  KlondikeGame game;
  final GameServices _services;
  final SaveSlot _slot;
  final HighScores highScores;
  final DateTime? today;

  final List<KlondikeGame> _history = [];
  TableSelection? selection;
  KlondikeMove? highlightedHint;
  GameOutcome? outcome;

  bool _paused = true;
  bool _disposed = false;
  bool _abandoned = false;
  bool _finished = false;
  Timer? _timer;

  bool get isPaused => _paused;
  bool get isWon => game.isWon;
  bool get isDaily => game.isDaily;
  bool get canUndo => _history.length > 1 && !_finished;
  String get statsMode => isDaily ? 'daily' : 'classic';
  SolitaireSettings get solitaireSettings => SolitaireSettings(_services.store);

  static HighScores scoresOf(GameServices services) =>
      HighScores(services.store, gameId: KlondikeGame.gameId);

  static Future<GameController> newGame(
    GameServices services, {
    int? seed,
    DrawMode? drawMode,
  }) async {
    final mode = drawMode ?? SolitaireSettings(services.store).drawMode;
    final controller = GameController._(
      KlondikeGame.deal(seed: seed, drawMode: mode),
      services,
      services.saveSlot(_currentSlot),
      scoresOf(services),
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  static GameController? resume(GameServices services) {
    final slot = services.saveSlot(_currentSlot);
    final game = KlondikeGame.fromJson(slot.load());
    if (game == null || game.isDaily || game.isWon) return null;
    return GameController._(game, services, slot, scoresOf(services));
  }

  static KlondikeGame? peekSavedGame(GameServices services) {
    final game = KlondikeGame.fromJson(services.saveSlot(_currentSlot).load());
    if (game == null || game.isDaily || game.isWon) return null;
    return game;
  }

  static KlondikeGame? peekDailyGame(GameServices services, DateTime today) {
    final saved = KlondikeGame.fromJson(services.saveSlot(_dailySlot).load());
    if (saved == null) return null;
    return saved.dailyKey == DailyPuzzle.dateKey(today) ? saved : null;
  }

  static Future<GameController> daily(
    GameServices services,
    DateTime today, {
    DrawMode? drawMode,
  }) async {
    final slot = services.saveSlot(_dailySlot);
    final saved = peekDailyGame(services, today);
    if (saved != null && !saved.isWon) {
      return GameController._(
        saved,
        services,
        slot,
        scoresOf(services),
        today: today,
      );
    }
    final mode = drawMode ?? SolitaireSettings(services.store).drawMode;
    final base = DailyPuzzle.seedFor(KlondikeGame.gameId, today);
    final seed = findWinnableDailySeed(base) ?? base;
    final controller = GameController._(
      KlondikeGame.daily(today, drawMode: mode, seed: seed),
      services,
      slot,
      scoresOf(services),
      today: today,
    );
    await services.stats.recordStart(controller.statsMode);
    await controller.save();
    return controller;
  }

  void resumeTimer() {
    if (_finished || game.isWon) return;
    _paused = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _paused || _finished) return;
      game.seconds++;
      if (game.seconds % _saveEverySeconds == 0) {
        unawaited(save());
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void pauseTimer() {
    _paused = true;
    _timer?.cancel();
    _timer = null;
    unawaited(save());
    notifyListeners();
  }

  void abandon() {
    _abandoned = true;
  }

  Future<void> restart() async {
    final mode = game.drawMode;
    game = game.isDaily && today != null
        ? KlondikeGame.daily(
            today!,
            drawMode: mode,
            seed: game.seed,
          )
        : KlondikeGame.deal(drawMode: mode, seed: game.seed);
    _history
      ..clear()
      ..add(game.copy());
    selection = null;
    highlightedHint = null;
    outcome = null;
    _finished = false;
    notifyListeners();
    await _services.stats.recordStart(statsMode);
    await save();
  }

  void clearSelection() {
    if (selection == null && highlightedHint == null) return;
    selection = null;
    highlightedHint = null;
    notifyListeners();
  }

  void select(CardRef ref, int count) {
    selection = TableSelection(ref, count);
    highlightedHint = null;
    notifyListeners();
  }

  /// Tap-to-move: select, or move the selection to this target / auto-best.
  bool tapCard(CardRef ref, {int? runCount}) {
    if (_finished || game.isWon) return false;

    if (ref.kind == PileKind.stock) {
      clearSelection();
      return _mutate(() => game.tapStock());
    }

    final count = runCount ?? _defaultCount(ref);
    if (count <= 0) {
      // Empty foundation / tableau as drop target for current selection.
      if (selection != null) {
        final moved = _mutate(
          () => game.transfer(selection!.ref, selection!.count, ref),
        );
        if (moved) selection = null;
        return moved;
      }
      return false;
    }

    if (selection != null) {
      final sel = selection!;
      // Tapping the same card clears selection.
      if (sel.ref.kind == ref.kind &&
          sel.ref.pileIndex == ref.pileIndex &&
          sel.ref.cardIndex == ref.cardIndex) {
        clearSelection();
        return false;
      }
      final moved = _mutate(
        () => game.transfer(sel.ref, sel.count, _asDestination(ref)),
      );
      if (moved) {
        selection = null;
        return true;
      }
      // Illegal drop: re-select the new card instead.
    }

    // Auto best-move for a fresh tap.
    final dest = game.bestDestination(ref, count);
    if (dest != null) {
      final moved = _mutate(() => game.transfer(ref, count, dest));
      if (moved) {
        selection = null;
        return true;
      }
    }
    select(ref, count);
    return false;
  }

  bool dropOn(CardRef from, int count, CardRef to) {
    if (_finished || game.isWon) return false;
    final moved = _mutate(() => game.transfer(from, count, _asDestination(to)));
    if (moved) selection = null;
    return moved;
  }

  CardRef _asDestination(CardRef ref) {
    // Dropping onto a card means onto its pile.
    return CardRef(ref.kind, pileIndex: ref.pileIndex);
  }

  int _defaultCount(CardRef ref) {
    final pile = game.pileAt(ref);
    if (pile.isEmpty) return 0;
    if (ref.kind == PileKind.waste || ref.kind == PileKind.foundation) {
      return 1;
    }
    if (ref.kind == PileKind.tableau) {
      return game.runLength(ref.pileIndex, ref.cardIndex);
    }
    return 0;
  }

  bool undo() {
    if (!canUndo) return false;
    _history.removeLast();
    game = _history.last.copy();
    selection = null;
    highlightedHint = null;
    _feedback(FeedbackEvent.select);
    unawaited(save());
    notifyListeners();
    return true;
  }

  KlondikeMove? get hintTarget => game.hint();

  void showHint(KlondikeMove move) {
    highlightedHint = move;
    game.hintsUsed++;
    // Snapshot already taken; bump hint count on current + top history.
    _history.last.hintsUsed = game.hintsUsed;
    notifyListeners();
    unawaited(save());
  }

  bool applyHint(KlondikeMove move) {
    final ok = _mutate(() => game.applyMove(move));
    if (ok) {
      game.hintsUsed++;
      _history.last.hintsUsed = game.hintsUsed;
      highlightedHint = null;
      selection = null;
      unawaited(save());
      notifyListeners();
    }
    return ok;
  }

  /// Runs foundation auto-moves until stuck (when [canAutoComplete]).
  int autoCompleteStep() {
    if (!game.canAutoComplete || game.isWon) return 0;
    var n = 0;
    while (game.autoMoveToFoundation()) {
      n++;
      _history.add(game.copy());
    }
    while (_history.length > _maxUndo + 1) {
      _history.removeAt(0);
    }
    if (n > 0) {
      selection = null;
      highlightedHint = null;
      _feedback(FeedbackEvent.complete);
      unawaited(_afterMove());
      notifyListeners();
    }
    return n;
  }

  bool _mutate(bool Function() action) {
    if (!action()) return false;
    _history.add(game.copy());
    while (_history.length > _maxUndo + 1) {
      _history.removeAt(0);
    }
    highlightedHint = null;
    _feedback(FeedbackEvent.place);
    unawaited(_afterMove());
    notifyListeners();
    return true;
  }

  Future<void> _afterMove() async {
    await save();
    if (game.isWon && !_finished) {
      await _finishWin();
    }
  }

  Future<void> _finishWin() async {
    if (_finished) return;
    _finished = true;
    pauseTimer();
    _feedback(FeedbackEvent.complete);
    final previousBest = highScores.bestFor(isDaily: isDaily);
    final isBest = await highScores.record(game.score, isDaily: isDaily);
    int? streak;
    var rewards = <GrantedReward>[];
    var freeze = false;
    if (isDaily && today != null) {
      final completion = await _services.completeDaily(today!);
      streak = completion.streak.streak;
      rewards = completion.rewards;
      freeze = completion.streak.freezeUsed;
    }
    await _services.stats.recordWin(statsMode, game.seconds);
    _services.onGameFinished();
    outcome = GameOutcome(
      score: game.score,
      moves: game.moves,
      seconds: game.seconds,
      hintsUsed: game.hintsUsed,
      isNewBest: isBest,
      previousBest: previousBest == 0 ? null : previousBest,
      dailyStreak: streak,
      rewards: rewards,
      streakFreezeUsed: freeze,
    );
    await _slot.clear();
    notifyListeners();
  }

  void _feedback(FeedbackEvent event) => _services.feedback.play(event);

  Future<void> save() async {
    if (_disposed || _abandoned || _finished) return;
    await _slot.save(game.toJson());
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    if (!_abandoned && !_finished) {
      unawaited(_slot.save(game.toJson()));
    }
    super.dispose();
  }
}
