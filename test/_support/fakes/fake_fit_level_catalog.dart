import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

/// Hand-written in-memory [IFitLevelCatalog] fake for domain tests.
final class FakeFitLevelCatalog implements IFitLevelCatalog {
  final Map<String, FitLevelGoals> goals;

  const FakeFitLevelCatalog([this.goals = const {}]);

  @override
  FitLevelGoals? goalsFor(String levelId) => goals[levelId];
}
