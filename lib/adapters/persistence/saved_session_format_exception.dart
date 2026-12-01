/// Typed exception thrown when a persisted `SavedSession` row or its
/// variant-specific `state_json` payload is malformed, missing required fields,
/// has an unsupported `schema_version`, or fails domain validation
/// (`UC-015 E1`, `ADR-0009`).
final class SavedSessionFormatException implements FormatException {
  @override
  final String message;

  @override
  final Object? source;

  @override
  final int? offset;

  const SavedSessionFormatException(this.message, [this.source, this.offset]);

  @override
  String toString() => 'SavedSessionFormatException: $message';
}
