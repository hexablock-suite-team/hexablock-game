import 'dart:async';

import 'package:hexa/application/application.dart';

/// Deterministic in-memory [IAuthSessionRepository] fake with optional gates
/// and fault injection for pure-Dart and widget tests (`ADR-0004`).
final class FakeAuthSessionRepository implements IAuthSessionRepository {
  AuthSession? _session;
  Completer<void>? loadGate;
  Object? loadError;
  Object? saveError;
  Object? clearError;
  int loadCount = 0;
  int saveCount = 0;
  int clearCount = 0;

  FakeAuthSessionRepository({
    AuthSession? initial,
    this.loadGate,
    this.loadError,
    this.saveError,
    this.clearError,
  }) : _session = initial;

  AuthSession? get current => _session;

  /// Seeds a session without incrementing [saveCount].
  void seed(AuthSession? session) {
    _session = session;
  }

  @override
  Future<AuthSession?> load() async {
    loadCount += 1;
    final gate = loadGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    if (loadError != null) {
      throw loadError!;
    }
    return _session;
  }

  @override
  Future<void> save(AuthSession session) async {
    if (saveError != null) {
      throw saveError!;
    }
    saveCount += 1;
    _session = session;
  }

  @override
  Future<void> clear() async {
    if (clearError != null) {
      throw clearError!;
    }
    clearCount += 1;
    _session = null;
  }
}
