import 'package:hexa/domain/engine/core/move.dart';
import 'package:hexa/domain/topology/coord.dart';

/// Variant-agnostic test move for exercising [GameEngine] without real variants.
final class FakeMove implements IMove {
  final String kind;
  final Coord? target;
  final String? label;

  const FakeMove.place(Coord this.target, String this.label) : kind = 'place';

  const FakeMove.noop() : kind = 'noop', target = null, label = null;

  const FakeMove.invalid() : kind = 'invalid', target = null, label = null;

  const FakeMove.win() : kind = 'win', target = null, label = null;

  const FakeMove.lose() : kind = 'lose', target = null, label = null;

  const FakeMove.spawnRandom() : kind = 'spawn_random', target = null, label = null;

  const FakeMove.throwInApply() : kind = 'throw_apply', target = null, label = null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FakeMove &&
          other.kind == kind &&
          other.target == target &&
          other.label == label;

  @override
  int get hashCode => Object.hash(kind, target, label);

  @override
  String toString() => 'FakeMove($kind, target: $target, label: $label)';
}
