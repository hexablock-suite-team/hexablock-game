import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_input.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

SavedSession<MergeState<Tile>> _savedMergeSession({
  required Map<Coord, Tile> cells,
  int boardRadius = 2,
  Tile? target,
  int score = 0,
  int moveCount = 1,
  int seed = 42,
}) {
  final board = BoardBuilder.hex<Tile>(radius: boardRadius)
      .withCells(cells)
      .buildHex();
  final rng = SeededRandom(seed);
  return SavedSession<MergeState<Tile>>(
    gameId: HexaMergeFactory.defaultGameId,
    seed: seed,
    snapshot: GameSnapshot<MergeState<Tile>>(
      session: GameSession<MergeState<Tile>>(
        state: MergeState<Tile>(board: board, target: target ?? Tile(2048)),
        score: Score(score),
        status: GameStatus.playing,
        moveCount: moveCount,
      ),
      rng: rng.snapshot(),
    ),
  );
}

const Map<HexDirection, Coord> _radiusTwoEdgesFromOrigin =
    <HexDirection, Coord>{
      HexDirection.e: Coord(2, 0),
      HexDirection.se: Coord(0, 2),
      HexDirection.sw: Coord(-2, 2),
      HexDirection.w: Coord(-2, 0),
      HexDirection.nw: Coord(0, -2),
      HexDirection.ne: Coord(2, -2),
    };

Offset _polarOffset(double angleDegrees, double distance) {
  final rad = angleDegrees * math.pi / 180.0;
  return Offset(math.cos(rad) * distance, math.sin(rad) * distance);
}

