import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Root Flutter application widget configuring Material 3 themes, English and
/// Spanish localization, and the offline Home screen.
final class MainApp extends StatelessWidget {
  final Locale? locale;
  final ThemeMode themeMode;
  final void Function(VariantSummaryView variant)? onSelectVariant;

  const MainApp({
    super.key,
    this.locale,
    this.themeMode = ThemeMode.system,
    this.onSelectVariant,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScreen(onSelectVariant: onSelectVariant),
    );
  }
}
