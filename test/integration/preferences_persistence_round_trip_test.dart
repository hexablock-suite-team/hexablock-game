import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

/// In-memory row-backed [IPreferencesRepository] exercising the real
/// [PreferencesRowMapper] without booting SQLite (`ADR-0004`, `ADR-0010`).
final class _RowBackedPreferencesRepository implements IPreferencesRepository {
  static const PreferencesRowMapper _mapper = PreferencesRowMapper();
  final Map<String, Object?> _rows = <String, Object?>{};

  void putRawEntry(String key, Object? value) {
    _rows[key] = value;
  }

  bool containsKey(String key) => _rows.containsKey(key);

  @override
  Future<AppPreferences> load() async {
    final rowList = <Map<String, Object?>>[
      for (final entry in _rows.entries)
        <String, Object?>{
          AppPreferencesTable.colKey: entry.key,
          AppPreferencesTable.colValue: entry.value,
        },
    ];
    return _mapper.fromRows(rowList);
  }

  @override
  Future<void> save(AppPreferences preferences) async {
    for (final row in _mapper.toRows(preferences)) {
      final key = row[AppPreferencesTable.colKey] as String;
      _rows[key] = row[AppPreferencesTable.colValue];
    }
  }
}

void main() {
  group('Preferences persistence round-trip', () {
    test(
      'should_persist_and_hydrate_preferences_when_restarted_via_row_mapper',
      () async {
        // Given
        final repo = _RowBackedPreferencesRepository();
        final updateUseCase = UpdatePreferencesUseCase(
          preferencesRepository: repo,
        );
        final loadUseCase = LoadPreferencesUseCase(preferencesRepository: repo);
        const expected = AppPreferences(
          theme: ThemePreference.dark,
          locale: LocalePreference.es,
          sfxEnabled: false,
          sfxVolume: 0.4,
        );

        // When
        final updateOutput = await updateUseCase(expected);
        final loadOutput = await loadUseCase();

        // Then
        expect(updateOutput.saveFailed, isFalse);
        expect(loadOutput.loadFailed, isFalse);
        expect(loadOutput.preferences, equals(expected));
      },
    );

    test(
      'should_preserve_unknown_keys_and_self_heal_corrupt_entries_when_loading_and_saving',
      () async {
        // Given — Future music key + corrupt theme + valid locale
        final repo = _RowBackedPreferencesRepository()
          ..putRawEntry('music_enabled', 'true')
          ..putRawEntry(AppPreferencesTable.keyThemeMode, 'corrupt_theme')
          ..putRawEntry(AppPreferencesTable.keyLocale, 'en');
        final loadUseCase = LoadPreferencesUseCase(preferencesRepository: repo);
        final updateUseCase = UpdatePreferencesUseCase(
          preferencesRepository: repo,
        );

        // When
        final loaded = await loadUseCase();
        await updateUseCase(
          loaded.preferences.copyWith(theme: ThemePreference.light),
        );
        final reloaded = await loadUseCase();

        // Then
        expect(loaded.preferences.theme, equals(ThemePreference.system));
        expect(loaded.preferences.locale, equals(LocalePreference.en));
        expect(reloaded.preferences.theme, equals(ThemePreference.light));
        expect(reloaded.preferences.locale, equals(LocalePreference.en));
        expect(repo.containsKey('music_enabled'), isTrue);
      },
    );
  });
}
