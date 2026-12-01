import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  group('GameFeedback', () {
    late SettingsController settings;
    late RecordingHaptics haptics;
    late RecordingSoundPlayer sounds;
    late GameFeedback feedback;

    setUp(() {
      settings = SettingsController(MemoryStore());
      haptics = RecordingHaptics();
      sounds = RecordingSoundPlayer();
      feedback = GameFeedback(
        settings: settings,
        haptics: haptics,
        sounds: sounds,
      );
    });

    test('by default vibrates but stays silent', () {
      expect(settings.hapticsEnabled, isTrue);
      expect(settings.soundEnabled, isFalse);

      feedback.play(FeedbackEvent.place);
      feedback.play(FeedbackEvent.error);
      feedback.play(FeedbackEvent.complete);

      expect(haptics.played, [
        FeedbackEvent.place,
        FeedbackEvent.error,
        FeedbackEvent.complete,
      ]);
      expect(sounds.played, isEmpty);
    });

    test('plays the matching sound once sound is switched on', () async {
      await settings.setSoundEnabled(true);

      feedback.play(FeedbackEvent.place);
      feedback.play(FeedbackEvent.error);
      feedback.play(FeedbackEvent.complete);
      feedback.play(FeedbackEvent.select);

      expect(sounds.played, [
        GameSounds.place,
        GameSounds.error,
        GameSounds.complete,
      ], reason: 'selecting is silent');
      expect(haptics.played, hasLength(4));
    });

    test('each toggle works on its own', () async {
      await settings.setHapticsEnabled(false);
      feedback.play(FeedbackEvent.place);
      expect(haptics.played, isEmpty);
      expect(sounds.played, isEmpty);

      await settings.setSoundEnabled(true);
      feedback.play(FeedbackEvent.place);
      expect(haptics.played, isEmpty);
      expect(sounds.played, [GameSounds.place]);
    });

    test('a broken sound player never breaks the game', () async {
      await settings.setSoundEnabled(true);
      final broken = GameFeedback(
        settings: settings,
        haptics: haptics,
        sounds: _ThrowingSoundPlayer(),
      );
      broken.play(FeedbackEvent.complete);
      await Future<void>.delayed(Duration.zero);
      expect(haptics.played, [FeedbackEvent.complete]);
    });

    test('in-memory services record instead of vibrating', () {
      final services = GameServices.inMemory();
      expect(services.feedback.haptics, isA<RecordingHaptics>());
      expect(services.feedback.sounds, isA<RecordingSoundPlayer>());
      services.feedback.play(FeedbackEvent.place);
      expect((services.feedback.haptics as RecordingHaptics).played, [
        FeedbackEvent.place,
      ]);
    });
  });

  group('SystemHaptics', () {
    testWidgets('asks the platform for light taps', (tester) async {
      final calls = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            calls.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      const haptics = SystemHaptics();
      haptics.play(FeedbackEvent.select);
      haptics.play(FeedbackEvent.place);
      haptics.play(FeedbackEvent.error);
      haptics.play(FeedbackEvent.complete);
      await tester.pump();

      expect(calls, [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.mediumImpact',
      ]);
    });

    test('is harmless where vibration is unavailable', () async {
      // Nothing answers the platform call here, like a device that can't
      // vibrate.
      const SystemHaptics().play(FeedbackEvent.place);
      await Future<void>.delayed(Duration.zero);
    });
  });

  group('bundled sounds', () {
    test('every sound is a small, valid WAV file', () {
      for (final asset in GameSounds.all) {
        final file = File(asset.replaceFirst('packages/game_core/', ''));
        expect(file.existsSync(), isTrue, reason: '$asset is missing');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, lessThan(100 * 1024), reason: 'keep it small');

        final header = ByteData.sublistView(bytes, 0, 44);
        expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
        expect(header.getUint16(20, Endian.little), 1, reason: 'plain PCM');
        expect(header.getUint16(22, Endian.little), 1, reason: 'mono');
        expect(header.getUint16(34, Endian.little), 16, reason: '16-bit');
        expect(header.getUint32(40, Endian.little), bytes.length - 44);

        // Soft: never louder than about half of full volume, and it fades
        // to silence at the end so it can't click.
        final samples = ByteData.sublistView(bytes, 44);
        var peak = 0;
        for (var i = 0; i < samples.lengthInBytes; i += 2) {
          final value = samples.getInt16(i, Endian.little).abs();
          if (value > peak) peak = value;
        }
        expect(peak, greaterThan(1000), reason: 'not silent');
        expect(peak, lessThanOrEqualTo(32767 * 0.55));
        final last = samples.getInt16(samples.lengthInBytes - 2, Endian.little);
        expect(last.abs(), lessThan(200));
      }
    });

    test('every feedback sound is one of the bundled files', () {
      expect(GameSounds.all, containsAll(GameFeedback.defaultSounds.values));
    });
  });
}

class _ThrowingSoundPlayer implements SoundPlayer {
  @override
  Future<void> play(String asset, {double volume = 1}) async {
    throw StateError('no audio device');
  }

  @override
  Future<void> dispose() async {}
}
