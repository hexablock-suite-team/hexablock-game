import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/hexa_fit_robot.dart';

// Fixture levels fit_1…N: Par 3 moves in 30 seconds; solution domino #0 at
// (0,0), monomino #1 at (0,1).

/// Bundled catalog that lists every level but can no longer load
/// [unloadableLevelId] (e.g. a corrupt download).
final class _UnloadableLevelCatalog implements ILevelCatalogRepository {
  final ILevelCatalogRepository inner;
  final String unloadableLevelId;

  _UnloadableLevelCatalog(this.inner, this.unloadableLevelId);

  @override
  Future<List<LevelSummary>> listLevels(String gameId) =>
      inner.listLevels(gameId);

  @override
  Future<IGameConfig?> findLevel(String gameId, String levelId) async =>
      levelId == unloadableLevelId ? null : inner.findLevel(gameId, levelId);
}

Future<HexaFitRobot> _openLevel(
  WidgetTester tester, {
  required FakeClock clock,
  String levelId = 'fit_1',
  int levelCount = 3,
  FakeProgressRepository? progress,
  String? unloadableLevelId,
  Locale locale = const Locale('en'),
}) async {
  final robot = HexaFitRobot(tester);
  await robot.home.pumpApp(
    progressRepository: progress ?? FakeProgressRepository(),
    levelDocument: numberedFitLevelDocument(levelCount),
    wrapLevelCatalog: unloadableLevelId == null
        ? null
        : (bundled) => _UnloadableLevelCatalog(bundled, unloadableLevelId),
    clock: clock,
    locale: locale,
  );
  await robot.openLevel(levelId);
  return robot;
}

/// Lets the HUD clock tick after the fake clock moved on.
Future<void> _tick(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
}

/// Progress where level 1 of the fixture catalog is completed with 3 stars.
FakeProgressRepository _levelOneCompleted() => FakeProgressRepository(
  initial: {
    'hexa_fit': Progress(
      gameId: 'hexa_fit',
      bestScore: 3,
      levelRecords: const {
        'fit_1': LevelRecord(
          stars: 3,
          bestScore: 3,
          bestMoves: 2,
          bestElapsed: Duration.zero,
        ),
      },
    ),
  },
);

/// Wins level 1 within both pars after five seconds.
Future<HexaFitRobot> _winLevelOne(
  WidgetTester tester, {
  FakeClock? clock,
  FakeProgressRepository? progress,
  String? unloadableLevelId,
}) async {
  final effectiveClock = clock ?? FakeClock();
  final robot = await _openLevel(
    tester,
    clock: effectiveClock,
    progress: progress,
    unloadableLevelId: unloadableLevelId,
  );
  effectiveClock.advance(const Duration(seconds: 5));
  await robot.solveFixtureLevel();
  return robot;
}

