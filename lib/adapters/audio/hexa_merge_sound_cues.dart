import 'package:hexa/application/audio/sound_cue.dart';

/// Hexa Merge (`hexa_merge`) variant-specific [SoundCue] constants (`ADR-0010`).
abstract final class HexaMergeSoundCues {
  static const SoundCue tileSlide = SoundCue('hexa_merge.tile_slide');
  static const SoundCue tileMerge = SoundCue('hexa_merge.tile_merge');
}
