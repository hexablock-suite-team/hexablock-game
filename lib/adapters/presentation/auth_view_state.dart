import 'package:hexa/application/application.dart';

/// Immutable app-wide authentication state exposed by [AuthViewModel]
/// (`ADR-0003`, `ADR-0012`, `UC-015`).
final class AuthViewState {
  final AuthSession? session;
  final bool isRestoring;
  final bool restoreFailed;
  final bool sessionExpired;

  const AuthViewState({
    this.session,
    this.isRestoring = false,
    this.restoreFailed = false,
    this.sessionExpired = false,
  });

  factory AuthViewState.initial() => const AuthViewState(isRestoring: true);

  /// Active signed-in [Account], or `null` when playing as Guest.
  Account? get account => session?.account;

  /// Whether an authenticated [AuthSession] is currently active.
  bool get isAuthenticated => session != null;

  /// Active local **Profile** scope (`account.id` when signed in, `'guest'`
  /// otherwise) (`BR-G5`, `ADR-0012`).
  String get activeProfileId => session?.account.id ?? ProfileIds.guest;

  /// Active signed-in username, or `null` when playing as Guest.
  String? get activeUsername => session?.account.username;

  AuthViewState copyWith({
    AuthSession? session,
    bool clearSession = false,
    bool? isRestoring,
    bool? restoreFailed,
    bool? sessionExpired,
  }) {
    return AuthViewState(
      session: clearSession ? null : (session ?? this.session),
      isRestoring: isRestoring ?? this.isRestoring,
      restoreFailed: restoreFailed ?? this.restoreFailed,
      sessionExpired: sessionExpired ?? this.sessionExpired,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthViewState &&
          other.session == session &&
          other.isRestoring == isRestoring &&
          other.restoreFailed == restoreFailed &&
          other.sessionExpired == sessionExpired;

  @override
  int get hashCode =>
      Object.hash(session, isRestoring, restoreFailed, sessionExpired);

  @override
  String toString() =>
      'AuthViewState(activeProfileId: $activeProfileId, '
      'isRestoring: $isRestoring, restoreFailed: $restoreFailed, '
      'sessionExpired: $sessionExpired)';
}
