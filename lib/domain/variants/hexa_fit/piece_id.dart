/// Identity of one **Piece** within a Hexa Fit **Level**, assigned from the
/// level's piece order; also the cell payload stored on the board.
final class PieceId implements Comparable<PieceId> {
  final int value;

  const PieceId(this.value);

  @override
  int compareTo(PieceId other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PieceId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PieceId($value)';
}
