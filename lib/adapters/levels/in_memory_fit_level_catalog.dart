import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

/// In-memory [IFitLevelCatalog] adapter backed by a fixed map of goals keyed
/// by level identifier.
final class InMemoryFitLevelCatalog implements IFitLevelCatalog {
  final Map<String, FitLevelGoals> _goals;

  InMemoryFitLevelCatalog(Map<String, FitLevelGoals> goals)
    : _goals = Map<String, FitLevelGoals>.unmodifiable(goals);

  @override
  FitLevelGoals? goalsFor(String levelId) => _goals[levelId];
}
