import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

VariantUiRegistry _singleCellLinesRegistry() {
  final factory = HexaLinesFactory(
    boardRadius: 2,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('Audio game cues widget integration', () {
    testWidgets(
      'should_register_all_core_audio_assets_when_reading_sound_asset_registry_provider',
      (tester) async {
        // Given
        final container = ProviderContainer();
        addTearDown(container.dispose);

        // When
        final assetRegistry = container.read(soundAssetRegistryProvider);
        final mapperRegistry = container.read(soundEventMapperRegistryProvider);

        // Then
        expect(assetRegistry.tryGet(SoundCue.uiTap), 'audio/ui_tap.wav');
        expect(assetRegistry.tryGet(SoundCue.undo), 'audio/undo.wav');
        expect(assetRegistry.tryGet(SoundCue.redo), 'audio/redo.wav');
        expect(
          assetRegistry.tryGet(SoundCue.invalidMove),
          'audio/invalid_move.wav',
        );
        expect(assetRegistry.tryGet(SoundCue.victory), 'audio/victory.wav');
        expect(assetRegistry.tryGet(SoundCue.gameOver), 'audio/game_over.wav');
        expect(mapperRegistry.tryGet('unregistered'), isNull);
      },
    );

    testWidgets(
      'should_play_invalid_move_cue_when_hexa_lines_rejects_placement',
      (tester) async {
        // Given — Hexa Lines with 1x1 pieces
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [11]),
          uiRegistry: _singleCellLinesRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        audio.clear();

        // When — Attempt invalid placement onto already occupied (0, 0)
        await robot.placePieceByTap(1, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            SoundCue.invalidMove,
          ]),
        );
      },
    );

    testWidgets(
      'should_play_invalid_move_cue_when_hexa_merge_rejects_slide',
      (tester) async {
        // Given — Hexa Merge with a tile already at the East edge (2, 0)
        final robot = GameRobot(tester);
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            cells: <Coord, Tile>{const Coord(2, 0): Tile(2)},
            seed: 22,
          ),
        );
        final mergeAudio = FakeAudioService();
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          audioService: mergeAudio,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();
        mergeAudio.clear();

        // When — Swipe East where tile (2, 0) cannot slide or merge
        await robot.swipeBoardInDirection(HexDirection.e);

        // Then
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          mergeAudio.playedCues,
          equals(const <SoundCue>[SoundCue.invalidMove]),
        );
      },
    );

    testWidgets(
      'should_play_undo_cue_without_duplicate_move_cue_when_undoing_in_hexa_merge',
      (tester) async {
        // Given — Active Hexa Merge session with one swipe played
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [77]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');
        await robot.swipeBoardInDirection(HexDirection.e);
        audio.clear();

        // When — Tap AppBar Undo
        await robot.tapUndo();

        // Then — Undo cue played once via AudioGameObserver
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.undo]));
      },
    );
  });
}
