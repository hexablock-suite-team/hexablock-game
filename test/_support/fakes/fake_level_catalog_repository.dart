import 'package:hexa/application/ports/level_catalog_repository.dart';
import 'package:hexa/domain/domain.dart';

/// Hand-written in-memory [ILevelCatalogRepository] fake keyed by `gameId`.
///
/// Levels are listed in ascending `order`, as the port requires, and each
/// listed level resolves to a [LevelConfig] carrying its `levelId`.
final class FakeLevelCatalogRepository implements ILevelCatalogRepository {
  final Map<String, List<LevelSummary>> _levels;
  Object? readError;

  FakeLevelCatalogRepository({
    Map<String, List<LevelSummary>> levels = const {},
    this.readError,
  }) : _levels = {
         for (final MapEntry(:key, :value) in levels.entries)
           key: [...value]..sort((a, b) => a.order.compareTo(b.order)),
       };

  /// Convenience catalog of [count] levels `<gameId>_1…N` with orders 1…N.
  factory FakeLevelCatalogRepository.numbered(String gameId, int count) =>
      FakeLevelCatalogRepository(
        levels: {
          gameId: [
            for (var order = 1; order <= count; order++)
              LevelSummary(levelId: '${gameId}_$order', order: order),
          ],
        },
      );

  @override
  Future<List<LevelSummary>> listLevels(String gameId) async {
    if (readError != null) throw readError!;
    return List<LevelSummary>.unmodifiable(_levels[gameId] ?? const []);
  }

  @override
  Future<IGameConfig?> findLevel(String gameId, String levelId) async {
    if (readError != null) throw readError!;
    for (final level in _levels[gameId] ?? const <LevelSummary>[]) {
      if (level.levelId == levelId) {
        return LevelConfig<Object?>(
          levelId: levelId,
          shape: HexagonShape(1),
          pieces: const [],
        );
      }
    }
    return null;
  }
}
