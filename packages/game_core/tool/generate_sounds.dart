// Generates the soft sound effects in assets/sounds/.
//
// Run from packages/game_core:
//
//     dart run tool/generate_sounds.dart
//
// Every sound is a handful of sine tones with a gentle fade (the boom adds
// some filtered noise), written as a small 16-bit mono WAV file. Nothing is
// recorded or downloaded, so the sounds are free to ship. Change the numbers
// below and re-run to retune. Running it again gives the same files.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const sampleRate = 22050;

/// One bell-like tone: a sine wave (plus a quiet octave above it for
/// warmth) that starts quickly and fades out smoothly.
class Tone {
  const Tone(
    this.frequency, {
    required this.start,
    required this.length,
    this.gain = 1,
    this.attack = 0.006,
    this.shimmer = 0.18,
    this.held = false,
  });

  final double frequency;
  final double start;
  final double length;
  final double gain;
  final double attack;
  final double shimmer;

  /// False rings out like a bell. True holds the note (like a horn) and
  /// lets it go near the end.
  final bool held;

  double sampleAt(double time) {
    final t = time - start;
    if (t < 0 || t > length) return 0;
    final fadeIn = t < attack ? t / attack : 1.0;
    // Exponential decay that reaches silence exactly at the end.
    final fadeOut = held
        ? 1 - math.pow(t / length, 4).toDouble()
        : math.exp(-5 * t / length) * (1 - t / length);
    final wave =
        math.sin(2 * math.pi * frequency * t) +
        shimmer * math.sin(2 * math.pi * frequency * 2 * t);
    return gain * fadeIn * fadeOut * wave;
  }
}

/// A distant explosion: a thump that drops in pitch, under a burst of
/// low-passed noise that rolls away. Kept soft and dull on purpose.
class Rumble {
  const Rumble({
    required this.length,
    this.startFrequency = 110,
    this.endFrequency = 38,
    this.noise = 0.9,
  });

  final double length;
  final double startFrequency;
  final double endFrequency;
  final double noise;

  Float64List samples() {
    final count = (length * sampleRate).ceil();
    final out = Float64List(count);
    // A tiny fixed-seed generator, so the file is the same on every run.
    var state = 0x2F6E2B1;
    double nextNoise() {
      state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
      return state / 0x3FFFFFFF - 1;
    }

    var phase = 0.0;
    var low = 0.0;
    for (var i = 0; i < count; i++) {
      final t = i / sampleRate;
      final life = t / length;
      final fadeIn = t < 0.004 ? t / 0.004 : 1.0;
      final thumpFade = math.exp(-4.5 * life) * (1 - life);
      final noiseFade = math.exp(-3 * life) * (1 - life);
      final frequency =
          endFrequency + (startFrequency - endFrequency) * math.exp(-9 * life);
      phase += 2 * math.pi * frequency / sampleRate;
      // The filter closes as the sound rolls away, so it gets duller.
      final openness = 0.008 + 0.07 * math.exp(-5 * life);
      low += openness * (nextNoise() - low);
      out[i] =
          fadeIn * (thumpFade * math.sin(phase) + noise * noiseFade * low * 4);
    }
    return out;
  }
}

Uint8List render(List<Tone> tones, {double peak = 0.5, Rumble? rumble}) {
  final extra = rumble?.samples();
  final seconds = [
    ...tones.map((t) => t.start + t.length),
    if (rumble != null) rumble.length,
  ].reduce(math.max);
  final count = (seconds * sampleRate).ceil();
  final samples = Float64List(count);
  var loudest = 0.0;
  for (var i = 0; i < count; i++) {
    final time = i / sampleRate;
    var value = 0.0;
    for (final tone in tones) {
      value += tone.sampleAt(time);
    }
    if (extra != null && i < extra.length) value += extra[i];
    samples[i] = value;
    loudest = math.max(loudest, value.abs());
  }

  final data = ByteData(44 + count * 2);
  void ascii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      data.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + count * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little); // size of the format block
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little); // bytes per second
  data.setUint16(32, 2, Endian.little); // bytes per sample
  data.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  data.setUint32(40, count * 2, Endian.little);
  final scale = loudest == 0 ? 0.0 : peak / loudest;
  for (var i = 0; i < count; i++) {
    final value = (samples[i] * scale * 32767).round().clamp(-32768, 32767);
    data.setInt16(44 + i * 2, value, Endian.little);
  }
  return data.buffer.asUint8List();
}

void main() {
  final sounds = <String, Uint8List>{
    // A soft, short tick.
    'place.wav': render(const [Tone(784, start: 0, length: 0.11)], peak: 0.35),
    // Two low notes stepping down: "not quite".
    'error.wav': render(const [
      Tone(277.18, start: 0, length: 0.16, shimmer: 0.08),
      Tone(207.65, start: 0.11, length: 0.22, shimmer: 0.08),
    ], peak: 0.45),
    // A slow rising chord (C, E, G, C) that rings out.
    'complete.wav': render(const [
      Tone(523.25, start: 0, length: 0.9),
      Tone(659.25, start: 0.13, length: 0.9),
      Tone(783.99, start: 0.26, length: 0.9),
      Tone(1046.5, start: 0.39, length: 1.1, gain: 0.9),
    ], peak: 0.5),
    // A ship's horn across the water: a short blast, then a long one. Two
    // low notes a fifth apart, with slow starts so it never barks.
    'horn.wav': render(const [
      Tone(
        155.56,
        start: 0,
        length: 0.38,
        attack: 0.05,
        shimmer: 0.4,
        held: true,
      ),
      Tone(
        233.08,
        start: 0,
        length: 0.38,
        attack: 0.05,
        shimmer: 0.25,
        gain: 0.7,
        held: true,
      ),
      Tone(
        155.56,
        start: 0.5,
        length: 1.2,
        attack: 0.07,
        shimmer: 0.4,
        held: true,
      ),
      Tone(
        233.08,
        start: 0.5,
        length: 1.2,
        attack: 0.07,
        shimmer: 0.25,
        gain: 0.7,
        held: true,
      ),
    ], peak: 0.45),
    // A far-off explosion.
    'boom.wav': render(const [], peak: 0.5, rumble: const Rumble(length: 1.4)),
  };

  final folder = Directory('assets/sounds')..createSync(recursive: true);
  for (final entry in sounds.entries) {
    final file = File('${folder.path}/${entry.key}');
    file.writeAsBytesSync(entry.value);
    stdout.writeln('${file.path}  ${entry.value.length} bytes');
  }
}
