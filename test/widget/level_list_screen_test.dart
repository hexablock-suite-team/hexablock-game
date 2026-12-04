import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/home_robot.dart';

const _fit = 'hexa_fit';

FakeProgressRepository _progressWithFirstLevelCompleted() =>
    FakeProgressRepository(
      initial: <String, Progress>{
        _fit: Progress(
          gameId: _fit,
          bestScore: 40,
          levelRecords: const {
            'fit_1': LevelRecord(
              stars: 2,
              bestScore: 40,
              bestMoves: 4,
              bestElapsed: Duration(seconds: 25),
            ),
          },
        ),
      },
    );

void main() {
  group('Level list', () {
    testWidgets(
      'should_show_level_progress_on_home_and_open_the_level_list_when_level_based_card_is_tapped',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: _progressWithFirstLevelCompleted(),
          levelDocument: numberedFitLevelDocument(3),
          locale: const Locale('en'),
        );

        // Then — the Home card summarizes level progress, not a best score
        expect(
          find.descendant(
            of: robot.variantCard(_fit),
            matching: find.text('Levels 1/3 · ★ 2/9'),
          ),
          findsOneWidget,
        );

        // When
        await robot.tapVariant(_fit);

        // Then — no resume prompt, the level list opens with rounded back button and derived statuses
        expect(robot.resumeDialog, findsNothing);
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.levelList, findsOneWidget);
        final backBtn = tester.widget<IconButton>(
          find.byKey(const Key('level_list_back_button')),
        );
        expect(backBtn.style?.backgroundColor, isNotNull);
        expect(
          backBtn.style?.shape?.resolve(<WidgetState>{}),
          isA<RoundedRectangleBorder>(),
        );
        expect(
          tester.widget<Text>(robot.levelListProgress).data,
          'Levels 1/3 · ★ 2/9',
        );
        expect(
          robot.levelStatus('fit_1', LevelStatus.completed),
          findsOneWidget,
        );
        expect(robot.levelStars('fit_1'), findsOneWidget);
        expect(
          robot.levelStatus('fit_2', LevelStatus.available),
          findsOneWidget,
        );
        expect(robot.levelStatus('fit_3', LevelStatus.locked), findsOneWidget);
        expect(find.text('Level 3'), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_complete_previous_level_message_and_not_start_a_game_when_locked_level_is_tapped',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: _progressWithFirstLevelCompleted(),
          levelDocument: numberedFitLevelDocument(3),
          locale: const Locale('en'),
        );
        await robot.tapVariant(_fit);

        // When
        await robot.tapLevel('fit_3');

        // Then
        expect(find.text('Complete level 2 first'), findsOneWidget);
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.levelList, findsOneWidget);
      },
    );

    testWidgets(
      'should_render_level_progress_and_locked_message_in_spanish_when_locale_is_es',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          levelDocument: numberedFitLevelDocument(3),
          locale: const Locale('es'),
        );
        expect(find.text('Niveles 0/3 · ★ 0/9'), findsOneWidget);

        // When
        await robot.tapVariant(_fit);
        await robot.tapLevel('fit_2');

        // Then
        expect(find.text('Nivel 1'), findsOneWidget);
        expect(find.text('Completa primero el nivel 1'), findsOneWidget);
      },
    );

    testWidgets(
      'should_keep_endless_variants_opening_the_game_screen_when_their_card_is_tapped',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          levelDocument: numberedFitLevelDocument(3),
          locale: const Locale('en'),
        );

        // When
        await robot.tapVariant('hexa_lines');

        // Then
        expect(find.byType(GameScreen), findsOneWidget);
        expect(robot.levelList, findsNothing);
      },
    );

    testWidgets(
      'should_show_levels_load_warning_when_level_catalog_cannot_be_read',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          levelDocument: numberedFitLevelDocument(3),
          levelDocumentError: StateError('asset missing'),
          locale: const Locale('en'),
        );

        // When
        await robot.tapVariant(_fit);

        // Then
        expect(robot.levelList, findsOneWidget);
        final appBarRect = tester.getRect(find.byType(AppBar));
        final backRect = tester.getRect(
          find.byKey(const Key('level_list_back_button')),
        );
        expect(appBarRect.height, closeTo(80.0, 0.5));
        expect(backRect.left, closeTo(20.0, 0.5));
        expect(backRect.top, closeTo(21.0, 0.5));
        expect(
          find.text('Could not load the levels. Try again later.'),
          findsOneWidget,
        );
        expect(find.text('No levels are available yet.'), findsNothing);
      },
    );
  });
}
