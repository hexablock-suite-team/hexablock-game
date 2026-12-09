import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 12, 8, 12, 0, 0);

  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-123',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );

  ({
    LoginViewModel loginViewModel,
    AuthViewModel authViewModel,
    FakeAuthApiClient api,
    FakeAuthSessionRepository sessionRepo,
    FakeProfileProgressStore progressStore,
  })
  buildSubject({
    AuthSession? initialSession,
    AuthSession? nextSession,
    Object? loginError,
    Completer<void>? loginGate,
    Map<String, Map<String, Progress>> initialByProfile =
        const <String, Map<String, Progress>>{},
  }) {
    final api = FakeAuthApiClient(
      nextSession: nextSession,
      loginError: loginError,
      loginGate: loginGate,
    );
    final sessionRepo = FakeAuthSessionRepository(initial: initialSession);
    final progressStore = FakeProfileProgressStore(
      initialByProfile: initialByProfile,
    );
    final restoreUseCase = RestoreAuthSessionUseCase(
      authSessionRepository: sessionRepo,
      nowUtc: () => fixedNow,
    );
    final authViewModel = AuthViewModel(
      restoreAuthSessionUseCase: restoreUseCase,
    );
    if (initialSession != null) {
      authViewModel.setAuthenticatedSession(initialSession);
    }
    final loginUseCase = LoginUseCase(
      authApiClient: api,
      authSessionRepository: sessionRepo,
      profileProgressStore: progressStore,
      nowUtc: () => fixedNow,
    );
    final loginViewModel = LoginViewModel(
      loginUseCase: loginUseCase,
      onAuthenticated: authViewModel.setAuthenticatedSession,
      hasActiveSession: () => authViewModel.state.isAuthenticated,
    );
    return (
      loginViewModel: loginViewModel,
      authViewModel: authViewModel,
      api: api,
      sessionRepo: sessionRepo,
      progressStore: progressStore,
    );
  }

  group('LoginViewModel', () {
    test(
      'should_validate_required_fields_and_avoid_api_call_when_identifier_or_password_is_blank',
      () async {
        // Given
        final subject = buildSubject(nextSession: aliceSession);

        // When
        final ok = await subject.loginViewModel.submit();

        // Then
        expect(ok, isFalse);
        expect(
          subject.loginViewModel.state.identifierError,
          equals(IdentifierValidationError.empty),
        );
        expect(
          subject.loginViewModel.state.passwordError,
          equals(PasswordValidationError.empty),
        );
        expect(
          subject.loginViewModel.state.status,
          equals(LoginSubmissionStatus.idle),
        );
        expect(subject.api.loginCallCount, equals(0));
      },
    );

    test(
      'should_clear_field_and_submission_errors_when_user_edits_inputs',
      () async {
        // Given — Trigger validation errors first
        final subject = buildSubject(
          loginError: const InvalidCredentialsException(),
        );
        await subject.loginViewModel.submit();
        expect(subject.loginViewModel.state.identifierError, isNotNull);
        expect(subject.loginViewModel.state.passwordError, isNotNull);

        // When — User enters values and submits invalid credentials
        subject.loginViewModel.setIdentifier('AliceHex');
        subject.loginViewModel.setPassword('wrong-pass');
        expect(subject.loginViewModel.state.identifierError, isNull);
        expect(subject.loginViewModel.state.passwordError, isNull);

        await subject.loginViewModel.submit();
        expect(
          subject.loginViewModel.state.failureKind,
          equals(LoginFailureKind.invalidCredentials),
        );

        // When — User edits password again
        subject.loginViewModel.setPassword('corrected-pass');

        // Then — Prior submission failure clears
        expect(subject.loginViewModel.state.failureKind, isNull);
        expect(
          subject.loginViewModel.state.status,
          equals(LoginSubmissionStatus.idle),
        );
      },
    );

    test(
      'should_transition_through_submitting_to_succeeded_update_auth_view_model_and_migrate_guest_when_login_succeeds',
      () async {
        // Given
        final gate = Completer<void>();
        final subject = buildSubject(
          nextSession: aliceSession,
          loginGate: gate,
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1200),
            },
          },
        );
        final observedStatuses = <LoginSubmissionStatus>[];
        subject.loginViewModel.addListener(
          (state) => observedStatuses.add(state.status),
        );

        subject.loginViewModel.setIdentifier('alice@example.com');
        subject.loginViewModel.setPassword('secret-pass');

        // When — Submit starts and pauses on gate
        final future = subject.loginViewModel.submit();
        expect(subject.loginViewModel.state.isSubmitting, isTrue);

        // When — Backend responds
        gate.complete();
        final ok = await future;

        // Then — Succeeded, AuthViewModel updated, password cleared, Guest migrated & cleared
        expect(ok, isTrue);
        expect(
          observedStatuses,
          containsAllInOrder(<LoginSubmissionStatus>[
            LoginSubmissionStatus.submitting,
            LoginSubmissionStatus.succeeded,
          ]),
        );
        expect(subject.loginViewModel.state.password, isEmpty);
        expect(
          subject.loginViewModel.state.authenticatedSession,
          equals(aliceSession),
        );
        expect(subject.authViewModel.state.isAuthenticated, isTrue);
        expect(subject.authViewModel.state.activeUsername, equals('AliceHex'));
        expect(
          subject.progressStore
              .snapshotForProfile('acc_alice')['hexa_lines']!
              .bestScore,
          equals(1200),
        );
        expect(
          subject.progressStore.snapshotForProfile(ProfileIds.guest),
          isEmpty,
        );
      },
    );

    test(
      'should_ignore_duplicate_submit_calls_when_request_is_already_in_flight',
      () async {
        // Given
        final gate = Completer<void>();
        final subject = buildSubject(
          nextSession: aliceSession,
          loginGate: gate,
        );
        subject.loginViewModel.setIdentifier('AliceHex');
        subject.loginViewModel.setPassword('password123');

        // When — Submit twice before the first finishes
        final first = subject.loginViewModel.submit();
        final second = await subject.loginViewModel.submit();
        gate.complete();
        final firstResult = await first;

        // Then
        expect(second, isFalse);
        expect(firstResult, isTrue);
        expect(subject.api.loginCallCount, equals(1));
      },
    );

    test(
      'should_expose_invalid_credentials_failure_and_keep_guest_mode_when_server_rejects_credentials',
      () async {
        // Given
        final subject = buildSubject(
          loginError: const InvalidCredentialsException(),
        );
        subject.loginViewModel.setIdentifier('alice@example.com');
        subject.loginViewModel.setPassword('wrong');

        // When
        final ok = await subject.loginViewModel.submit();

        // Then
        expect(ok, isFalse);
        expect(
          subject.loginViewModel.state.status,
          equals(LoginSubmissionStatus.failed),
        );
        expect(
          subject.loginViewModel.state.failureKind,
          equals(LoginFailureKind.invalidCredentials),
        );
        expect(subject.authViewModel.state.isAuthenticated, isFalse);
        expect(subject.sessionRepo.current, isNull);
      },
    );

    test(
      'should_expose_network_unavailable_failure_and_keep_guest_progress_when_offline',
      () async {
        // Given
        final subject = buildSubject(
          loginError: const NetworkUnavailableException(),
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 450),
            },
          },
        );
        subject.loginViewModel.setIdentifier('AliceHex');
        subject.loginViewModel.setPassword('password123');

        // When
        final ok = await subject.loginViewModel.submit();

        // Then
        expect(ok, isFalse);
        expect(
          subject.loginViewModel.state.status,
          equals(LoginSubmissionStatus.failed),
        );
        expect(
          subject.loginViewModel.state.failureKind,
          equals(LoginFailureKind.networkUnavailable),
        );
        expect(
          subject.progressStore
              .snapshotForProfile(ProfileIds.guest)['hexa_lines']!
              .bestScore,
          equals(450),
        );
      },
    );

    test(
      'should_expose_already_authenticated_status_without_calling_api_when_session_is_already_active',
      () async {
        // Given — Active session already present (`UC-013 A1`)
        final subject = buildSubject(initialSession: aliceSession);

        // When
        final alreadyActive = subject.loginViewModel
            .checkAlreadyAuthenticated();

        // Then
        expect(alreadyActive, isTrue);
        expect(
          subject.loginViewModel.state.status,
          equals(LoginSubmissionStatus.alreadyAuthenticated),
        );
        expect(subject.api.loginCallCount, equals(0));
      },
    );

    test(
      'should_redact_password_from_login_view_state_to_string_when_rendered',
      () {
        // Given
        const state = LoginViewState(
          identifier: 'alice@example.com',
          password: 'super-secret-password',
        );

        // When
        final rendered = state.toString();

        // Then
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('super-secret-password')));
      },
    );
  });
}
