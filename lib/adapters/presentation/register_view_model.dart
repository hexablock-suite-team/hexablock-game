import 'package:hexa/application/application.dart';

import 'register_view_state.dart';

/// Listener callback invoked whenever [RegisterViewModel.state] changes.
typedef RegisterStateListener = void Function(RegisterViewState state);

/// Flutter-free ViewModel coordinating the Create Account form (`UC-012`,
/// `RF-002`, `ADR-0003`, `ADR-0012`).
final class RegisterViewModel {
  final IUseCase<RegisterInput, RegisterOutput> _registerUseCase;
  final void Function(AuthSession session) _onAuthenticated;
  final List<RegisterStateListener> _listeners = <RegisterStateListener>[];
  RegisterViewState _state = const RegisterViewState();

  RegisterViewModel({
    required this._registerUseCase,
    required this._onAuthenticated,
  });

  RegisterViewState get state => _state;

  void addListener(RegisterStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(RegisterStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Updates the username input and clears stale field/submission errors.
  void setUsername(String value) {
    _setState(
      _state.copyWith(
        username: value,
        clearUsernameError: true,
        clearFailureKind: true,
        status: _state.status == RegisterSubmissionStatus.failed
            ? RegisterSubmissionStatus.idle
            : _state.status,
      ),
    );
  }

  /// Updates the email input and clears stale field/submission errors.
  void setEmail(String value) {
    _setState(
      _state.copyWith(
        email: value,
        clearEmailError: true,
        clearFailureKind: true,
        status: _state.status == RegisterSubmissionStatus.failed
            ? RegisterSubmissionStatus.idle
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
        status: _state.status == RegisterSubmissionStatus.failed
            ? RegisterSubmissionStatus.idle
            : _state.status,
      ),
    );
  }

  /// Validates inputs locally (`UC-012 E1`) and submits registration to
  /// [RegisterUseCase].
  ///
  /// Returns `true` on successful account creation and session establishment,
  /// and `false` on validation, conflict (`UC-012 E2`), or connectivity
  /// (`UC-012 E3`) errors while preserving form values for editing.
  Future<bool> submit() async {
    if (_state.isSubmitting) {
      return false;
    }

    final usernameError = CredentialValidator.validateUsername(_state.username);
    final emailError = CredentialValidator.validateEmail(_state.email);
    final passwordError = CredentialValidator.validateRegisterPassword(
      _state.password,
    );
    if (usernameError != null || emailError != null || passwordError != null) {
      _setState(
        _state.copyWith(
          usernameError: usernameError,
          clearUsernameError: usernameError == null,
          emailError: emailError,
          clearEmailError: emailError == null,
          passwordError: passwordError,
          clearPasswordError: passwordError == null,
          status: RegisterSubmissionStatus.idle,
          clearFailureKind: true,
        ),
      );
      return false;
    }

    _setState(
      _state.copyWith(
        clearUsernameError: true,
        clearEmailError: true,
        clearPasswordError: true,
        clearFailureKind: true,
        status: RegisterSubmissionStatus.submitting,
      ),
    );

    try {
      final output = await _registerUseCase(
        RegisterInput(
          username: _state.username,
          email: _state.email,
          password: _state.password,
        ),
      );
      _onAuthenticated(output.session);
      _setState(
        _state.copyWith(
          password: '',
          status: RegisterSubmissionStatus.succeeded,
          authenticatedSession: output.session,
          migratedGameCount: output.migratedGameCount,
          clearFailureKind: true,
        ),
      );
      return true;
    } on DuplicateAccountException catch (error) {
      final failureKind = switch (error.field?.trim().toLowerCase()) {
        'email' => RegisterFailureKind.duplicateEmail,
        'username' => RegisterFailureKind.duplicateUsername,
        _ => RegisterFailureKind.duplicateAccount,
      };
      _setState(
        _state.copyWith(
          status: RegisterSubmissionStatus.failed,
          failureKind: failureKind,
        ),
      );
      return false;
    } on NetworkUnavailableException {
      _setState(
        _state.copyWith(
          status: RegisterSubmissionStatus.failed,
          failureKind: RegisterFailureKind.networkUnavailable,
        ),
      );
      return false;
    } on ApiValidationException {
      _setState(
        _state.copyWith(
          status: RegisterSubmissionStatus.failed,
          failureKind: RegisterFailureKind.validationError,
        ),
      );
      return false;
    } on Object {
      _setState(
        _state.copyWith(
          status: RegisterSubmissionStatus.failed,
          failureKind: RegisterFailureKind.unexpected,
        ),
      );
      return false;
    }
  }

  void _setState(RegisterViewState next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<RegisterStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
