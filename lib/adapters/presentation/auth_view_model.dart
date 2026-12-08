import 'package:hexa/application/application.dart';

import 'auth_view_state.dart';

/// Listener callback invoked whenever [AuthViewModel.state] changes.
typedef AuthStateListener = void Function(AuthViewState state);

/// Flutter-free ViewModel holding the active [AuthSession] and startup
/// restoration lifecycle (`ADR-0003`, `ADR-0012`, `UC-015`).
final class AuthViewModel {
  final IUseCase<NoParams, RestoreAuthSessionOutput> _restoreAuthSessionUseCase;
  final List<AuthStateListener> _listeners = <AuthStateListener>[];
  AuthViewState _state = AuthViewState.initial();
  int _mutationEpoch = 0;

  AuthViewModel({required this._restoreAuthSessionUseCase});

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
    _setState(
      AuthViewState(
        session: output.session,
        isRestoring: false,
        restoreFailed: output.loadFailed,
        sessionExpired: output.sessionExpired,
      ),
    );
    return _state;
  }

  /// Sets [session] as the active authenticated session, switching the active
  /// **Profile** to `session.account.id`.
  void setAuthenticatedSession(AuthSession session) {
    _mutationEpoch += 1;
    _setState(
      AuthViewState(
        session: session,
        isRestoring: false,
        restoreFailed: false,
        sessionExpired: false,
      ),
    );
  }

  /// Clears the active [AuthSession], returning the active **Profile** to
  /// Guest (`'guest'`).
  void clearSession({bool sessionExpired = false}) {
    _mutationEpoch += 1;
    _setState(
      AuthViewState(
        session: null,
        isRestoring: false,
        restoreFailed: false,
        sessionExpired: sessionExpired,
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

  void _setState(AuthViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<AuthStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
