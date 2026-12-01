import '../../engine/core/game_status.dart';
import '../../engine/core/rejection.dart';
import '../../engine/core/transition.dart';
import '../../engine/core/validation_result.dart';
import '../../engine/rules/game_rules.dart';
import 'fit_move.dart';
import 'fit_state.dart';
import 'hexa_fit_events.dart';
import 'piece_id.dart';

/// Rule strategy for Hexa Fit exact-cover levels.
final class HexaFitRules implements IGameRules<PieceId, FitMove, FitState> {
  const HexaFitRules();

  static const String unknownPieceCode = 'hexa_fit.unknown_piece';
  static const String pieceNotInPoolCode = 'hexa_fit.piece_not_in_pool';
  static const String pieceNotPlacedCode = 'hexa_fit.piece_not_placed';
  static const String outOfShapeCode = 'hexa_fit.out_of_shape';
  static const String overlapCode = 'hexa_fit.overlap';
  static const String noOpRotationCode = 'hexa_fit.no_op_rotation';

  @override
  ValidationResult validate(FitState state, FitMove move) {
    final id = move.pieceId;
    if (!state.contains(id)) {
      return _reject(unknownPieceCode, id);
    }
    return switch (move) {
      FitPlacePiece() => _validatePlace(state, move),
      FitRemovePiece() =>
        state.placed.containsKey(id)
            ? const ValidationResult.valid()
            : _reject(pieceNotPlacedCode, id),
      FitRotatePiece() => _validateRotate(state, move),
    };
  }

  ValidationResult _validatePlace(FitState state, FitPlacePiece move) {
    final piece = state.pool[move.pieceId];
    if (piece == null) {
      return _reject(pieceNotInPoolCode, move.pieceId);
    }
    final shape = state.board.shape;
    final coords = PlacedPiece(piece: piece, origin: move.origin).coords;
    if (!coords.every(shape.contains)) {
      return _reject(outOfShapeCode, move.pieceId);
    }
    if (!coords.every(state.board.isEmpty)) {
      return _reject(overlapCode, move.pieceId);
    }
    return const ValidationResult.valid();
  }

  ValidationResult _validateRotate(FitState state, FitRotatePiece move) {
    if (!state.pool.containsKey(move.pieceId)) {
      return _reject(pieceNotInPoolCode, move.pieceId);
    }
    if (_normalisedSteps(state, move) == 0) {
      return _reject(noOpRotationCode, move.pieceId);
    }
    return const ValidationResult.valid();
  }

  Transition<FitState> _rotate(FitState state, FitRotatePiece move) {
    final steps = _normalisedSteps(state, move);
    final rotated = state.pool[move.pieceId]!.rotate(
      steps,
      state.board.topology,
    );
    return Transition<FitState>(
      state: FitState(
        board: state.board,
        pool: {...state.pool, move.pieceId: rotated},
        placed: state.placed,
      ),
      events: [
        FitPieceRotated(
          pieceId: move.pieceId,
          steps: _shortestSignedSteps(state, steps),
        ),
      ],
    );
  }

  /// Maps normalised [steps] (`1..n-1`) to the equivalent signed turn of
  /// smallest magnitude, e.g. `5 → -1`, `4 → -2`; a half turn stays positive.
  static int _shortestSignedSteps(FitState state, int steps) {
    final full = state.board.topology.rotationSteps;
    return steps * 2 > full ? steps - full : steps;
  }

  static int _normalisedSteps(FitState state, FitRotatePiece move) =>
      move.steps % state.board.topology.rotationSteps;

  Transition<FitState> _remove(FitState state, FitRemovePiece move) {
    final placedPiece = state.placed[move.pieceId]!;
    final coords = placedPiece.coords.toList(growable: false);
    var board = state.board;
    for (final coord in coords) {
      board = board.without(coord);
    }
    return Transition<FitState>(
      state: FitState(
        board: board,
        pool: {...state.pool, move.pieceId: placedPiece.piece},
        placed: Map.of(state.placed)..remove(move.pieceId),
      ),
      events: [FitPieceRemoved(pieceId: move.pieceId, coords: coords)],
    );
  }

  static ValidationResult _reject(String code, PieceId id) =>
      ValidationResult.rejected(
        Rejection(code, details: {'pieceId': id.value}),
      );

  @override
  Transition<FitState> apply(FitState state, FitMove move) => switch (move) {
    FitPlacePiece() => _place(state, move),
    FitRemovePiece() => _remove(state, move),
    FitRotatePiece() => _rotate(state, move),
  };

  Transition<FitState> _place(FitState state, FitPlacePiece move) {
    final piece = state.pool[move.pieceId]!;
    final placedPiece = PlacedPiece(piece: piece, origin: move.origin);
    return Transition<FitState>(
      state: FitState(
        board: state.board.place(piece, move.origin),
        pool: Map.of(state.pool)..remove(move.pieceId),
        placed: {...state.placed, move.pieceId: placedPiece},
      ),
      events: [
        FitPiecePlaced(pieceId: move.pieceId, coords: placedPiece.coords),
      ],
    );
  }

  @override
  Transition<FitState>? resolveStep(FitState state) => null;

  @override
  GameStatus evaluate(FitState state) =>
      state.board.isFull ? GameStatus.won : GameStatus.playing;
}
