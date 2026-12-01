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
    final prefs = state.preferences;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('settings_back_button'),
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.settingsBackTooltip,
          onPressed: () {
            unawaited(ref.read(audioServiceProvider).play(SoundCue.uiTap));
            Navigator.of(context).maybePop();
          },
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
                Card(
                  key: const Key('settings_audio_section'),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              prefs.sfxEnabled
                                  ? Icons.volume_up_outlined
                                  : Icons.volume_off_outlined,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              l10n.settingsAudioTitle,
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.settingsSfxLabel,
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                            Switch(
                              key: const Key('settings_sfx_switch'),
                              value: prefs.sfxEnabled,
                              onChanged: (enabled) {
                                unawaited(
                                  ref
                                      .read(settingsControllerProvider.notifier)
                                      .setSfxEnabled(enabled)
                                      .then((_) {
                                        if (enabled) {
                                          unawaited(
                                            ref
                                                .read(audioServiceProvider)
                                                .play(SoundCue.uiTap),
                                          );
                                        }
                                      }),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.settingsSfxVolumeLabel,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: prefs.sfxEnabled
                                      ? colors.onSurfaceVariant
                                      : colors.onSurfaceVariant.withValues(
                                          alpha: 0.5,
                                        ),
                                ),
                              ),
                            ),
                            Text(
                              '${(prefs.sfxVolume * 100).round()}%',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: prefs.sfxEnabled
                                    ? colors.onSurface
                                    : colors.onSurfaceVariant.withValues(
                                        alpha: 0.5,
                                      ),
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          key: const Key('settings_sfx_slider'),
                          value: prefs.sfxVolume.clamp(0.0, 1.0).toDouble(),
                          onChanged: prefs.sfxEnabled
                              ? (value) {
                                  unawaited(
                                    ref
                                        .read(
                                          settingsControllerProvider.notifier,
                                        )
                                        .setSfxVolume(value),
                                  );
                                }
                              : null,
                          onChangeEnd: prefs.sfxEnabled
                              ? (_) {
                                  unawaited(
                                    ref
                                        .read(
                                          settingsControllerProvider.notifier,
                                        )
                                        .previewSfxVolume(),
                                  );
                                }
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _SettingsChoiceCard<ThemePreference>(
                  key: const Key('settings_appearance_section'),
                  selectorKey: const Key('settings_theme_selector'),
                  icon: Icons.palette_outlined,
                  title: l10n.settingsAppearanceTitle,
                  label: l10n.settingsThemeLabel,
                  selected: prefs.theme,
                  options: <({ThemePreference value, String label})>[
                    (value: ThemePreference.system, label: l10n.themeSystem),
                    (value: ThemePreference.light, label: l10n.themeLight),
                    (value: ThemePreference.dark, label: l10n.themeDark),
                  ],
                  onSelected: (selectedTheme) {
                    unawaited(
                      ref.read(audioServiceProvider).play(SoundCue.uiTap),
                    );
                    unawaited(
                      ref
                          .read(settingsControllerProvider.notifier)
                          .setTheme(selectedTheme),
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
                  selected: prefs.locale,
                  options: <({LocalePreference value, String label})>[
                    (
                      value: LocalePreference.system,
                      label: l10n.languageSystem,
                    ),
                    (value: LocalePreference.en, label: l10n.languageEnglish),
                    (value: LocalePreference.es, label: l10n.languageSpanish),
                  ],
                  onSelected: (selectedLocale) {
                    unawaited(
                      ref.read(audioServiceProvider).play(SoundCue.uiTap),
                    );
                    unawaited(
                      ref
                          .read(settingsControllerProvider.notifier)
                          .setLocale(selectedLocale),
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
