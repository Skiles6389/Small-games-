import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../settings/settings_controller.dart';
import 'asset_url_stub.dart' if (dart.library.js_interop) 'asset_url_web.dart';
import 'sound_player.dart';

/// A sound that plays quietly, on and on, behind a game (rain, say).
///
/// The file fades in at its start and out at its end, each over
/// [overlap]. Played again and again with each copy starting [overlap]
/// before the last one ends, the fades add up to a steady sound with no
/// seam, however exactly the phone keeps time. (A plain loop of one file
/// hiccups on iPhones each time it starts over.)
@immutable
class AmbienceSound {
  const AmbienceSound({
    required this.asset,
    required this.title,
    required this.subtitle,
    required this.length,
    required this.overlap,
    this.volume = 0.35,
  });

  /// Soft rain, heard from indoors. Made by `tool/generate_sounds.dart`.
  static const rain = AmbienceSound(
    asset: GameSounds.rain,
    title: 'Rain sound',
    subtitle: 'Soft rain in the background',
    length: Duration(seconds: 12),
    overlap: Duration(seconds: 2),
  );

  /// The bundled sound file (a full asset key, see [GameSounds]).
  final String asset;

  /// What its switch in Settings is called, and the line under it.
  final String title;
  final String subtitle;

  /// How long the file is, and how long each of its fades.
  final Duration length;
  final Duration overlap;

  /// How loud it plays (0-1). Kept low on purpose: it is a background.
  final double volume;

  /// How long after one copy starts the next one does.
  Duration get period => length - overlap;
}

/// Plays an [AmbienceSound]. Behind an interface so tests and platforms
/// without audio can swap it out.
abstract class AmbiencePlayer {
  /// Starts [sound]. False if it could not be started (a browser that
  /// wants the player to touch the page first, a phone without audio).
  Future<bool> start(AmbienceSound sound);

  Future<void> stop();

  Future<void> dispose();
}

/// Plays nothing.
class SilentAmbiencePlayer implements AmbiencePlayer {
  const SilentAmbiencePlayer();

  @override
  Future<bool> start(AmbienceSound sound) async => false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

/// Remembers what it was asked instead of playing (for tests).
class RecordingAmbiencePlayer implements AmbiencePlayer {
  /// "start" with the sound's asset name, and "stop", in the order they
  /// were asked for.
  final List<String> log = [];

  /// Whether a sound is playing now.
  bool playing = false;

  /// Set to false to act like a browser that refuses to play before the
  /// player has touched the page.
  bool allowed = true;

  @override
  Future<bool> start(AmbienceSound sound) async {
    log.add('start ${sound.asset}');
    playing = allowed;
    return allowed;
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    playing = false;
  }

  @override
  Future<void> dispose() async {
    playing = false;
  }
}

/// Real audio through the `audioplayers` plugin: two players that take
/// turns, each starting the file a little before the other one's copy
/// ends (see [AmbienceSound]).
///
/// It plays the way the sound effects do: under the player's own music,
/// never instead of it, and not at all when an iPhone is switched to
/// silent. Any audio failure is swallowed: a missing sound must never
/// interrupt a game.
class AudioplayersAmbiencePlayer implements AmbiencePlayer {
  final AudioCache _cache = AudioCache(prefix: '');
  final List<AudioPlayer> _players = [];
  AmbienceSound? _loaded;
  Timer? _next;
  int _turn = 0;

  /// How long the first copy may take to start. A browser that wants the
  /// player to touch the page first does not say no: it never answers.
  static const _patience = Duration(seconds: 3);

  @override
  Future<bool> start(AmbienceSound sound) async {
    try {
      // Every time, not once: a video ad may have changed how the phone
      // plays this app's sound.
      await configureGameAudio(again: true);
      _next?.cancel();
      if (_loaded != sound) {
        await _release();
        final Source source = kIsWeb
            ? UrlSource(bundledAssetUrl(sound.asset))
            : AssetSource(sound.asset);
        for (var i = 0; i < 2; i++) {
          final player = AudioPlayer()..audioCache = _cache;
          _players.add(player);
          await player.setReleaseMode(ReleaseMode.stop);
          await player.setVolume(sound.volume);
          await player.setSource(source);
        }
        _loaded = sound;
      }
      _turn = 0;
      await _players[_turn].resume().timeout(_patience);
      _schedule(sound);
      return true;
    } on Object catch (error) {
      debugPrint('[AudioplayersAmbiencePlayer] could not start: $error');
      _next?.cancel();
      return false;
    }
  }

