import 'package:hexa/application/application.dart';

/// Volatile in-memory [IAuthSessionRepository] fallback used on Flutter Web
/// (`ADR-0001`, `ADR-0012`).
final class InMemoryAuthSessionRepository implements IAuthSessionRepository {
  AuthSession? _session;

  InMemoryAuthSessionRepository({AuthSession? initial}) : _session = initial;

  @override
  Future<AuthSession?> load() async => _session;

  @override
  Future<void> save(AuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clear() async {
    _session = null;
  }
}
