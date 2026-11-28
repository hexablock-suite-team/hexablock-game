/// Immutable domain score value object.
final class Score implements Comparable<Score> {
  static const Score zero = Score(0);

  final int value;

  const Score(this.value);

  Score operator +(Score other) => Score(value + other.value);

  Score operator *(int factor) => Score(value * factor);

  @override
  int compareTo(Score other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Score && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Score($value)';
}
