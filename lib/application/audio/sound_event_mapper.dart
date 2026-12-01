import 'package:hexa/domain/domain.dart';

import 'sound_cue.dart';

/// Pure-Dart Strategy port mapping a synchronous turn's coalesced domain events
/// into logical [SoundCue]s (`ADR-0010`, `RNF-01`).
///
/// New game variants implement this interface in `lib/adapters/audio/` and
/// register it in [SoundEventMapperRegistry] without modifying `GameEngine`,
/// `SoundCue`, or `AudioGameObserver`.
abstract interface class ISoundEventMapper {
  /// Maps a turn's [events] into the ordered list of [SoundCue]s to play.
  List<SoundCue> map(List<IDomainEvent> events);
}
