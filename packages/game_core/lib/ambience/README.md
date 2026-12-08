# Background sounds

Sounds that play quietly, on and on, behind a game. They live under `lib/`
and not under `assets/` so that only the games that want one carry it: a
game names the file in its own `pubspec.yaml` (see `GameSounds.rain`).

| File | What it is | Where it comes from | License |
| --- | --- | --- | --- |
| `rain.wav` | Soft rain heard from indoors. 12 seconds, mono, 22,050 Hz, 16-bit, about half a megabyte | Made by this repository's own script, `tool/generate_sounds.dart` (the `Rain` class): filtered random noise and nothing else | Nothing to license. It is not a recording, and no part of it was taken from anywhere: no sample, no sound library, no download. It belongs to this project, like the script that makes it |

To change the rain, edit the numbers in `Rain` and run, from
`packages/game_core`:

```bash
dart run tool/generate_sounds.dart
```

Running it again without changes gives the same file, byte for byte.

## How it loops

The file fades in over its first two seconds and out over its last two.
The game starts a second copy two seconds before the first one ends, and
so on: the fades of the two copies add up to a steady level, so there is
no seam to hear and no gap, whatever the phone. `AmbienceSound.rain` (in
`lib/src/feedback/ambience.dart`) holds the two numbers, 12 seconds and 2
seconds, and has to agree with `Rain`; a test checks the file against
them.

If a recording is ever used instead, write here where it came from and
under which license, and keep a copy of the license text beside it.