void main() {
  group('quantizeHexSwipe', () {
    test('should_quantize_drag_vectors_into_six_pointy_top_axial_sectors_when_distance_meets_threshold', () {
      // Given — Canonical ADR-0005 pointy-top screen-down angles and interior offsets
      const expectedSectors = <HexDirection, double>{
        HexDirection.e: 0.0,
        HexDirection.se: 60.0,
        HexDirection.sw: 120.0,
        HexDirection.w: 180.0,
        HexDirection.nw: 240.0,
        HexDirection.ne: 300.0,
      };

      // When / Then — Exact center and ±25° offsets inside each 60° sector map cleanly
      for (final entry in expectedSectors.entries) {
        for (final offsetDeg in const <double>[-25.0, 0.0, 25.0]) {
          final delta = _polarOffset(
            entry.value + offsetDeg,
            defaultHexaMergeMinSwipeDistance,
          );
          expect(
            quantizeHexSwipe(delta),
            entry.key,
            reason:
                'angle ${entry.value + offsetDeg}° should map to ${entry.key}',
          );
        }
      }

      // Wraparound around 0° / 360° and 180° / -180°
      expect(quantizeHexSwipe(_polarOffset(-15.0, 40.0)), HexDirection.e);
      expect(quantizeHexSwipe(_polarOffset(345.0, 40.0)), HexDirection.e);
      expect(quantizeHexSwipe(_polarOffset(-175.0, 40.0)), HexDirection.w);
      expect(quantizeHexSwipe(_polarOffset(175.0, 40.0)), HexDirection.w);
    });

    test(
      'should_return_null_when_drag_distance_is_below_minimum_threshold',
      () {
        // Given — Zero and sub-threshold drag vectors
        final subThreshold = _polarOffset(
          0.0,
          defaultHexaMergeMinSwipeDistance - 0.5,
        );

        // When / Then
        expect(quantizeHexSwipe(Offset.zero), isNull);
        expect(quantizeHexSwipe(const Offset(10, 0)), isNull);
        expect(quantizeHexSwipe(subThreshold), isNull);
      },
    );
  });

  group('Hexa Merge board swipe controls', () {
    testWidgets(
      'should_slide_center_tile_to_exact_edge_coord_when_swiping_board_in_each_of_six_axial_sectors',
      (tester) async {
        // Given — Each of the 6 axial directions mapped to its radius-2 edge from (0, 0)
        final robot = GameRobot(tester);

        for (final entry in _radiusTwoEdgesFromOrigin.entries) {
          final savedSessionRepo = FakeSavedSessionRepository();
          await savedSessionRepo.save<MergeState<Tile>>(
            _savedMergeSession(
              cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
              moveCount: 1,
            ),
          );

          await robot.pumpApp(
            progressRepository: FakeProgressRepository(),
            savedSessionRepository: savedSessionRepo,
            seedGenerator: FakeSeedGenerator(const [42]),
            locale: const Locale('en'),
          );
          await robot.home.tapVariant('hexa_merge');
          await robot.home.tapContinue();

          // When — Swipe across the board within that direction's 60° sector (+12° off-axis)
          await robot.swipeBoardInDirection(
            entry.key,
            distance: 90.0,
            angleOffsetDeg: 12.0,
          );

          // Then — Center 2-tile slid to the exact axial edge and a new tile spawned
          final board = robot.readHexBoard();
          expect(
            board.cellLabels[entry.value],
            '2',
            reason:
                'swipe ${entry.key} should move (0,0) tile to ${entry.value}',
          );
          expect(board.cellLabels, hasLength(2));
          expect(
            tester.widget<IconButton>(robot.undoButton).onPressed,
            isNotNull,
          );

          await robot.tapBackToHome();
        }
      },
    );

    testWidgets(
      'should_ignore_short_board_drag_when_below_minimum_swipe_threshold',
      (tester) async {
        // Given — Saved session with a movable center tile
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          _savedMergeSession(
            cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final labelsBefore = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // When — Perform short touch and mouse drags below min threshold (28px)
        await robot.swipeBoard(
          const Offset(16, 0),
          kind: PointerDeviceKind.touch,
        );
        await robot.swipeBoard(
          const Offset(20, 0),
          kind: PointerDeviceKind.mouse,
        );

        // Then — No move submitted, board unchanged, Undo still disabled, no rejection banner
        expect(robot.readHexBoard().cellLabels, labelsBefore);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        expect(robot.rejectionBanner, findsNothing);
      },
    );
  });

  group('resolveHexaMergeKeyAction', () {
    test('should_map_letter_numpad_and_undo_shortcuts_and_ignore_conflicting_modifiers_when_resolving_keys', () {
      // Given — Letter and Numpad tables from Ticket #20
      final letterBindings = <LogicalKeyboardKey, HexDirection>{
        LogicalKeyboardKey.keyQ: HexDirection.nw,
        LogicalKeyboardKey.keyE: HexDirection.ne,
        LogicalKeyboardKey.keyA: HexDirection.w,
        LogicalKeyboardKey.keyD: HexDirection.e,
        LogicalKeyboardKey.keyZ: HexDirection.sw,
        LogicalKeyboardKey.keyC: HexDirection.se,
      };
      final numpadBindings = <LogicalKeyboardKey, HexDirection>{
        LogicalKeyboardKey.numpad7: HexDirection.nw,
        LogicalKeyboardKey.numpad9: HexDirection.ne,
        LogicalKeyboardKey.numpad4: HexDirection.w,
        LogicalKeyboardKey.numpad6: HexDirection.e,
        LogicalKeyboardKey.numpad1: HexDirection.sw,
        LogicalKeyboardKey.numpad3: HexDirection.se,
      };

      // When / Then — Plain letter and numpad keys resolve to Slide actions
      for (final entry in {...letterBindings, ...numpadBindings}.entries) {
        expect(
          resolveHexaMergeKeyAction(entry.key),
          HexaMergeSlideAction(entry.value),
        );
      }

      // Ctrl+Z and Cmd+Z resolve to Undo (not SW)
      expect(
        resolveHexaMergeKeyAction(
          LogicalKeyboardKey.keyZ,
          isControlPressed: true,
        ),
        const HexaMergeUndoAction(),
      );
      expect(
        resolveHexaMergeKeyAction(LogicalKeyboardKey.keyZ, isMetaPressed: true),
        const HexaMergeUndoAction(),
      );

      // Conflicting modifiers & unrelated keys return null
      expect(
        resolveHexaMergeKeyAction(
          LogicalKeyboardKey.keyZ,
          isControlPressed: true,
          isShiftPressed: true,
        ),
        isNull,
      );
      expect(
        resolveHexaMergeKeyAction(
          LogicalKeyboardKey.keyC,
          isControlPressed: true,
        ),
        isNull,
      );
      expect(
        resolveHexaMergeKeyAction(LogicalKeyboardKey.keyQ, isMetaPressed: true),
        isNull,
      );
      expect(
        resolveHexaMergeKeyAction(LogicalKeyboardKey.keyD, isAltPressed: true),
        isNull,
      );
      expect(resolveHexaMergeKeyAction(LogicalKeyboardKey.escape), isNull);
      expect(resolveHexaMergeKeyAction(LogicalKeyboardKey.enter), isNull);
    });
  });

  group('Hexa Merge desktop and web keyboard controls', () {
    testWidgets(
      'should_slide_center_tile_to_matching_edge_when_pressing_letter_keyboard_shortcuts',
      (tester) async {
        // Given — Letter shortcuts Q/E/A/D/Z/C mapped to NW/NE/W/E/SW/SE
        final letterToDirection = <LogicalKeyboardKey, HexDirection>{
          LogicalKeyboardKey.keyQ: HexDirection.nw,
          LogicalKeyboardKey.keyE: HexDirection.ne,
          LogicalKeyboardKey.keyA: HexDirection.w,
          LogicalKeyboardKey.keyD: HexDirection.e,
          LogicalKeyboardKey.keyZ: HexDirection.sw,
          LogicalKeyboardKey.keyC: HexDirection.se,
        };
        final robot = GameRobot(tester);

        for (final entry in letterToDirection.entries) {
          final savedSessionRepo = FakeSavedSessionRepository();
          await savedSessionRepo.save<MergeState<Tile>>(
            _savedMergeSession(
              cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
              moveCount: 1,
            ),
          );

          await robot.pumpApp(
            progressRepository: FakeProgressRepository(),
            savedSessionRepository: savedSessionRepo,
            seedGenerator: FakeSeedGenerator(const [42]),
            locale: const Locale('en'),
          );
          await robot.home.tapVariant('hexa_merge');
          await robot.home.tapContinue();

          // When — Press the letter key directly without clicking the board first
          await robot.pressKey(entry.key);

          // Then — Tile slid to the expected axial edge
          final expectedEdge = _radiusTwoEdgesFromOrigin[entry.value]!;
          final board = robot.readHexBoard();
          expect(
            board.cellLabels[expectedEdge],
            '2',
            reason: '${entry.key.keyLabel} should slide to $expectedEdge',
          );
          expect(board.cellLabels, hasLength(2));

          await robot.tapBackToHome();
        }
      },
    );

    testWidgets(
      'should_slide_center_tile_to_matching_edge_when_pressing_numpad_keyboard_shortcuts',
      (tester) async {
        // Given — Numpad shortcuts 7/9/4/6/1/3 mapped to NW/NE/W/E/SW/SE
        final numpadToDirection = <LogicalKeyboardKey, HexDirection>{
          LogicalKeyboardKey.numpad7: HexDirection.nw,
          LogicalKeyboardKey.numpad9: HexDirection.ne,
          LogicalKeyboardKey.numpad4: HexDirection.w,
          LogicalKeyboardKey.numpad6: HexDirection.e,
          LogicalKeyboardKey.numpad1: HexDirection.sw,
          LogicalKeyboardKey.numpad3: HexDirection.se,
        };
        final robot = GameRobot(tester);

        for (final entry in numpadToDirection.entries) {
          final savedSessionRepo = FakeSavedSessionRepository();
          await savedSessionRepo.save<MergeState<Tile>>(
            _savedMergeSession(
              cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
              moveCount: 1,
            ),
          );

          await robot.pumpApp(
            progressRepository: FakeProgressRepository(),
            savedSessionRepository: savedSessionRepo,
            seedGenerator: FakeSeedGenerator(const [42]),
            locale: const Locale('en'),
          );
          await robot.home.tapVariant('hexa_merge');
          await robot.home.tapContinue();

          // When — Press the numpad key directly
          await robot.pressKey(entry.key);

          // Then — Tile slid to the expected axial edge
          final expectedEdge = _radiusTwoEdgesFromOrigin[entry.value]!;
          final board = robot.readHexBoard();
          expect(
            board.cellLabels[expectedEdge],
            '2',
            reason: '${entry.key.keyLabel} should slide to $expectedEdge',
          );
          expect(board.cellLabels, hasLength(2));

          await robot.tapBackToHome();
        }
      },
    );

    testWidgets(
      'should_undo_slide_restore_rng_and_disable_consecutive_undo_when_pressing_ctrl_z_or_cmd_z',
      (tester) async {
        // Given — Saved session with two mergeable 2-tiles on row r=0 (Undo initially disabled)
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          _savedMergeSession(
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(2),
              const Coord(0, 0): Tile(2),
            },
            score: 0,
            moveCount: 1,
            seed: 77,
          ),
        );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [77]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final initialLabels = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When — Press Ctrl+Z and Cmd+Z while Undo is unavailable
        await robot.pressUndoShortcut(useMeta: false);
        await robot.pressUndoShortcut(useMeta: true);

        // Then — Safely no-ops (does not trigger SW slide)
        expect(robot.readHexBoard().cellLabels, initialLabels);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When — Slide East via D key (merges into 4 at (2,0) + spawns tile)
        await robot.pressKey(LogicalKeyboardKey.keyD);
        final afterFirstSlideLabels = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );
        expect(afterFirstSlideLabels[const Coord(2, 0)], '4');
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('4')),
          findsOneWidget,
        );
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );

        // When — Press Ctrl+Z
        await robot.pressUndoShortcut(useMeta: false);

        // Then — Board & score restored, Undo disabled
        expect(robot.readHexBoard().cellLabels, initialLabels);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // Second consecutive Ctrl+Z safely no-ops
        await robot.pressUndoShortcut(useMeta: false);
        expect(robot.readHexBoard().cellLabels, initialLabels);

        // When — Repeat East slide via D key, then undo via Cmd+Z
        await robot.pressKey(LogicalKeyboardKey.keyD);

        // Then — Restored RandomSnapshot spawns the exact same tile at the exact same Coord
        expect(robot.readHexBoard().cellLabels, afterFirstSlideLabels);
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );

        await robot.pressUndoShortcut(useMeta: true);
        expect(robot.readHexBoard().cellLabels, initialLabels);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
      },
    );

    testWidgets(
      'should_ignore_swipe_and_keyboard_inputs_when_session_is_resolving_or_loading',
      (tester) async {
        // Given — Live HexaMergeSessionController with a valid slide executed so canUndo == true
        final adapter = HexaMergeUiAdapter();
        final factory = HexaMergeFactory();
        final viewModel =
            GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<Tile, Slide, MergeState<Tile>>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const HexaMergePresenter(),
            );
        await viewModel.start();
        for (final direction in HexDirection.values) {
          await viewModel.submitMove(Slide(direction));
          if (viewModel.state.canUndo) {
            break;
          }
        }
        expect(viewModel.state.canUndo, isTrue);

        final controller = HexaMergeSessionController(viewModel: viewModel);
        addTearDown(controller.dispose);
        final robot = GameRobot(tester);

        Future<void> pumpLockedState(
          GameViewState<HexaMergeBoardView> locked,
        ) async {
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) =>
                      adapter.buildPlayArea(context, controller, locked),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // When — Session is resolving; attempt swipe, letter, numpad, Ctrl+Z, Cmd+Z
        final moveCountBefore = viewModel.state.moveCount;
        final boardBefore = viewModel.state.boardView;
        await pumpLockedState(viewModel.state.copyWith(isResolving: true));
        await robot.swipeBoardInDirection(HexDirection.w, distance: 90.0);
        await robot.pressKey(LogicalKeyboardKey.keyD);
        await robot.pressKey(LogicalKeyboardKey.numpad6);
        await robot.pressUndoShortcut(useMeta: false);
        await robot.pressUndoShortcut(useMeta: true);

        // Then — No move or undo executed while resolving
        expect(viewModel.state.moveCount, moveCountBefore);
        expect(viewModel.state.boardView, boardBefore);
        expect(viewModel.state.canUndo, isTrue);

        // When — Session is loading; attempt swipe, letter, numpad, Ctrl+Z, Cmd+Z
        await pumpLockedState(viewModel.state.copyWith(isLoading: true));
        await robot.swipeBoardInDirection(HexDirection.e, distance: 90.0);
        await robot.pressKey(LogicalKeyboardKey.keyA);
        await robot.pressKey(LogicalKeyboardKey.numpad4);
        await robot.pressUndoShortcut(useMeta: false);
        await robot.pressUndoShortcut(useMeta: true);

        // Then — No move or undo executed while loading
        expect(viewModel.state.moveCount, moveCountBefore);
        expect(viewModel.state.boardView, boardBefore);
        expect(viewModel.state.canUndo, isTrue);
      },
    );

    testWidgets('should_ignore_swipe_and_keyboard_inputs_when_session_is_won', (
      tester,
    ) async {
      // Given — Near-victory session (target 4; one East slide wins)
      final victoryFactory = HexaMergeFactory(targetTile: Tile(4));
      final savedVictoryRepo = FakeSavedSessionRepository();
      await savedVictoryRepo.save<MergeState<Tile>>(
        _savedMergeSession(
          cells: <Coord, Tile>{
            const Coord(-1, 0): Tile(2),
            const Coord(0, 0): Tile(2),
          },
          target: Tile(4),
          moveCount: 1,
        ),
      );
      final robot = GameRobot(tester);

      await robot.pumpApp(
        progressRepository: FakeProgressRepository(),
        savedSessionRepository: savedVictoryRepo,
        seedGenerator: FakeSeedGenerator(const [42]),
        registry: GameVariantRegistry()..register(victoryFactory),
        uiRegistry: VariantUiRegistry()
          ..register(HexaMergeUiAdapter(factory: victoryFactory)),
        locale: const Locale('en'),
      );
      await robot.home.tapVariant('hexa_merge');
      await robot.home.tapContinue();

      // Trigger victory via keyboard D
      await robot.pressKey(LogicalKeyboardKey.keyD);
      expect(robot.gameOverOverlay, findsOneWidget);
      final wonBoardLabels = Map<Coord, String>.of(
        robot.readHexBoard().cellLabels,
      );

      // When — Attempt swipe, letter, numpad, and Ctrl+Z/Cmd+Z after victory
      await robot.swipeBoardInDirection(HexDirection.w, distance: 90.0);
      await robot.pressKey(LogicalKeyboardKey.keyA);
      await robot.pressKey(LogicalKeyboardKey.numpad4);
      await robot.pressUndoShortcut(useMeta: false);
      await robot.pressUndoShortcut(useMeta: true);

      // Then — Victory overlay remains and board state is untouched
      expect(robot.gameOverOverlay, findsOneWidget);
      expect(robot.readHexBoard().cellLabels, wonBoardLabels);
    });

    testWidgets('should_ignore_swipe_and_keyboard_inputs_when_session_is_lost', (
      tester,
    ) async {
      // Given — Radius-1 near-loss session (6 distinct tiles + 1 empty cell at (1, 0);
      // East slide shifts (0, 0) into (1, 0) and spawns 2/4 at (-1, 0) leaving zero valid moves)
      final lossFactory = HexaMergeFactory(
        boardRadius: 1,
        targetTile: Tile(2048),
      );
      final savedLossRepo = FakeSavedSessionRepository();
      await savedLossRepo.save<MergeState<Tile>>(
        _savedMergeSession(
          boardRadius: 1,
          cells: <Coord, Tile>{
            const Coord(0, -1): Tile(8),
            const Coord(1, -1): Tile(16),
            const Coord(-1, 0): Tile(32),
            const Coord(0, 0): Tile(64),
            const Coord(-1, 1): Tile(128),
            const Coord(0, 1): Tile(256),
          },
          target: Tile(2048),
          moveCount: 1,
          seed: 42,
        ),
      );
      final robot = GameRobot(tester);

      await robot.pumpApp(
        progressRepository: FakeProgressRepository(),
        savedSessionRepository: savedLossRepo,
        seedGenerator: FakeSeedGenerator(const [42]),
        registry: GameVariantRegistry()..register(lossFactory),
        uiRegistry: VariantUiRegistry()
          ..register(HexaMergeUiAdapter(factory: lossFactory)),
        locale: const Locale('en'),
      );
      await robot.home.tapVariant('hexa_merge');
      await robot.home.tapContinue();

      // Slide East to fill the last cell and reach Game Over
      await robot.pressKey(LogicalKeyboardKey.keyD);
      expect(robot.gameOverOverlay, findsOneWidget);
      final lostBoardLabels = Map<Coord, String>.of(
        robot.readHexBoard().cellLabels,
      );

      // When — Attempt swipe, letter, numpad, and Ctrl+Z/Cmd+Z after Game Over
      await robot.swipeBoardInDirection(HexDirection.w, distance: 90.0);
      await robot.pressKey(LogicalKeyboardKey.keyQ);
      await robot.pressKey(LogicalKeyboardKey.numpad7);
      await robot.pressUndoShortcut(useMeta: false);
      await robot.pressUndoShortcut(useMeta: true);

      // Then — Game Over overlay remains and board state is untouched
      expect(robot.gameOverOverlay, findsOneWidget);
      expect(robot.readHexBoard().cellLabels, lostBoardLabels);
    });

    testWidgets(
      'should_not_steal_focus_from_modal_dialogs_or_break_back_navigation_when_keyboard_handler_is_active',
      (tester) async {
        // Given — Active Hexa Merge session opened from Home
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          _savedMergeSession(
            cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Open a modal dialog with a TextField on top of GameScreen
        final gameContext = tester.element(robot.gameScreen);
        final dialogFocusNode = FocusNode();
        addTearDown(dialogFocusNode.dispose);
        final dialogFuture = showDialog<void>(
          context: gameContext,
          builder: (context) => AlertDialog(
            title: const Text('Test Dialog'),
            content: TextField(
              key: const Key('dialog_text_field'),
              focusNode: dialogFocusNode,
              autofocus: true,
            ),
            actions: [
              TextButton(
                key: const Key('dialog_close_button'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        final labelsBeforeDialogKeys = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // Then — Dialog TextField holds focus and pressing game keys does NOT slide the board
        expect(dialogFocusNode.hasFocus, isTrue);
        await robot.pressKey(LogicalKeyboardKey.keyD);
        await robot.pressKey(LogicalKeyboardKey.numpad6);
        expect(robot.readHexBoard().cellLabels, labelsBeforeDialogKeys);

        // When — Close the dialog
        await tester.tap(find.byKey(const Key('dialog_close_button')));
        await tester.pumpAndSettle();
        await dialogFuture;

        // Then — Focus returns to GameScreen so keyboard slide works again
        await robot.pressKey(LogicalKeyboardKey.keyD);
        expect(robot.readHexBoard().cellLabels[const Coord(2, 0)], '2');

        // When — Navigate back via Back button
        await robot.tapBackToHome();

        // Then — Back navigation cleanly returns to Home
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_merge'), findsOneWidget);
      },
    );
  });
}
