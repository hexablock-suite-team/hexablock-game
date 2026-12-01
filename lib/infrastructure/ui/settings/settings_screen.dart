import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shared Material 3 Settings screen reachable from Home and Game (`UC-018`).
final class SettingsScreen extends ConsumerWidget {
  static const double _maxContentWidth = 720.0;

  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(settingsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('settings_back_button'),
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.settingsBackTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(l10n.settingsTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (state.saveFailed) ...[
                  _SettingsWarningBanner(
                    key: const Key('settings_save_warning_banner'),
                    message: l10n.settingsSaveWarning,
                  ),
                  const SizedBox(height: 16),
                ],
                _SettingsChoiceCard<ThemePreference>(
                  key: const Key('settings_appearance_section'),
                  selectorKey: const Key('settings_theme_selector'),
                  icon: Icons.palette_outlined,
                  title: l10n.settingsAppearanceTitle,
                  label: l10n.settingsThemeLabel,
                  selected: state.preferences.theme,
                  options: <({ThemePreference value, String label})>[
                    (value: ThemePreference.system, label: l10n.themeSystem),
                    (value: ThemePreference.light, label: l10n.themeLight),
                    (value: ThemePreference.dark, label: l10n.themeDark),
                  ],
                  onSelected: (theme) {
                    unawaited(
                      ref
                          .read(settingsControllerProvider.notifier)
                          .setTheme(theme),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _SettingsChoiceCard<LocalePreference>(
                  key: const Key('settings_language_section'),
                  selectorKey: const Key('settings_language_selector'),
                  icon: Icons.language_outlined,
                  title: l10n.settingsLanguageTitle,
                  label: l10n.settingsLanguageLabel,
                  selected: state.preferences.locale,
                  options: <({LocalePreference value, String label})>[
                    (
                      value: LocalePreference.system,
                      label: l10n.languageSystem,
                    ),
                    (value: LocalePreference.en, label: l10n.languageEnglish),
                    (value: LocalePreference.es, label: l10n.languageSpanish),
                  ],
                  onSelected: (locale) {
                    unawaited(
                      ref
                          .read(settingsControllerProvider.notifier)
                          .setLocale(locale),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _SettingsChoiceCard<T> extends StatelessWidget {
  final Key selectorKey;
  final IconData icon;
  final String title;
  final String label;
  final T selected;
  final List<({T value, String label})> options;
  final ValueChanged<T> onSelected;

  const _SettingsChoiceCard({
    super.key,
    required this.selectorKey,
    required this.icon,
    required this.title,
    required this.label,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 12),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<T>(
                key: selectorKey,
                showSelectedIcon: false,
                segments: [
                  for (final option in options)
                    ButtonSegment<T>(
                      value: option.value,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(option.label),
                      ),
                    ),
                ],
                selected: <T>{selected},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  onSelected(selection.first);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _SettingsWarningBanner extends StatelessWidget {
  final String message;

  const _SettingsWarningBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
