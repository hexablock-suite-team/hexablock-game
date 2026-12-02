import '../../engine/progress/par_goals.dart';

/// Per-**Level** par values used to award stars in Hexa Fit.
final class FitLevelGoals implements IParGoals {
  @override
  final int parMoves;
  @override
  final Duration parTime;

  FitLevelGoals({required this.parMoves, required this.parTime}) {
    if (parMoves < 1) {
      throw ArgumentError.value(parMoves, 'parMoves', 'Must be at least 1.');
    }
    if (parTime <= Duration.zero) {
      throw ArgumentError.value(parTime, 'parTime', 'Must be positive.');
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitLevelGoals &&
          other.parMoves == parMoves &&
          other.parTime == parTime;

  @override
  int get hashCode => Object.hash(parMoves, parTime);

  @override
  String toString() => 'FitLevelGoals(parMoves: $parMoves, parTime: $parTime)';
}

/// Domain port looking up Hexa Fit **Level** goals by level identifier;
/// implemented in outer layers (ADR-0002).
abstract interface class IFitLevelCatalog {
  FitLevelGoals? goalsFor(String levelId);
}
