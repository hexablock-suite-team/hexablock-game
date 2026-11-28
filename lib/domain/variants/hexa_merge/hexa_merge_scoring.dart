import '../../engine/core/domain_event.dart';
import '../../engine/core/score.dart';
import '../../engine/rules/scoring_policy.dart';
import 'hexa_merge_events.dart';
import 'merge_state.dart';
import 'tile.dart';

/// Stateless [IScoringPolicy] for Hexa Merge awarding the sum of values of
/// every merged [Tile] produced during the turn.
final class HexaMergeScoringPolicy implements IScoringPolicy<MergeState<Tile>> {
  const HexaMergeScoringPolicy();

  @override
  Score score(MergeState<Tile> after, List<IDomainEvent> events) {
    var points = 0;
    for (final event in events) {
      if (event is TileMerged<Tile>) {
        points += event.result.value;
      }
    }
    return Score(points);
  }
}
