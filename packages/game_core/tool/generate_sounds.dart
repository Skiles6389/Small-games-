// Generates the soft sound effects in assets/sounds/, and the rain that
// plays behind a game in lib/ambience/.
//
// Run from packages/game_core:
//
//     dart run tool/generate_sounds.dart
//
// Every sound effect is a handful of sine tones with a gentle fade (the
// boom adds some filtered noise), written as a small 16-bit mono WAV file.
// The rain is filtered noise and nothing else. Nothing is recorded or
// downloaded, so the sounds are free to ship. Change the numbers below and
// re-run to retune. Running it again gives the same files.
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

/// Soft rain heard from indoors: a steady wash (the rain itself, dulled by
/// the window), a low murmur under it (the roof), a little air on top, and
/// a patter of single drops on the glass and the sill.
///
/// The sound fades in over its first [fade] seconds and out over its last.
/// The game plays it again and again, starting each copy [fade] seconds
/// before the last one ends, and the two fades add up to a steady level:
/// rain with no seam and no end (see `AmbienceSound` in
/// lib/src/feedback/ambience.dart, which has to agree on both numbers).
class Rain {
  const Rain({
    this.length = 12,
    this.fade = 2,
    this.level = 0.07,
    this.dropsPerSecond = 70,
  });

  final double length;
  final double fade;

  /// How loud the steady part is (the root mean square, 1 = full scale).
  /// Quiet on purpose.
  final double level;
  final double dropsPerSecond;

  Float64List samples() {
    final count = (length * sampleRate).round();
    final out = Float64List(count);
    var state = 0x5DEECE6;
    double next() {
      state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
      return state / 0x7FFFFFFF;
    }

    double noise() => next() * 2 - 1;
    // How far a simple low-pass filter moves towards its input for each
    // sample, for a filter that lets through what is below [hertz].
    double pole(double hertz) =>
        1 - math.exp(-2 * math.pi * hertz / sampleRate);

    final washLow = pole(1700);
    final washHigh = pole(280);
    final airLow = pole(5200);
    final airHigh = pole(2400);
    final murmur = pole(140);
    final murmurHigh = pole(45);
    var w1 = 0.0, w2 = 0.0, wh = 0.0;
    var a1 = 0.0, ah = 0.0;
    var m1 = 0.0, m2 = 0.0, mh = 0.0;

    // Drops: each one rings one of these for a few thousandths of a
    // second, like a tap on glass. (Pitch in hertz, how long it rings in
    // seconds.)
    const voices = [
      (820.0, 0.009),
      (1350.0, 0.007),
      (2100.0, 0.005),
      (3100.0, 0.004),
    ];
    final turn = [
      for (final v in voices)
        2 *
            math.exp(-1 / (v.$2 * sampleRate)) *
            math.cos(2 * math.pi * v.$1 / sampleRate),
    ];
    final decay = [for (final v in voices) math.exp(-2 / (v.$2 * sampleRate))];
    final ring1 = List.filled(voices.length, 0.0);
    final ring2 = List.filled(voices.length, 0.0);
    final dropChance = dropsPerSecond / sampleRate;

    for (var i = 0; i < count; i++) {
      final t = i / sampleRate;
      final white = noise();

      // The wash: everything between about 280 and 1700 hertz, falling
      // away gently above.
      w1 += washLow * (white - w1);
      w2 += washLow * (w1 - w2);
      wh += washHigh * (w2 - wh);
      final wash = w2 - wh;

      final air0 = noise();
      a1 += airLow * (air0 - a1);
      ah += airHigh * (a1 - ah);
      final air = a1 - ah;

      // The murmur: low, but not so low that only headphones play it.
      m1 += murmur * (noise() - m1);
      m2 += murmur * (m1 - m2);
      mh += murmurHigh * (m2 - mh);

      var hit = 0.0;
      var voice = 0;
      if (next() < dropChance) {
        // Most drops are faint; a few are not.
        final size = next();
        hit = size * size * size;
        voice = (next() * voices.length).floor().clamp(0, voices.length - 1);
      }
      var patter = 0.0;
      for (var v = 0; v < voices.length; v++) {
        final ring =
            turn[v] * ring1[v] - decay[v] * ring2[v] + (v == voice ? hit : 0);
        ring2[v] = ring1[v];
        ring1[v] = ring;
        patter += ring;
      }

      // The rain comes and goes a little, slowly.
      final swell =
          1 +
          0.10 * math.sin(2 * math.pi * t / 7.3) +
          0.06 * math.sin(2 * math.pi * t / 3.1 + 1);
      out[i] = swell * (wash + 0.22 * air + 1.5 * (m2 - mh)) + 0.11 * patter;
    }

    // Set the level from the steady middle, then fade both ends. The two
    // fades are a quarter turn of a sine and of a cosine: overlapped, the
    // loudness of the two copies adds up to that of one.
    final edge = (fade * sampleRate).round();
    var sum = 0.0;
    for (var i = edge; i < count - edge; i++) {
      sum += out[i] * out[i];
    }
    final scale = level / math.sqrt(sum / (count - 2 * edge));
    for (var i = 0; i < count; i++) {
      var gain = scale;
      if (i < edge) {
        gain *= math.sin(math.pi / 2 * i / edge);
      } else if (i >= count - edge) {
        gain *= math.cos(math.pi / 2 * (i - (count - edge)) / edge);
      }
      // A soft ceiling, so that a big drop never clicks.
      out[i] = 0.4 * _tanh(out[i] * gain / 0.4);
    }
    return out;
  }

  static double _tanh(double x) {
    final e = math.exp(2 * x);
    return (e - 1) / (e + 1);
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
  return wav(samples, scale: loudest == 0 ? 0.0 : peak / loudest);
}

/// [samples] (1 = full scale, each multiplied by [scale]) as a 16-bit mono
/// WAV file.
Uint8List wav(Float64List samples, {double scale = 1}) {
  final count = samples.length;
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

  // Under lib/ and not under assets/: a game that wants the rain names the
  // file in its own pubspec.yaml, and games that do not are not made to
  // carry it.
  final rain = File('lib/ambience/rain.wav')..createSync(recursive: true);
  rain.writeAsBytesSync(wav(const Rain().samples()));
  stdout.writeln('${rain.path}  ${rain.lengthSync()} bytes');
}
