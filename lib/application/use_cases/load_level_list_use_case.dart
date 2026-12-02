import 'package:hexa/domain/domain.dart';

import '../ports/level_catalog_repository.dart';
import '../ports/progress_repository.dart';
import 'use_case.dart';

/// Derived availability of a **Level** (never stored, see GLOSSARY).
enum LevelStatus { locked, available, completed }

/// One **Level** of a level list with its derived [status] and earned [stars].
final class LevelListItem {
  final String levelId;
  final int order;
  final LevelStatus status;
  final int stars;

  const LevelListItem({
    required this.levelId,
    required this.order,
    required this.status,
    this.stars = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelListItem &&
          other.levelId == levelId &&
          other.order == order &&
          other.status == status &&
          other.stars == stars;

  @override
  int get hashCode => Object.hash(levelId, order, status, stars);

  @override
  String toString() =>
      'LevelListItem($levelId, order: $order, status: $status, stars: $stars)';
}

/// Overall completion of a level-based variant's catalog.
final class LevelProgressSummary {
  /// Stars a single **Level** can award (1–3 per winning attempt).
  static const int maxStarsPerLevel = 3;

  final int completedCount;
  final int levelCount;
  final int earnedStars;

  const LevelProgressSummary({
    required this.completedCount,
    required this.levelCount,
    required this.earnedStars,
  });

  int get maxStars => levelCount * maxStarsPerLevel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelProgressSummary &&
          other.completedCount == completedCount &&
          other.levelCount == levelCount &&
          other.earnedStars == earnedStars;

  @override
  int get hashCode => Object.hash(completedCount, levelCount, earnedStars);

  @override
  String toString() =>
      'LevelProgressSummary($completedCount/$levelCount, '
      'stars: $earnedStars/$maxStars)';
}

/// Output of [LoadLevelListUseCase]: the ordered levels of one `gameId` with
/// their derived **Level Status**, plus the overall [summary].
final class LevelList {
  final List<LevelListItem> levels;
  final LevelProgressSummary summary;
  final bool progressLoadFailed;
  final bool catalogLoadFailed;

  LevelList._({
    required Iterable<LevelListItem> levels,
    required this.summary,
    this.progressLoadFailed = false,
    this.catalogLoadFailed = false,
  }) : levels = List<LevelListItem>.unmodifiable(levels);

  /// Derives each level's status from [progress] and catalog order (BR-002-2):
  /// the lowest `order` is always available, a level with a [LevelRecord] is
  /// completed, and the level after a completed one is available.
  factory LevelList.derive(
    List<LevelSummary> catalog,
    Progress? progress, {
    bool progressLoadFailed = false,
    bool catalogLoadFailed = false,
  }) {
    final ordered = [...catalog]..sort((a, b) => a.order.compareTo(b.order));
    final records = progress?.levelRecords ?? const <String, LevelRecord>{};
    final items = <LevelListItem>[];
    var previousCompleted = true;
    var earnedStars = 0;
    var completedCount = 0;
    for (final level in ordered) {
      final record = records[level.levelId];
      final LevelStatus status;
      if (record != null) {
        status = LevelStatus.completed;
        completedCount++;
        earnedStars += record.stars;
      } else {
        status = previousCompleted ? LevelStatus.available : LevelStatus.locked;
      }
      items.add(
        LevelListItem(
          levelId: level.levelId,
          order: level.order,
          status: status,
          stars: record?.stars ?? 0,
        ),
      );
      previousCompleted = record != null;
    }
    return LevelList._(
      levels: items,
      summary: LevelProgressSummary(
        completedCount: completedCount,
        levelCount: items.length,
        earnedStars: earnedStars,
      ),
      progressLoadFailed: progressLoadFailed,
      catalogLoadFailed: catalogLoadFailed,
    );
  }
}

/// Generic use case listing the **Level**s of a level-based variant, keyed by
/// `gameId`, with **Level Status** derived from **Progress** (`UC-002`,
/// `ADR-0010`).
///
/// Read failures are non-blocking: unreadable **Progress** lists the catalog
/// as if nothing were completed, and an unreadable catalog yields an empty
/// list; both are flagged on the result.
final class LoadLevelListUseCase implements IUseCase<String, LevelList> {
  final ILevelCatalogRepository _catalogRepository;
  final IProgressRepository _progressRepository;

  const LoadLevelListUseCase({
    required this._catalogRepository,
    required this._progressRepository,
  });

  @override
  Future<LevelList> call(String gameId) async {
    var catalogLoadFailed = false;
    var catalog = const <LevelSummary>[];
    try {
      catalog = await _catalogRepository.listLevels(gameId);
    } catch (_) {
      catalogLoadFailed = true;
    }

    var progressLoadFailed = false;
    Progress? progress;
    try {
      progress = await _progressRepository.get(gameId);
    } catch (_) {
      progressLoadFailed = true;
    }

    return LevelList.derive(
      catalog,
      progress,
      progressLoadFailed: progressLoadFailed,
      catalogLoadFailed: catalogLoadFailed,
    );
  }
}
