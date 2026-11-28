import '../../engine/core/domain_event.dart';
import '../../topology/coord.dart';
import '../../topology/hex_direction.dart';

/// Records a single cell displacement from [from] to [to] during a slide turn.
final class TileMovement<TCell> {
  final Coord from;
  final Coord to;
  final TCell tile;

  const TileMovement({
    required this.from,
    required this.to,
    required this.tile,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileMovement<TCell> &&
          other.from == from &&
          other.to == to &&
          other.tile == tile;

  @override
  int get hashCode => Object.hash(from, to, tile);

  @override
  String toString() => 'TileMovement(from: $from, to: $to, tile: $tile)';
}

/// Emitted once per valid slide turn with the chosen [direction] and all cell
/// [movements] that changed coordinates (including tiles moving into a merge).
final class TilesSlid<TCell> implements IDomainEvent {
  final HexDirection direction;
  final List<TileMovement<TCell>> movements;

  TilesSlid({
    required this.direction,
    required Iterable<TileMovement<TCell>> movements,
  }) : movements = List<TileMovement<TCell>>.unmodifiable(movements);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TilesSlid<TCell> ||
        other.direction != direction ||
        other.movements.length != movements.length) {
      return false;
    }
    for (var i = 0; i < movements.length; i++) {
      if (other.movements[i] != movements[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(direction, Object.hashAll(movements));

  @override
  String toString() =>
      'TilesSlid(direction: ${direction.name}, movements: $movements)';
}

/// Emitted once per fusion produced during a slide turn, capturing destination
/// [at], merged [result], and both source coordinates ([firstSource] leading,
/// [secondSource] trailing).
final class TileMerged<TCell> implements IDomainEvent {
  final Coord at;
  final TCell result;
  final Coord firstSource;
  final Coord secondSource;

  const TileMerged({
    required this.at,
    required this.result,
    required this.firstSource,
    required this.secondSource,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileMerged<TCell> &&
          other.at == at &&
          other.result == result &&
          other.firstSource == firstSource &&
          other.secondSource == secondSource;

  @override
  int get hashCode => Object.hash(at, result, firstSource, secondSource);

  @override
  String toString() =>
      'TileMerged(at: $at, result: $result, firstSource: $firstSource, secondSource: $secondSource)';
}

/// Emitted when a new [tile] spawns at an empty coordinate [at] after a valid,
/// non-winning slide.
final class TileSpawned<TCell> implements IDomainEvent {
  final Coord at;
  final TCell tile;

  const TileSpawned({required this.at, required this.tile});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileSpawned<TCell> && other.at == at && other.tile == tile;

  @override
  int get hashCode => Object.hash(at, tile);

  @override
  String toString() => 'TileSpawned(at: $at, tile: $tile)';
}
