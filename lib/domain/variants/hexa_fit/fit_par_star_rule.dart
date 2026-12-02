import '../../engine/progress/game_result.dart';
import '../../engine/progress/star_rule.dart';
import 'fit_level_catalog.dart';

/// Star rule awarding 1–3 stars from the **Level**'s par moves and par time:
/// 3 when both are met, 2 when one is met, otherwise 1 (also when the level
/// has no goals, so a won level never shows zero stars).
final class FitParStarRule implements IStarRule {
  final IFitLevelCatalog catalog;

  const FitParStarRule({required this.catalog});

  @override
  int calculateStars(GameResult result) {
    final levelId = result.levelId;
    final goals = levelId == null ? null : catalog.goalsFor(levelId);
    if (goals == null) {
      return 1;
    }
    final metMoves = result.moveCount <= goals.parMoves;
    final metTime = result.elapsed <= goals.parTime;
    return 1 + (metMoves ? 1 : 0) + (metTime ? 1 : 0);
  }
}
