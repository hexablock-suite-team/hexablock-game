import 'dart:async';

import '../auth/auth_exceptions.dart';
import '../ports/auth_session_repository.dart';
import '../ports/connectivity_monitor.dart';
import '../ports/profile_progress_store.dart';
import '../use_cases/sync_progress_use_case.dart';
import '../use_cases/use_case.dart';

/// Pure-Dart coordinator serializing and coalescing automatic and manual cloud
/// **Progress** sync triggers across the app lifecycle (`UC-012`, `UC-013`,
/// `UC-015`, `UC-016`, `AC-016-3`, `BR-G3`, `BR-016-3`, `ADR-0012`).
///
/// Concurrency guarantee:
/// - At most one sync pass executes at any instant (mutual exclusion), so
///   overlapping triggers never race on local rows or corrupt `pending_sync`
///   flags.
/// - Any number of overlapping triggers arriving while a pass is in flight are
///   coalesced into at most one follow-up pass once the active pass completes.
/// - Guest sessions (`AuthSession == null`) are skipped safely without
///   triggering [SessionExpiredException].
/// - Background triggers never rethrow unhandled errors; HTTP `401` /
///   [SessionExpiredException] still flows through the wrapped
///   [AuthenticatedUseCaseDecorator] so `AuthSession` is cleared, local
///   **Progress** is preserved, and the `UC-014 A2` prompt is surfaced.
final class SyncCoordinator {
  final IUseCase<NoParams, SyncProgressOutput> _syncProgressUseCase;
  final IAuthSessionRepository _authSessionRepository;
  final IProfileProgressStore _profileProgressStore;
  final void Function(String profileId)? _onSyncStarted;
  final void Function(String profileId, SyncProgressOutput output)?
  _onSyncCompleted;
  final void Function(String profileId)? _onSyncFailed;

  StreamSubscription<bool>? _connectivitySubscription;
  Completer<SyncProgressOutput?>? _activeCompleter;
  Completer<SyncProgressOutput?>? _queuedCompleter;
  bool _queuedOnlyIfPending = true;
  bool _disposed = false;

  SyncCoordinator({
    required this._syncProgressUseCase,
    required this._authSessionRepository,
    required this._profileProgressStore,
    IConnectivityMonitor? connectivityMonitor,
    this._onSyncStarted,
    this._onSyncCompleted,
    this._onSyncFailed,
  }) {
    if (connectivityMonitor != null) {
      _connectivitySubscription = connectivityMonitor.onConnectivityChanged
          .listen(_handleConnectivityChanged);
    }
  }

  /// Whether a sync pass is currently running.
  bool get isSyncing => _activeCompleter != null;

  /// Triggers an immediate non-blocking sync after **Account** registration
  /// (`UC-012`, `AC-012-1`).
  Future<SyncProgressOutput?> onRegistered() =>
      _scheduleSync(onlyIfPending: false);

  /// Triggers an immediate non-blocking sync after **Account** sign-in
  /// (`UC-013`, `AC-013-1`).
  Future<SyncProgressOutput?> onLoggedIn() =>
      _scheduleSync(onlyIfPending: false);

  /// Triggers a non-blocking sync after restoring a persisted [AuthSession] on
  /// app startup (`UC-015`, `UC-015 E1`, `AC-015-2`).
  Future<SyncProgressOutput?> onSessionRestored() =>
      _scheduleSync(onlyIfPending: false);

  /// Triggers a non-blocking sync after local **Progress** is persisted on
  /// game completion (`UC-004`) or abandon with a new record (`UC-009`).
  Future<SyncProgressOutput?> onGameResultRecorded() =>
      _scheduleSync(onlyIfPending: false);

  /// Triggers a background retry when the app returns to the foreground
  /// (`AppLifecycleState.resumed`) and `pending_sync` entries exist
  /// (`UC-016 E1`, `AC-016-3`).
  Future<SyncProgressOutput?> onAppResumed() =>
      _scheduleSync(onlyIfPending: true);

  /// Triggers a background retry when connectivity is regained and
  /// `pending_sync` entries exist (`UC-016 E1`, `AC-016-3`).
  Future<SyncProgressOutput?> onConnectivityRegained() =>
      _scheduleSync(onlyIfPending: true);

  /// Triggers an explicit manual sync from Settings (`UC-016`), serialized
  /// safely with any active background pass.
  Future<SyncProgressOutput?> syncNow() => _scheduleSync(onlyIfPending: false);

  /// Cancels connectivity listeners and prevents future follow-up passes.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    final queued = _queuedCompleter;
    _queuedCompleter = null;
    _queuedOnlyIfPending = true;
    if (queued != null && !queued.isCompleted) {
      queued.complete(null);
    }
  }

  void _handleConnectivityChanged(bool isOnline) {
    if (!isOnline || _disposed) {
      return;
    }
    unawaited(onConnectivityRegained());
  }

  Future<SyncProgressOutput?> _scheduleSync({required bool onlyIfPending}) {
    if (_disposed) {
      return Future<SyncProgressOutput?>.value(null);
    }

    if (_activeCompleter != null) {
      if (_queuedCompleter == null) {
        _queuedCompleter = Completer<SyncProgressOutput?>();
        _queuedOnlyIfPending = onlyIfPending;
      } else if (!onlyIfPending) {
        _queuedOnlyIfPending = false;
      }
      return _queuedCompleter!.future;
    }

    final completer = Completer<SyncProgressOutput?>();
    _activeCompleter = completer;
    unawaited(_runLoop(completer, onlyIfPending: onlyIfPending));
    return completer.future;
  }

  Future<void> _runLoop(
    Completer<SyncProgressOutput?> initialCompleter, {
    required bool onlyIfPending,
  }) async {
    var currentCompleter = initialCompleter;
    var currentOnlyIfPending = onlyIfPending;

    while (true) {
      var sessionExpired = false;
      SyncProgressOutput? result;
      try {
        result = await _executeSinglePass(onlyIfPending: currentOnlyIfPending);
      } on SessionExpiredException {
        sessionExpired = true;
        result = null;
      } on Object {
        result = null;
      }

      if (!currentCompleter.isCompleted) {
        currentCompleter.complete(result);
      }

      final nextCompleter = _queuedCompleter;
      final nextOnlyIfPending = _queuedOnlyIfPending;
      _queuedCompleter = null;
      _queuedOnlyIfPending = true;

      if (nextCompleter == null) {
        _activeCompleter = null;
        return;
      }

      if (_disposed || sessionExpired) {
        _activeCompleter = null;
        if (!nextCompleter.isCompleted) {
          nextCompleter.complete(null);
        }
        return;
      }

      _activeCompleter = nextCompleter;
      currentCompleter = nextCompleter;
      currentOnlyIfPending = nextOnlyIfPending;
    }
  }

  Future<SyncProgressOutput?> _executeSinglePass({
    required bool onlyIfPending,
  }) async {
    if (_disposed) {
      return null;
    }

    final session = await _authSessionRepository.load();
    if (session == null || _disposed) {
      return null;
    }

    final profileId = session.account.id;
    if (onlyIfPending) {
      final pending = await _profileProgressStore.getPendingSync(profileId);
      if (pending.isEmpty || _disposed) {
        return null;
      }
    }

    _onSyncStarted?.call(profileId);
    try {
      final output = await _syncProgressUseCase(const NoParams());
      if (!_disposed) {
        _onSyncCompleted?.call(profileId, output);
      }
      return output;
    } on SessionExpiredException {
      rethrow;
    } on Object {
      if (!_disposed) {
        _onSyncFailed?.call(profileId);
      }
      return null;
    }
  }
}
