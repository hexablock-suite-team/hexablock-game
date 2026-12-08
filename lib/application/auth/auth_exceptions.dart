/// Base type for typed authentication and cloud synchronization failures
/// (`UC-012`–`UC-016`, `ADR-0012`).
sealed class AuthSyncException implements Exception {
  final String message;

  const AuthSyncException([this.message = '']);

  @override
  String toString() => message.isEmpty
      ? '$runtimeType'
      : '$runtimeType($message)';
}

/// Raised when credentials fail authentication without revealing whether the
/// identifier exists (`UC-013 E1`, `BR-013-3`, `AC-013-2`).
final class InvalidCredentialsException extends AuthSyncException {
  const InvalidCredentialsException([super.message = 'Invalid credentials']);
}

/// Raised when registration conflicts with an existing email or username
/// (`UC-012 E2`, HTTP `409`).
final class DuplicateAccountException extends AuthSyncException {
  final String? field;

  const DuplicateAccountException({
    this.field,
    String message = 'Account already exists',
  }) : super(message);
}

/// Raised when an authenticated request is rejected due to a missing or expired
/// **AuthSession** (`UC-014 A2`, `UC-016 E2`, HTTP `401`).
final class SessionExpiredException extends AuthSyncException {
  const SessionExpiredException([super.message = 'Session expired']);
}

/// Raised when the device is offline, the server is unreachable, or no backend
/// URL is configured (`UC-012 E3`, `UC-013 E2`, `UC-016 E1`, `BR-G1`).
final class NetworkUnavailableException extends AuthSyncException {
  const NetworkUnavailableException([
    super.message = 'Network or backend unavailable',
  ]);
}

/// Raised when the backend rejects a request payload as invalid (HTTP `400`,
/// e.g. missing or unknown `gameId` per `AC-016-2`).
final class ApiValidationException extends AuthSyncException {
  final Map<String, String> fieldErrors;

  const ApiValidationException({
    String message = 'Validation failed',
    this.fieldErrors = const <String, String>{},
  }) : super(message);
}