void main() {
  group('Level HUD', () {
    testWidgets(
      'should_show_level_number_and_time_and_moves_against_par_when_a_level_starts',
      (tester) async {
        // Given
        final clock = FakeClock();

        // When
        final robot = await _openLevel(tester, clock: clock);

        // Then
        final error = Theme.of(tester.element(robot.hudTime)).colorScheme.error;
        expect(robot.textOf(robot.hudLevel), '1');
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.colorOf(robot.hudTime), isNot(error));
        expect(robot.colorOf(robot.hudMoves), isNot(error));
      },
    );

    testWidgets(
      'should_show_time_in_the_warning_color_when_elapsed_time_exceeds_par_time',
      (tester) async {
        // Given
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);

        // When
        clock.advance(const Duration(seconds: 42));
        await _tick(tester);

        // Then
        final error = Theme.of(tester.element(robot.hudTime)).colorScheme.error;
        expect(robot.textOf(robot.hudTime), '00:42 / 00:30');
        expect(robot.colorOf(robot.hudTime), error);
        expect(robot.colorOf(robot.hudMoves), isNot(error));
      },
    );

    testWidgets(
      'should_show_moves_in_the_warning_color_when_moves_exceed_par_moves',
      (tester) async {
        // Given
        final robot = await _openLevel(tester, clock: FakeClock());

        // When — four rotations against a Par of 3 moves
        for (var i = 0; i < 4; i++) {
          await robot.tapPoolPiece(1);
        }

        // Then
        final error = Theme.of(
          tester.element(robot.hudMoves),
        ).colorScheme.error;
        expect(robot.textOf(robot.hudMoves), '4 / 3');
        expect(robot.colorOf(robot.hudMoves), error);
        expect(robot.colorOf(robot.hudTime), isNot(error));
      },
    );
  });

  group('Level victory screen', () {
    testWidgets(
      'should_show_three_stars_par_results_a_new_record_and_all_level_actions_when_level_is_won_within_par',
      (tester) async {
        // Given
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);
        clock.advance(const Duration(seconds: 5));

        // When
        await robot.solveFixtureLevel();

        // Then
        expect(robot.resultOverlay, findsOneWidget);
        expect(robot.resultFilledStars, findsNWidgets(3));
        expect(robot.textOf(robot.resultTime), '00:05 / 00:30');
        expect(robot.textOf(robot.resultMoves), '2 / 3');
        expect(robot.resultNewRecordBadge, findsOneWidget);
        expect(robot.resultAllLevelsCompleted, findsNothing);
        expect(robot.nextLevelButton, findsOneWidget);
        expect(robot.retryButton, findsOneWidget);
        expect(robot.levelsButton, findsOneWidget);
      },
    );

    testWidgets(
      'should_open_the_following_level_in_a_playable_state_when_next_level_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.nextLevelButton);

        // Then
        expect(robot.resultOverlay, findsNothing);
        expect(robot.textOf(robot.hudLevel), '2');
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_restart_the_same_level_at_zero_when_retry_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.retryButton);

        // Then
        expect(robot.resultOverlay, findsNothing);
        expect(robot.textOf(robot.hudLevel), '1');
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_one_star_without_a_new_record_and_keep_the_best_stars_when_a_worse_retry_is_won',
      (tester) async {
        // Given — a 3-star win, then Retry
        final clock = FakeClock();
        final progress = FakeProgressRepository();
        final robot = await _winLevelOne(
          tester,
          clock: clock,
          progress: progress,
        );
        await robot.tapAndSettle(robot.retryButton);

        // When — 2 extra rotations and over par time
        await robot.tapPoolPiece(1);
        await robot.tapPoolPiece(1);
        clock.advance(const Duration(minutes: 1));
        await robot.solveFixtureLevel();

        // Then
        expect(robot.resultFilledStars, findsOneWidget);
        expect(robot.resultNewRecordBadge, findsNothing);
        expect(progress.snapshot['hexa_fit']!.levelRecords['fit_1']!.stars, 3);
      },
    );

    testWidgets(
      'should_hide_next_level_and_say_all_levels_are_completed_when_the_last_level_is_won',
      (tester) async {
        // Given — level 1 of 2 completed, so level 2 is available
        final robot = await _openLevel(
          tester,
          clock: FakeClock(),
          levelId: 'fit_2',
          levelCount: 2,
          progress: _levelOneCompleted(),
          locale: const Locale('es'),
        );

        // When
        await robot.solveFixtureLevel();

        // Then
        expect(robot.nextLevelButton, findsNothing);
        expect(robot.resultAllLevelsCompleted, findsOneWidget);
        expect(find.text('¡Completaste todos los niveles!'), findsOneWidget);
        expect(robot.retryButton, findsOneWidget);
        expect(robot.levelsButton, findsOneWidget);
      },
    );

    testWidgets(
      'should_return_to_the_level_list_with_the_level_completed_when_levels_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.levelsButton);

        // Then
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.home.levelList, findsOneWidget);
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
      'should_return_to_the_level_list_with_an_error_when_the_next_level_cannot_be_loaded',
      (tester) async {
        // Given — level 1 won, but level 2 cannot be loaded
        final robot = await _winLevelOne(tester, unloadableLevelId: 'fit_2');

        // When
        await robot.tapAndSettle(robot.nextLevelButton);

        // Then
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.home.levelList, findsOneWidget);
        expect(
          find.text('The next level could not be loaded.'),
          findsOneWidget,
        );
      },
    );
  });
}
