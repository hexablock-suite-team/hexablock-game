/// Variant-agnostic test cell proving the generic engine has zero coupling
/// to any concrete game variant (ADR-0004).
final class FakeCell {
  final String label;

  const FakeCell(this.label);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FakeCell && other.label == label;

  @override
  int get hashCode => label.hashCode;

  @override
  String toString() => 'FakeCell($label)';
}
