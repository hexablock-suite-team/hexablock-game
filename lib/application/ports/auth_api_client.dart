import '../auth/auth_exceptions.dart';
import '../auth/auth_session.dart';

/// Outbound authentication API port (`UC-012`, `UC-013`, `RF-002`, `RF-003`,
/// `ADR-0012`).
///
/// Implemented in `lib/infrastructure/network/` behind `API_BASE_URL` with an
/// explicit offline/unconfigured fallback when no backend URL is provided.
abstract interface class IAuthApiClient {
  /// Authenticates an existing **Account** using either its email address or
  /// username ([identifier]) and [password] (`UC-013`, `RF-003`).
  ///
  /// Throws:
  /// - [InvalidCredentialsException] on HTTP `401` (`BR-013-3`, `AC-013-2`).
  /// - [ApiValidationException] on HTTP `400` / `422`.
  /// - [NetworkUnavailableException] when offline, unreachable, unconfigured,
  ///   or when the backend returns a transient server error (`UC-013 E2`,
  ///   `BR-G1`).
  Future<AuthSession> login({
    required String identifier,
    required String password,
  });
}
