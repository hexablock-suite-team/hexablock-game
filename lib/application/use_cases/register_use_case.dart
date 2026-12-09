import '../auth/auth_exceptions.dart';
import '../auth/auth_session.dart';
import '../auth/credential_validator.dart';
import '../auth/guest_progress_migrator.dart';
import '../ports/auth_api_client.dart';
import '../ports/auth_session_repository.dart';
import '../ports/profile_progress_store.dart';
import 'use_case.dart';

/// Input payload for [RegisterUseCase] (`UC-012`).
final class RegisterInput {
  final String username;
  final String email;
  final String password;

  const RegisterInput({
    required this.username,
    required this.email,
    required this.password,
  });

  /// Redacts [password] so credentials are never leaked in logs (`BR-012-2`,
  /// `RNF-09`).
  @override
  String toString() =>
      'RegisterInput(username: $username, email: $email, '
      'hasPassword: ${password.isNotEmpty})';
}

/// Output produced by [RegisterUseCase] (`UC-012`, `AC-012-1`).
final class RegisterOutput {
  final AuthSession session;
  final int migratedGameCount;

  const RegisterOutput({required this.session, this.migratedGameCount = 0});

  bool get migratedGuestProgress => migratedGameCount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegisterOutput &&
          other.session == session &&
          other.migratedGameCount == migratedGameCount;

  @override
  int get hashCode => Object.hash(session, migratedGameCount);

  @override
  String toString() =>
      'RegisterOutput(session: $session, migratedGameCount: $migratedGameCount)';
}

/// Generic application use case creating a new **Account**, persisting the
/// resulting [AuthSession], and migrating local Guest **Progress** (`UC-012`,
/// `RF-002`, `ADR-0012`).
///
/// - Validates non-empty username, valid email syntax, and password length >= 8
///   before calling [IAuthApiClient] (`UC-012 E1`).
/// - Persists the returned [AuthSession] automatically, merges any local
///   `'guest'` `Progress` monotonically into the new **Account**'s **Profile**
///   (flagged `pending_sync = true`), and immediately clears `'guest'` progress
///   so future **Account**s on the same device never inherit it (`AC-012-1`,
///   `BR-G3`, `BR-G5`).
/// - Never logs or stores plaintext passwords (`BR-012-2`, `RNF-09`).
final class RegisterUseCase implements IUseCase<RegisterInput, RegisterOutput> {
  final IAuthApiClient _authApiClient;
  final IAuthSessionRepository _authSessionRepository;
  final GuestProgressMigrator _guestProgressMigrator;

  RegisterUseCase({
    required this._authApiClient,
    required this._authSessionRepository,
    required IProfileProgressStore profileProgressStore,
  }) : _guestProgressMigrator = GuestProgressMigrator(
         profileProgressStore: profileProgressStore,
       );

  @override
  Future<RegisterOutput> call(RegisterInput input) async {
    final fieldErrors = <String, String>{};
    final usernameError = CredentialValidator.validateUsername(input.username);
    if (usernameError != null) {
      fieldErrors['username'] = usernameError.name;
    }
    final emailError = CredentialValidator.validateEmail(input.email);
    if (emailError != null) {
      fieldErrors['email'] = emailError.name;
    }
    final passwordError = CredentialValidator.validateRegisterPassword(
      input.password,
    );
    if (passwordError != null) {
      fieldErrors['password'] = passwordError.name;
    }
    if (fieldErrors.isNotEmpty) {
      throw ApiValidationException(
        message: 'Invalid registration details',
        fieldErrors: Map<String, String>.unmodifiable(fieldErrors),
      );
    }

    final session = await _authApiClient.register(
      username: input.username.trim(),
      email: input.email.trim(),
      password: input.password,
    );

    await _authSessionRepository.save(session);

    final migratedCount = await _guestProgressMigrator.migrateToAccount(
      session.account.id,
    );

    return RegisterOutput(session: session, migratedGameCount: migratedCount);
  }
}
