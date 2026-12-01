import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../persistence/app_database.dart';
import '../persistence/in_memory_preferences_repository.dart';
import '../persistence/in_memory_progress_repository.dart';
import '../persistence/in_memory_saved_session_repository.dart';
import '../persistence/sqlite_preferences_repository.dart';
import '../persistence/sqlite_progress_repository.dart';
import '../persistence/sqlite_saved_session_repository.dart';
import '../random/system_seed_generator.dart';
import '../ui/game/hexa_lines_ui_adapter.dart';
import '../ui/game/hexa_merge_ui_adapter.dart';
import '../ui/game/variant_ui_registry.dart';

/// Composition-root registry of enabled [IGameVariant] factories.
final gameVariantRegistryProvider = Provider<GameVariantRegistry>((ref) {
  final registry = GameVariantRegistry()
    ..register(HexaLinesFactory())
    ..register(HexaMergeFactory());
  return registry;
});

/// Shared lazy-initialized SQLite database lifecycle helper (`ADR-0009`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() {
    unawaited(database.close());
  });
  return database;
});

/// Composition-root registry of [ISessionStateCodec]s keyed by `gameId`
/// (`ADR-0009`).
final sessionStateCodecRegistryProvider = Provider<SessionStateCodecRegistry>((
  ref,
) {
  return SessionStateCodecRegistry()
    ..register(const HexaLinesSessionStateCodec())
    ..register(const HexaMergeSessionStateCodec());
});

/// Root persistence port for player [Progress]. Uses SQLite on mobile/desktop
/// and falls back to volatile memory on Flutter Web (`ADR-0001`, `ADR-0009`).
/// Override in tests.
final progressRepositoryProvider = Provider<IProgressRepository>((ref) {
  if (kIsWeb) {
    return InMemoryProgressRepository();
  }
  return SqliteProgressRepository(database: ref.watch(appDatabaseProvider));
});

/// Root persistence port for mid-session [SavedSession]s (`UC-003 A1`). Uses
/// SQLite on mobile/desktop and falls back to volatile memory on Flutter Web
/// (`ADR-0001`, `ADR-0009`). Override in tests.
final savedSessionRepositoryProvider = Provider<ISavedSessionRepository>((ref) {
  if (kIsWeb) {
    return InMemorySavedSessionRepository();
  }
  return SqliteSavedSessionRepository(
    database: ref.watch(appDatabaseProvider),
    codecs: ref.watch(sessionStateCodecRegistryProvider),
  );
});

/// Root seed generator port for deterministic endless sessions. Override in
/// tests.
final seedGeneratorProvider = Provider<ISeedGenerator>((ref) {
  return SystemSeedGenerator();
});

/// Composition-root registry of Flutter [IVariantUiAdapter]s keyed by
/// `gameId` (`ADR-0008`).
final variantUiRegistryProvider = Provider<VariantUiRegistry>((ref) {
  final registry = VariantUiRegistry()
    ..register(HexaLinesUiAdapter())
    ..register(HexaMergeUiAdapter());
  return registry;
});

/// Generic use case for loading Home summaries.
final loadHomeUseCaseProvider = Provider<LoadHomeUseCase>((ref) {
  return LoadHomeUseCase(
    registry: ref.watch(gameVariantRegistryProvider),
    progressRepository: ref.watch(progressRepositoryProvider),
    savedSessionRepository: ref.watch(savedSessionRepositoryProvider),
  );
});

/// Generic single-responsibility use case managing the [SavedSession]
/// checkpoint/discard lifecycle (`UC-003 A1`, `ADR-0008`).
final persistSessionUseCaseProvider = Provider<PersistSessionUseCase>((ref) {
  return PersistSessionUseCase(
    savedSessionRepository: ref.watch(savedSessionRepositoryProvider),
  );
});

/// Generic single-responsibility use case recording terminal [Progress]
/// monotonically (`BR-G3`, `ADR-0008`).
final recordGameResultUseCaseProvider = Provider<RecordGameResultUseCase>((
  ref,
) {
  return RecordGameResultUseCase(
    progressRepository: ref.watch(progressRepositoryProvider),
  );
});

/// Root persistence port for device-global [AppPreferences] (`UC-015`, `UC-018`,
/// `ADR-0010`). Uses SQLite on mobile/desktop and falls back to volatile
/// memory on Flutter Web (`ADR-0001`, `ADR-0009`). Override in tests.
final preferencesRepositoryProvider = Provider<IPreferencesRepository>((ref) {
  if (kIsWeb) {
    return InMemoryPreferencesRepository();
  }
  return SqlitePreferencesRepository(database: ref.watch(appDatabaseProvider));
});

/// Generic use case for loading persisted [AppPreferences] (`UC-015`).
final loadPreferencesUseCaseProvider = Provider<LoadPreferencesUseCase>((ref) {
  return LoadPreferencesUseCase(
    preferencesRepository: ref.watch(preferencesRepositoryProvider),
  );
});

/// Generic use case for updating persisted [AppPreferences] (`UC-018`).
final updatePreferencesUseCaseProvider = Provider<UpdatePreferencesUseCase>((
  ref,
) {
  return UpdatePreferencesUseCase(
    preferencesRepository: ref.watch(preferencesRepositoryProvider),
  );
});

/// App-lifetime Riverpod 3.x adapter bridging the Flutter-free
/// [SettingsViewModel] (`ADR-0003`, `ADR-0010`).
final settingsControllerProvider =
    NotifierProvider<SettingsNotifier, SettingsViewState>(SettingsNotifier.new);

final class SettingsNotifier extends Notifier<SettingsViewState> {
  late SettingsViewModel _viewModel;

  @override
  SettingsViewState build() {
    final loadUseCase = ref.watch(loadPreferencesUseCaseProvider);
    final updateUseCase = ref.watch(updatePreferencesUseCaseProvider);
    _viewModel = SettingsViewModel(
      loadPreferencesUseCase: loadUseCase,
      updatePreferencesUseCase: updateUseCase,
    );

    void onStateChanged(SettingsViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Reloads persisted preferences from storage.
  Future<void> refresh() => _viewModel.load();

  /// Updates the active theme immediately and persists it asynchronously.
  Future<void> setTheme(ThemePreference theme) => _viewModel.setTheme(theme);

  /// Updates the active locale immediately and persists it asynchronously.
  Future<void> setLocale(LocalePreference locale) =>
      _viewModel.setLocale(locale);
}

/// Thin Riverpod 3.x adapter bridging the Flutter-free [HomeViewModel]
/// (`ADR-0003`).
final homeControllerProvider =
    NotifierProvider.autoDispose<HomeNotifier, HomeViewState>(HomeNotifier.new);

final class HomeNotifier extends Notifier<HomeViewState> {
  late HomeViewModel _viewModel;

  @override
  HomeViewState build() {
    final useCase = ref.watch(loadHomeUseCaseProvider);
    _viewModel = HomeViewModel(loadHomeUseCase: useCase);

    void onStateChanged(HomeViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Reloads registered variants and local [Progress] summaries.
  Future<void> refresh() async {
    await _viewModel.load();
  }

  /// Resolves a variant selection without mutating stored [Progress] (`BR-001-2`).
  VariantSummaryView? selectVariant(String gameId) =>
      _viewModel.selectVariant(gameId);
}
