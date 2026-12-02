import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Immutable presentation summary for one registered [IGameVariant] on Home.
final class VariantSummaryView {
  final String gameId;
  final GameMode mode;
  final int bestScore;
  final bool hasRecord;
  final bool hasSavedSession;

  /// Catalog completion for [GameMode.levels] variants; `null` otherwise.
  final LevelProgressSummary? levelProgress;

  const VariantSummaryView({
    required this.gameId,
    required this.mode,
    required this.bestScore,
    required this.hasRecord,
    this.hasSavedSession = false,
    this.levelProgress,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VariantSummaryView &&
          other.gameId == gameId &&
          other.mode == mode &&
          other.bestScore == bestScore &&
          other.hasRecord == hasRecord &&
          other.hasSavedSession == hasSavedSession &&
          other.levelProgress == levelProgress;

  @override
  int get hashCode => Object.hash(
    gameId,
    mode,
    bestScore,
    hasRecord,
    hasSavedSession,
    levelProgress,
  );

  @override
  String toString() =>
      'VariantSummaryView(gameId: $gameId, mode: $mode, bestScore: $bestScore, '
      'hasRecord: $hasRecord, hasSavedSession: $hasSavedSession, '
      'levelProgress: $levelProgress)';
}

/// Immutable state exposed by [HomeViewModel] (`ADR-0003`).
final class HomeViewState {
  final List<VariantSummaryView> variants;
  final bool isLoading;
  final bool progressLoadFailed;

  HomeViewState({
    Iterable<VariantSummaryView> variants = const <VariantSummaryView>[],
    this.isLoading = false,
    this.progressLoadFailed = false,
  }) : variants = List<VariantSummaryView>.unmodifiable(variants);

  factory HomeViewState.initial() => HomeViewState(isLoading: true);

  HomeViewState copyWith({
    Iterable<VariantSummaryView>? variants,
    bool? isLoading,
    bool? progressLoadFailed,
  }) => HomeViewState(
    variants: variants ?? this.variants,
    isLoading: isLoading ?? this.isLoading,
    progressLoadFailed: progressLoadFailed ?? this.progressLoadFailed,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeViewState) return false;
    if (other.isLoading != isLoading ||
        other.progressLoadFailed != progressLoadFailed) {
      return false;
    }
    if (other.variants.length != variants.length) return false;
    for (var i = 0; i < variants.length; i++) {
      if (other.variants[i] != variants[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    isLoading,
    progressLoadFailed,
    Object.hashAll(variants),
  );

  @override
  String toString() =>
      'HomeViewState(variants: ${variants.length}, isLoading: $isLoading, '
      'progressLoadFailed: $progressLoadFailed)';
}
