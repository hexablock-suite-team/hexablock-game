import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

void main() {
  group('Hexa Merge Home discovery & session start', () {
    testWidgets(
      'should_show_hexa_merge_alongside_hexa_lines_with_isolated_progress_when_home_loads_in_english',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 1500),
            'hexa_merge': Progress.highScore('hexa_merge', 512),
          },
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
        );

        // Then — Both variants appear on Home with isolated best scores
        final mergeCard = robot.home.variantCard('hexa_merge');
        final linesCard = robot.home.variantCard('hexa_lines');
        expect(linesCard, findsOneWidget);
        expect(mergeCard, findsOneWidget);
        expect(
          find.descendant(of: mergeCard, matching: find.text('Hexa Merge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: mergeCard,
            matching: find.text('Slide and merge tiles to reach 2048.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: mergeCard,
            matching: find.text('Best score: 512'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: linesCard,
            matching: find.text('Best score: 1500'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_spanish_copy_and_non_blocking_warning_on_hexa_merge_card_when_progress_read_fails_in_es',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('disk unavailable'),
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('es'),
        );

        // Then
        final mergeCard = robot.home.variantCard('hexa_merge');
        expect(robot.home.warningBanner, findsOneWidget);
        expect(mergeCard, findsOneWidget);
        expect(
          find.descendant(of: mergeCard, matching: find.text('Hexa Merge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: mergeCard,
            matching: find.text('Desliza y fusiona fichas hasta 2048.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: mergeCard, matching: find.text('Sin récord')),
          findsOneWidget,
        );

        // When — Opening Hexa Merge still works and renders Spanish target badge + Undo tooltip
        await robot.openVariantFromHome('hexa_merge');

        // Then
        expect(robot.gameScreen, findsOneWidget);
        expect(robot.targetTileBadge, findsOneWidget);
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('OBJETIVO'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('2048'),
          ),
          findsOneWidget,
        );
        final undoButton = tester.widget<IconButton>(robot.undoButton);
        expect(undoButton.tooltip, 'Deshacer');
        expect(undoButton.onPressed, isNull);
        expect(progressRepo.saveCount, 0);
      },
    );

    testWidgets(
      'should_open_hexa_merge_with_19_cell_board_two_styled_tiles_target_badge_disabled_undo_and_clean_back_when_selected',
      (tester) async {
        // Given
        final initialProgress = Progress.highScore('hexa_merge', 256);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_merge': initialProgress},
        );
        final robot = GameRobot(tester);

        // When — Boot in light theme and open Hexa Merge
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [101]),
          locale: const Locale('en'),
          themeMode: ThemeMode.light,
        );
        await robot.openVariantFromHome('hexa_merge');

        // Then — 19-cell radius-2 board with exactly 2 initial tiles (2 or 4)
        expect(robot.gameScreen, findsOneWidget);
        final board = robot.readHexBoard();
        expect(board.radius, 2);
        expect(board.coords, hasLength(19));
        expect(board.cellColors, hasLength(2));
        expect(board.cellLabels, hasLength(2));
        expect(board.cellLabelColors, hasLength(2));

        final lightPalette = HexaMergePalette.light;
        for (final entry in board.cellLabels.entries) {
          final parsedValue = int.parse(entry.value);
          expect(parsedValue, anyOf(2, 4));
          final expectedStyle = lightPalette.styleFor(parsedValue);
          expect(board.cellColors[entry.key], expectedStyle.background);
          expect(board.cellLabelColors[entry.key], expectedStyle.foreground);
        }

        // Then — HUD shows SCORE 0, BEST 256, and highlighted TARGET 2048 inline
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: robot.bestScoreValue, matching: find.text('256')),
          findsOneWidget,
        );
        expect(robot.targetTileBadge, findsOneWidget);
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('TARGET'),
          ),
          findsOneWidget,
        );
        final lightTargetValue = tester.widget<Text>(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('2048'),
          ),
        );
        expect(
          lightTargetValue.style?.color,
          HexaUiTokens.light.targetHighlight,
        );
        final scoreTop = tester.getTopLeft(robot.scoreValue).dy;
        final bestTop = tester.getTopLeft(robot.bestScoreValue).dy;
        final targetTop = tester.getTopLeft(robot.targetTileBadge).dy;
        expect((scoreTop - bestTop).abs(), lessThanOrEqualTo(2.0));
        expect((scoreTop - targetTop).abs(), lessThanOrEqualTo(2.0));

        // Then — AppBar Undo button is visible and disabled at moveCount == 0 (UC-005 A1)
        expect(robot.undoButton, findsOneWidget);
        final undoButton = tester.widget<IconButton>(robot.undoButton);
        expect(undoButton.tooltip, 'Undo');
        expect(undoButton.onPressed, isNull);

        // Then — Selection did not mutate Progress (BR-001-2)
        expect(progressRepo.saveCount, 0);

        // When — Tapping Back returns cleanly to Home without mutating Progress (UC-009)
        await robot.tapBackToHome();

        // Then
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_merge'), findsOneWidget);
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_merge': initialProgress,
        });
      },
    );

    testWidgets(
      'should_apply_dark_power_of_two_tile_palette_when_hexa_merge_rendered_in_dark_theme',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [202]),
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        );
        await robot.openVariantFromHome('hexa_merge');

        // Then
        final board = robot.readHexBoard();
        expect(board.cellLabels, hasLength(2));
        final darkPalette = HexaMergePalette.dark;
        for (final entry in board.cellLabels.entries) {
          final parsedValue = int.parse(entry.value);
          final expectedStyle = darkPalette.styleFor(parsedValue);
          expect(board.cellColors[entry.key], expectedStyle.background);
          expect(board.cellLabelColors[entry.key], expectedStyle.foreground);
        }
        final darkTargetValue = tester.widget<Text>(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('2048'),
          ),
        );
        expect(darkTargetValue.style?.color, HexaUiTokens.dark.targetHighlight);
      },
    );

    testWidgets(
      'should_spawn_identical_initial_tiles_when_two_hexa_merge_sessions_use_same_seed',
      (tester) async {
        // Given — Session 1 with seed 777
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [777]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');
        final firstBoard = robot.readHexBoard();
        final firstLabels = Map<Coord, String>.from(firstBoard.cellLabels);
        expect(firstLabels, hasLength(2));

        // When — Return to Home and start Session 2 with the exact same seed 777
        await robot.tapBackToHome();
        await robot.openVariantFromHome('hexa_merge');
        final secondBoard = robot.readHexBoard();

        // Then — Exact same 2 initial coordinates and tile values (BR-003-4)
        expect(secondBoard.cellLabels, equals(firstLabels));
        expect(secondBoard.cellColors, equals(firstBoard.cellColors));
      },
    );
  });
}
