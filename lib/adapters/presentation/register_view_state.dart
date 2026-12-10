import 'package:hexa/application/application.dart';

/// Submission lifecycle of [RegisterViewModel] (`UC-012`, `ADR-0003`).
enum RegisterSubmissionStatus { idle, submitting, succeeded, failed }

/// Typed UI-localizable failure categories surfaced by [RegisterViewModel]
/// (`UC-012 E1`, `UC-012 E2`, `UC-012 E3`, `BR-G2`).
enum RegisterFailureKind {
  duplicateEmail,
  duplicateUsername,
  duplicateAccount,
  networkUnavailable,
  validationError,
  unexpected,
}

/// Immutable Create Account screen state owned by [RegisterViewModel]
/// (`ADR-0003`, `UC-012`).
final class RegisterViewState {
  final String username;
  final String email;
  final String password;
  final UsernameValidationError? usernameError;
  final EmailValidationError? emailError;
  final PasswordValidationError? passwordError;
  final RegisterSubmissionStatus status;
  final RegisterFailureKind? failureKind;
  final AuthSession? authenticatedSession;
  final int migratedGameCount;

  const RegisterViewState({
    this.username = '',
    this.email = '',
    this.password = '',
    this.usernameError,
    this.emailError,
    this.passwordError,
    this.status = RegisterSubmissionStatus.idle,
    this.failureKind,
    this.authenticatedSession,
    this.migratedGameCount = 0,
  });

  bool get isSubmitting => status == RegisterSubmissionStatus.submitting;

  bool get hasSucceeded => status == RegisterSubmissionStatus.succeeded;

  RegisterViewState copyWith({
    String? username,
    String? email,
    String? password,
    UsernameValidationError? usernameError,
    bool clearUsernameError = false,
    EmailValidationError? emailError,
    bool clearEmailError = false,
    PasswordValidationError? passwordError,
    bool clearPasswordError = false,
    RegisterSubmissionStatus? status,
    RegisterFailureKind? failureKind,
    bool clearFailureKind = false,
    AuthSession? authenticatedSession,
    bool clearAuthenticatedSession = false,
    int? migratedGameCount,
  }) {
    return RegisterViewState(
      username: username ?? this.username,
      email: email ?? this.email,
      password: password ?? this.password,
      usernameError: clearUsernameError
          ? null
          : (usernameError ?? this.usernameError),
      emailError: clearEmailError ? null : (emailError ?? this.emailError),
      passwordError: clearPasswordError
          ? null
          : (passwordError ?? this.passwordError),
      status: status ?? this.status,
      failureKind: clearFailureKind ? null : (failureKind ?? this.failureKind),
      authenticatedSession: clearAuthenticatedSession
          ? null
          : (authenticatedSession ?? this.authenticatedSession),
      migratedGameCount: migratedGameCount ?? this.migratedGameCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegisterViewState &&
          other.username == username &&
          other.email == email &&
          other.password == password &&
          other.usernameError == usernameError &&
          other.emailError == emailError &&
          other.passwordError == passwordError &&
          other.status == status &&
          other.failureKind == failureKind &&
          other.authenticatedSession == authenticatedSession &&
          other.migratedGameCount == migratedGameCount;

  @override
  int get hashCode => Object.hash(
    username,
    email,
    password,
    usernameError,
    emailError,
    passwordError,
    status,
    failureKind,
    authenticatedSession,
    migratedGameCount,
  );

  /// Redacts [password] so credentials are never leaked in logs (`BR-012-2`,
  /// `RNF-09`).
  @override
  String toString() =>
      'RegisterViewState(username: $username, email: $email, '
      'hasPassword: ${password.isNotEmpty}, '
      'usernameError: $usernameError, emailError: $emailError, '
      'passwordError: $passwordError, status: $status, '
      'failureKind: $failureKind, migratedGameCount: $migratedGameCount)';
}
