import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'catalog_level_repository.dart';

/// Production [IFitLevelCatalog] answering Hexa Fit **Par** from the loaded
/// level catalog document (ADR-0010).
final class CatalogFitLevelCatalog implements IFitLevelCatalog {
  final CatalogLevelRepository repository;

  const CatalogFitLevelCatalog({required this.repository});

  @override
  FitLevelGoals? goalsFor(String levelId) {
    final goals = repository.cachedGoals(HexaFitFactory.defaultGameId, levelId);
    return goals is FitLevelGoals ? goals : null;
  }
}
