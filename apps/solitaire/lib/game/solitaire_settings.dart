import 'package:game_core/game_core.dart';

import '../engine/card.dart';

/// Player preferences that belong to Solitaire only (draw mode).
class SolitaireSettings {
  SolitaireSettings(this._store);

  static const _drawModeKey = 'solitaire.drawMode';

  final KeyValueStore _store;

  DrawMode get drawMode =>
      DrawMode.tryParse(_store.getString(_drawModeKey)) ?? DrawMode.one;

  Future<void> setDrawMode(DrawMode mode) =>
      _store.setString(_drawModeKey, mode.name);
}
