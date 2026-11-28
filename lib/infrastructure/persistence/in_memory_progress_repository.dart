import 'package:hexa/application/ports/progress_repository.dart';
import 'package:hexa/domain/domain.dart';

/// In-memory [IProgressRepository] used until SQLite persistence is wired.
final class InMemoryProgressRepository implements IProgressRepository {
  final Map<String, Progress> _store;

  InMemoryProgressRepository({Map<String, Progress>? initial})
    : _store = Map<String, Progress>.of(initial ?? const <String, Progress>{});

  @override
  Future<Progress?> get(String gameId) async => _store[gameId];

  @override
  Future<Map<String, Progress>> getAll() async =>
      Map<String, Progress>.unmodifiable(_store);

  @override
  Future<void> save(Progress progress) async {
    _store[progress.gameId] = progress;
  }
}
