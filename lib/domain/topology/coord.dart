/// Axial coordinate `(q, r)` on an infinite pointy-top hexagonal plane,
/// with implied cube coordinate `s = -q - r` and screen-down `+r` (ADR-0005).
final class Coord {
  final int q;
  final int r;

  const Coord(this.q, this.r);

  int get s => -q - r;

  Coord add(Coord other) => Coord(q + other.q, r + other.r);

  Coord subtract(Coord other) => Coord(q - other.q, r - other.r);

  Coord operator +(Coord other) => add(other);

  Coord operator -(Coord other) => subtract(other);

  int distanceTo(Coord other) {
    final dq = (q - other.q).abs();
    final dr = (r - other.r).abs();
    final ds = (s - other.s).abs();
    return (dq + dr + ds) ~/ 2;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Coord && other.q == q && other.r == r;

  @override
  int get hashCode => Object.hash(q, r);

  @override
  String toString() => 'Coord($q, $r)';
}
