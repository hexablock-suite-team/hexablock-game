import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/presentation/home_view_state.dart';
import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/app.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_progress_repository.dart';

/// Thin Widget Robot for driving and asserting the Home screen (`ADR-0004`).
final class HomeRobot {
  final WidgetTester tester;

  const HomeRobot(this.tester);

  Future<void> pumpApp({
    required FakeProgressRepository progressRepository,
    ISavedSessionRepository? savedSessionRepository,
    GameVariantRegistry? registry,
    Locale? locale,
    ThemeMode themeMode = ThemeMode.system,
    void Function(VariantSummaryView variant)? onSelectVariant,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressRepositoryProvider.overrideWithValue(progressRepository),
          if (savedSessionRepository != null)
            savedSessionRepositoryProvider.overrideWithValue(
              savedSessionRepository,
            ),
          if (registry != null)
            gameVariantRegistryProvider.overrideWithValue(registry),
        ],
        child: MainApp(
          locale: locale,
          themeMode: themeMode,
          onSelectVariant: onSelectVariant,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder get guestBadge => find.byKey(const Key('home_guest_badge'));

  Finder get warningBanner =>
      find.byKey(const Key('home_progress_warning_banner'));

  Finder variantCard(String gameId) => find.byKey(Key('variant_card_$gameId'));

  Finder variantRecord(String gameId) =>
      find.byKey(Key('variant_record_$gameId'));

  Finder variantResumeBadge(String gameId) =>
      find.byKey(Key('variant_resume_badge_$gameId'));

  Finder get resumeDialog => find.byKey(const Key('resume_session_dialog'));

  Finder get continueButton => find.byKey(const Key('resume_continue_button'));

  Finder get newGameButton => find.byKey(const Key('resume_new_game_button'));

  Future<void> tapVariant(String gameId) async {
    await tester.tap(variantCard(gameId));
    await tester.pumpAndSettle();
  }

  Future<void> tapContinue() async {
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapNewGame() async {
    await tester.tap(newGameButton);
    await tester.pumpAndSettle();
  }
}
