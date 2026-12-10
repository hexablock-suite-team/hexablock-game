import 'dart:async';

import 'package:hexa/application/application.dart';

import 'auth_view_state.dart';

/// Listener callback invoked whenever [AuthViewModel.state] changes.
typedef AuthStateListener = void Function(AuthViewState state);

/// Flutter-free ViewModel holding the active [AuthSession], startup
/// restoration lifecycle, and cloud **Progress** sync status (`ADR-0003`,
/// `ADR-0012`, `UC-014 A2`, `UC-015`, `UC-016`).
final class AuthViewModel {
  final IUseCase<NoParams, RestoreAuthSessionOutput> _restoreAuthSessionUseCase;
  final IUseCase<NoParams, SyncProgressOutput>? _syncProgressUseCase;
  final IUseCase<LogoutInput, LogoutOutput>? _logoutUseCase;
  final IProfileProgressStore? _profileProgressStore;
  final Future<SyncProgressOutput?> Function()? _onSessionRestored;
  final Future<SyncProgressOutput?> Function()? _onSyncRequested;
  final List<AuthStateListener> _listeners = <AuthStateListener>[];
  AuthViewState _state = AuthViewState.initial();
  int _mutationEpoch = 0;
  int _pendingCountEpoch = 0;

  AuthViewModel({
    required this._restoreAuthSessionUseCase,
    this._syncProgressUseCase,
    this._logoutUseCase,
    this._profileProgressStore,
    this._onSessionRestored,
    this._onSyncRequested,
  });

  AuthViewState get state => _state;

