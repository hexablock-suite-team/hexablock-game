import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

void main() {
  group('GameScreen', () {
    testWidgets(
      'should_navigate_from_home_and_render_empty_61_cell_board_and_three_tray_pieces_when_hexa_lines_tapped',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 1520),
          },
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [101]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(robot.gameScreen, findsOneWidget);
        expect(find.text('Hexa Lines'), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.bestScoreValue,
            matching: find.text('1520'),
          ),
          findsOneWidget,
        );
        expect(robot.hexBoard, findsOneWidget);
        final board = robot.readHexBoard();
        expect(board.radius, 4);
        expect(board.coords.length, 61);
        expect(board.cellColors, isEmpty);

        for (var i = 0; i < 3; i++) {
          expect(robot.traySlot(i), findsOneWidget);
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }
        expect(progressRepo.saveCount, 0);
      },
    );

    testWidgets(
      'should_render_identical_initial_tray_pieces_when_started_twice_with_same_seed',
      (tester) async {
        // Given
        final firstRobot = GameRobot(tester);
        await firstRobot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [777]),
          locale: const Locale('en'),
        );
        await firstRobot.openVariantFromHome('hexa_lines');
        final firstTray = firstRobot.readTrayPieceCells();

        // When — Navigate back and start again with the same deterministic seed
        await firstRobot.tapBackToHome();
        await firstRobot.openVariantFromHome('hexa_lines');
        final secondTray = firstRobot.readTrayPieceCells();

        // Then
        expect(secondTray, firstTray);
      },
    );

    testWidgets(
      'should_return_to_home_without_mutating_progress_when_back_button_is_tapped',
      (tester) async {
        // Given
        final initial = Progress.highScore('hexa_lines', 880);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_lines': initial},
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [55]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When
        await robot.tapBackToHome();

        // Then
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
        expect(find.text('Best score: 880'), findsOneWidget);
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_lines': initial,
        });
      },
    );

    testWidgets(
      'should_render_spanish_labels_on_game_screen_when_locale_is_es',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('offline storage error'),
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [12]),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(find.text('Hexa Lines'), findsOneWidget);
        expect(find.text('Puntuación'), findsOneWidget);
        expect(find.text('Mejor'), findsOneWidget);
        expect(find.text('Piezas'), findsOneWidget);
        expect(robot.warningBanner, findsOneWidget);
        expect(
          find.text(
            'No se pudo cargar el progreso guardado. Puedes seguir jugando con normalidad.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_layout_board_and_tray_without_overflow_when_viewport_is_mobile_or_wide_web',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When — Mobile portrait viewport
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [33]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then — Mobile
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);

        // When — Wide web viewport
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        // Then — Wide web
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_localized_unavailable_message_when_variant_ui_adapter_not_registered',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: VariantUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(robot.gameScreen, findsOneWidget);
        expect(
          find.text('This game variant is not available yet.'),
          findsOneWidget,
        );
      },
    );
  });
}
