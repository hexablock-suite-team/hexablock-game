import '../auth/auth_exceptions.dart';
import '../auth/auth_session.dart';
import '../auth/credential_validator.dart';
import '../auth/guest_progress_migrator.dart';
import '../ports/auth_api_client.dart';
import '../ports/auth_session_repository.dart';
import '../ports/profile_progress_store.dart';
import 'use_case.dart';

/// Input payload for [LoginUseCase] (`UC-013`).
final class LoginInput {
  final String identifier;
  final String password;

  const LoginInput({required this.identifier, required this.password});

  /// Redacts [password] so credentials are never leaked in logs (`RNF-09`).
  @override
  String toString() =>
      'LoginInput(identifier: $identifier, hasPassword: ${password.isNotEmpty})';
}

/// Output produced by [LoginUseCase] (`UC-013`, `UC-013 A1`).
final class LoginOutput {
  final AuthSession session;
  final bool alreadyAuthenticated;
  final int migratedGameCount;

  const LoginOutput({
    required this.session,
    this.alreadyAuthenticated = false,
    this.migratedGameCount = 0,
  });

  bool get migratedGuestProgress => migratedGameCount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LoginOutput &&
          other.session == session &&
          other.alreadyAuthenticated == alreadyAuthenticated &&
          other.migratedGameCount == migratedGameCount;

  @override
  int get hashCode =>
      Object.hash(session, alreadyAuthenticated, migratedGameCount);

  @override
  String toString() =>
      'LoginOutput(session: $session, '
      'alreadyAuthenticated: $alreadyAuthenticated, '
      'migratedGameCount: $migratedGameCount)';
}

/// Generic application use case authenticating an existing **Account**
/// (`UC-013`, `RF-003`, `ADR-0012`).
///
/// - If a non-expired [AuthSession] is already active, returns it immediately
///   without contacting the backend or creating a duplicate session
///   (`UC-013 A1`).
/// - Validates non-empty identifier and password before calling
///   [IAuthApiClient].
/// - Persists the authenticated [AuthSession], merges any local `'guest'`
///   `Progress` monotonically into the signed-in **Account**'s **Profile**
///   (flagged `pending_sync = true`), and immediately clears `'guest'` progress
///   so future **Account**s on the same device never inherit it (`BR-G3`,
///   `BR-G5`, `AC-013-3`).
final class LoginUseCase implements IUseCase<LoginInput, LoginOutput> {
  final IAuthApiClient _authApiClient;
  final IAuthSessionRepository _authSessionRepository;
  final GuestProgressMigrator _guestProgressMigrator;
  final DateTime Function() _nowUtc;

  LoginUseCase({
    required this._authApiClient,
    required this._authSessionRepository,
    required IProfileProgressStore profileProgressStore,
    DateTime Function()? nowUtc,
  }) : _guestProgressMigrator = GuestProgressMigrator(
         profileProgressStore: profileProgressStore,
       ),
       _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  @override
  Future<LoginOutput> call(LoginInput input) async {
    final existing = await _authSessionRepository.load();
    if (existing != null && !existing.isExpiredAt(_nowUtc())) {
      return LoginOutput(session: existing, alreadyAuthenticated: true);
    }

    final fieldErrors = <String, String>{};
    final identifierError = CredentialValidator.validateIdentifier(
      input.identifier,
    );
    if (identifierError != null) {
      fieldErrors['identifier'] = identifierError.name;
    }
    final passwordError = CredentialValidator.validateLoginPassword(
      input.password,
    );
    if (passwordError != null) {
      fieldErrors['password'] = passwordError.name;
    }
    if (fieldErrors.isNotEmpty) {
      throw ApiValidationException(
        message: 'Identifier and password are required',
        fieldErrors: Map<String, String>.unmodifiable(fieldErrors),
      );
    }

    final session = await _authApiClient.login(
      identifier: input.identifier.trim(),
      password: input.password,
    );

    await _authSessionRepository.save(session);

    final migratedCount = await _guestProgressMigrator.migrateToAccount(
      session.account.id,
    );

    return LoginOutput(session: session, migratedGameCount: migratedCount);
  }
}
