import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../../_support/builders/level_config_builder.dart';
import '../../../_support/builders/piece_builder.dart';
import '../../../_support/fakes/fake_clock.dart';
import '../../../_support/fakes/fake_fit_level_catalog.dart';
import '../../../_support/scenarios/engine_scenario.dart';

/// Placeholder payload proving the factory re-stamps ids by level order.
const _anyId = PieceId(99);

Piece<PieceId> _domino() =>
    PieceBuilder<PieceId>().cell(0, 0, _anyId).cell(1, 0, _anyId).build();

/// Domino with cells at `(0,0)` and [other], stamped with [id].
Piece<PieceId> _dominoAs(PieceId id, Coord other) =>
    PieceBuilder<PieceId>().cell(0, 0, id).cell(other.q, other.r, id).build();

Piece<PieceId> _mono() => PieceBuilder<PieceId>().cell(0, 0, _anyId).build();

/// Shape: (0,0) (1,0) (2,0) (0,1). Pieces: #0 domino, #1 mono, #2 mono.
/// One solution: #0 at (0,0), #1 at (2,0), #2 at (0,1).
LevelConfig<PieceId> _level({String id = 'fit_1'}) =>
    LevelConfigBuilder<PieceId>()
        .withId(id)
        .withShape(
          CustomShape(const [
            Coord(0, 0),
            Coord(1, 0),
            Coord(2, 0),
            Coord(0, 1),
          ]),
        )
        .withPiece(_domino())
        .withPiece(_mono())
        .withPiece(_mono())
        .build();

EngineScenario<PieceId, FitMove, FitState> _assemble({
  LevelConfig<PieceId>? config,
  FakeClock? clock,
}) => EngineScenario.assemble(
  factory: HexaFitFactory(catalog: const FakeFitLevelCatalog()),
  config: config ?? _level(),
  clock: clock ?? FakeClock(),
);

