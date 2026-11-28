import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/builders/piece_builder.dart';
import '../../../_support/scenarios/engine_scenario.dart';

void main() {
  Piece<HexColor> monomino([HexColor color = HexColor.yellow]) =>
      PieceBuilder<HexColor>().cell(0, 0, color).build();

  Piece<HexColor> horizontalBar2([HexColor color = HexColor.cyan]) =>
      PieceBuilder<HexColor>().cell(0, 0, color).cell(1, 0, color).build();

  /// Radius-2 board leaving only (0,0) plus 5 pairwise non-adjacent cells empty
  /// (one per q, r, and s line). Placing a monomino at (0,0) clears zero lines
  /// and leaves no two adjacent empty cells, so no 2-cell piece can fit.
  HexBoard<HexColor> isolatedGapsRadius2Board() {
    final emptyCells = <Coord>{
      const Coord(0, 0),
      const Coord(-2, 0),
      const Coord(-1, 2),
      const Coord(0, -1),
      const Coord(1, 1),
      const Coord(2, -2),
    };
    final builder = BoardBuilder.hex<HexColor>(radius: 2);
    for (final coord in HexagonShape(2).cells()) {
      if (!emptyCells.contains(coord)) {
        builder.withCell(coord, HexColor.blue);
      }
    }
    return builder.buildHex();
  }

  EngineScenario<HexColor, PlacePiece, LinesState> stagedScenario({
    required HexBoard<HexColor> board,
    required List<Piece<HexColor>?> tray,
    required int boardRadius,
    required List<Piece<HexColor>> catalog,
    int traySize = 3,
    int streak = 0,
    Score score = Score.zero,
    int moveCount = 0,
    IScoringPolicy<LinesState>? scoringPolicy,
    int seed = 1,
  }) {
    final scenario = EngineScenario.assemble(
      factory: HexaLinesFactory(
        boardRadius: boardRadius,
        traySize: traySize,
        catalog: catalog,
        scoringPolicy: scoringPolicy,
      ),
      config: EndlessConfig(seed: seed),
    );
    scenario.engine.restore(
      GameSession<LinesState>(
        state: LinesState(board: board, tray: tray, streak: streak),
        score: score,
        status: GameStatus.playing,
        moveCount: moveCount,
      ),
    );
    return scenario;
  }

  PlacePiece? findFirstLegalMove(LinesState state, {int? onlySlot}) {
    final startSlot = onlySlot ?? 0;
    final endSlot = onlySlot != null ? onlySlot + 1 : state.tray.length;
    for (var slot = startSlot; slot < endSlot; slot++) {
      final piece = state.tray[slot];
      if (piece == null) continue;
      final referenceOffset = piece.cells.keys.first;
      for (final coord in state.board.shape.cells()) {
        final origin = coord - referenceOffset;
        if (state.board.canPlace(piece, origin)) {
          return PlacePiece(slotIndex: slot, origin: origin);
        }
      }
    }
    return null;
  }

  group('Hexa Lines — session initialization & placement', () {
    test(
      'should_start_empty_radius_4_board_with_3_tray_pieces_and_zero_score_when_assembled',
      () {
        // Given / When
        final scenario = EngineScenario.assemble(
          factory: HexaLinesFactory(),
          config: const EndlessConfig(seed: 101),
        );

        // Then
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.score, equals(Score.zero));
        expect(scenario.session.moveCount, equals(0));
        expect(scenario.session.state.board.shape.cells(), hasLength(61));
        expect(scenario.session.state.board.occupiedCount, equals(0));
        expect(scenario.session.state.tray, hasLength(3));
        expect(scenario.session.state.tray.every((p) => p != null), isTrue);
        expect(scenario.session.state.streak, equals(0));
      },
    );

    test(
      'should_deal_identical_initial_trays_when_assembled_with_same_seed',
      () {
        // Given / When
        final first = EngineScenario.assemble(
          factory: HexaLinesFactory(),
          config: const EndlessConfig(seed: 2026),
        );
        final second = EngineScenario.assemble(
          factory: HexaLinesFactory(),
          config: const EndlessConfig(seed: 2026),
        );

        // Then
        expect(first.session.state.tray, equals(second.session.state.tray));
      },
    );

    test(
      'should_place_piece_null_only_chosen_slot_and_score_placed_cells_when_move_is_valid',
      () {
        // Given
        final pieceA = horizontalBar2();
        final pieceB = monomino(HexColor.yellow);
        final pieceC = monomino(HexColor.red);
        final scenario = stagedScenario(
          boardRadius: 2,
          board: BoardBuilder.hex<HexColor>(radius: 2).buildHex(),
          tray: [pieceA, pieceB, pieceC],
          catalog: [pieceA],
        );

        // When
        const move = PlacePiece(slotIndex: 1, origin: Coord(0, 0));
        final result = scenario.play(move);

        // Then
        expect(result.accepted, isTrue);
        expect(
          scenario.session.state.board.get(const Coord(0, 0)),
          equals(HexColor.yellow),
        );
        expect(scenario.session.state.tray[0], equals(pieceA));
        expect(scenario.session.state.tray[1], isNull);
        expect(scenario.session.state.tray[2], equals(pieceC));
        expect(scenario.session.score, equals(const Score(1)));
        expect(
          result.events,
          equals([
            const PiecePlaced(slotIndex: 1, origin: Coord(0, 0), cellCount: 1),
            const MovePlayed<PlacePiece>(move),
          ]),
        );
      },
    );

    test(
      'should_reject_with_invalid_move_and_preserve_session_when_slot_or_placement_is_illegal',
      () {
        // Given
        final piece = monomino(HexColor.yellow);
        final scenario = EngineScenario.assemble(
          factory: HexaLinesFactory(boardRadius: 1, catalog: [piece]),
          config: const EndlessConfig(seed: 1),
        );
        scenario.play(const PlacePiece(slotIndex: 0, origin: Coord(0, 0)));
        final snapshotBefore = scenario.session;
        final eventsBefore = scenario.events.length;

        // When
        final negativeSlot = scenario.play(
          const PlacePiece(slotIndex: -1, origin: Coord(1, 0)),
        );
        final outOfRangeSlot = scenario.play(
          const PlacePiece(slotIndex: 3, origin: Coord(1, 0)),
        );
        final emptySlot = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(1, 0)),
        );
        final outOfBounds = scenario.play(
          const PlacePiece(slotIndex: 1, origin: Coord(2, 0)),
        );
        final overlap = scenario.play(
          const PlacePiece(slotIndex: 1, origin: Coord(0, 0)),
        );

        // Then
        for (final rejected in [
          negativeSlot,
          outOfRangeSlot,
          emptySlot,
          outOfBounds,
          overlap,
        ]) {
          expect(rejected.accepted, isFalse);
          expect(rejected.rejection, equals(Rejection.invalidMove));
          expect(rejected.events, isEmpty);
        }
        expect(scenario.session, equals(snapshotBefore));
        expect(scenario.events, hasLength(eventsBefore));
      },
    );
  });

  group('Hexa Lines — line clearing, combos, streaks & scoring', () {
    test(
      'should_clear_completed_line_regardless_of_color_and_preserve_bystander_when_any_axis_fills',
      () {
        // Given — radius-2 board testing q=0, r=0, and s=0 lines with mixed
        // colors plus an untouched interior bystander at (1,1).
        final cases = <(LineAxis, List<Coord>, Coord, Coord)>[
          (
            LineAxis.q,
            const [Coord(0, -2), Coord(0, -1), Coord(0, 1), Coord(0, 2)],
            const Coord(0, 0),
            const Coord(1, 1),
          ),
          (
            LineAxis.r,
            const [Coord(-2, 0), Coord(-1, 0), Coord(1, 0), Coord(2, 0)],
            const Coord(0, 0),
            const Coord(1, 1),
          ),
          (
            LineAxis.s,
            const [Coord(-2, 2), Coord(-1, 1), Coord(1, -1), Coord(2, -2)],
            const Coord(0, 0),
            const Coord(1, 1),
          ),
        ];

        for (final (axis, prefilled, missingCoord, bystander) in cases) {
          final piece = monomino(HexColor.red);
          final board = BoardBuilder.hex<HexColor>(radius: 2).withCells({
            prefilled[0]: HexColor.blue,
            prefilled[1]: HexColor.green,
            prefilled[2]: HexColor.orange,
            prefilled[3]: HexColor.cyan,
            bystander: HexColor.purple,
          }).buildHex();
          final scenario = stagedScenario(
            boardRadius: 2,
            board: board,
            tray: [piece, piece, piece],
            catalog: [piece],
          );

          // When
          final result = scenario.play(
            PlacePiece(slotIndex: 0, origin: missingCoord),
          );

          // Then
          expect(result.accepted, isTrue);
          expect(scenario.session.state.board.occupiedCount, equals(1));
          expect(
            scenario.session.state.board.get(bystander),
            equals(HexColor.purple),
          );
          expect(scenario.session.state.streak, equals(1));
          expect(scenario.session.score, equals(const Score(11)));
          final clearedEvents = result.events.whereType<LineCleared>().toList();
          expect(clearedEvents, hasLength(1));
          expect(clearedEvents.single.line.axis, equals(axis));
          expect(clearedEvents.single.line.index, equals(0));
        }
      },
    );

    test(
      'should_clear_all_three_intersecting_axes_simultaneously_and_award_combo_bonus_when_center_completes_all_axes',
      () {
        // Given — radius-3 board with q=0, r=0, s=0 filled except (0,0), plus
        // an interior bystander at (1,1) that does not complete any axis.
        final piece = monomino(HexColor.yellow);
        final board = BoardBuilder.hex<HexColor>(radius: 3).withCells({
          const Coord(0, -3): HexColor.red,
          const Coord(0, -2): HexColor.orange,
          const Coord(0, -1): HexColor.yellow,
          const Coord(0, 1): HexColor.green,
          const Coord(0, 2): HexColor.blue,
          const Coord(0, 3): HexColor.purple,
          const Coord(-3, 0): HexColor.cyan,
          const Coord(-2, 0): HexColor.purple,
          const Coord(-1, 0): HexColor.blue,
          const Coord(1, 0): HexColor.red,
          const Coord(2, 0): HexColor.green,
          const Coord(3, 0): HexColor.orange,
          const Coord(-3, 3): HexColor.blue,
          const Coord(-2, 2): HexColor.orange,
          const Coord(-1, 1): HexColor.cyan,
          const Coord(1, -1): HexColor.purple,
          const Coord(2, -2): HexColor.red,
          const Coord(3, -3): HexColor.green,
          const Coord(1, 1): HexColor.yellow,
        }).buildHex();
        final scenario = stagedScenario(
          boardRadius: 3,
          board: board,
          tray: [piece, piece, piece],
          catalog: [piece],
        );

        // When
        final result = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then — 1 placed cell + 10 * 3^2 * 1 = 91 points; bystander untouched
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.occupiedCount, equals(1));
        expect(
          scenario.session.state.board.get(const Coord(1, 1)),
          equals(HexColor.yellow),
        );
        expect(scenario.session.state.streak, equals(1));
        expect(scenario.session.score, equals(const Score(91)));
        final clearedAxes = result.events
            .whereType<LineCleared>()
            .map((e) => e.line.axis)
            .toSet();
        expect(clearedAxes, equals({LineAxis.q, LineAxis.r, LineAxis.s}));
      },
    );

    test(
      'should_increment_streak_reset_to_zero_and_restart_at_one_when_clearing_turns_break_and_resume',
      () {
        // Given — radius-2 board staged for 4 turns:
        // Turn 1: mono at (-2,2) completes q=-2 (1 line, streak 1 -> +11 = 11)
        // Turn 2: mono at (2,0) completes q=2 & s=-2 (2 lines, streak 2 -> +81 = 92)
        // Turn 3: bar2 at (0,-2) clears nothing (streak 0 -> +2 = 94) and refills
        // Turn 4: mono at (2,-2) completes r=-2 (1 line, streak 1 -> +11 = 105)
        final bar2 = horizontalBar2();
        final mono = monomino(HexColor.yellow);
        final board = BoardBuilder.hex<HexColor>(radius: 2).withCells({
          const Coord(-2, 0): HexColor.red,
          const Coord(-2, 1): HexColor.red,
          const Coord(2, -2): HexColor.blue,
          const Coord(2, -1): HexColor.blue,
          const Coord(0, 2): HexColor.green,
          const Coord(1, 1): HexColor.green,
        }).buildHex();
        final scenario = stagedScenario(
          boardRadius: 2,
          board: board,
          tray: [mono, bar2, mono],
          catalog: [mono],
        );

        // When
        scenario.play(const PlacePiece(slotIndex: 0, origin: Coord(-2, 2)));
        final scoreTurn1 = scenario.session.score;
        final streakTurn1 = scenario.session.state.streak;

        scenario.play(const PlacePiece(slotIndex: 2, origin: Coord(2, 0)));
        final scoreTurn2 = scenario.session.score;
        final streakTurn2 = scenario.session.state.streak;

        // Turn 3 places bar2 at (0,-2),(1,-2), empties tray (refills with mono), resets streak
        scenario.play(const PlacePiece(slotIndex: 1, origin: Coord(0, -2)));
        final scoreTurn3 = scenario.session.score;
        final streakTurn3 = scenario.session.state.streak;

        // Turn 4 completes r=-2 ((0,-2), (1,-2), (2,-2)) -> streak restarts at 1
        scenario.play(const PlacePiece(slotIndex: 0, origin: Coord(2, -2)));
        final scoreTurn4 = scenario.session.score;
        final streakTurn4 = scenario.session.state.streak;

        // Then
        expect(scoreTurn1, equals(const Score(11)));
        expect(streakTurn1, equals(1));
        expect(scoreTurn2, equals(const Score(92)));
        expect(streakTurn2, equals(2));
        expect(scoreTurn3, equals(const Score(94)));
        expect(streakTurn3, equals(0));
        expect(scoreTurn4, equals(const Score(105)));
        expect(streakTurn4, equals(1));
      },
    );

    test(
      'should_scale_turn_score_when_composed_with_bonus_multiplier_decorator',
      () {
        // Given
        final piece = monomino(HexColor.yellow);
        final board = BoardBuilder.hex<HexColor>(radius: 1).withCells({
          const Coord(-1, 0): HexColor.cyan,
          const Coord(1, 0): HexColor.cyan,
        }).buildHex();
        final scenario = stagedScenario(
          boardRadius: 1,
          board: board,
          tray: [piece, piece, piece],
          catalog: [piece],
          scoringPolicy: BonusMultiplierDecorator<LinesState>(
            inner: const HexaLinesScoringPolicy(),
            multiplier: 2,
          ),
        );

        // When — base delta = 1 + 10 * 1^2 * 1 = 11, doubled = 22
        scenario.play(const PlacePiece(slotIndex: 0, origin: Coord(0, 0)));

        // Then
        expect(scenario.session.score, equals(const Score(22)));
      },
    );
  });

  group('Hexa Lines — tray replenishment, defeat detection & invariants', () {
    test(
      'should_refill_tray_from_same_rng_stream_without_repeating_initial_deal_when_all_slots_emptied',
      () {
        // Given
        final firstRun = EngineScenario.assemble(
          factory: HexaLinesFactory(),
          config: const EndlessConfig(seed: 12345),
        );
        final secondRun = EngineScenario.assemble(
          factory: HexaLinesFactory(),
          config: const EndlessConfig(seed: 12345),
        );
        final initialTray = firstRun.session.state.tray;

        // When — place all 3 slots in both runs
        late TurnResult<LinesState> thirdMoveResult;
        for (var slot = 0; slot < 3; slot++) {
          final move = findFirstLegalMove(firstRun.session.state, onlySlot: slot)!;
          thirdMoveResult = firstRun.play(move);
          secondRun.play(move);
        }

        // Then
        final refilledTray = firstRun.session.state.tray;
        expect(refilledTray, hasLength(3));
        expect(refilledTray.every((p) => p != null), isTrue);
        expect(refilledTray, equals(secondRun.session.state.tray));
        expect(refilledTray, isNot(equals(initialTray)));

        final refillEvents = thirdMoveResult.events
            .whereType<TrayRefilled>()
            .toList();
        expect(refillEvents, hasLength(1));
        expect(refillEvents.single.pieces, equals(refilledTray));
      },
    );

    test(
      'should_deal_and_refill_custom_tray_size_when_factory_overrides_tray_size',
      () {
        // Given
        final mono = monomino(HexColor.yellow);
        final scenario = EngineScenario.assemble(
          factory: HexaLinesFactory(
            boardRadius: 2,
            traySize: 2,
            catalog: [mono],
          ),
          config: const EndlessConfig(seed: 5),
        );

        // When
        expect(scenario.session.state.tray, hasLength(2));
        scenario.play(const PlacePiece(slotIndex: 0, origin: Coord(0, 0)));
        final secondResult = scenario.play(
          const PlacePiece(slotIndex: 1, origin: Coord(1, 0)),
        );

        // Then
        expect(scenario.session.state.tray, equals([mono, mono]));
        final refillEvents = secondResult.events
            .whereType<TrayRefilled>()
            .toList();
        expect(refillEvents, hasLength(1));
        expect(refillEvents.single.pieces, hasLength(2));
      },
    );

    test(
      'should_clear_line_and_refill_tray_preserving_incremented_streak_when_last_piece_clears_a_line',
      () {
        // Given
        final mono = monomino(HexColor.yellow);
        final board = BoardBuilder.hex<HexColor>(radius: 1).withCells({
          const Coord(-1, 0): HexColor.red,
          const Coord(1, 0): HexColor.blue,
        }).buildHex();
        final scenario = stagedScenario(
          boardRadius: 1,
          board: board,
          tray: [null, null, mono],
          catalog: [mono],
          streak: 1,
          score: const Score(11),
          moveCount: 1,
          seed: 7,
        );

        // When
        final result = scenario.play(
          const PlacePiece(slotIndex: 2, origin: Coord(0, 0)),
        );

        // Then — streak -> 2, delta = 1 + 10 * 1^2 * 2 = 21 -> total 32, then refill
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.occupiedCount, equals(0));
        expect(scenario.session.state.streak, equals(2));
        expect(scenario.session.score, equals(const Score(32)));
        expect(scenario.session.state.tray, equals([mono, mono, mono]));
        expect(result.events.whereType<LineCleared>(), hasLength(1));
        expect(result.events.whereType<TrayRefilled>(), hasLength(1));
      },
    );

    test(
      'should_declare_game_over_mid_tray_when_remaining_pieces_cannot_fit',
      () {
        // Given
        final mono = monomino(HexColor.yellow);
        final bar2 = horizontalBar2();
        final scenario = stagedScenario(
          boardRadius: 2,
          board: isolatedGapsRadius2Board(),
          tray: [mono, bar2, null],
          catalog: [bar2],
        );

        // When
        final result = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(result.events.whereType<GameOver>(), hasLength(1));
        expect(result.events.whereType<Victory>(), isEmpty);
      },
    );

    test(
      'should_declare_game_over_after_refill_when_new_tray_cannot_fit',
      () {
        // Given
        final mono = monomino(HexColor.yellow);
        final bar2 = horizontalBar2();
        final scenario = stagedScenario(
          boardRadius: 2,
          board: isolatedGapsRadius2Board(),
          tray: [null, null, mono],
          catalog: [bar2],
        );

        // When
        final result = scenario.play(
          const PlacePiece(slotIndex: 2, origin: Coord(0, 0)),
        );

        // Then
        expect(result.accepted, isTrue);
        expect(result.events.whereType<TrayRefilled>(), hasLength(1));
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(result.events.whereType<GameOver>(), hasLength(1));
      },
    );

    test(
      'should_remain_playing_when_non_origin_custom_piece_fits_an_empty_cell',
      () {
        // Given — 1-cell piece offset at (5,5) (does not contain Coord(0,0))
        final offsetMono = PieceBuilder<HexColor>()
            .cell(5, 5, HexColor.purple)
            .build();
        final mono = monomino(HexColor.yellow);
        final scenario = stagedScenario(
          boardRadius: 2,
          board: isolatedGapsRadius2Board(),
          tray: [mono, offsetMono, null],
          catalog: [offsetMono],
        );

        // When — placing mono leaves (-2,0) empty, reachable via origin (-7,-5)
        final firstResult = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        final secondResult = scenario.play(
          const PlacePiece(slotIndex: 1, origin: Coord(-7, -5)),
        );

        // Then
        expect(firstResult.accepted, isTrue);
        expect(secondResult.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
      },
    );

    test(
      'should_declare_game_over_when_non_origin_custom_piece_cannot_fit',
      () {
        // Given — 2-cell piece offset at (5,5),(6,5) cannot fit isolated gaps
        final offsetBar = PieceBuilder<HexColor>()
            .cell(5, 5, HexColor.cyan)
            .cell(6, 5, HexColor.cyan)
            .build();
        final mono = monomino(HexColor.yellow);
        final scenario = stagedScenario(
          boardRadius: 2,
          board: isolatedGapsRadius2Board(),
          tray: [mono, offsetBar, null],
          catalog: [offsetBar],
        );

        // When
        final result = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(result.events.whereType<GameOver>(), hasLength(1));
      },
    );

    test(
      'should_reject_moves_while_paused_and_accept_when_resumed',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: HexaLinesFactory(boardRadius: 2, catalog: [monomino()]),
          config: const EndlessConfig(seed: 1),
        );

        // When
        scenario.pause();
        final rejectedWhilePaused = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );
        scenario.resume();
        final acceptedAfterResume = scenario.play(
          const PlacePiece(slotIndex: 0, origin: Coord(0, 0)),
        );

        // Then
        expect(rejectedWhilePaused.accepted, isFalse);
        expect(rejectedWhilePaused.rejection, equals(Rejection.enginePaused));
        expect(acceptedAfterResume.accepted, isTrue);
      },
    );

    test(
      'should_preserve_domain_invariants_when_playing_seeded_multi_turn_session',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: HexaLinesFactory(boardRadius: 2),
          config: const EndlessConfig(seed: 42),
        );
        final shape = scenario.session.state.board.shape;
        var previousScore = Score.zero;
        var previousMoveCount = 0;

        // When
        const maxTurns = 300;
        for (var turn = 0; turn < maxTurns; turn++) {
          if (scenario.session.status != GameStatus.playing) {
            break;
          }
          final stateBefore = scenario.session.state;
          final boardCellsBefore = Map<Coord, HexColor>.of(
            stateBefore.board.cells,
          );
          final nextMove = findFirstLegalMove(stateBefore);
          expect(nextMove, isNotNull);

          final result = scenario.play(nextMove!);

          // Then — per-turn invariants
          expect(result.accepted, isTrue);
          expect(stateBefore.board.cells, equals(boardCellsBefore));
          expect(
            scenario.session.score.value,
            greaterThan(previousScore.value),
          );
          previousScore = scenario.session.score;
          expect(scenario.session.moveCount, equals(previousMoveCount + 1));
          previousMoveCount = scenario.session.moveCount;
          for (final coord in scenario.session.state.board.cells.keys) {
            expect(shape.contains(coord), isTrue);
          }
          expect(scenario.session.state.tray, hasLength(3));
          expect(scenario.session.state.isTrayEmpty, isFalse);
          expect(scenario.session.status, isNot(equals(GameStatus.won)));
        }

        expect(scenario.session.status, equals(GameStatus.lost));
        expect(scenario.events.whereType<GameOver>(), hasLength(1));
      },
    );
  });
}
