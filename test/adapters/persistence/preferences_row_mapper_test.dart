import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

void main() {
  group('PreferencesRowMapper', () {
    const mapper = PreferencesRowMapper();

    test(
      'should_expose_sqlite_schema_and_preferences_table_constants_when_checked',
      () {
        // Given / When / Then
        expect(PersistenceSchema.databaseVersion, greaterThanOrEqualTo(2));
        expect(AppPreferencesTable.tableName, equals('app_preferences'));
        expect(AppPreferencesTable.colKey, equals('pref_key'));
        expect(AppPreferencesTable.colValue, equals('pref_value'));
        expect(AppPreferencesTable.keyThemeMode, equals('theme_mode'));
        expect(AppPreferencesTable.keyLocale, equals('locale'));
        expect(AppPreferencesTable.keySfxEnabled, equals('sfx_enabled'));
        expect(AppPreferencesTable.keySfxVolume, equals('sfx_volume'));
      },
    );

    test(
      'should_round_trip_all_four_preferences_keys_when_mapped_to_and_from_rows',
      () {
        // Given
        const preferences = AppPreferences(
          theme: ThemePreference.dark,
          locale: LocalePreference.es,
          sfxEnabled: false,
          sfxVolume: 0.35,
        );

        // When
        final rows = mapper.toRows(preferences);
        final restored = mapper.fromRows(rows);

        // Then
        expect(rows, hasLength(4));
        expect(
          rows,
          containsAll(<Map<String, Object?>>[
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
              AppPreferencesTable.colValue: 'dark',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
              AppPreferencesTable.colValue: 'es',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
              AppPreferencesTable.colValue: 'false',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
              AppPreferencesTable.colValue: '0.35',
            },
          ]),
        );
        expect(restored, equals(preferences));
      },
    );

    test(
      'should_return_default_preferences_when_rows_are_empty',
      () {
        // Given
        const emptyRows = <Map<String, Object?>>[];

        // When
        final restored = mapper.fromRows(emptyRows);

        // Then
        expect(restored, equals(const AppPreferences()));
      },
    );

    test(
      'should_self_heal_corrupt_keys_independently_when_other_keys_are_valid',
      () {
        // Given — Corrupt theme_mode, valid locale/sfx_enabled/sfx_volume
        final rows = <Map<String, Object?>>[
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
            AppPreferencesTable.colValue: 'neon_purple',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
            AppPreferencesTable.colValue: 'es',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
            AppPreferencesTable.colValue: 'false',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
            AppPreferencesTable.colValue: '0.25',
          },
        ];

        // When
        final restored = mapper.fromRows(rows);

        // Then
        expect(
          restored,
          equals(
            const AppPreferences(
              theme: ThemePreference.system,
              locale: LocalePreference.es,
              sfxEnabled: false,
              sfxVolume: 0.25,
            ),
          ),
        );
      },
    );

    test(
      'should_self_heal_invalid_locale_sfx_enabled_and_volume_when_corrupted',
      () {
        // Given
        for (final badVolume in const <String>[
          '-0.1',
          '1.01',
          'NaN',
          'Infinity',
          '-Infinity',
          'loud',
          '',
        ]) {
          final rows = <Map<String, Object?>>[
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
              AppPreferencesTable.colValue: 'light',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
              AppPreferencesTable.colValue: 'fr',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
              AppPreferencesTable.colValue: '1',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
              AppPreferencesTable.colValue: badVolume,
            },
          ];

          // When
          final restored = mapper.fromRows(rows);

          // Then
          expect(
            restored,
            equals(
              const AppPreferences(
                theme: ThemePreference.light,
                locale: LocalePreference.system,
                sfxEnabled: true,
                sfxVolume: AppPreferences.defaultSfxVolume,
              ),
            ),
          );
        }
      },
    );

    test(
      'should_ignore_unknown_and_malformed_rows_when_decoding_for_future_extensibility',
      () {
        // Given — Future BGM keys and malformed rows mixed with valid keys
        final rows = <Map<String, Object?>>[
          <String, Object?>{
            AppPreferencesTable.colKey: 'music_enabled',
            AppPreferencesTable.colValue: 'true',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: 'music_volume',
            AppPreferencesTable.colValue: '0.5',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: null,
            AppPreferencesTable.colValue: 'ignored',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
            AppPreferencesTable.colValue: 42,
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
            AppPreferencesTable.colValue: 'en',
          },
        ];

        // When
        final restored = mapper.fromRows(rows);

        // Then
        expect(
          restored,
          equals(
            const AppPreferences(
              theme: ThemePreference.system,
              locale: LocalePreference.en,
              sfxEnabled: true,
              sfxVolume: AppPreferences.defaultSfxVolume,
            ),
          ),
        );
      },
    );

    test(
      'should_self_heal_corrupt_sfx_enabled_and_preserve_valid_sfx_volume_and_boundaries_when_decoding',
      () {
        // Given — Corrupt sfx_enabled with valid 0.0 volume, and valid false with 1.0 volume
        final corruptEnabledRows = <Map<String, Object?>>[
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
            AppPreferencesTable.colValue: 'yes',
          },
          <String, Object?>{
            AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
            AppPreferencesTable.colValue: '0.0',
          },
        ];
        final validBoundaryRows = mapper.toRows(
          const AppPreferences(sfxEnabled: false, sfxVolume: 1.0),
        );

        // When
        final healedFromEnabled = mapper.fromRows(corruptEnabledRows);
        final boundaryRestored = mapper.fromRows(validBoundaryRows);

        // Then
        expect(healedFromEnabled.sfxEnabled, isTrue);
        expect(healedFromEnabled.sfxVolume, equals(0.0));
        expect(boundaryRestored.sfxEnabled, isFalse);
        expect(boundaryRestored.sfxVolume, equals(1.0));
      },
    );

    test(
      'should_self_heal_corrupt_locale_independently_and_round_trip_all_locales_when_mapped',
      () {
        // Given — Corrupt/unrecognized locale values alongside valid theme & audio keys
        for (final badLocale in const <String>[
          'fr',
          'de',
          'ES',
          'pt_BR',
          '',
        ]) {
          final rows = <Map<String, Object?>>[
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyThemeMode,
              AppPreferencesTable.colValue: 'dark',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keyLocale,
              AppPreferencesTable.colValue: badLocale,
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxEnabled,
              AppPreferencesTable.colValue: 'false',
            },
            <String, Object?>{
              AppPreferencesTable.colKey: AppPreferencesTable.keySfxVolume,
              AppPreferencesTable.colValue: '0.4',
            },
          ];

          // When
          final restored = mapper.fromRows(rows);

          // Then — Only locale self-heals to system; other preferences remain intact
          expect(
            restored,
            equals(
              const AppPreferences(
                theme: ThemePreference.dark,
                locale: LocalePreference.system,
                sfxEnabled: false,
                sfxVolume: 0.4,
              ),
            ),
          );
        }

        // Given / When / Then — Every LocalePreference value round-trips cleanly
        for (final locale in LocalePreference.values) {
          final prefs = AppPreferences(locale: locale);
          expect(mapper.fromRows(mapper.toRows(prefs)), equals(prefs));
        }
      },
    );
  });
}
