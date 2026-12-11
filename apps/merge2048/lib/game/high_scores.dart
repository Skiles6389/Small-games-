import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../engine/board_size.dart';

/// Best scores for Gem Merge, saved next to the shared stats.
class HighScores extends ChangeNotifier {
  HighScores(this._store, {required String gameId})
      : _key = '$gameId.bestScores',
        _classic = (_read(_store, '$gameId.bestScores')['classic'] as int?) ?? 0,
        _large = (_read(_store, '$gameId.bestScores')['large'] as int?) ?? 0;

  static Map<String, dynamic> _read(KeyValueStore store, String key) =>
      store.getJson(key) ?? const {};

  final KeyValueStore _store;
  final String _key;

  int _classic;
  int _large;

  int get classic => _classic;
  int get large => _large;

  int bestFor(BoardSize size) =>
      size == BoardSize.large ? _large : _classic;

  /// Records [score] and returns true if it is a new best for that board.
  Future<bool> record(int score, BoardSize size) async {
    if (size == BoardSize.large) {
      if (score <= _large) return false;
      _large = score;
    } else {
      if (score <= _classic) return false;
      _classic = score;
    }
    await _persist();
    return true;
  }

  Future<void> _persist() async {
    await _store.setJson(_key, {'classic': _classic, 'large': _large});
    notifyListeners();
  }
}
