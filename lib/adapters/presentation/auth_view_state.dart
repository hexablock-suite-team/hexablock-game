import 'package:hexa/application/application.dart';

/// Cloud synchronization lifecycle state tracked by [AuthViewModel]
/// (`UC-016`, `ADR-0003`, `ADR-0012`).
enum AuthSyncStatus {
  /// No synchronization has completed in the current session (or Guest mode).
  idle,

  /// A cloud synchronization attempt is currently in progress.
  syncing,

  /// The last synchronization succeeded and the backend is reachable.
  synced,

  /// The last synchronization failed offline or the backend is unconfigured
  /// (`UC-016 E1`).
  offline,
}

/// Immutable app-wide authentication and cloud-sync state exposed by
/// [AuthViewModel] (`ADR-0003`, `ADR-0012`, `UC-015`, `UC-016`).
final class AuthViewState {
  final AuthSession? session;
  final bool isRestoring;
  final bool restoreFailed;
  final bool sessionExpired;
  final AuthSyncStatus syncStatus;
  final bool isSyncReachable;
  final int pendingSyncCount;
  final int progressSyncRevision;
  final bool isSigningOut;

  const AuthViewState({
    this.session,
    this.isRestoring = false,
    this.restoreFailed = false,
    this.sessionExpired = false,
    this.syncStatus = AuthSyncStatus.idle,
    this.isSyncReachable = false,
    this.pendingSyncCount = 0,
    this.progressSyncRevision = 0,
    this.isSigningOut = false,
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

  /// Whether Home's connectivity pill should show **Online** (authenticated
  /// and synced/reachable; Offline when Guest, unconfigured, or last sync
  /// failed offline).
  bool get isOnline => isAuthenticated && isSyncReachable;

  /// Whether a synchronization call is currently running.
  bool get isSyncing => syncStatus == AuthSyncStatus.syncing;

  /// Whether the signed-in **Account** currently has pending unsynced local
  /// **Progress** (`UC-014 A1`, `UC-016 E1`).
  bool get hasPendingSync => isAuthenticated && pendingSyncCount > 0;

  AuthViewState copyWith({
    AuthSession? session,
    bool clearSession = false,
    bool? isRestoring,
    bool? restoreFailed,
    bool? sessionExpired,
    AuthSyncStatus? syncStatus,
    bool? isSyncReachable,
    int? pendingSyncCount,
    int? progressSyncRevision,
    bool? isSigningOut,
  }) {
    return AuthViewState(
      session: clearSession ? null : (session ?? this.session),
      isRestoring: isRestoring ?? this.isRestoring,
      restoreFailed: restoreFailed ?? this.restoreFailed,
      sessionExpired: sessionExpired ?? this.sessionExpired,
      syncStatus: syncStatus ?? this.syncStatus,
      isSyncReachable: isSyncReachable ?? this.isSyncReachable,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      progressSyncRevision: progressSyncRevision ?? this.progressSyncRevision,
      isSigningOut: isSigningOut ?? this.isSigningOut,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthViewState &&
          other.session == session &&
          other.isRestoring == isRestoring &&
          other.restoreFailed == restoreFailed &&
          other.sessionExpired == sessionExpired &&
          other.syncStatus == syncStatus &&
          other.isSyncReachable == isSyncReachable &&
          other.pendingSyncCount == pendingSyncCount &&
          other.progressSyncRevision == progressSyncRevision &&
          other.isSigningOut == isSigningOut;

  @override
  int get hashCode => Object.hash(
    session,
    isRestoring,
    restoreFailed,
    sessionExpired,
    syncStatus,
    isSyncReachable,
    pendingSyncCount,
    progressSyncRevision,
    isSigningOut,
  );

  @override
  String toString() =>
      'AuthViewState(activeProfileId: $activeProfileId, '
      'isRestoring: $isRestoring, restoreFailed: $restoreFailed, '
      'sessionExpired: $sessionExpired, syncStatus: $syncStatus, '
      'isOnline: $isOnline, pendingSyncCount: $pendingSyncCount, '
      'progressSyncRevision: $progressSyncRevision, '
      'isSigningOut: $isSigningOut)';
}