  void addListener(AuthStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(AuthStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Restores any persisted [AuthSession] into [state] without overwriting
  /// explicit session changes applied while restoration was in flight (`UC-015`).
  Future<AuthViewState> restore() async {
    final epochAtStart = _mutationEpoch;
    _setState(_state.copyWith(isRestoring: true));
    final output = await _restoreAuthSessionUseCase(const NoParams());
    if (_mutationEpoch != epochAtStart) {
      _setState(_state.copyWith(isRestoring: false));
      return _state;
    }

    var pendingCount = 0;
    final restoredSession = output.session;
    if (restoredSession != null && _profileProgressStore != null) {
      try {
        final pending = await _profileProgressStore.getPendingSync(
          restoredSession.account.id,
        );
        pendingCount = pending.length;
      } on Object {
        pendingCount = 0;
      }
    }
    if (_mutationEpoch != epochAtStart) {
      _setState(_state.copyWith(isRestoring: false));
      return _state;
    }

    _setState(
      AuthViewState(
        session: restoredSession,
        isRestoring: false,
        restoreFailed: output.loadFailed,
        sessionExpired: output.sessionExpired,
        syncStatus: AuthSyncStatus.idle,
        isSyncReachable: false,
        pendingSyncCount: pendingCount,
        progressSyncRevision: _state.progressSyncRevision,
      ),
    );
    if (restoredSession != null && _onSessionRestored != null) {
      unawaited(_onSessionRestored());
    }
    return _state;
  }

  /// Sets [session] as the active authenticated session, switching the active
  /// **Profile** to `session.account.id` and refreshing pending sync count.
  void setAuthenticatedSession(AuthSession session) {
    _mutationEpoch += 1;
    _pendingCountEpoch += 1;
    _setState(
      AuthViewState(
        session: session,
        isRestoring: false,
        restoreFailed: false,
        sessionExpired: false,
        syncStatus: AuthSyncStatus.idle,
        isSyncReachable: false,
        pendingSyncCount: 0,
        progressSyncRevision: _state.progressSyncRevision,
      ),
    );
    unawaited(refreshPendingSyncCount());
  }

  /// Clears the active [AuthSession], returning the active **Profile** to
  /// Guest (`'guest'`).
  void clearSession({bool sessionExpired = false}) {
    _mutationEpoch += 1;
    _pendingCountEpoch += 1;
    _setState(
      AuthViewState(
        session: null,
        isRestoring: false,
        restoreFailed: false,
        sessionExpired: sessionExpired,
        syncStatus: AuthSyncStatus.idle,
        isSyncReachable: false,
        pendingSyncCount: 0,
        progressSyncRevision: _state.progressSyncRevision,
      ),
    );
  }

  /// Clears the [AuthViewState.sessionExpired] notification flag once handled.
  void acknowledgeSessionExpired() {
    if (!_state.sessionExpired) {
      return;
    }
    _setState(_state.copyWith(sessionExpired: false));
  }

  /// Reads the current number of `pending_sync` games for the signed-in
  /// **Account** so Settings accurately reflects unsynced local changes.
  Future<void> refreshPendingSyncCount() async {
    final store = _profileProgressStore;
    final session = _state.session;
    if (store == null || session == null) {
      return;
    }
    final epochAtStart = _pendingCountEpoch;
    try {
      final pending = await store.getPendingSync(session.account.id);
      if (_pendingCountEpoch != epochAtStart || !_state.isAuthenticated) {
        return;
      }
      _setState(_state.copyWith(pendingSyncCount: pending.length));
    } on Object {
      // Non-blocking best-effort indicator refresh.
    }
  }

  /// Runs cloud **Progress** synchronization for the active authenticated
  /// **Account** (`UC-016`), updating sync status, reachability, pending count,
  /// and `progressSyncRevision` when local records change.
  ///
  /// Returns `null` when playing as Guest, when already syncing, when no sync
  /// coordinator/use case is configured, or when the session expires
  /// (`UC-014 A2`).
  Future<SyncProgressOutput?> syncProgress() async {
    if (!_state.isAuthenticated || _state.isSyncing || _state.isSigningOut) {
      return null;
    }

    final onSyncRequested = _onSyncRequested;
    if (onSyncRequested != null) {
      return onSyncRequested();
    }

    final useCase = _syncProgressUseCase;
    if (useCase == null) {
      return null;
    }

    final epochAtStart = _mutationEpoch;
    final profileId = _state.activeProfileId;
    markSyncStarted(profileId);

    try {
      final output = await useCase(const NoParams());
      if (_mutationEpoch != epochAtStart) {
        return output;
      }
      recordSyncResult(output, profileId: profileId);
      return output;
    } on SessionExpiredException {
      if (_state.isAuthenticated || !_state.sessionExpired) {
        clearSession(sessionExpired: true);
      }
      return null;
    } on Object {
      if (_mutationEpoch == epochAtStart) {
        markSyncFailed(profileId);
      }
      return null;
    }
  }

  /// Marks an in-flight cloud sync pass for [profileId], ignoring stale
  /// callbacks if the active **Profile** has already changed.
  void markSyncStarted(String profileId) {
    if (!_state.isAuthenticated || _state.activeProfileId != profileId) {
      return;
    }
    _setState(_state.copyWith(syncStatus: AuthSyncStatus.syncing));
  }

  /// Signs out the active authenticated **Account** (`UC-014`, `AC-014-1`,
  /// `UC-014 A1`).
  ///
  /// When [force] is `false` and pending unsynced **Progress** exists, attempts
  /// a final cloud sync before clearing the local [AuthSession]. If offline
  /// sync fails with unsynced changes remaining, keeps the player signed in and
  /// returns [LogoutStatus.pendingUnsyncedConfirmationRequired] so the UI can
  /// present the confirmation dialog. Once confirmed ([force] `true`) or synced,
  /// always clears the local session and returns to Guest (`'guest'`) mode.
  ///
  /// Returns `null` only if a sign-out operation is already in flight.
  Future<LogoutOutput?> logout({bool force = false}) async {
    if (!_state.isAuthenticated) {
      return const LogoutOutput(status: LogoutStatus.signedOut);
    }
    if (_state.isSigningOut && !force) {
      return null;
    }

    final useCase = _logoutUseCase;
    if (useCase == null) {
      clearSession();
      return const LogoutOutput(status: LogoutStatus.signedOut);
    }

    final epochAtStart = _mutationEpoch;
    _setState(_state.copyWith(isSigningOut: true));

    try {
      final output = await useCase(LogoutInput(force: force));
      if (output.isSignedOut) {
        clearSession(sessionExpired: output.sessionExpired);
        return output;
      }

      if (_mutationEpoch == epochAtStart && _state.isAuthenticated) {
        _setState(
          _state.copyWith(
            isSigningOut: false,
            syncStatus: AuthSyncStatus.offline,
            isSyncReachable: false,
            pendingSyncCount: output.pendingGameCount,
          ),
        );
      }
      return output;
    } on Object {
      if (force || !_state.hasPendingSync) {
        clearSession();
        return const LogoutOutput(status: LogoutStatus.signedOut);
      }
      if (_mutationEpoch == epochAtStart && _state.isAuthenticated) {
        _setState(
          _state.copyWith(
            isSigningOut: false,
            syncStatus: AuthSyncStatus.offline,
            isSyncReachable: false,
          ),
        );
      }
      return LogoutOutput(
        status: LogoutStatus.pendingUnsyncedConfirmationRequired,
        pendingGameCount: _state.pendingSyncCount,
      );
    }
  }

  /// Applies a completed [SyncProgressOutput] to [state], bumping
  /// [AuthViewState.progressSyncRevision] whenever local **Progress** changed.
  ///
  /// When [profileId] is supplied, ignores stale completions from a different
  /// **Profile**.
  void recordSyncResult(SyncProgressOutput output, {String? profileId}) {
    if (!_state.isAuthenticated) {
      return;
    }
    if (profileId != null && _state.activeProfileId != profileId) {
      return;
    }
    _pendingCountEpoch += 1;
    final isSynced = output.status == SyncProgressStatus.synced;
    _setState(
      _state.copyWith(
        syncStatus: isSynced ? AuthSyncStatus.synced : AuthSyncStatus.offline,
        isSyncReachable: isSynced,
        pendingSyncCount: output.pendingGameCount,
        progressSyncRevision: output.didUpdateLocalProgress
            ? _state.progressSyncRevision + 1
            : _state.progressSyncRevision,
      ),
    );
  }

  /// Records an unexpected non-auth sync failure for [profileId] so the UI
  /// exits `syncing` cleanly back to `offline`.
  void markSyncFailed(String profileId) {
    if (!_state.isAuthenticated || _state.activeProfileId != profileId) {
      return;
    }
    _setState(
      _state.copyWith(
        syncStatus: AuthSyncStatus.offline,
        isSyncReachable: false,
      ),
    );
  }

  void _setState(AuthViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<AuthStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
