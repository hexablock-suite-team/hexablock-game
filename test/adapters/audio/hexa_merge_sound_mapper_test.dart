import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/builders/board_builder.dart';
import '../../_support/fakes/fake_audio_service.dart';

void main() {
  group('HexaMergeSoundMapper', () {
    test('should_emit_tile_slide_when_tiles_slid_without_merge', () {
      // Given
      const mapper = HexaMergeSoundMapper();
      final events = <IDomainEvent>[
        const MovePlayed<Slide>(Slide(HexDirection.e)),
        TilesSlid<Tile>(
          direction: HexDirection.e,
          movements: <TileMovement<Tile>>[
            TileMovement<Tile>(
              from: const Coord(-1, 0),
              to: const Coord(2, 0),
              tile: Tile(2),
            ),
          ],
        ),
        TileSpawned<Tile>(at: const Coord(0, 0), tile: Tile(2)),
      ];

      // When
      final cues = mapper.map(events);

      // Then
      expect(cues, equals(const <SoundCue>[HexaMergeSoundCues.tileSlide]));
    });

    test(
      'should_emit_single_tile_merge_and_suppress_slide_when_one_tile_merged',
      () {
        // Given
        const mapper = HexaMergeSoundMapper();
        final events = <IDomainEvent>[
          const MovePlayed<Slide>(Slide(HexDirection.e)),
          TilesSlid<Tile>(
            direction: HexDirection.e,
            movements: <TileMovement<Tile>>[
              TileMovement<Tile>(
                from: const Coord(0, 0),
                to: const Coord(2, 0),
                tile: Tile(2),
              ),
              TileMovement<Tile>(
                from: const Coord(-1, 0),
                to: const Coord(2, 0),
                tile: Tile(2),
              ),
            ],
          ),
          TileMerged<Tile>(
            at: const Coord(2, 0),
            result: Tile(4),
            firstSource: const Coord(0, 0),
            secondSource: const Coord(-1, 0),
          ),
          TileSpawned<Tile>(at: const Coord(-2, 0), tile: Tile(2)),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaMergeSoundCues.tileMerge]));
      },
    );

    test(
      'should_coalesce_multiple_merges_into_single_tile_merge_when_multi_merge_chain_occurs',
      () {
        // Given — Two parallel lines merging during a single slide turn
        const mapper = HexaMergeSoundMapper();
        final events = <IDomainEvent>[
          const MovePlayed<Slide>(Slide(HexDirection.e)),
          TilesSlid<Tile>(
            direction: HexDirection.e,
            movements: <TileMovement<Tile>>[
              TileMovement<Tile>(
                from: const Coord(-1, 0),
                to: const Coord(2, 0),
                tile: Tile(2),
              ),
            ],
          ),
          TileMerged<Tile>(
            at: const Coord(2, 0),
            result: Tile(4),
            firstSource: const Coord(0, 0),
            secondSource: const Coord(-1, 0),
          ),
          TileMerged<Tile>(
            at: const Coord(1, 1),
            result: Tile(8),
            firstSource: const Coord(0, 1),
            secondSource: const Coord(-1, 1),
          ),
          TileMerged<Tile>(
            at: const Coord(2, -1),
            result: Tile(16),
            firstSource: const Coord(1, -1),
            secondSource: const Coord(0, -1),
          ),
          TileSpawned<Tile>(at: const Coord(-2, 0), tile: Tile(2)),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(cues, equals(const <SoundCue>[HexaMergeSoundCues.tileMerge]));
      },
    );

    test(
      'should_remain_silent_when_only_tile_spawned_or_non_merge_events_received',
      () {
        // Given
        const mapper = HexaMergeSoundMapper();
        final events = <IDomainEvent>[
          const MovePlayed<Slide>(Slide(HexDirection.w)),
          TileSpawned<Tile>(at: const Coord(0, 0), tile: Tile(2)),
        ];

        // When
        final emptyResult = mapper.map(const <IDomainEvent>[]);
        final spawnOnlyResult = mapper.map(events);

        // Then
        expect(emptyResult, isEmpty);
        expect(spawnOnlyResult, isEmpty);
      },
    );

    test(
      'should_scope_cues_under_hexa_merge_and_suppress_slide_regardless_of_event_order_when_mapped',
      () {
        // Given — TileMerged arriving before TilesSlid in a batch
        const mapper = HexaMergeSoundMapper();
        final events = <IDomainEvent>[
          TileMerged<int>(
            at: const Coord(2, 0),
            result: 4,
            firstSource: const Coord(0, 0),
            secondSource: const Coord(-1, 0),
          ),
          TilesSlid<int>(
            direction: HexDirection.e,
            movements: const <TileMovement<int>>[],
          ),
        ];

        // When
        final cues = mapper.map(events);

        // Then
        expect(HexaMergeSoundCues.tileSlide.id, startsWith('hexa_merge.'));
        expect(HexaMergeSoundCues.tileMerge.id, startsWith('hexa_merge.'));
        expect(cues, equals(const <SoundCue>[HexaMergeSoundCues.tileMerge]));
      },
    );

    test(
      'should_emit_slide_then_coalesced_merge_via_audio_game_observer_when_real_hexa_merge_engine_runs',
      () async {
        // Given — Real GameEngine assembled for Hexa Merge with AudioGameObserver
        final audioService = FakeAudioService();
        final registry = SoundEventMapperRegistry()
          ..register(
            HexaMergeFactory.defaultGameId,
            const HexaMergeSoundMapper(),
          );
        final observer = AudioGameObserver(
          gameId: HexaMergeFactory.defaultGameId,
          audioService: audioService,
          mapperRegistry: registry,
        );
        final factory = HexaMergeFactory(boardRadius: 2);
        final rng = SeededRandom(42);
        final engine = GameEngine<Tile, Slide, MergeState<Tile>>(
          rules: factory.createRules(rng),
          scoring: factory.createScoring(),
        )..subscribe(observer);

        final slideBoard = BoardBuilder.hex<Tile>(
          radius: 2,
        ).withCells(<Coord, Tile>{const Coord(-2, 0): Tile(2)}).buildHex();
        engine.start(MergeState<Tile>(board: slideBoard, target: Tile(2048)));

        // When — Slide without merge
        engine.submit(const Slide(HexDirection.e));
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(
          audioService.playedCues,
          equals(const <SoundCue>[HexaMergeSoundCues.tileSlide]),
        );

        // Given — Merge turn with two parallel pairs
        audioService.clear();
        final mergeBoard = BoardBuilder.hex<Tile>(radius: 2).withCells(
          <Coord, Tile>{
            const Coord(-1, 0): Tile(2),
            const Coord(0, 0): Tile(2),
            const Coord(-1, 1): Tile(4),
            const Coord(0, 1): Tile(4),
          },
        ).buildHex();
        engine.start(MergeState<Tile>(board: mergeBoard, target: Tile(2048)));

        // When
        engine.submit(const Slide(HexDirection.e));
        await Future<void>.delayed(Duration.zero);

        // Then
        expect(
          audioService.playedCues,
          equals(const <SoundCue>[HexaMergeSoundCues.tileMerge]),
        );
      },
    );
  });
}
