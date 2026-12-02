import 'sound_event_mapper.dart';

/// Pure-Dart Registry mapping canonical `gameId` strings to variant
/// [ISoundEventMapper] implementations (`ADR-0010`).
final class SoundEventMapperRegistry {
  final Map<String, ISoundEventMapper> _mappers = <String, ISoundEventMapper>{};

  /// Registers [mapper] for [gameId].
  ///
  /// Throws [ArgumentError] if a mapper is already registered for [gameId].
  void register(String gameId, ISoundEventMapper mapper) {
    if (_mappers.containsKey(gameId)) {
      throw ArgumentError.value(
        gameId,
        'gameId',
        'A sound event mapper is already registered for gameId "$gameId".',
      );
    }
    _mappers[gameId] = mapper;
  }

  /// Returns the mapper registered for [gameId], or `null` if unregistered.
  ISoundEventMapper? tryGet(String gameId) => _mappers[gameId];

  /// Returns `true` when a mapper is registered for [gameId].
  bool contains(String gameId) => _mappers.containsKey(gameId);

  /// Unmodifiable snapshot of all registered mappers keyed by `gameId`.
  Map<String, ISoundEventMapper> get all =>
      Map<String, ISoundEventMapper>.unmodifiable(_mappers);
}
