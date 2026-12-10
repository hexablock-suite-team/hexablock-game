import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

VariantUiRegistry _singleCellLinesRegistry({int boardRadius = 2}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

extension _HexaLinesAudioDragRobot on GameRobot {
  Offset boardCellGlobalCenter(Coord coord) {
    final board = readHexBoard();
    final rect = tester.getRect(hexBoard);
    final geometry = HexGeometry.fitRadius(
      radius: board.radius,
      viewportSize: rect.size,
      padding: board.padding,
    );
    return rect.topLeft + geometry.axialToPixel(coord);
  }

  Offset pointerPositionForBoardCell(Coord coord) =>
      boardCellGlobalCenter(coord) - HexaLinesUiAdapter.dragTouchOffset;

  Future<TestGesture> startDragToBoardCell(
    int slotIndex,
    Coord targetCoord,
  ) async {
    final start = tester.getCenter(traySlot(slotIndex));
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveTo(pointerPositionForBoardCell(targetCoord));
    await tester.pump();
    return gesture;
  }

  Future<void> dragPieceToBoardCell(int slotIndex, Coord targetCoord) async {
    final gesture = await startDragToBoardCell(slotIndex, targetCoord);
    await gesture.up();
    await tester.pump();
  }
}

void main() {
  group('Hexa Lines audio registration and widget cues', () {
    testWidgets(
      'should_register_hexa_lines_mapper_and_all_six_assets_when_reading_providers',
      (tester) async {
        // Given
        final container = ProviderContainer();
        addTearDown(container.dispose);

        // When
        final mapperRegistry = container.read(soundEventMapperRegistryProvider);
        final assetRegistry = container.read(soundAssetRegistryProvider);

        // Then
        expect(
          mapperRegistry.tryGet(HexaLinesFactory.defaultGameId),
          isA<HexaLinesSoundMapper>(),
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.piecePlace),
          'audio/piece_place.wav',
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.pieceRotate),
          'audio/fit_piece_rotate.wav',
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.lineClear),
          'audio/line_clear.wav',
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.comboClear),
          'audio/combo_clear.wav',
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.piecePickup),
          'audio/piece_pickup.wav',
        );
        expect(
          assetRegistry.tryGet(HexaLinesSoundCues.pieceSnapBack),
          'audio/piece_snap_back.wav',
        );
      },
    );

    testWidgets(
      'should_play_piece_pickup_on_tray_select_and_piece_rotate_on_second_tap_when_tapping_tray_slots',
      (tester) async {
        // Given
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [1]),
          uiRegistry: _singleCellLinesRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        audio.clear();

        // When — Tap tray slot 0 to select
        await robot.tapTraySlot(0);

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaLinesSoundCues.piecePickup]),
        );
        audio.clear();

        // When — Tap already-selected tray slot 0 to rotate 60° CW
        await robot.tapTraySlot(0);
        await tester.pumpAndSettle();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaLinesSoundCues.pieceRotate]),
        );
        audio.clear();

        // When — Tap tray slot 1 to select another slot
        await robot.tapTraySlot(1);

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaLinesSoundCues.piecePickup]),
        );
      },
    );

    testWidgets(
      'should_play_piece_pickup_on_drag_start_and_piece_snap_back_when_drag_cancelled_or_invalid',
      (tester) async {
        // Given — Radius-2 board with (0, 0) occupied
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [2]),
          uiRegistry: _singleCellLinesRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.dragPieceToBoardCell(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        audio.clear();

        // When — Start dragging slot 1 over the board, move off-board, and cancel
        final cancelGesture = await robot.startDragToBoardCell(
          1,
          const Coord(1, 0),
        );
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaLinesSoundCues.piecePickup]),
        );
        audio.clear();

        await cancelGesture.moveTo(const Offset(4.0, 4.0));
        await tester.pump();
        await cancelGesture.cancel();
        await tester.pumpAndSettle();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[HexaLinesSoundCues.pieceSnapBack]),
        );
        audio.clear();

        // When — Drag slot 1 off-board and release
        final offBoardGesture = await robot.startDragToBoardCell(
          1,
          const Coord(1, 0),
        );
        await offBoardGesture.moveTo(const Offset(4.0, 4.0));
        await tester.pump();
        await offBoardGesture.up();
        await tester.pumpAndSettle();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.pieceSnapBack,
          ]),
        );
        audio.clear();

        // When — Drag slot 1 onto occupied (0, 0) and release
        await robot.dragPieceToBoardCell(1, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.pieceSnapBack,
            SoundCue.invalidMove,
          ]),
        );
      },
    );

    testWidgets(
      'should_play_piece_place_and_line_clear_with_silent_tray_refill_when_playing_hexa_lines',
      (tester) async {
        // Given — Radius-2 board with single-cell pieces
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [3]),
          uiRegistry: _singleCellLinesRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        audio.clear();

        // When — Place piece 0 at (2, -2) without clearing a line
        await robot.placePieceByTap(0, const Coord(2, -2));
        await tester.pumpAndSettle();

        // Then
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.piecePlace,
          ]),
        );
        audio.clear();

        // When — Place piece 1 at (2, -1)
        await robot.placePieceByTap(1, const Coord(2, -1));
        await tester.pumpAndSettle();
        audio.clear();

        // When — Place piece 2 at (2, 0) to complete line q=2 and refill tray
        await robot.dragPieceToBoardCell(2, const Coord(2, 0));
        await tester.pumpAndSettle();

        // Then — Single lineClear cue emitted; piecePlace suppressed and refill silent
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.lineClear,
          ]),
        );
      },
    );

    testWidgets(
      'should_play_single_combo_clear_cue_when_one_move_clears_two_lines',
      (tester) async {
        // Given — Radius-2 board with lines q=0 and r=0 filled except intersection (0, 0)
        final audio = FakeAudioService();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          seedGenerator: FakeSeedGenerator(const [4]),
          uiRegistry: _singleCellLinesRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        const setupCoords = <Coord>[
          Coord(0, -2),
          Coord(0, -1),
          Coord(0, 1),
          Coord(0, 2),
          Coord(-2, 0),
          Coord(-1, 0),
          Coord(1, 0),
          Coord(2, 0),
        ];
        for (var i = 0; i < setupCoords.length; i++) {
          await robot.placePieceByTap(i % 3, setupCoords[i]);
          await tester.pumpAndSettle();
        }
        audio.clear();

        // When — Place slot 2 at (0, 0) to complete both q=0 and r=0 at once
        await robot.placePieceByTap(2, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Coalesced to one comboClear without overlapping lineClear/piecePlace
        expect(
          audio.playedCues,
          equals(const <SoundCue>[
            HexaLinesSoundCues.piecePickup,
            HexaLinesSoundCues.comboClear,
          ]),
        );
      },
    );
  });
}
