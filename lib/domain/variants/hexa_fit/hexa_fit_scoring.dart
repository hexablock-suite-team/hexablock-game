import '../../engine/core/domain_event.dart';
import '../../engine/core/score.dart';
import '../../engine/rules/scoring_policy.dart';
import 'fit_state.dart';

/// Hexa Fit scoring policy: every turn scores zero except the one that covers
/// the whole **Shape**, which scores the Shape's cell count.
final class HexaFitScoringPolicy implements IScoringPolicy<FitState> {
  const HexaFitScoringPolicy();

  @override
  Score score(FitState after, List<IDomainEvent> events) =>
      after.board.isFull ? Score(after.board.shape.cells().length) : Score.zero;
}
