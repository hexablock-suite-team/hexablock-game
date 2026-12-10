import '../../engine/core/domain_event.dart';
import '../../topology/coord.dart';
import '../../topology/line.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';

/// Emitted when a valid [Piece] is placed from the tray onto the board.
final class PiecePlaced implements IDomainEvent {
  final int slotIndex;
  final Coord origin;
  final int cellCount;

  const PiecePlaced({
    required this.slotIndex,
    required this.origin,
    required this.cellCount,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PiecePlaced &&
          other.slotIndex == slotIndex &&
          other.origin == origin &&
          other.cellCount == cellCount;

  @override
  int get hashCode => Object.hash(slotIndex, origin, cellCount);

  @override
  String toString() =>
      'PiecePlaced(slotIndex: $slotIndex, origin: $origin, cellCount: $cellCount)';
}

/// Emitted when a tray [Piece] is rotated in place without consuming its slot.
final class PieceRotated implements IDomainEvent {
  final int slotIndex;
  final int steps;

  const PieceRotated({required this.slotIndex, required this.steps});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PieceRotated &&
          other.slotIndex == slotIndex &&
          other.steps == steps;

  @override
  int get hashCode => Object.hash(PieceRotated, slotIndex, steps);

  @override
  String toString() => 'PieceRotated(slotIndex: $slotIndex, steps: $steps)';
}

/// Emitted once for each completed hexagonal [Line] cleared during resolution.
final class LineCleared implements IDomainEvent {
  final Line line;

  const LineCleared(this.line);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is LineCleared && other.line == line;

  @override
  int get hashCode => line.hashCode;

  @override
  String toString() => 'LineCleared($line)';
}

/// Emitted when an emptied tray is replenished with newly dealt pieces.
final class TrayRefilled implements IDomainEvent {
  final List<Piece<HexColor>> pieces;

  TrayRefilled(Iterable<Piece<HexColor>> pieces)
    : pieces = List<Piece<HexColor>>.unmodifiable(pieces);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TrayRefilled || other.pieces.length != pieces.length) {
      return false;
    }
    for (var i = 0; i < pieces.length; i++) {
      if (other.pieces[i] != pieces[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(pieces);

  @override
  String toString() => 'TrayRefilled($pieces)';
}
