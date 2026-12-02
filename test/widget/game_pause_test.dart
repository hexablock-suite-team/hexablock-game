import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

/// Pause and background auto-pause on the shared Game screen (`UC-007`),
/// exercised in the endless variants Hexa Lines and Hexa Merge.
void main() {
  Future<GameRobot> openGame(
    WidgetTester tester,
    String gameId, {
    FakeSavedSessionRepository? savedSessionRepository,
    Locale locale = const Locale('en'),
  }) async {
    final robot = GameRobot(tester);
    await robot.pumpApp(
      progressRepository: FakeProgressRepository(),
      savedSessionRepository: savedSessionRepository,
      seedGenerator: FakeSeedGenerator(const [42]),
      locale: locale,
    );
    await robot.openVariantFromHome(gameId);
    return robot;
  }

  /// Plays one valid move in [gameId] through its real controls.
  Future<void> playOneMove(GameRobot robot, String gameId) async {
    if (gameId == 'hexa_lines') {
      await robot.placePieceByTap(0, const Coord(0, 0));
      await robot.tester.pumpAndSettle();
      return;
    }
    for (final direction in HexDirection.values) {
      await robot.tapDirection(direction);
      final undo = robot.tester.widget<IconButton>(robot.undoButton);
      if (undo.onPressed != null) return;
    }
    fail('No valid slide found in $gameId');
  }

  for (final gameId in const ['hexa_lines', 'hexa_merge']) {
    group('GameScreen pause in $gameId', () {
      testWidgets(
        'should_hide_the_board_and_show_the_pause_menu_when_pause_is_tapped',
        (tester) async {
          // Given
          final robot = await openGame(tester, gameId);
          expect(robot.pauseButton, findsOneWidget);
          expect(robot.hexBoard, findsOneWidget);

          // When
          await robot.tapPause();

          // Then
          expect(robot.pauseMenu, findsOneWidget);
          expect(find.text('Paused'), findsOneWidget);
          expect(robot.pauseResumeButton, findsOneWidget);
          expect(robot.pauseExitButton, findsOneWidget);
          expect(robot.hexBoard, findsNothing);
          expect(robot.pauseButton, findsNothing);
        },
      );

      testWidgets(
        'should_restore_the_board_and_accept_moves_when_resume_is_tapped',
        (tester) async {
          // Given
          final saved = FakeSavedSessionRepository();
          final robot = await openGame(
            tester,
            gameId,
            savedSessionRepository: saved,
          );
          await robot.tapPause();

          // When
          await robot.tapPauseResume();
          await playOneMove(robot, gameId);

          // Then
          expect(robot.pauseMenu, findsNothing);
          expect(robot.hexBoard, findsOneWidget);
          expect(robot.pauseButton, findsOneWidget);
          expect(await saved.hasSavedSession(gameId), isTrue);
        },
      );

      testWidgets(
        'should_stay_paused_until_resume_when_the_app_returns_from_background',
        (tester) async {
          // Given
          final robot = await openGame(tester, gameId);

          // When
          await robot.sendAppToBackground();
          await robot.bringAppToForeground();

          // Then (AC-007-2)
          expect(robot.pauseMenu, findsOneWidget);
          expect(robot.hexBoard, findsNothing);

          // When
          await robot.tapPauseResume();

          // Then
          expect(robot.pauseMenu, findsNothing);
          expect(robot.hexBoard, findsOneWidget);
        },
      );

      testWidgets(
        'should_return_home_and_keep_the_saved_session_when_exit_is_tapped',
        (tester) async {
          // Given
          final saved = FakeSavedSessionRepository();
          final robot = await openGame(
            tester,
            gameId,
            savedSessionRepository: saved,
          );
          await playOneMove(robot, gameId);
          await robot.tapPause();

          // When
          await robot.tapPauseExit();

          // Then
          expect(robot.gameScreen, findsNothing);
          expect(robot.home.variantResumeBadge(gameId), findsOneWidget);
          expect(await saved.hasSavedSession(gameId), isTrue);
        },
      );
    });
  }

  testWidgets('should_render_the_spanish_pause_menu_when_locale_is_es', (
    tester,
  ) async {
    // Given
    final robot = await openGame(
      tester,
      'hexa_lines',
      locale: const Locale('es'),
    );

    final tooltip = tester.widget<IconButton>(robot.pauseButton).tooltip;

    // When
    await robot.tapPause();

    // Then
    expect(tooltip, 'Pausar');
    expect(find.text('Pausa'), findsOneWidget);
    expect(find.text('Reanudar'), findsOneWidget);
    expect(find.text('Salir'), findsOneWidget);
  });
}
