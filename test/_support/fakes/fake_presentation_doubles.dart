import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

import 'fake_cell.dart';
import 'fake_state.dart';

/// Variant-agnostic presenter projecting [FakeState] directly as a cell map.
final class FakeBoardPresenter
    extends IVariantPresenter<FakeState, Map<Coord, FakeCell>> {
  const FakeBoardPresenter();

  @override
  Map<Coord, FakeCell> present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => state.board.cells;
}

/// Variant-agnostic board view capturing projected cells and last turn events.
final class ProjectedFakeBoardView {
  final Map<Coord, FakeCell> cells;
  final List<IDomainEvent> lastEvents;

  ProjectedFakeBoardView({
    required Map<Coord, FakeCell> cells,
    required List<IDomainEvent> lastEvents,
  }) : cells = Map<Coord, FakeCell>.unmodifiable(cells),
       lastEvents = List<IDomainEvent>.unmodifiable(lastEvents);
}

/// Variant-agnostic presenter projecting [ProjectedFakeBoardView] with optional
/// resolution-feedback signaling for testing `isResolving` locks and pause/undo
/// interactions without coupling to any concrete variant.
final class ProjectedFakePresenter
    extends IVariantPresenter<FakeState, ProjectedFakeBoardView> {
  final bool resolveOnEvent;

  const ProjectedFakePresenter({this.resolveOnEvent = false});

  @override
  ProjectedFakeBoardView present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => ProjectedFakeBoardView(
    cells: state.board.cells,
    lastEvents: lastEvents,
  );

  @override
  bool hasResolutionFeedback(List<IDomainEvent> events) =>
      resolveOnEvent && events.isNotEmpty;
}

/// Async-gated [SubmitMoveUseCase] decorator for testing concurrent in-flight
/// move rejection (`UC-004 A2`).
final class DelayedSubmitMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          SubmitMoveInput<TCell, TMove, TState>,
          SubmitMoveOutput<TCell, TState>
        > {
  final SubmitMoveUseCase<TCell, TMove, TState> _inner;
  final Completer<void> gate;
  int invocationCount = 0;

  DelayedSubmitMoveUseCase({
    required this.gate,
    SubmitMoveUseCase<TCell, TMove, TState>? inner,
  }) : _inner = inner ?? SubmitMoveUseCase<TCell, TMove, TState>();

  @override
  Future<SubmitMoveOutput<TCell, TState>> call(
    SubmitMoveInput<TCell, TMove, TState> input,
  ) async {
    invocationCount += 1;
    await gate.future;
    return _inner(input);
  }
}
