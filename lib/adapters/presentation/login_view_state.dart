import 'package:hexa/application/application.dart';

/// Submission lifecycle of [LoginViewModel] (`UC-013`, `ADR-0003`).
enum LoginSubmissionStatus {
  idle,
  submitting,
  succeeded,
  alreadyAuthenticated,
  failed,
}

/// Typed UI-localizable failure categories surfaced by [LoginViewModel]
/// (`UC-013 E1`, `UC-013 E2`, `BR-013-3`, `BR-G2`).
enum LoginFailureKind {
  invalidCredentials,
  networkUnavailable,
  validationError,
  unexpected,
}

/// Immutable Sign In screen state owned by [LoginViewModel] (`ADR-0003`,
/// `UC-013`).
final class LoginViewState {
  final String identifier;
  final String password;
  final IdentifierValidationError? identifierError;
  final PasswordValidationError? passwordError;
  final LoginSubmissionStatus status;
  final LoginFailureKind? failureKind;
  final AuthSession? authenticatedSession;

  const LoginViewState({
    this.identifier = '',
    this.password = '',
    this.identifierError,
    this.passwordError,
    this.status = LoginSubmissionStatus.idle,
    this.failureKind,
    this.authenticatedSession,
  });

  bool get isSubmitting => status == LoginSubmissionStatus.submitting;

  bool get hasSucceeded =>
      status == LoginSubmissionStatus.succeeded ||
      status == LoginSubmissionStatus.alreadyAuthenticated;

  LoginViewState copyWith({
    String? identifier,
    String? password,
    IdentifierValidationError? identifierError,
    bool clearIdentifierError = false,
    PasswordValidationError? passwordError,
    bool clearPasswordError = false,
    LoginSubmissionStatus? status,
    LoginFailureKind? failureKind,
    bool clearFailureKind = false,
    AuthSession? authenticatedSession,
    bool clearAuthenticatedSession = false,
  }) {
    return LoginViewState(
      identifier: identifier ?? this.identifier,
      password: password ?? this.password,
      identifierError: clearIdentifierError
          ? null
          : (identifierError ?? this.identifierError),
      passwordError: clearPasswordError
          ? null
          : (passwordError ?? this.passwordError),
      status: status ?? this.status,
      failureKind: clearFailureKind ? null : (failureKind ?? this.failureKind),
      authenticatedSession: clearAuthenticatedSession
          ? null
          : (authenticatedSession ?? this.authenticatedSession),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LoginViewState &&
          other.identifier == identifier &&
          other.password == password &&
          other.identifierError == identifierError &&
          other.passwordError == passwordError &&
          other.status == status &&
          other.failureKind == failureKind &&
          other.authenticatedSession == authenticatedSession;

  @override
  int get hashCode => Object.hash(
    identifier,
    password,
    identifierError,
    passwordError,
    status,
    failureKind,
    authenticatedSession,
  );

  /// Redacts [password] so credentials are never leaked in logs (`RNF-09`).
  @override
  String toString() =>
      'LoginViewState(identifier: $identifier, '
      'hasPassword: ${password.isNotEmpty}, '
      'identifierError: $identifierError, '
      'passwordError: $passwordError, '
      'status: $status, failureKind: $failureKind)';
}
