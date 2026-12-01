import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

void main() {
  group('Hexa Merge audio integration', () {
    testWidgets(
      'should_register_hexa_merge_mapper_and_bundled_wav_assets_when_reading_providers',
      (tester) async {
        // Given
        final container = ProviderContainer();
        addTearDown(container.dispose);

        // When
        final mapperRegistry = container.read(soundEventMapperRegistryProvider);
        final assetRegistry = container.read(soundAssetRegistryProvider);
        final slideAsset = await rootBundle.load('assets/audio/tile_slide.wav');
        final mergeAsset = await rootBundle.load('assets/audio/tile_merge.wav');

        // Then
        expect(
          mapperRegistry.tryGet(HexaMergeFactory.defaultGameId),
          isA<HexaMergeSoundMapper>(),
        );
        expect(
          assetRegistry.tryGet(HexaMergeSoundCues.tileSlide),
          'audio/tile_slide.wav',
        );
        expect(
          assetRegistry.tryGet(HexaMergeSoundCues.tileMerge),
          'audio/tile_merge.wav',
        );
        expect(slideAsset.lengthInBytes, greaterThan(44));
        expect(mergeAsset.lengthInBytes, greaterThan(44));
      },
    );

    testWidgets(
      'should_play_tile_slide_without_spawn_sound_when_hexa_merge_slides_without_merging',
      (tester) async {
        // Given — Single tile on the west edge that can slide east without merging
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            cells: <Coord, Tile>{const Coord(-2, 0): Tile(2)},
            seed: 22,
          ),
        );
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [22]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant(HexaMergeFactory.defaultGameId);
        await robot.home.tapContinue();
        audio.clear();

        // When — Swipe east to slide tile from (-2, 0) to (2, 0) and spawn a new tile
        await robot.swipeBoardInDirection(HexDirection.e);

        // Then — Only tileSlide plays; TileSpawned remains silent
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaMergeSoundCues.tileSlide]),
        );
      },
    );

    testWidgets(
      'should_play_single_coalesced_tile_merge_without_slide_when_hexa_merge_merges_tiles',
      (tester) async {
        // Given — Two parallel rows of mergeable tiles sliding east in one turn
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(2),
              const Coord(0, 0): Tile(2),
              const Coord(-1, 1): Tile(4),
              const Coord(0, 1): Tile(4),
            },
            seed: 42,
          ),
        );
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant(HexaMergeFactory.defaultGameId);
        await robot.home.tapContinue();
        audio.clear();

        // When — Swipe east triggering multiple merges and a tile spawn
        await robot.swipeBoardInDirection(HexDirection.e);

        // Then — Single coalesced tileMerge cue played, suppressing tileSlide and spawn
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaMergeSoundCues.tileMerge]),
        );
      },
    );

    testWidgets(
      'should_play_invalid_move_cue_when_hexa_merge_slide_is_blocked',
      (tester) async {
        // Given — Tile anchored at the east corner (2, 0)
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            cells: <Coord, Tile>{const Coord(2, 0): Tile(2)},
            seed: 22,
          ),
        );
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [22]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant(HexaMergeFactory.defaultGameId);
        await robot.home.tapContinue();
        audio.clear();

        // When — Swipe east where the tile cannot slide or merge
        await robot.swipeBoardInDirection(HexDirection.e);

        // Then
        expect(robot.rejectionBanner, findsOneWidget);
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.invalidMove]));
      },
    );
  });
}
