import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/game_robot.dart';
import '../_support/robots/hexa_fit_robot.dart';

Future<(HexaFitRobot, GameRobot, FakeAudioService)> _openFirstFitLevel(
  WidgetTester tester, {
  int levelCount = 2,
}) async {
  final audio = FakeAudioService();
  final fit = HexaFitRobot(tester);
  final game = GameRobot(tester);
  await fit.home.pumpApp(
    progressRepository: FakeProgressRepository(),
    audioService: audio,
    levelDocument: numberedFitLevelDocument(levelCount),
    clock: FakeClock(),
    locale: const Locale('en'),
  );
  await fit.openLevel('fit_1');
  audio.clear();
  return (fit, game, audio);
}

void main() {
  group('Hexa Fit audio registration and widget cues', () {
    testWidgets(
      'should_register_hexa_fit_mapper_and_bundled_wav_assets_when_reading_providers',
      (tester) async {
        // Given
        final container = ProviderContainer();
        addTearDown(container.dispose);

        // When
        final mapperRegistry = container.read(soundEventMapperRegistryProvider);
        final assetRegistry = container.read(soundAssetRegistryProvider);
        final rotateAsset = await rootBundle.load(
          'assets/audio/fit_piece_rotate.wav',
        );
        final removeAsset = await rootBundle.load(
          'assets/audio/fit_piece_remove.wav',
        );

        // Then
        expect(
          mapperRegistry.tryGet(HexaFitFactory.defaultGameId),
          isA<HexaFitSoundMapper>(),
        );
        expect(
          assetRegistry.tryGet(HexaFitSoundCues.piecePickup),
          'audio/piece_pickup.wav',
        );
        expect(
          assetRegistry.tryGet(HexaFitSoundCues.piecePlace),
          'audio/piece_place.wav',
        );
        expect(
          assetRegistry.tryGet(HexaFitSoundCues.pieceRotate),
          'audio/fit_piece_rotate.wav',
        );
        expect(
          assetRegistry.tryGet(HexaFitSoundCues.pieceRemove),
          'audio/fit_piece_remove.wav',
        );
        expect(
          assetRegistry.tryGet(HexaFitSoundCues.pieceSnapBack),
          'audio/piece_snap_back.wav',
        );
        expect(rotateAsset.lengthInBytes, greaterThan(44));
        expect(removeAsset.lengthInBytes, greaterThan(44));
      },
    );

    testWidgets(
      'should_play_invalid_move_on_locked_level_and_ui_tap_on_available_level_when_tapped',
      (tester) async {
        // Given
        final audio = FakeAudioService();
        final fit = HexaFitRobot(tester);
        await fit.home.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          levelDocument: numberedFitLevelDocument(2),
          clock: FakeClock(),
          locale: const Locale('en'),
        );
        await fit.home.tapVariant(HexaFitFactory.defaultGameId);
        audio.clear();

        // When — Tap locked level 2
        await fit.home.tapLevel('fit_2');

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.invalidMove]));
        audio.clear();

        // When — Tap unlocked level 1
        await fit.home.tapLevel('fit_1');

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_play_piece_rotate_on_pool_tap_and_rotation_buttons_when_rotating',
      (tester) async {
        // Given
        final (fit, _, audio) = await _openFirstFitLevel(tester);

        // When — Select piece 0, second tap rotates CW, then tap Rotate left button
        await fit.tapPoolPiece(0);
        await fit.tapPoolPiece(0);
        await fit.tapRotateCounterClockwise();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.pieceRotate,
            HexaFitSoundCues.pieceRotate,
          ]),
        );
      },
    );

    testWidgets(
      'should_play_pickup_place_remove_snap_back_and_invalid_move_cues_when_interacting_with_board',
      (tester) async {
        // Given
        final (fit, _, audio) = await _openFirstFitLevel(tester);

        // When — Drag domino #0 off-board and drop
        final offBoardGesture = await tester.startGesture(
          tester.getCenter(fit.poolPiece(0)),
        );
        await tester.pump();
        await offBoardGesture.moveBy(const Offset(-200, 0));
        await tester.pump();
        await offBoardGesture.up();
        await tester.pumpAndSettle();

        // Then — Pickup + SnapBack
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.piecePickup,
            HexaFitSoundCues.pieceSnapBack,
          ]),
        );
        audio.clear();

        // When — Drag domino #0 to invalid out-of-shape origin (1, 0)
        await fit.dragToBoard(0, const Coord(1, 0));

        // Then — Pickup + invalidMove
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.piecePickup,
            SoundCue.invalidMove,
          ]),
        );
        audio.clear();

        // When — Validly drag domino #0 to (0, 0), then tap placed cell (0, 0) to remove
        await fit.dragToBoard(0, const Coord(0, 0));
        await fit.tapBoardCell(const Coord(0, 0));

        // Then — Pickup -> Place -> Remove
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.piecePickup,
            HexaFitSoundCues.piecePlace,
            HexaFitSoundCues.pieceRemove,
          ]),
        );
      },
    );

    testWidgets(
      'should_play_undo_redo_victory_and_overlay_ui_tap_cues_when_completing_level',
      (tester) async {
        // Given
        final (fit, game, audio) = await _openFirstFitLevel(tester, levelCount: 2);

        // When — Place piece #0, undo, redo
        await fit.dragToBoard(0, const Coord(0, 0));
        audio.clear();
        await game.tapUndo();
        await game.tapRedo();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[SoundCue.undo, SoundCue.redo]),
        );
        audio.clear();

        // When — Place final piece #1 at (0, 1) to win, then tap Next level
        await fit.dragToBoard(1, const Coord(0, 1));

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaFitSoundCues.piecePickup,
            HexaFitSoundCues.piecePlace,
            SoundCue.victory,
          ]),
        );
        audio.clear();

        // When — Tap Next level on the victory overlay
        await fit.tapAndSettle(fit.nextLevelButton);

        // Then
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );
  });
}
