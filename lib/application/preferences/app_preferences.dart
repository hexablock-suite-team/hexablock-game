/// Device-global theme mode preference (`UC-018`).
enum ThemePreference { system, light, dark }

/// Device-global locale preference (`UC-018`).
enum LocalePreference { system, en, es }

/// Immutable device-global application preferences (`UC-015`, `UC-018`,
/// `ADR-0010`).
final class AppPreferences {
  static const double defaultSfxVolume = 0.8;

  final ThemePreference theme;
  final LocalePreference locale;
  final bool sfxEnabled;
  final double sfxVolume;

  const AppPreferences({
    this.theme = ThemePreference.system,
    this.locale = LocalePreference.system,
    this.sfxEnabled = true,
    this.sfxVolume = defaultSfxVolume,
  });

  AppPreferences copyWith({
    ThemePreference? theme,
    LocalePreference? locale,
    bool? sfxEnabled,
    double? sfxVolume,
  }) {
    return AppPreferences(
      theme: theme ?? this.theme,
      locale: locale ?? this.locale,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      sfxVolume: sfxVolume ?? this.sfxVolume,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences &&
          other.theme == theme &&
          other.locale == locale &&
          other.sfxEnabled == sfxEnabled &&
          other.sfxVolume == sfxVolume;

  @override
  int get hashCode => Object.hash(theme, locale, sfxEnabled, sfxVolume);

  @override
  String toString() =>
      'AppPreferences(theme: $theme, locale: $locale, '
      'sfxEnabled: $sfxEnabled, sfxVolume: $sfxVolume)';
}
