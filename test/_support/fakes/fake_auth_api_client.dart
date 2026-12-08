import 'dart:async';

import 'package:hexa/application/application.dart';

/// Deterministic in-memory [IAuthApiClient] fake with optional gates, handler
/// override, and fault injection for pure-Dart and widget tests (`ADR-0004`).
final class FakeAuthApiClient implements IAuthApiClient {
  AuthSession? nextSession;
  Object? loginError;
  Completer<void>? loginGate;
  Future<AuthSession> Function({
    required String identifier,
    required String password,
  })?
  onLogin;

  final List<String> recordedIdentifiers = <String>[];
  int loginCallCount = 0;

  FakeAuthApiClient({
    this.nextSession,
    this.loginError,
    this.loginGate,
    this.onLogin,
  });

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    loginCallCount += 1;
    recordedIdentifiers.add(identifier);

    final gate = loginGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }

    if (loginError != null) {
      throw loginError!;
    }

    final handler = onLogin;
    if (handler != null) {
      return handler(identifier: identifier, password: password);
    }

    final session = nextSession;
    if (session == null) {
      throw const InvalidCredentialsException();
    }
    return session;
  }
}
