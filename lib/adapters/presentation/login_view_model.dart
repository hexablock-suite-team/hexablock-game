import 'package:hexa/application/application.dart';

import 'login_view_state.dart';

/// Listener callback invoked whenever [LoginViewModel.state] changes.
typedef LoginStateListener = void Function(LoginViewState state);

/// Flutter-free ViewModel coordinating the Sign In form (`UC-013`, `ADR-0003`,
/// `ADR-0012`).
final class LoginViewModel {
  final IUseCase<LoginInput, LoginOutput> _loginUseCase;
  final void Function(AuthSession session) _onAuthenticated;
  final bool Function()? _hasActiveSession;
  final List<LoginStateListener> _listeners = <LoginStateListener>[];
  LoginViewState _state = const LoginViewState();

  LoginViewModel({
    required this._loginUseCase,
    required this._onAuthenticated,
    this._hasActiveSession,
  });

  LoginViewState get state => _state;

  void addListener(LoginStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(LoginStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Updates the email/username input and clears stale field/submission errors.
  void setIdentifier(String value) {
    _setState(
      _state.copyWith(
        identifier: value,
        clearIdentifierError: true,
        clearFailureKind: true,
        status: _state.status == LoginSubmissionStatus.failed
            ? LoginSubmissionStatus.idle
            : _state.status,
      ),
    );
  }

  /// Updates the password input and clears stale field/submission errors.
  void setPassword(String value) {
    _setState(
      _state.copyWith(
        password: value,
        clearPasswordError: true,
        clearFailureKind: true,
        status: _state.status == LoginSubmissionStatus.failed
            ? LoginSubmissionStatus.idle
            : _state.status,
      ),
    );
  }

  /// Checks whether an active **AuthSession** already exists so the UI can
  /// redirect/return cleanly without creating a duplicate session (`UC-013 A1`).
  bool checkAlreadyAuthenticated() {
    if (_hasActiveSession?.call() != true) {
      return false;
    }
    _setState(
      _state.copyWith(
        status: LoginSubmissionStatus.alreadyAuthenticated,
        clearFailureKind: true,
      ),
    );
    return true;
  }

  /// Validates inputs and submits credentials to [LoginUseCase].
  ///
  /// Returns `true` when authentication succeeds (or an active session already
  /// existed), and `false` on validation or backend errors.
  Future<bool> submit() async {
    if (_state.isSubmitting) {
      return false;
    }
    if (checkAlreadyAuthenticated()) {
      return true;
    }

    final identifierError = CredentialValidator.validateIdentifier(
      _state.identifier,
    );
    final passwordError = CredentialValidator.validateLoginPassword(
      _state.password,
    );
    if (identifierError != null || passwordError != null) {
      _setState(
        _state.copyWith(
          identifierError: identifierError,
          clearIdentifierError: identifierError == null,
          passwordError: passwordError,
          clearPasswordError: passwordError == null,
          status: LoginSubmissionStatus.idle,
          clearFailureKind: true,
        ),
      );
      return false;
    }

    _setState(
      _state.copyWith(
        clearIdentifierError: true,
        clearPasswordError: true,
        clearFailureKind: true,
        status: LoginSubmissionStatus.submitting,
      ),
    );

    try {
      final output = await _loginUseCase(
        LoginInput(identifier: _state.identifier, password: _state.password),
      );
      _onAuthenticated(output.session);
      _setState(
        _state.copyWith(
          password: '',
          status: output.alreadyAuthenticated
              ? LoginSubmissionStatus.alreadyAuthenticated
              : LoginSubmissionStatus.succeeded,
          authenticatedSession: output.session,
          clearFailureKind: true,
        ),
      );
      return true;
    } on InvalidCredentialsException {
      _setState(
        _state.copyWith(
          status: LoginSubmissionStatus.failed,
          failureKind: LoginFailureKind.invalidCredentials,
        ),
      );
      return false;
    } on NetworkUnavailableException {
      _setState(
        _state.copyWith(
          status: LoginSubmissionStatus.failed,
          failureKind: LoginFailureKind.networkUnavailable,
        ),
      );
      return false;
    } on ApiValidationException {
      _setState(
        _state.copyWith(
          status: LoginSubmissionStatus.failed,
          failureKind: LoginFailureKind.validationError,
        ),
      );
      return false;
    } on Object {
      _setState(
        _state.copyWith(
          status: LoginSubmissionStatus.failed,
          failureKind: LoginFailureKind.unexpected,
        ),
      );
      return false;
    }
  }

  void _setState(LoginViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<LoginStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
