import 'package:hexa/domain/domain.dart';

import '../ports/progress_repository.dart';
import '../ports/saved_session_repository.dart';
import 'use_case.dart';

/// Read-only summary of a single registered [IGameVariant] shown on Home.
final class VariantHomeItem {
  final String gameId;
  final GameMode mode;
  final int bestScore;
  final bool hasRecord;
  final bool hasSavedSession;

  const VariantHomeItem({
    required this.gameId,
    required this.mode,
    required this.bestScore,
    required this.hasRecord,
    this.hasSavedSession = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VariantHomeItem &&
          other.gameId == gameId &&
          other.mode == mode &&
          other.bestScore == bestScore &&
          other.hasRecord == hasRecord &&
          other.hasSavedSession == hasSavedSession;

  @override
  int get hashCode =>
      Object.hash(gameId, mode, bestScore, hasRecord, hasSavedSession);

  @override
  String toString() =>
      'VariantHomeItem(gameId: $gameId, mode: $mode, bestScore: $bestScore, '
      'hasRecord: $hasRecord, hasSavedSession: $hasSavedSession)';
}

/// Output of [LoadHomeUseCase] combining dynamically registered variants with
/// local [Progress] status.
final class HomeSummary {
  final List<VariantHomeItem> variants;
  final bool progressLoadFailed;

  HomeSummary({
    required Iterable<VariantHomeItem> variants,
    this.progressLoadFailed = false,
  }) : variants = List<VariantHomeItem>.unmodifiable(variants);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeSummary) return false;
    if (other.progressLoadFailed != progressLoadFailed) return false;
    if (other.variants.length != variants.length) return false;
    for (var i = 0; i < variants.length; i++) {
      if (other.variants[i] != variants[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(progressLoadFailed, Object.hashAll(variants));

  @override
  String toString() =>
      'HomeSummary(variants: ${variants.length}, progressLoadFailed: $progressLoadFailed)';
}

/// Loads all variants currently registered in [GameVariantRegistry] together
/// with their local [Progress] summaries (`UC-015` lean, `UC-001`).
///
/// Storage read errors are handled non-blockingly (`UC-001 E1`): all registered
/// variants are still returned with empty summaries and
/// [HomeSummary.progressLoadFailed] set to `true`.
final class LoadHomeUseCase implements IUseCase<NoParams, HomeSummary> {
  final GameVariantRegistry _registry;
  final IProgressRepository _progressRepository;
  final ISavedSessionRepository? _savedSessionRepository;

  const LoadHomeUseCase({
    required this._registry,
    required this._progressRepository,
    this._savedSessionRepository,
  });

  @override
  Future<HomeSummary> call([NoParams input = const NoParams()]) async {
    var progressLoadFailed = false;
    var progressByGame = const <String, Progress>{};

    try {
      progressByGame = await _progressRepository.getAll();
    } catch (_) {
      progressLoadFailed = true;
    }

    final savedSessionRepo = _savedSessionRepository;
    final items = <VariantHomeItem>[];
    for (final variant in _registry.all) {
      final progress = progressByGame[variant.gameId];
      final bestScore = progress?.bestScore ?? 0;
      final hasRecord =
          progress != null &&
          (progress.bestScore > 0 || progress.levelRecords.isNotEmpty);
      var hasSavedSession = false;
      if (savedSessionRepo != null) {
        try {
          hasSavedSession = await savedSessionRepo.hasSavedSession(
            variant.gameId,
          );
        } catch (_) {
          hasSavedSession = false;
        }
      }
      items.add(
        VariantHomeItem(
          gameId: variant.gameId,
          mode: variant.mode,
          bestScore: bestScore,
          hasRecord: hasRecord,
          hasSavedSession: hasSavedSession,
        ),
      );
    }

    return HomeSummary(
      variants: items,
      progressLoadFailed: progressLoadFailed,
    );
  }
}
