import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/hexa_fit_robot.dart';

// Fixture level: Shape (0,0) (1,0) (0,1); pool #0 domino (0,0)-(1,0),
// #1 monomino. Solution: #0 at (0,0), #1 at (0,1).
final _east = {const Coord(0, 0), const Coord(1, 0)};
final _southEast = {const Coord(0, 0), const Coord(0, 1)};

Future<HexaFitRobot> _openFirstLevel(
  WidgetTester tester, {
  FakeProgressRepository? progress,
  Locale locale = const Locale('en'),
}) async {
  final robot = HexaFitRobot(tester);
  await robot.home.pumpApp(
    progressRepository: progress ?? FakeProgressRepository(),
    levelDocument: numberedFitLevelDocument(2),
    clock: FakeClock(),
    locale: locale,
  );
  await robot.openLevel('fit_1');
  return robot;
}

void main() {
  group('Hexa Fit play', () {
    testWidgets(
      'should_show_redo_button_and_replay_rotation_when_redo_is_tapped_after_undo',
      (tester) async {
        // Given — a rotated pool piece, then undone
        final robot = await _openFirstLevel(tester);
        final undo = find.byKey(const Key('game_undo_button'));
        final redo = find.byKey(const Key('game_redo_button'));
        expect(redo, findsOneWidget);
        expect(tester.widget<IconButton>(redo).onPressed, isNull);
        await robot.tapPoolPiece(0);
        await robot.tapAndSettle(undo);
        expect(robot.poolPieceOffsets(0), _east);

        // When
        await robot.tapAndSettle(redo);

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(tester.widget<IconButton>(redo).onPressed, isNull);
      },
    );

    testWidgets(
      'should_complete_level_and_unlock_the_next_when_pieces_are_rotated_placed_removed_and_shape_covered',
      (tester) async {
        // Given — level 1 opened from the level list
        final progress = FakeProgressRepository();
        final robot = await _openFirstLevel(tester, progress: progress);
        expect(find.byType(GameScreen), findsOneWidget);
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
        expect(robot.poolPieceOffsets(0), _east);

        // When — tap rotates 60° clockwise, ⟲ rotates it back
        await robot.tapPoolPiece(0);

        // Then
        expect(robot.poolPieceOffsets(0), _southEast);
        expect(robot.rotateCounterClockwiseButton, findsOneWidget);

        // When
        await robot.tapRotateCounterClockwise();

        // Then
        expect(robot.poolPieceOffsets(0), _east);

        // When — drag the monomino in, then tap it to send it back
        await robot.dragToBoard(1, const Coord(0, 1));

        // Then
        expect(robot.poolPiece(1), findsNothing);
        final monoColor = robot.boardCellColor(const Coord(0, 1));
        expect(monoColor, isNotNull);

        // When
        await robot.tapBoardCell(const Coord(0, 1));

        // Then
        expect(robot.poolPiece(1), findsOneWidget);
        expect(robot.boardCellColor(const Coord(0, 1)), isNot(monoColor));

        // When — cover the Shape exactly
        await robot.dragToBoard(0, const Coord(0, 0));
        await robot.dragToBoard(1, const Coord(0, 1));

        // Then — each piece keeps a distinct color and the level is won
        expect(
          robot.boardCellColor(const Coord(0, 0)),
          robot.boardCellColor(const Coord(1, 0)),
        );
        expect(
          robot.boardCellColor(const Coord(0, 0)),
          isNot(robot.boardCellColor(const Coord(0, 1))),
        );
        expect(robot.resultOverlay, findsOneWidget);
        expect(tester.widget<Text>(robot.resultTitle).data, 'Victory!');
        expect(
          progress.snapshot['hexa_fit']!.levelRecords['fit_1']!.stars,
          greaterThanOrEqualTo(1),
        );

        // When — back to the level list
        await robot.tapAndSettle(robot.levelsButton);

        // Then
        expect(
          robot.home.levelStatus('fit_1', LevelStatus.completed),
          findsOneWidget,
        );
        expect(
          robot.home.levelStatus('fit_2', LevelStatus.available),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_invalid_preview_then_localized_rejection_and_keep_piece_in_pool_when_dropped_off_shape',
      (tester) async {
        // Given
        final robot = await _openFirstLevel(tester);

        // When — the domino's east cell would hang off the Shape
        final gesture = await robot.startDrag(0, const Coord(1, 0));

        // Then
        final board = tester.widget<HexBoardWidget>(robot.board);
        expect(board.previewIsValid, isFalse);

        // When
        await gesture.up();
        await tester.pumpAndSettle();

        // Then
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          find.text('That piece does not fit inside the shape.'),
          findsOneWidget,
        );
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.boardCellColor(const Coord(1, 0)), isNull);
      },
    );

    testWidgets(
      'should_show_spanish_overlap_rejection_when_piece_is_dropped_on_a_placed_piece',
      (tester) async {
        // Given — the domino covers (0,0) and (1,0)
        final robot = await _openFirstLevel(tester, locale: const Locale('es'));
        await robot.dragToBoard(0, const Coord(0, 0));

        // When
        await robot.dragToBoard(1, const Coord(1, 0));

        // Then
        expect(
          find.text('Esa pieza se superpone con otra pieza.'),
          findsOneWidget,
        );
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_start_a_fresh_attempt_when_level_is_left_mid_play_and_reopened',
      (tester) async {
        // Given — one piece placed, then the player leaves
        final robot = await _openFirstLevel(tester);
        await robot.dragToBoard(1, const Coord(0, 1));
        await tester.tap(find.byKey(const Key('game_back_button')));
        await tester.pumpAndSettle();

        // When
        await robot.home.tapLevel('fit_1');

        // Then
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
        expect(find.byType(GameScreen), findsOneWidget);
        expect(robot.boardCellColor(const Coord(0, 1)), isNull);
      },
    );
  });
}
