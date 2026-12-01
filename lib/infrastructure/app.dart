import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Root Flutter application widget configuring Material 3 themes, English and
/// Spanish localization, and the offline Home screen.
final class MainApp extends ConsumerWidget {
  final Locale? locale;
  final ThemeMode? themeMode;

  const MainApp({super.key, this.locale, this.themeMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsState = ref.watch(settingsControllerProvider);
    final effectiveThemeMode =
        themeMode ?? _toFlutterThemeMode(settingsState.preferences.theme);

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: effectiveThemeMode,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    );
  }

  ThemeMode _toFlutterThemeMode(ThemePreference preference) {
    return switch (preference) {
      ThemePreference.system => ThemeMode.system,
      ThemePreference.light => ThemeMode.light,
      ThemePreference.dark => ThemeMode.dark,
    };
  }
}
