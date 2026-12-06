import 'package:hexa/application/ports/progress_repository.dart';
import 'package:hexa/domain/domain.dart';

/// Deterministic in-memory [IProgressRepository] fake with optional read/write
/// fault injection and write-count tracking for unit and widget tests.
final class FakeProgressRepository implements IProgressRepository {
  final Map<String, Progress> _store;
  Object? readError;
  Object? writeError;
  int saveCount = 0;

  FakeProgressRepository({
    Map<String, Progress>? initial,
    this.readError,
    this.writeError,
  }) : _store = Map<String, Progress>.of(initial ?? const {});

  Map<String, Progress> get snapshot => Map<String, Progress>.unmodifiable(_store);

  /// Seeds an initial [progress] record without incrementing [saveCount].
  void seed(Progress progress) {
    _store[progress.gameId] = progress;
  }

  @override
  Future<Progress?> get(String gameId) async {
    if (readError != null) {
      throw readError!;
    }
    return _store[gameId];
  }

  @override
  Future<Map<String, Progress>> getAll() async {
    if (readError != null) {
      throw readError!;
    }
    return Map<String, Progress>.unmodifiable(_store);
  }

  @override
  Future<void> save(Progress progress) async {
    if (writeError != null) {
      throw writeError!;
    }
    saveCount += 1;
    _store[progress.gameId] = progress;
  }
}
