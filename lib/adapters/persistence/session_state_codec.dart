import 'saved_session_format_exception.dart';

/// Variant-specific codec contract keyed by canonical `gameId` that translates
/// between an immutable domain `GameState` and a JSON-compatible map
/// (`ADR-0009`).
///
/// New game variants implement this contract and register it in
/// `SessionStateCodecRegistry` without editing core persistence repositories
/// (Open/Closed Principle).
abstract class ISessionStateCodec<TState> {
  const ISessionStateCodec();

  /// Canonical `gameId` handled by this codec (e.g. `'hexa_lines'`).
  String get gameId;

  /// Encodes [state] into a JSON-compatible map.
  Map<String, Object?> encode(TState state);

  /// Decodes a JSON-compatible map back into a validated [TState].
  ///
  /// Throws [SavedSessionFormatException] when [json] is malformed or violates
  /// domain invariants.
  TState decode(Map<String, Object?> json);

  /// Encodes [state] after checking runtime type compatibility with [TState].
  Map<String, Object?> encodeState(Object? state) {
    if (state is! TState) {
      throw SavedSessionFormatException(
        'Session codec for "$gameId" expected $TState '
        'but received ${state.runtimeType}.',
      );
    }
    return encode(state);
  }
}
