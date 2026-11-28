import '../../engine/core/domain_event.dart';
import '../../engine/core/score.dart';
import '../../engine/rules/scoring_policy.dart';
import 'hexa_lines_events.dart';
import 'lines_state.dart';

/// Stateless [IScoringPolicy] for Hexa Lines awarding 1 point per placed cell
/// plus a combo- and streak-scaled bonus for simultaneously cleared lines.
final class HexaLinesScoringPolicy implements IScoringPolicy<LinesState> {
  static const int baseLineClearPoints = 10;

  const HexaLinesScoringPolicy();

  @override
  Score score(LinesState after, List<IDomainEvent> events) {
    var placedCells = 0;
    var linesCleared = 0;

    for (final event in events) {
      if (event is PiecePlaced) {
        placedCells += event.cellCount;
      } else if (event is LineCleared) {
        linesCleared++;
      }
    }

    final lineBonus = linesCleared > 0
        ? baseLineClearPoints * linesCleared * linesCleared * after.streak
        : 0;
    return Score(placedCells + lineBonus);
  }
}
