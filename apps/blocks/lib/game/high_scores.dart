import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

/// Best scores for Block Drop, saved next to the shared stats.
///
/// The shared [StatsRepository] tracks times (lower is better). This game
/// chases a high score instead, so the best lives here.
class HighScores extends ChangeNotifier {
  HighScores(this._store, {required String gameId})
    : _key = '$gameId.bestScores',
      _classic = (_read(_store, '$gameId.bestScores')['classic'] as int?) ?? 0,
      _daily = (_read(_store, '$gameId.bestScores')['daily'] as int?) ?? 0;

  static Map<String, dynamic> _read(KeyValueStore store, String key) =>
      store.getJson(key) ?? const {};

  final KeyValueStore _store;
  final String _key;

  int _classic;
  int _daily;

  int get classic => _classic;
  int get daily => _daily;

  int bestFor({required bool isDaily}) => isDaily ? _daily : _classic;

  /// Records [score] and returns true if it is a new best for that mode.
  Future<bool> record(int score, {required bool isDaily}) async {
    if (isDaily) {
      if (score <= _daily) return false;
      _daily = score;
    } else {
      if (score <= _classic) return false;
      _classic = score;
    }
    await _persist();
    return true;
  }

  Future<void> _persist() async {
    await _store.setJson(_key, {'classic': _classic, 'daily': _daily});
    notifyListeners();
  }
}
