import 'session_state_codec.dart';

/// Pure-Dart registry mapping canonical `gameId` strings to their registered
/// [ISessionStateCodec] implementations (`ADR-0009`).
final class SessionStateCodecRegistry {
  final Map<String, ISessionStateCodec<Object?>> _codecs =
      <String, ISessionStateCodec<Object?>>{};

  /// Registers [codec] under `codec.gameId`.
  ///
  /// Throws [ArgumentError] if another codec is already registered for the
  /// same `gameId`.
  void register<TState>(ISessionStateCodec<TState> codec) {
    if (_codecs.containsKey(codec.gameId)) {
      throw ArgumentError.value(
        codec.gameId,
        'codec.gameId',
        'A session state codec is already registered for gameId '
            '"${codec.gameId}".',
      );
    }
    _codecs[codec.gameId] = codec;
  }

  /// Returns `true` when any codec is registered for [gameId].
  bool contains(String gameId) => _codecs.containsKey(gameId);

  /// Returns the registered codec for [gameId] if it matches [TState], or
  /// `null` if unregistered or type-incompatible.
  ISessionStateCodec<TState>? tryGet<TState>(String gameId) {
    final codec = _codecs[gameId];
    if (codec is ISessionStateCodec<TState>) {
      return codec;
    }
    return null;
  }

  /// Returns the registered codec for [gameId] matching [TState].
  ///
  /// Throws [StateError] if no codec is registered or its state type does not
  /// match [TState].
  ISessionStateCodec<TState> get<TState>(String gameId) {
    final codec = _codecs[gameId];
    if (codec == null) {
      throw StateError(
        'No session state codec registered for gameId "$gameId".',
      );
    }
    if (codec is! ISessionStateCodec<TState>) {
      throw StateError(
        'Session state codec for "$gameId" does not match requested '
        'state type $TState.',
      );
    }
    return codec;
  }

  /// Unmodifiable snapshot of all registered codecs.
  List<ISessionStateCodec<Object?>> get all =>
      List<ISessionStateCodec<Object?>>.unmodifiable(_codecs.values);
}
