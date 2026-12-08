import 'package:game_core/game_core.dart';
import 'package:sudoku/app.dart';

/// Memory-only services set up the way lib/main.dart sets up the real
/// ones: Sudoku's own list of themes (the rainy one first) and its rain
/// sound. Nothing is played; the sound's player only keeps a record.
GameServices sudokuServices({KeyValueStore? store}) => GameServices.inMemory(
  gameId: 'sudoku',
  store: store,
  themes: sudokuThemes,
  ambienceSound: sudokuAmbience,
);
