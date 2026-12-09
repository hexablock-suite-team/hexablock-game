import '../auth/auth_session.dart';

/// Persistence port for the device's single active [AuthSession] (`UC-012`–`UC-015`,
/// `ADR-0012`).
///
/// Backed by SQLite v3 (`auth_session`) on mobile/desktop and volatile memory
/// on Flutter Web, keeping encrypted platform storage a single-class swap later.
abstract interface class IAuthSessionRepository {
  /// Returns the currently persisted [AuthSession], or `null` when signed out.
  Future<AuthSession?> load();

  /// Persists [session] as the device's sole active [AuthSession].
  Future<void> save(AuthSession session);

  /// Removes any persisted [AuthSession], returning the device to Guest mode.
  Future<void> clear();
}
