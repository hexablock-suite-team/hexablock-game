import 'package:hexa/domain/domain.dart';

/// Ordered, display-free summary of one catalog **Level** of a variant.
final class LevelSummary {
  final String levelId;
  final int order;

  const LevelSummary({required this.levelId, required this.order});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LevelSummary && other.levelId == levelId && other.order == order;

  @override
  int get hashCode => Object.hash(levelId, order);

  @override
  String toString() => 'LevelSummary($levelId, order: $order)';
}

/// Generic port over the **Level** catalog, keyed by `gameId` (ADR-0010).
///
/// Invalid catalog entries are never surfaced: implementations skip them and
/// keep the valid ones (`UC-002 E1`).
abstract interface class ILevelCatalogRepository {
  /// Valid levels of [gameId] sorted by ascending `order`; empty when the
  /// variant has no catalog section.
  Future<List<LevelSummary>> listLevels(String gameId);

  /// The game config that starts [levelId] of [gameId], or `null` when the
  /// level is unknown or invalid.
  Future<IGameConfig?> findLevel(String gameId, String levelId);
}
