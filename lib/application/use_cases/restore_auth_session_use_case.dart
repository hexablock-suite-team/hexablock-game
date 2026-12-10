import '../auth/auth_session.dart';
import '../ports/auth_session_repository.dart';
import 'use_case.dart';

/// Result returned by [RestoreAuthSessionUseCase] on app startup (`UC-015`).
final class RestoreAuthSessionOutput {
  final AuthSession? session;
  final bool sessionExpired;
  final bool loadFailed;

  const RestoreAuthSessionOutput({
    required this.session,
    this.sessionExpired = false,
    this.loadFailed = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RestoreAuthSessionOutput &&
          other.session == session &&
          other.sessionExpired == sessionExpired &&
          other.loadFailed == loadFailed;

  @override
  int get hashCode => Object.hash(session, sessionExpired, loadFailed);

  @override
  String toString() =>
      'RestoreAuthSessionOutput(session: $session, '
      'sessionExpired: $sessionExpired, loadFailed: $loadFailed)';
}

/// Restores any persisted [AuthSession] on app startup (`UC-015`, `ADR-0012`).
///
/// Locally expired sessions are cleared and reported via
/// [RestoreAuthSessionOutput.sessionExpired]. Corrupt or unreadable storage
/// rows self-heal safely back to Guest mode without crashing startup.
final class RestoreAuthSessionUseCase
    implements IUseCase<NoParams, RestoreAuthSessionOutput> {
  final IAuthSessionRepository _authSessionRepository;
  final DateTime Function() _nowUtc;

  RestoreAuthSessionUseCase({
    required this._authSessionRepository,
    DateTime Function()? nowUtc,
  }) : _nowUtc = nowUtc ?? _defaultNowUtc;

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();

  @override
  Future<RestoreAuthSessionOutput> call([
    NoParams input = const NoParams(),
  ]) async {
    try {
      final persisted = await _authSessionRepository.load();
      if (persisted == null) {
        return const RestoreAuthSessionOutput(session: null);
      }
      if (persisted.isExpiredAt(_nowUtc())) {
        await _clearSafely();
        return const RestoreAuthSessionOutput(
          session: null,
          sessionExpired: true,
        );
      }
      return RestoreAuthSessionOutput(session: persisted);
    } catch (_) {
      await _clearSafely();
      return const RestoreAuthSessionOutput(session: null, loadFailed: true);
    }
  }

  Future<void> _clearSafely() async {
    try {
      await _authSessionRepository.clear();
    } catch (_) {
      // Never block startup on cleanup failure.
    }
  }
}
