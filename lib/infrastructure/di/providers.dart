import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../levels/bundled_level_document_source.dart';
import '../persistence/app_database.dart';
import '../persistence/in_memory_progress_repository.dart';
import '../persistence/in_memory_saved_session_repository.dart';
import '../persistence/sqlite_progress_repository.dart';
import '../persistence/sqlite_saved_session_repository.dart';
import '../random/system_seed_generator.dart';
import '../ui/game/hexa_lines_ui_adapter.dart';
import '../ui/game/hexa_merge_ui_adapter.dart';
import '../ui/game/variant_ui_registry.dart';

/// Source of the bundled level catalog document (`ADR-0010`). Override in
/// tests with an in-memory document.
final levelDocumentSourceProvider = Provider<ILevelDocumentSource>((ref) {
  return BundledLevelDocumentSource();
});

/// Level catalog loaded from the single per-`gameId` document (`ADR-0010`).
/// Loading starts eagerly so synchronous **Par** lookups are ready before a
/// level ends; a failed read is retried on the next catalog call.
final catalogLevelRepositoryProvider = Provider<CatalogLevelRepository>((ref) {
  final repository = CatalogLevelRepository(
    source: ref.watch(levelDocumentSourceProvider),
    mappers: const [HexaFitLevelMapper()],
  );
  repository.load().ignore();
  return repository;
});

/// Generic level catalog port keyed by `gameId` (`ADR-0010`).
final levelCatalogRepositoryProvider = Provider<ILevelCatalogRepository>((ref) {
  return ref.watch(catalogLevelRepositoryProvider);
});

/// Composition-root registry of enabled [IGameVariant] factories.
final gameVariantRegistryProvider = Provider<GameVariantRegistry>((ref) {
  final registry = GameVariantRegistry()
    ..register(HexaLinesFactory())
    ..register(HexaMergeFactory())
    ..register(
      HexaFitFactory(
        catalog: CatalogFitLevelCatalog(
          repository: ref.watch(catalogLevelRepositoryProvider),
        ),
      ),
    );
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
