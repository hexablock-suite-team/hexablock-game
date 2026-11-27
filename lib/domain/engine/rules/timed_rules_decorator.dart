import '../capabilities/timed.dart';
import '../core/game_state.dart';
import '../core/game_status.dart';
import '../core/move.dart';
import '../core/rejection.dart';
import '../core/validation_result.dart';
import 'game_rules.dart';
import 'rules_decorator.dart';

/// Optional rule-level decorator enforcing a maximum time limit via [ITimed]
/// (ADR-0006; pause-aware elapsed tracking itself lives in [TimedEngine]).
class TimedRulesDecorator<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    extends RulesDecorator<TCell, TMove, TState> {
  final ITimed timer;
  final Duration timeLimit;

  TimedRulesDecorator({
    required IGameRules<TCell, TMove, TState> inner,
    required this.timer,
    required this.timeLimit,
  }) : super(inner) {
    if (timeLimit <= Duration.zero) {
      throw ArgumentError.value(
        timeLimit,
        'timeLimit',
        'Time limit must be positive.',
      );
    }
  }

  bool get _isExpired => timer.elapsed() >= timeLimit;

  @override
  ValidationResult validate(TState state, TMove move) {
    if (_isExpired) {
      return const ValidationResult.rejected(Rejection('rules.time_expired'));
    }
    return super.validate(state, move);
  }

  @override
  GameStatus evaluate(TState state) {
    final innerStatus = super.evaluate(state);
    if (innerStatus == GameStatus.playing && _isExpired) {
      return GameStatus.lost;
    }
    return innerStatus;
  }
}
