import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../settings/settings_controller.dart';
import 'sound_player.dart';

/// The moments a game can give feedback for.
enum FeedbackEvent {
  /// Something was selected or toggled (a cell, a pencil mark, undo).
  select,

  /// A number or piece was placed.
  place,

  /// The move was a mistake.
  error,

  /// The puzzle was finished.
  complete,

  /// Something blew up (the one loud moment a game may have).
  explode,
}

/// Makes the phone vibrate. Behind an interface so tests can record calls.
abstract class HapticsDriver {
  void play(FeedbackEvent event);
}

/// Real vibration through Flutter's [HapticFeedback]. All of these are short,
/// light taps. Browsers and devices without a vibration motor ignore them.
class SystemHaptics implements HapticsDriver {
  const SystemHaptics();

  @override
  void play(FeedbackEvent event) {
    final Future<void> call = switch (event) {
      FeedbackEvent.select => HapticFeedback.selectionClick(),
      FeedbackEvent.place => HapticFeedback.lightImpact(),
      FeedbackEvent.error => HapticFeedback.mediumImpact(),
      FeedbackEvent.complete => HapticFeedback.mediumImpact(),
      FeedbackEvent.explode => HapticFeedback.heavyImpact(),
    };
    // A platform that can't vibrate must never break a move.
    unawaited(call.catchError((Object _) {}));
  }
}

/// Remembers the requested vibrations instead of playing them (for tests).
class RecordingHaptics implements HapticsDriver {
  final List<FeedbackEvent> played = [];

  @override
  void play(FeedbackEvent event) => played.add(event);
}

/// Light vibration and soft sounds for game moments, each behind its own
/// setting ([SettingsController.hapticsEnabled], default on, and
/// [SettingsController.soundEnabled], default off).
///
/// Games just call `feedback.play(FeedbackEvent.place)`.
class GameFeedback {
  GameFeedback({
    required this.settings,
    this.haptics = const SystemHaptics(),
    this.sounds = const SilentSoundPlayer(),
    this.soundAssets = defaultSounds,
    this.volume = 0.6,
  });

  /// Which bundled sound goes with which moment. Selecting is silent.
  static const Map<FeedbackEvent, String> defaultSounds = {
    FeedbackEvent.place: GameSounds.place,
    FeedbackEvent.error: GameSounds.error,
    FeedbackEvent.complete: GameSounds.complete,
    FeedbackEvent.explode: GameSounds.boom,
  };

  final SettingsController settings;
  final HapticsDriver haptics;
  final SoundPlayer sounds;
  final Map<FeedbackEvent, String> soundAssets;

  /// How loud sound effects are (0-1). Kept low on purpose.
  final double volume;

  void play(FeedbackEvent event) {
    if (settings.hapticsEnabled) haptics.play(event);
    if (settings.soundEnabled) {
      final asset = soundAssets[event];
      if (asset != null) {
        unawaited(
          sounds.play(asset, volume: volume).catchError((Object error) {
            debugPrint('[GameFeedback] sound failed: $error');
          }),
        );
      }
    }
  }
}
