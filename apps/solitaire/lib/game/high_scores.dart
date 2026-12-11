import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/klondike.dart';

/// Best scores for classic and daily Klondike.
class HighScores extends ChangeNotifier {
  HighScores(this._store, {this.gameId = KlondikeGame.gameId});

  final KeyValueStore _store;
  final String gameId;

  String get _classicKey => '$gameId.best.classic';
  String get _dailyKey => '$gameId.best.daily';

  int get classic => int.tryParse(_store.getString(_classicKey) ?? '') ?? 0;
  int get daily => int.tryParse(_store.getString(_dailyKey) ?? '') ?? 0;

  int bestFor({required bool isDaily}) => isDaily ? daily : classic;

  Future<bool> record(int score, {required bool isDaily}) async {
    final key = isDaily ? _dailyKey : _classicKey;
    final previous = bestFor(isDaily: isDaily);
    if (score <= previous) return false;
    await _store.setString(key, '$score');
    notifyListeners();
    return true;
  }
}
