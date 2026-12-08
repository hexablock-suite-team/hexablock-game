import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';

void main() {
  const novaSession = AuthSession(
    accessToken: 'jwt-nova-123',
    account: Account(
      id: 'acc_nova',
      username: 'NovaHex',
      email: 'nova@example.com',
    ),
  );

  ({
    RegisterViewModel registerViewModel,
    AuthViewModel authViewModel,
    FakeAuthApiClient api,
    FakeAuthSessionRepository sessionRepo,
    FakeProfileProgressStore progressStore,
  })
  buildSubject({
    AuthSession? nextSession,
    Object? registerError,
    Completer<void>? registerGate,
    Map<String, Map<String, Progress>> initialByProfile =
        const <String, Map<String, Progress>>{},
  }) {
    final api = FakeAuthApiClient(
      nextSession: nextSession,
      registerError: registerError,
      registerGate: registerGate,
    );
    final sessionRepo = FakeAuthSessionRepository();
    final progressStore = FakeProfileProgressStore(
      initialByProfile: initialByProfile,
    );
    final restoreUseCase = RestoreAuthSessionUseCase(
      authSessionRepository: sessionRepo,
    );
    final authViewModel = AuthViewModel(
      restoreAuthSessionUseCase: restoreUseCase,
    );
    final registerUseCase = RegisterUseCase(
      authApiClient: api,
      authSessionRepository: sessionRepo,
      profileProgressStore: progressStore,
    );
    final registerViewModel = RegisterViewModel(
      registerUseCase: registerUseCase,
      onAuthenticated: authViewModel.setAuthenticatedSession,
    );
    return (
      registerViewModel: registerViewModel,
      authViewModel: authViewModel,
      api: api,
      sessionRepo: sessionRepo,
      progressStore: progressStore,
    );
  }

  group('RegisterViewModel', () {
    test(
      'should_report_per_field_validation_errors_without_calling_api_when_inputs_are_invalid',
      () async {
        // Given
        final subject = buildSubject(nextSession: novaSession);

        // When — Empty submit
        final emptyOk = await subject.registerViewModel.submit();

        // Then
        expect(emptyOk, isFalse);
        expect(
          subject.registerViewModel.state.usernameError,
          equals(UsernameValidationError.empty),
        );
        expect(
          subject.registerViewModel.state.emailError,
          equals(EmailValidationError.empty),
        );
        expect(
          subject.registerViewModel.state.passwordError,
          equals(PasswordValidationError.empty),
        );
        expect(subject.api.registerCallCount, equals(0));

        // When — Malformed email and password shorter than 8 characters
        subject.registerViewModel.setUsername('NovaHex');
        subject.registerViewModel.setEmail('not-an-email');
        subject.registerViewModel.setPassword('1234567');
        final invalidOk = await subject.registerViewModel.submit();

        // Then
        expect(invalidOk, isFalse);
        expect(subject.registerViewModel.state.usernameError, isNull);
        expect(
          subject.registerViewModel.state.emailError,
          equals(EmailValidationError.invalidFormat),
        );
        expect(
          subject.registerViewModel.state.passwordError,
          equals(PasswordValidationError.tooShort),
        );
        expect(subject.api.registerCallCount, equals(0));
      },
    );

    test(
      'should_clear_field_and_failure_errors_when_user_edits_inputs',
      () async {
        // Given
        final subject = buildSubject(
          registerError: const DuplicateAccountException(field: 'email'),
        );
        await subject.registerViewModel.submit();
        expect(subject.registerViewModel.state.usernameError, isNotNull);
        expect(subject.registerViewModel.state.emailError, isNotNull);
        expect(subject.registerViewModel.state.passwordError, isNotNull);

        // When — Editing clears field errors
        subject.registerViewModel.setUsername('NovaHex');
        subject.registerViewModel.setEmail('taken@example.com');
        subject.registerViewModel.setPassword('password123');
        expect(subject.registerViewModel.state.usernameError, isNull);
        expect(subject.registerViewModel.state.emailError, isNull);
        expect(subject.registerViewModel.state.passwordError, isNull);

        // When — Submit triggers duplicate conflict, then user edits email
        await subject.registerViewModel.submit();
        expect(
          subject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.duplicateEmail),
        );
        subject.registerViewModel.setEmail('fresh@example.com');

        // Then
        expect(subject.registerViewModel.state.failureKind, isNull);
        expect(
          subject.registerViewModel.state.status,
          equals(RegisterSubmissionStatus.idle),
        );
      },
    );

    test(
      'should_register_update_auth_state_migrate_guest_progress_and_clear_password_when_valid',
      () async {
        // Given
        final gate = Completer<void>();
        final subject = buildSubject(
          nextSession: novaSession,
          registerGate: gate,
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 3200),
            },
          },
        );
        final observedStatuses = <RegisterSubmissionStatus>[];
        subject.registerViewModel.addListener(
          (state) => observedStatuses.add(state.status),
        );

        subject.registerViewModel.setUsername('NovaHex');
        subject.registerViewModel.setEmail('nova@example.com');
        subject.registerViewModel.setPassword('password123');

        // When — Submit and verify in-flight double-submit guard
        final pendingSubmit = subject.registerViewModel.submit();
        expect(subject.registerViewModel.state.isSubmitting, isTrue);
        final duplicateSubmit = await subject.registerViewModel.submit();
        expect(duplicateSubmit, isFalse);

        gate.complete();
        final ok = await pendingSubmit;

        // Then
        expect(ok, isTrue);
        expect(subject.api.registerCallCount, equals(1));
        expect(
          observedStatuses,
          containsAllInOrder(<RegisterSubmissionStatus>[
            RegisterSubmissionStatus.submitting,
            RegisterSubmissionStatus.succeeded,
          ]),
        );
        expect(subject.registerViewModel.state.password, isEmpty);
        expect(
          subject.registerViewModel.state.authenticatedSession,
          equals(novaSession),
        );
        expect(subject.registerViewModel.state.migratedGameCount, equals(1));
        expect(subject.authViewModel.state.isAuthenticated, isTrue);
        expect(subject.authViewModel.state.activeProfileId, equals('acc_nova'));
        expect(
          (await subject.progressStore.getAllForProfile(
            'acc_nova',
          ))['hexa_lines']?.bestScore,
          equals(3200),
        );
        expect(
          await subject.progressStore.getAllForProfile(ProfileIds.guest),
          isEmpty,
        );
      },
    );

    test(
      'should_map_duplicate_account_conflicts_by_field_and_keep_form_editable_when_409_returned',
      () async {
        // Given — Email conflict
        final emailSubject = buildSubject(
          registerError: const DuplicateAccountException(field: 'EMAIL'),
        );
        emailSubject.registerViewModel.setUsername('NovaHex');
        emailSubject.registerViewModel.setEmail('alice@example.com');
        emailSubject.registerViewModel.setPassword('password123');

        // When
        final emailOk = await emailSubject.registerViewModel.submit();

        // Then
        expect(emailOk, isFalse);
        expect(
          emailSubject.registerViewModel.state.status,
          equals(RegisterSubmissionStatus.failed),
        );
        expect(
          emailSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.duplicateEmail),
        );
        expect(emailSubject.registerViewModel.state.username, equals('NovaHex'));
        expect(
          emailSubject.registerViewModel.state.email,
          equals('alice@example.com'),
        );
        expect(emailSubject.authViewModel.state.isAuthenticated, isFalse);

        // Given — Username conflict
        final usernameSubject = buildSubject(
          registerError: const DuplicateAccountException(field: 'username'),
        );
        usernameSubject.registerViewModel.setUsername('AliceHex');
        usernameSubject.registerViewModel.setEmail('nova@example.com');
        usernameSubject.registerViewModel.setPassword('password123');

        // When
        final usernameOk = await usernameSubject.registerViewModel.submit();

        // Then
        expect(usernameOk, isFalse);
        expect(
          usernameSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.duplicateUsername),
        );

        // Given — Generic conflict without field
        final genericSubject = buildSubject(
          registerError: const DuplicateAccountException(),
        );
        genericSubject.registerViewModel.setUsername('AliceHex');
        genericSubject.registerViewModel.setEmail('alice@example.com');
        genericSubject.registerViewModel.setPassword('password123');

        // When
        final genericOk = await genericSubject.registerViewModel.submit();

        // Then
        expect(genericOk, isFalse);
        expect(
          genericSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.duplicateAccount),
        );
      },
    );

    test(
      'should_map_network_validation_and_unexpected_errors_when_register_fails',
      () async {
        // Given — Network unavailable
        final offlineSubject = buildSubject(
          registerError: const NetworkUnavailableException(),
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 450),
            },
          },
        );
        offlineSubject.registerViewModel.setUsername('NovaHex');
        offlineSubject.registerViewModel.setEmail('nova@example.com');
        offlineSubject.registerViewModel.setPassword('password123');

        // When
        final offlineOk = await offlineSubject.registerViewModel.submit();

        // Then
        expect(offlineOk, isFalse);
        expect(
          offlineSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.networkUnavailable),
        );
        expect(
          (await offlineSubject.progressStore.getAllForProfile(
            ProfileIds.guest,
          ))['hexa_lines']?.bestScore,
          equals(450),
        );

        // Given — Server 400 validation error
        final validationSubject = buildSubject(
          registerError: const ApiValidationException(
            message: 'Invalid registration details',
          ),
        );
        validationSubject.registerViewModel.setUsername('NovaHex');
        validationSubject.registerViewModel.setEmail('nova@example.com');
        validationSubject.registerViewModel.setPassword('password123');

        // When
        final validationOk = await validationSubject.registerViewModel.submit();

        // Then
        expect(validationOk, isFalse);
        expect(
          validationSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.validationError),
        );

        // Given — Unexpected failure
        final unexpectedSubject = buildSubject(
          registerError: StateError('boom'),
        );
        unexpectedSubject.registerViewModel.setUsername('NovaHex');
        unexpectedSubject.registerViewModel.setEmail('nova@example.com');
        unexpectedSubject.registerViewModel.setPassword('password123');

        // When
        final unexpectedOk = await unexpectedSubject.registerViewModel.submit();

        // Then
        expect(unexpectedOk, isFalse);
        expect(
          unexpectedSubject.registerViewModel.state.failureKind,
          equals(RegisterFailureKind.unexpected),
        );
      },
    );

    test(
      'should_redact_password_in_state_string_representation_when_formatted',
      () {
        // Given
        const state = RegisterViewState(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'top-secret-password',
        );

        // When
        final rendered = state.toString();

        // Then
        expect(rendered, contains('NovaHex'));
        expect(rendered, contains('nova@example.com'));
        expect(rendered, isNot(contains('top-secret-password')));
      },
    );
  });
}
