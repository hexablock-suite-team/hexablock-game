import 'package:hexa/domain/domain.dart';

/// Persistence port for monotonic player [Progress] keyed by `gameId`.
abstract interface class IProgressRepository {
  /// Returns the stored [Progress] for [gameId], or `null` if none exists.
  Future<Progress?> get(String gameId);

  /// Returns all stored [Progress] records keyed by `gameId`.
  Future<Map<String, Progress>> getAll();

  /// Stores [progress] under `progress.gameId`.
  Future<void> save(Progress progress);
}