void main() {
  group('Hexa Fit — level initialization', () {
    test(
      'should_expose_hexa_fit_timed_level_metadata_when_factory_is_created',
      () {
        // Given / When
        final factory = HexaFitFactory(catalog: const FakeFitLevelCatalog());

        // Then
        expect(factory.gameId, equals('hexa_fit'));
        expect(factory.mode, equals(GameMode.levels));
        expect(factory.isTimed, isTrue);
        expect(factory.createPieceSource(_level(), SeededRandom(1)), isNull);
      },
    );

    test('should_start_with_empty_board_and_all_pieces_in_pool_when_level_is_assembled', () {
      // Given / When
      final scenario = _assemble();

      // Then
      final state = scenario.session.state;
      expect(scenario.session.status, equals(GameStatus.playing));
      expect(scenario.session.score, equals(Score.zero));
      expect(scenario.session.moveCount, equals(0));
      expect(state.board.occupiedCount, equals(0));
      expect(state.board.shape.cells(), hasLength(4));
      expect(state.placed, isEmpty);
      expect(
        state.pool.keys,
        unorderedEquals(const [PieceId(0), PieceId(1), PieceId(2)]),
      );
      expect(
        state.pool[const PieceId(0)],
        equals(
          PieceBuilder<PieceId>()
              .cell(0, 0, const PieceId(0))
              .cell(1, 0, const PieceId(0))
              .build(),
        ),
      );
    });

    test('should_reject_assembly_when_config_is_not_a_level_config', () {
      // Given
      final factory = HexaFitFactory(catalog: const FakeFitLevelCatalog());

      // When / Then
      expect(
        () => factory.createInitialState(const EndlessConfig(seed: 1)),
        throwsArgumentError,
      );
    });

    test(
      'should_stamp_piece_ids_by_order_when_level_pieces_carry_other_payloads',
      () {
        // Given: a level loaded with untyped payloads (e.g. from JSON)
        final config = LevelConfigBuilder<Object?>()
            .withShape(CustomShape(const [Coord(0, 0), Coord(1, 0)]))
            .withPiece(PieceBuilder<Object?>().cell(0, 0, 'a').build())
            .withPiece(PieceBuilder<Object?>().cell(0, 0, null).build())
            .build();

        // When
        final state = HexaFitFactory(catalog: const FakeFitLevelCatalog())
            .createInitialState(config);

        // Then
        expect(
          state.pool,
          equals({
            const PieceId(0): PieceBuilder<PieceId>()
                .cell(0, 0, const PieceId(0))
                .build(),
            const PieceId(1): PieceBuilder<PieceId>()
                .cell(0, 0, const PieceId(1))
                .build(),
          }),
        );
      },
    );

    test('should_reject_assembly_when_level_has_no_pieces', () {
      // Given
      final config = LevelConfigBuilder<PieceId>()
          .withShape(CustomShape(const [Coord(0, 0)]))
          .build();

      // When / Then
      expect(() => _assemble(config: config), throwsArgumentError);
    });

    test('should_reject_assembly_when_piece_area_differs_from_shape_area', () {
      // Given: 4-cell shape, pieces totalling 3 cells
      final config = LevelConfigBuilder<PieceId>()
          .withShape(
            CustomShape(const [
              Coord(0, 0),
              Coord(1, 0),
              Coord(2, 0),
              Coord(0, 1),
            ]),
          )
          .withPiece(_domino())
          .withPiece(_mono())
          .build();

      // When / Then
      expect(() => _assemble(config: config), throwsArgumentError);
    });
  });

  group('Hexa Fit — placing pieces', () {
    test('should_cover_cells_with_piece_id_and_move_piece_out_of_pool_when_place_fits', () {
      // Given
      final scenario = _assemble();

      // When
      final result = scenario.play(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      );

      // Then
      expect(result.accepted, isTrue);
      final state = scenario.session.state;
      expect(state.board.get(const Coord(0, 0)), equals(const PieceId(0)));
      expect(state.board.get(const Coord(1, 0)), equals(const PieceId(0)));
      expect(state.board.occupiedCount, equals(2));
      expect(state.pool.keys, isNot(contains(const PieceId(0))));
      expect(state.placed[const PieceId(0)]?.origin, equals(const Coord(0, 0)));
      expect(scenario.session.moveCount, equals(1));
      expect(
        result.events,
        contains(
          FitPiecePlaced(
            pieceId: const PieceId(0),
            coords: const [Coord(0, 0), Coord(1, 0)],
          ),
        ),
      );
    });

    test('should_reject_with_out_of_shape_when_piece_overflows_shape_edge', () {
      // Given
      final scenario = _assemble();
      final before = scenario.session;

      // When: domino at (2,0) would cover (3,0), outside the shape
      final result = scenario.play(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(2, 0)),
      );

      // Then
      expect(
        result.rejection,
        equals(
          const Rejection('hexa_fit.out_of_shape', details: {'pieceId': 0}),
        ),
      );
      expect(scenario.session, equals(before));
    });

    test('should_reject_with_overlap_when_piece_covers_occupied_cell', () {
      // Given
      final scenario = _assemble()
        ..play(const FitPlacePiece(pieceId: PieceId(1), origin: Coord(1, 0)));
      final before = scenario.session;

      // When
      final result = scenario.play(
        const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      );

      // Then
      expect(
        result.rejection,
        equals(const Rejection('hexa_fit.overlap', details: {'pieceId': 0})),
      );
      expect(scenario.session, equals(before));
    });

    test(
      'should_reject_with_piece_not_in_pool_when_piece_is_already_placed',
      () {
        // Given
        final scenario = _assemble()
          ..play(const FitPlacePiece(pieceId: PieceId(1), origin: Coord(2, 0)));

        // When
        final result = scenario.play(
          const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
        );

        // Then
        expect(
          result.rejection,
          equals(
            const Rejection(
              'hexa_fit.piece_not_in_pool',
              details: {'pieceId': 1},
            ),
          ),
        );
      },
    );

    test('should_reject_with_unknown_piece_when_id_is_not_in_level', () {
      // Given
      final scenario = _assemble();

      // When
      final results = scenario.playAll(const [
        FitPlacePiece(pieceId: PieceId(7), origin: Coord(0, 0)),
        FitRemovePiece(pieceId: PieceId(7)),
        FitRotatePiece(pieceId: PieceId(7), steps: 1),
      ]);

      // Then
      for (final result in results) {
        expect(
          result.rejection,
          equals(
            const Rejection('hexa_fit.unknown_piece', details: {'pieceId': 7}),
          ),
        );
      }
      expect(scenario.session.moveCount, equals(0));
    });
  });

  group('Hexa Fit — removing pieces', () {
    test(
      'should_free_cells_and_return_piece_to_pool_when_placed_piece_is_removed',
      () {
        // Given
        final scenario = _assemble()
          ..play(const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)));

        // When
        final result = scenario.play(const FitRemovePiece(pieceId: PieceId(0)));

        // Then
        expect(result.accepted, isTrue);
        final state = scenario.session.state;
        expect(state.board.occupiedCount, equals(0));
        expect(state.placed, isEmpty);
        expect(state.pool.keys, contains(const PieceId(0)));
        expect(scenario.session.moveCount, equals(2));
        expect(
          result.events,
          contains(
            FitPieceRemoved(
              pieceId: const PieceId(0),
              coords: const [Coord(0, 0), Coord(1, 0)],
            ),
          ),
        );
      },
    );

    test('should_reject_with_piece_not_placed_when_removing_pool_piece', () {
      // Given
      final scenario = _assemble();

      // When
      final result = scenario.play(const FitRemovePiece(pieceId: PieceId(0)));

      // Then
      expect(
        result.rejection,
        equals(
          const Rejection('hexa_fit.piece_not_placed', details: {'pieceId': 0}),
        ),
      );
    });

    test('should_return_piece_with_board_orientation_when_rotated_piece_is_removed', () {
      // Given: domino rotated 60° clockwise then placed covering (0,0),(0,1)
      final scenario = _assemble()
        ..playAll(const [
          FitRotatePiece(pieceId: PieceId(0), steps: 1),
          FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        ]);

      // When
      scenario.play(const FitRemovePiece(pieceId: PieceId(0)));

      // Then
      expect(
        scenario.session.state.pool[const PieceId(0)],
        equals(_dominoAs(const PieceId(0), const Coord(0, 1))),
      );
    });
  });

  group('Hexa Fit — rotating pieces', () {
    test('should_rotate_pool_piece_60_degrees_clockwise_when_steps_is_one', () {
      // Given
      final scenario = _assemble();

      // When
      final result = scenario.play(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );

      // Then
      expect(result.accepted, isTrue);
      expect(
        scenario.session.state.pool[const PieceId(0)],
        equals(_dominoAs(const PieceId(0), const Coord(0, 1))),
      );
      expect(scenario.session.moveCount, equals(1));
      expect(
        result.events,
        contains(const FitPieceRotated(pieceId: PieceId(0), steps: 1)),
      );
    });

    test('should_rotate_counter_clockwise_and_report_signed_steps_when_steps_is_negative', () {
      // Given
      final scenario = _assemble();

      // When
      final result = scenario.play(
        const FitRotatePiece(pieceId: PieceId(0), steps: -1),
      );

      // Then: (1,0) turned 60° counter-clockwise is (1,-1)
      expect(
        scenario.session.state.pool[const PieceId(0)],
        equals(_dominoAs(const PieceId(0), const Coord(1, -1))),
      );
      expect(
        result.events,
        contains(const FitPieceRotated(pieceId: PieceId(0), steps: -1)),
      );
    });

    test(
      'should_report_shortest_signed_steps_when_rotation_exceeds_half_turn',
      () {
        // Given
        final scenario = _assemble();

        // When
        final results = scenario.playAll(const [
          FitRotatePiece(pieceId: PieceId(0), steps: 4),
          FitRotatePiece(pieceId: PieceId(0), steps: 7),
          FitRotatePiece(pieceId: PieceId(0), steps: -3),
        ]);

        // Then: 4 → -2, 7 → 1, -3 → 3 (half turn reported clockwise)
        expect(
          results.map(
            (r) => r.events.whereType<FitPieceRotated>().single.steps,
          ),
          equals([-2, 1, 3]),
        );
      },
    );

    test('should_restore_original_orientation_when_rotated_six_times', () {
      // Given
      final scenario = _assemble();
      final original = scenario.session.state.pool[const PieceId(0)];

      // When
      final results = scenario.playAll(
        List.filled(6, const FitRotatePiece(pieceId: PieceId(0), steps: 1)),
      );

      // Then
      expect(results.every((r) => r.accepted), isTrue);
      expect(scenario.session.state.pool[const PieceId(0)], equals(original));
      expect(scenario.session.moveCount, equals(6));
    });

    test('should_reject_with_no_op_rotation_when_steps_is_multiple_of_six', () {
      // Given
      final scenario = _assemble();

      // When
      final results = scenario.playAll(const [
        FitRotatePiece(pieceId: PieceId(0), steps: 0),
        FitRotatePiece(pieceId: PieceId(0), steps: 6),
        FitRotatePiece(pieceId: PieceId(0), steps: -12),
      ]);

      // Then
      for (final result in results) {
        expect(
          result.rejection,
          equals(
            const Rejection('hexa_fit.no_op_rotation', details: {'pieceId': 0}),
          ),
        );
      }
      expect(scenario.session.moveCount, equals(0));
    });

    test('should_reject_with_piece_not_in_pool_when_rotating_placed_piece', () {
      // Given
      final scenario = _assemble()
        ..play(const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)));

      // When
      final result = scenario.play(
        const FitRotatePiece(pieceId: PieceId(0), steps: 1),
      );

      // Then
      expect(
        result.rejection,
        equals(
          const Rejection(
            'hexa_fit.piece_not_in_pool',
            details: {'pieceId': 0},
          ),
        ),
      );
    });
  });

  group('Hexa Fit — victory & scoring', () {
    const solution = [
      FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      FitPlacePiece(pieceId: PieceId(1), origin: Coord(2, 0)),
      FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 1)),
    ];

    test('should_stay_playing_with_zero_score_when_shape_has_gaps', () {
      // Given
      final scenario = _assemble();

      // When
      scenario.playAll(solution.take(2));

      // Then
      expect(scenario.session.status, equals(GameStatus.playing));
      expect(scenario.session.score, equals(Score.zero));
    });

    test(
      'should_win_and_score_shape_area_when_every_shape_cell_is_covered',
      () {
        // Given
        final scenario = _assemble();

        // When
        scenario.playAll(solution);

        // Then
        expect(scenario.session.status, equals(GameStatus.won));
        expect(scenario.session.score, equals(const Score(4)));
        expect(scenario.session.state.pool, isEmpty);
        expect(scenario.session.moveCount, equals(3));
      },
    );

    test('should_never_lose_when_pieces_are_placed_in_a_dead_end', () {
      // Given: domino placed so no remaining cells form a domino-free solution
      final scenario = _assemble();

      // When
      scenario.playAll(const [
        FitPlacePiece(pieceId: PieceId(1), origin: Coord(1, 0)),
        FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 0)),
      ]);

      // Then: domino cannot fit (2,0)+(0,1), yet the game is still playing
      expect(scenario.session.status, equals(GameStatus.playing));
    });
  });

  group('Hexa Fit — undo / redo', () {
    const moves = [
      FitRotatePiece(pieceId: PieceId(0), steps: 1),
      FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
      FitPlacePiece(pieceId: PieceId(1), origin: Coord(1, 0)),
      FitRemovePiece(pieceId: PieceId(0)),
      FitPlacePiece(pieceId: PieceId(2), origin: Coord(2, 0)),
    ];

    test('should_restore_initial_session_when_every_move_is_undone', () {
      // Given
      final scenario = _assemble();
      final initial = scenario.session;
      scenario.playAll(moves);

      // When
      final undone = [for (var i = 0; i < moves.length; i++) scenario.undo()];

      // Then
      expect(undone, everyElement(isTrue));
      expect(scenario.session, equals(initial));
      expect(scenario.undoable!.canUndo, isFalse);
    });

    test('should_replay_to_final_session_when_every_undone_move_is_redone', () {
      // Given
      final scenario = _assemble()..playAll(moves);
      final last = scenario.session;
      for (var i = 0; i < moves.length; i++) {
        scenario.undo();
      }

      // When
      final redone = [for (var i = 0; i < moves.length; i++) scenario.redo()];

      // Then
      expect(redone, everyElement(isTrue));
      expect(scenario.session, equals(last));
    });

    test('should_undo_every_move_when_history_is_much_deeper_than_one', () {
      // Given: 60 accepted rotations, far beyond Hexa Merge's limit of 1
      final scenario = _assemble();
      final initial = scenario.session;
      scenario.playAll(
        List.filled(60, const FitRotatePiece(pieceId: PieceId(0), steps: 1)),
      );

      // When
      var undone = 0;
      while (scenario.undo()) {
        undone++;
      }

      // Then
      expect(undone, equals(60));
      expect(scenario.session, equals(initial));
    });

    test('should_do_nothing_when_undo_is_requested_with_empty_history', () {
      // Given
      final scenario = _assemble();
      final initial = scenario.session;

      // When
      final undone = scenario.undo();

      // Then
      expect(undone, isFalse);
      expect(scenario.session, equals(initial));
    });

    test('should_discard_redo_history_when_new_move_follows_undo', () {
      // Given
      final scenario = _assemble()..playAll(moves.take(2));
      scenario.undo();

      // When
      scenario.play(
        const FitPlacePiece(pieceId: PieceId(1), origin: Coord(2, 0)),
      );

      // Then
      expect(scenario.undoable!.canRedo, isFalse);
      expect(scenario.redo(), isFalse);
    });

    test('should_leave_previous_state_untouched_when_move_is_applied', () {
      // Given
      final scenario = _assemble();
      final before = scenario.session.state;
      final beforeCopy = FitState(
        board: before.board.copy(),
        pool: before.pool,
        placed: before.placed,
      );

      // When
      scenario.playAll(moves);

      // Then
      expect(before, equals(beforeCopy));
      expect(before.board.occupiedCount, equals(0));
      expect(before.pool, hasLength(3));
    });
  });

  group('Hexa Fit — timing', () {
    test('should_exclude_paused_time_from_elapsed_when_level_is_paused', () {
      // Given
      final clock = FakeClock();
      final scenario = _assemble(clock: clock);

      // When
      clock.advance(const Duration(seconds: 10));
      scenario.pause();
      clock.advance(const Duration(seconds: 30));
      scenario.resume();
      clock.advance(const Duration(seconds: 5));

      // Then
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 15)));
    });

    test('should_freeze_elapsed_time_when_level_is_won', () {
      // Given
      final clock = FakeClock();
      final scenario = _assemble(clock: clock);
      clock.advance(const Duration(seconds: 20));

      // When
      scenario.playAll(const [
        FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        FitPlacePiece(pieceId: PieceId(1), origin: Coord(2, 0)),
        FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 1)),
      ]);
      clock.advance(const Duration(minutes: 5));

      // Then
      expect(scenario.timed!.elapsed(), equals(const Duration(seconds: 20)));
    });
  });
}
