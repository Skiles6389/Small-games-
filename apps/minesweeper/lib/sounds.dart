import 'package:game_core/game_core.dart';

/// This game's sounds: the shared ones, except that a win ("Waters
/// cleared") is the ship sounding her horn instead of the chime.
const minefieldSounds = {
  FeedbackEvent.place: GameSounds.place,
  FeedbackEvent.error: GameSounds.error,
  FeedbackEvent.complete: GameSounds.horn,
  FeedbackEvent.explode: GameSounds.boom,
};
