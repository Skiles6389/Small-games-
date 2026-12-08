import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';

/// Player settings, saved automatically.
///
/// Settings shared by every game have their own getters below. A game can
/// add its own switches with [getBool]/[setBool] (or [getInt]/[setInt] and
/// [getString]/[setString] for "pick one of a few" choices) and its own key
/// names.
class SettingsController extends ChangeNotifier {
  /// [storageKey] is where the settings are saved. The default is the one
  /// name the first game used; see `GameServices.ownSettings`.
  SettingsController(this._store, {String storageKey = sharedStorageKey})
    : _key = storageKey {
    final data = _store.getJson(_key) ?? const {};
    for (final entry in data.entries) {
      final value = entry.value;
      if (value is bool || value is int || value is String) {
        _values[entry.key] = value as Object;
      }
    }
  }

  static const sharedStorageKey = 'settings';

  final String _key;

  static const hapticsKey = 'haptics';
  static const soundKey = 'sound';
  static const ambienceKey = 'ambience';
  static const largerTextKey = 'largerText';
  static const reduceMotionKey = 'reduceMotion';
  static const mistakeLimitKey = 'mistakeLimit';
  static const tutorialSeenKey = 'tutorialSeen';
  static const themeKey = 'theme';

  final KeyValueStore _store;
  final Map<String, Object> _values = {};

  bool getBool(String key, {required bool defaultValue}) {
    final value = _values[key];
    return value is bool ? value : defaultValue;
  }

  Future<void> setBool(String key, bool value) => _set(key, value);

  int getInt(String key, {required int defaultValue}) {
    final value = _values[key];
    return value is int ? value : defaultValue;
  }

  Future<void> setInt(String key, int value) => _set(key, value);

  String getString(String key, {required String defaultValue}) {
    final value = _values[key];
    return value is String ? value : defaultValue;
  }

  Future<void> setString(String key, String value) => _set(key, value);

  Future<void> _set(String key, Object value) async {
    if (_values[key] == value) return;
    _values[key] = value;
    notifyListeners();
    await _store.setJson(_key, Map<String, dynamic>.from(_values));
  }

  /// Light vibration on taps, mistakes and wins.
  bool get hapticsEnabled => getBool(hapticsKey, defaultValue: true);
  Future<void> setHapticsEnabled(bool value) => setBool(hapticsKey, value);

  /// Soft sound effects. Off until the player asks for them.
  bool get soundEnabled => getBool(soundKey, defaultValue: false);
  Future<void> setSoundEnabled(bool value) => setBool(soundKey, value);

  /// The game's quiet background sound (rain), for games that have one.
  /// On until the player switches it off.
  bool get ambienceEnabled => getBool(ambienceKey, defaultValue: true);
  Future<void> setAmbienceEnabled(bool value) => setBool(ambienceKey, value);

  /// Accessibility: makes text (and puzzle digits) bigger.
  bool get largerText => getBool(largerTextKey, defaultValue: false);
  Future<void> setLargerText(bool value) => setBool(largerTextKey, value);

  /// Accessibility: tones animations down (no shaking or flashing, still
  /// water). The app shell applies it together with the phone's own
  /// "reduce motion" setting, so widgets only need to ask
  /// `MediaQuery.disableAnimationsOf(context)`.
  bool get reduceMotion => getBool(reduceMotionKey, defaultValue: false);
  Future<void> setReduceMotion(bool value) => setBool(reduceMotionKey, value);

  /// The mistake limit for players who have never changed it.
  static const defaultMistakeLimit = 3;

  /// How many mistakes end a game. 0 means no limit (the player switched
  /// it off).
  int get mistakeLimit =>
      getInt(mistakeLimitKey, defaultValue: defaultMistakeLimit);
  Future<void> setMistakeLimit(int value) => setInt(mistakeLimitKey, value);

  /// True once the player has been through the "How to play" cards.
  bool get tutorialSeen => getBool(tutorialSeenKey, defaultValue: false);
  Future<void> setTutorialSeen(bool value) => setBool(tutorialSeenKey, value);

  /// The id of the color theme the player picked (see `CalmThemes`), or
  /// null if they never picked one. `GameServices.theme` is the theme to
  /// show: it knows the game's own look and what is unlocked.
  String? get themeId {
    final value = _values[themeKey];
    return value is String ? value : null;
  }

  Future<void> setThemeId(String value) => setString(themeKey, value);
}
