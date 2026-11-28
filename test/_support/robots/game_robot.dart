import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/ports/seed_generator.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/app.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_progress_repository.dart';
import '../fakes/fake_seed_generator.dart';
import 'home_robot.dart';

/// Thin Widget Robot for driving and asserting the shared [GameScreen] flow
/// (`ADR-0004`).
final class GameRobot {
  final WidgetTester tester;
  final HomeRobot home;

  GameRobot(this.tester) : home = HomeRobot(tester);

  Future<void> pumpApp({
    required FakeProgressRepository progressRepository,
    ISeedGenerator? seedGenerator,
    GameVariantRegistry? registry,
    VariantUiRegistry? uiRegistry,
    Locale? locale,
    ThemeMode themeMode = ThemeMode.system,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressRepositoryProvider.overrideWithValue(progressRepository),
          seedGeneratorProvider.overrideWithValue(
            seedGenerator ?? FakeSeedGenerator(const [42]),
          ),
          if (registry != null)
            gameVariantRegistryProvider.overrideWithValue(registry),
          if (uiRegistry != null)
            variantUiRegistryProvider.overrideWithValue(uiRegistry),
        ],
        child: MainApp(locale: locale, themeMode: themeMode),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openVariantFromHome(String gameId) async {
    await home.tapVariant(gameId);
  }

  Future<void> tapBackToHome() async {
    await tester.tap(backButton);
    await tester.pumpAndSettle();
  }

  Finder get gameScreen => find.byType(GameScreen);

  Finder get backButton => find.byKey(const Key('game_back_button'));

  Finder get scoreValue => find.byKey(const Key('game_hud_score'));

  Finder get bestScoreValue => find.byKey(const Key('game_hud_best_score'));

  Finder get warningBanner => find.byKey(const Key('game_warning_banner'));

  Finder get hexBoard => find.byType(HexBoardWidget);

  Finder traySlot(int index) => find.byKey(Key('tray_slot_$index'));

  Finder trayPiecePreview(int index) => find.descendant(
    of: traySlot(index),
    matching: find.byType(HexPiecePreview),
  );

  HexBoardWidget readHexBoard() => tester.widget<HexBoardWidget>(hexBoard);

  List<Map<Coord, Color>> readTrayPieceCells() {
    return <Map<Coord, Color>>[
      for (var i = 0; i < 3; i++)
        tester.widget<HexPiecePreview>(trayPiecePreview(i)).cells,
    ];
  }
}
