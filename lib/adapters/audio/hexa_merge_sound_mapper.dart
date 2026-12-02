import 'package:hexa/application/audio/sound_cue.dart';
import 'package:hexa/application/audio/sound_event_mapper.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge_events.dart';

import 'hexa_merge_sound_cues.dart';

/// Pure-Dart [ISoundEventMapper] for Hexa Merge (`hexa_merge`) turn event
/// batches (`ADR-0010`).
///
/// Maps one or more [TileMerged] events in a turn to a single coalesced
/// [HexaMergeSoundCues.tileMerge] (suppressing [HexaMergeSoundCues.tileSlide]),
/// maps [TilesSlid] without merges to [HexaMergeSoundCues.tileSlide], and leaves
/// [TileSpawned] silent.
final class HexaMergeSoundMapper implements ISoundEventMapper {
  const HexaMergeSoundMapper();

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    if (events.isEmpty) {
      return const <SoundCue>[];
    }

    var hasSlide = false;
    for (final event in events) {
      if (event is TileMerged) {
        return const <SoundCue>[HexaMergeSoundCues.tileMerge];
      }
      if (event is TilesSlid) {
        hasSlide = true;
      }
    }

    if (hasSlide) {
      return const <SoundCue>[HexaMergeSoundCues.tileSlide];
    }
    return const <SoundCue>[];
  }
}
