import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:hexa/infrastructure/ui/home/title_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Root entry gate that presents [TitleScreen] once per app process (after
/// persisted theme and locale preferences finish loading) and smoothly fades
/// into [HomeScreen] once the player presses Play.
final class HomeEntryScreen extends ConsumerWidget {
  static const Duration _transitionDuration = Duration(milliseconds: 280);

  const HomeEntryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(titleScreenDismissedProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final Widget child;
    if (dismissed) {
      child = const HomeScreen(key: ValueKey('entry_home'));
    } else {
      final isLoadingPreferences = ref.watch(
        settingsControllerProvider.select((state) => state.isLoading),
      );
      if (isLoadingPreferences) {
        child = const Scaffold(key: Key('title_loading_gate'));
      } else {
        child = TitleScreen(
          key: const ValueKey('entry_title'),
          onPlay: () {
            ref.read(titleScreenDismissedProvider.notifier).dismiss();
          },
        );
      }
    }

    return AnimatedSwitcher(
      duration: disableAnimations ? Duration.zero : _transitionDuration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }
}
