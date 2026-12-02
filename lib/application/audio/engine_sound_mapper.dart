import 'package:hexa/domain/domain.dart';

import 'sound_cue.dart';
import 'sound_event_mapper.dart';

/// Default [ISoundEventMapper] for variant-agnostic engine lifecycle events
/// (`ADR-0010`).
///
/// Maps [MoveUndone], [MoveRedone], [Victory], and [GameOver] to their core
/// [SoundCue]s, while leaving [MovePlayed] silent so each variant's registered
/// mapper owns move-specific SFX without duplication.
final class EngineSoundMapper implements ISoundEventMapper {
  const EngineSoundMapper();

  @override
  List<SoundCue> map(List<IDomainEvent> events) {
    if (events.isEmpty) {
      return const <SoundCue>[];
    }
    final cues = <SoundCue>[];
    for (final event in events) {
      switch (event) {
        case MoveUndone():
          cues.add(SoundCue.undo);
        case MoveRedone():
          cues.add(SoundCue.redo);
        case Victory():
          cues.add(SoundCue.victory);
        case GameOver():
          cues.add(SoundCue.gameOver);
        default:
          break;
      }
    }
    return cues;
  }
}
