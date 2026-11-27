import 'package:hexa/domain/engine/core/domain_event.dart';
import 'package:hexa/domain/engine/core/game_state.dart';
import 'package:hexa/domain/topology/board.dart';

import 'fake_cell.dart';

/// Variant-agnostic immutable play state for testing the generic engine.
final class FakeState implements IGameState<FakeCell> {
  @override
  final Board<FakeCell> board;

  final int pendingResolutions;
  final int resolvedCount;
  final int? lastSpawnedRoll;
  final bool won;
  final bool lost;

  const FakeState({
    required this.board,
    this.pendingResolutions = 0,
    this.resolvedCount = 0,
    this.lastSpawnedRoll,
    this.won = false,
    this.lost = false,
  });

  FakeState copyWith({
    Board<FakeCell>? board,
    int? pendingResolutions,
    int? resolvedCount,
    int? lastSpawnedRoll,
    bool? won,
    bool? lost,
  }) => FakeState(
    board: board ?? this.board,
    pendingResolutions: pendingResolutions ?? this.pendingResolutions,
    resolvedCount: resolvedCount ?? this.resolvedCount,
    lastSpawnedRoll: lastSpawnedRoll ?? this.lastSpawnedRoll,
    won: won ?? this.won,
    lost: lost ?? this.lost,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FakeState &&
          other.board == board &&
          other.pendingResolutions == pendingResolutions &&
          other.resolvedCount == resolvedCount &&
          other.lastSpawnedRoll == lastSpawnedRoll &&
          other.won == won &&
          other.lost == lost;

  @override
  int get hashCode => Object.hash(
    board,
    pendingResolutions,
    resolvedCount,
    lastSpawnedRoll,
    won,
    lost,
  );
}

/// Custom test event emitted by [StubRules] during apply or resolution steps.
final class FakeStepEvent implements IDomainEvent {
  final String tag;

  const FakeStepEvent(this.tag);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FakeStepEvent && other.tag == tag;

  @override
  int get hashCode => tag.hashCode;

  @override
  String toString() => 'FakeStepEvent($tag)';
}