  void _schedule(AmbienceSound sound) {
    _next = Timer(sound.period, () {
      _turn = 1 - _turn;
      // The player whose turn it is finished its last copy a moment ago
      // (or is about to) and starts again from the top.
      unawaited(
        _players[_turn].resume().catchError((Object error) {
          debugPrint('[AudioplayersAmbiencePlayer] could not go on: $error');
        }),
      );
      _schedule(sound);
    });
  }

  @override
  Future<void> stop() async {
    _next?.cancel();
    _next = null;
    for (final player in _players) {
      try {
        await player.stop();
      } on Object catch (error) {
        debugPrint('[AudioplayersAmbiencePlayer] stop failed: $error');
      }
    }
  }

  Future<void> _release() async {
    final players = _players.toList();
    _players.clear();
    _loaded = null;
    for (final player in players) {
      try {
        await player.dispose();
      } on Object catch (error) {
        debugPrint('[AudioplayersAmbiencePlayer] dispose failed: $error');
      }
    }
  }

  @override
  Future<void> dispose() async {
    _next?.cancel();
    _next = null;
    await _release();
  }
}

/// Decides when a game's background sound plays, and keeps it to that.
///
/// It plays when all of these hold: the game has one, its switch in
/// Settings is on ([SettingsController.ambienceEnabled], on unless the
/// player turns it off), the app is in front, and nothing has asked for
/// quiet (a video ad, which has its own sound).
class Ambience {
  Ambience({
    required this.settings,
    this.sound,
    this.player = const SilentAmbiencePlayer(),
  });

  final SettingsController settings;

  /// The game's background sound, or null if it has none.
  final AmbienceSound? sound;
  final AmbiencePlayer player;

  bool _open = false;
  bool _inFront = true;
  int _quiet = 0;

  /// What the player has been told to do last, and whether it did.
  bool _started = false;
  bool _working = false;

  bool get _wanted =>
      _open &&
      sound != null &&
      settings.ambienceEnabled &&
      _inFront &&
      _quiet == 0;

  /// True while the sound is (as far as anyone can tell) playing.
  bool get isPlaying => _started;

  /// Call when the game is on screen. Nothing plays before this.
  void open() {
    if (_open) return;
    _open = true;
    settings.addListener(_sync);
    _sync();
  }

  /// Call when the game goes away for good.
  Future<void> close() async {
    if (!_open) return;
    _open = false;
    settings.removeListener(_sync);
    _sync();
  }

  /// Call when the app comes to the front or leaves it. A game left in
  /// the background must not go on raining in the player's pocket.
  void setInFront(bool inFront) {
    if (_inFront == inFront) return;
    _inFront = inFront;
    _sync();
  }

  /// Keeps the sound off for as long as [work] takes (a video ad).
  Future<T> quietWhile<T>(Future<T> Function() work) async {
    _quiet++;
    _sync();
    try {
      return await work();
    } finally {
      _quiet--;
      _sync();
    }
  }

  /// Call when the player touches the screen. A browser refuses to play
  /// anything before that, so a sound that could not start tries again.
  void nudge() {
    if (_wanted && !_started) _sync();
  }

  /// Brings the player in line with [_wanted]. One change at a time: if
  /// what is wanted changes while the player is busy, it is looked at
  /// again when the player is done.
  void _sync() {
    if (_working) return;
    final sound = this.sound;
    if (sound == null || _wanted == _started) return;
    _working = true;
    unawaited(_apply(sound));
  }

  Future<void> _apply(AmbienceSound sound) async {
    var refused = false;
    try {
      while (_wanted != _started && !refused) {
        if (_wanted) {
          _started = await player.start(sound);
          // Refused (a browser before the first touch): wait for a nudge
          // instead of asking over and over.
          refused = !_started;
        } else {
          await player.stop();
          _started = false;
        }
      }
    } on Object catch (error) {
      debugPrint('[Ambience] $error');
    } finally {
      _working = false;
    }
  }
}
