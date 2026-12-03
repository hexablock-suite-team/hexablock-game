import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/widgets/rounded_chrome_button.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Starts a [PlayableLevel] chosen in the level list; completes when the
/// player returns to the list.
typedef PlayLevelHandler = Future<void> Function(
  BuildContext context,
  PlayableLevel level,
);

/// Generic level list of any `GameMode.levels` variant (`UC-002`,
/// `ADR-0011`): ordered **Level**s with their **Level Status** and stars, plus
/// overall progress. Driven by the Flutter-free [LevelListViewModel] that
/// [levelListControllerProvider] owns.
final class LevelListScreen extends ConsumerWidget {
  final String gameId;

  /// Opens a playable level; Home wires it to the shared game screen. When
  /// `null`, selecting an available level does nothing.
  final PlayLevelHandler? onPlayLevel;

  const LevelListScreen({super.key, required this.gameId, this.onPlayLevel});

  Future<void> _onLevelTap(
    BuildContext context,
    WidgetRef ref,
    LevelListItem level,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(levelListControllerProvider(gameId).notifier);
    final selection = await controller.selectLevel(level.levelId);
    if (!context.mounted) return;
    switch (selection) {
      case LockedLevel(:final requiredOrder):
        unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.invalidMove));
        _showMessage(context, l10n.levelLockedMessage(requiredOrder));
      case UnavailableLevel():
        unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
        _showMessage(context, l10n.levelUnavailableMessage);
      case PlayableLevel():
        unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
        final play = onPlayLevel;
        if (play == null) return;
        await play(context, selection);
        if (context.mounted) await controller.refresh();
    }
  }

  static void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final copy = localizedVariantCopy(
      l10n,
      gameId,
      ref.watch(variantUiRegistryProvider),
    );
    final state = ref.watch(levelListControllerProvider(gameId));
    final warning = state.catalogLoadFailed
        ? l10n.levelsLoadWarning
        : state.progressLoadFailed
        ? l10n.progressLoadWarning
        : null;

    return Scaffold(
      key: const Key('level_list_screen'),
      appBar: AppBar(
        leadingWidth: 64,
        leading: Center(
          child: RoundedChromeIconButton(
            buttonKey: const Key('level_list_back_button'),
            icon: Icons.arrow_back_rounded,
            tooltip: l10n.backToHomeTooltip,
            onPressed: () {
              unawaited(
                ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
              );
              Navigator.of(context).maybePop();
            },
          ),
        ),
        title: Text(copy.title),
      ),
      body: SafeArea(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    l10n.levelProgressLabel(
                      state.completedCount,
                      state.levelCount,
                      state.earnedStars,
                      state.maxStars,
                    ),
                    key: const Key('level_list_progress'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: state.levelCount == 0
                        ? 0
                        : state.completedCount / state.levelCount,
                  ),
                  if (warning != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      warning,
                      key: const Key('level_list_warning'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (state.levels.isEmpty && !state.catalogLoadFailed)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.emptyLevelsMessage,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                    )
                  else
                    for (final level in state.levels)
                      _LevelTile(
                        level: level,
                        onTap: () => _onLevelTap(context, ref, level),
                      ),
                ],
              ),
      ),
    );
  }
}

final class _LevelTile extends StatelessWidget {
  final LevelListItem level;
  final VoidCallback onTap;

  const _LevelTile({required this.level, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final (icon, statusLabel) = switch (level.status) {
      LevelStatus.locked => (Icons.lock_outline, l10n.levelStatusLocked),
      LevelStatus.available => (
        Icons.play_circle_outline,
        l10n.levelStatusAvailable,
      ),
      LevelStatus.completed => (
        Icons.check_circle_outline,
        l10n.levelStatusCompleted,
      ),
    };
    final locked = level.status == LevelStatus.locked;

    return Card(
      key: Key('level_tile_${level.levelId}'),
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          icon,
          key: Key('level_status_${level.levelId}_${level.status.name}'),
          semanticLabel: statusLabel,
          color: locked ? colors.outline : colors.primary,
        ),
        title: Text(
          l10n.levelNumberLabel(level.order),
          style: locked ? TextStyle(color: colors.outline) : null,
        ),
        trailing: level.status == LevelStatus.completed
            ? Row(
                key: Key('level_stars_${level.levelId}'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (
                    var i = 0;
                    i < LevelProgressSummary.maxStarsPerLevel;
                    i++
                  )
                    Icon(
                      i < level.stars ? Icons.star : Icons.star_border,
                      size: 20,
                      color: colors.tertiary,
                    ),
                ],
              )
            : null,
      ),
    );
  }
}
