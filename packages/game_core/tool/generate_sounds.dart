// Generates the soft sound effects in assets/sounds/.
//
// Run from packages/game_core:
//
//     dart run tool/generate_sounds.dart
//
// Every sound is a handful of sine tones with a gentle fade, written as a
// small 16-bit mono WAV file. Nothing is recorded or downloaded, so the
// sounds are free to ship. Change the numbers below and re-run to retune.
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
  });

  final double frequency;
  final double start;
  final double length;
  final double gain;
  final double attack;
  final double shimmer;

  double sampleAt(double time) {
    final t = time - start;
    if (t < 0 || t > length) return 0;
    final fadeIn = t < attack ? t / attack : 1.0;
    // Exponential decay that reaches silence exactly at the end.
    final fadeOut = math.exp(-5 * t / length) * (1 - t / length);
    final wave =
        math.sin(2 * math.pi * frequency * t) +
        shimmer * math.sin(2 * math.pi * frequency * 2 * t);
    return gain * fadeIn * fadeOut * wave;
  }
}

Uint8List render(List<Tone> tones, {double peak = 0.5}) {
  final seconds = tones.map((t) => t.start + t.length).reduce(math.max);
  final count = (seconds * sampleRate).ceil();
  final samples = Float64List(count);
  var loudest = 0.0;
  for (var i = 0; i < count; i++) {
    final time = i / sampleRate;
    var value = 0.0;
    for (final tone in tones) {
      value += tone.sampleAt(time);
    }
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
  };

  final folder = Directory('assets/sounds')..createSync(recursive: true);
  for (final entry in sounds.entries) {
    final file = File('${folder.path}/${entry.key}');
    file.writeAsBytesSync(entry.value);
    stdout.writeln('${file.path}  ${entry.value.length} bytes');
  }
}
