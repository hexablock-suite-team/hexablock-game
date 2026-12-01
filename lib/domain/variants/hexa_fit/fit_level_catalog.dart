import '../../engine/factory/game_config.dart';

/// Per-**Level** par values used to award stars in Hexa Fit.
final class FitLevelGoals implements ILevelGoals {
  final int parMoves;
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

/// Domain port looking up Hexa Fit **Level** goals by level identifier.
abstract interface class IFitLevelCatalog {
  FitLevelGoals? goalsFor(String levelId);
}

/// In-memory [IFitLevelCatalog] backed by a fixed map.
final class InMemoryFitLevelCatalog implements IFitLevelCatalog {
  final Map<String, FitLevelGoals> _goals;

  InMemoryFitLevelCatalog(Map<String, FitLevelGoals> goals)
    : _goals = Map<String, FitLevelGoals>.unmodifiable(goals);

  @override
  FitLevelGoals? goalsFor(String levelId) => _goals[levelId];
}
