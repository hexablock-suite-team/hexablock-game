import 'rejection.dart';

/// Result of validating a [Move] against the current [GameState].
final class ValidationResult {
  final bool ok;
  final Rejection? reason;

  const ValidationResult.valid() : ok = true, reason = null;

  const ValidationResult.rejected(Rejection this.reason) : ok = false;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ValidationResult && other.ok == ok && other.reason == reason;

  @override
  int get hashCode => Object.hash(ok, reason);

  @override
  String toString() => ok ? 'ValidationResult.valid()' : 'ValidationResult.rejected($reason)';
}
