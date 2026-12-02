import '../ports/level_catalog_repository.dart';
import 'find_level_use_case.dart';
import 'use_case.dart';

/// Where a **Level** sits in its variant's catalog: its display [order] and
/// the level that follows it by `order` ([nextLevelId], `null` on the last).
final class LevelPosition {
  final String levelId;
  final int order;
  final String? nextLevelId;

  const LevelPosition({
    required this.levelId,
    required this.order,
    this.nextLevelId,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelPosition &&
          other.levelId == levelId &&
          other.order == order &&
          other.nextLevelId == nextLevelId;

  @override
  int get hashCode => Object.hash(levelId, order, nextLevelId);

  @override
  String toString() =>
      'LevelPosition($levelId, order: $order, next: $nextLevelId)';
}

/// Generic use case locating a **Level** in the catalog of its `gameId`
/// (`UC-011`, `ADR-0010`); `null` when the level is not listed or the catalog
/// cannot be read.
final class LocateLevelUseCase implements IUseCase<LevelRef, LevelPosition?> {
  final ILevelCatalogRepository _catalogRepository;

  const LocateLevelUseCase({required this._catalogRepository});

  @override
  Future<LevelPosition?> call(LevelRef input) async {
    final List<LevelSummary> levels;
    try {
      levels = await _catalogRepository.listLevels(input.gameId);
    } catch (_) {
      return null;
    }
    final index = levels.indexWhere((level) => level.levelId == input.levelId);
    if (index < 0) return null;
    return LevelPosition(
      levelId: input.levelId,
      order: levels[index].order,
      nextLevelId: index + 1 < levels.length ? levels[index + 1].levelId : null,
    );
  }
}
