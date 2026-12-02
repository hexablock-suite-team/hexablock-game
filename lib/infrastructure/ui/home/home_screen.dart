import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/levels/level_list_screen.dart';
import 'package:hexa/infrastructure/ui/settings/settings_screen.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Responsive offline Home screen dynamically listing all variants registered
/// in [GameVariantRegistry] (`UC-015`, `UC-001`).
final class HomeScreen extends ConsumerWidget {
  static const double _maxContentWidth = 840.0;
  static const double _wideBreakpoint = 600.0;

  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(homeControllerProvider);
    final uiRegistry = ref.watch(variantUiRegistryProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('home_settings_button'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () {
              unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (state.isLoading && state.variants.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                final isWide = constraints.maxWidth > _wideBreakpoint;
                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      sliver: SliverToBoxAdapter(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.homeSubtitle,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            Chip(
                              key: const Key('home_guest_badge'),
                              avatar: Icon(
                                Icons.cloud_off_outlined,
                                size: 16,
                                color: colors.onSecondaryContainer,
                              ),
                              label: Text(l10n.guestModeLabel),
                              backgroundColor: colors.secondaryContainer,
                              side: BorderSide.none,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (state.progressLoadFailed)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        sliver: SliverToBoxAdapter(
                          child: _ProgressWarningBanner(
                            message: l10n.progressLoadWarning,
                          ),
                        ),
                      ),
                    if (state.variants.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              l10n.emptyVariantsMessage,
                              style: theme.textTheme.bodyLarge,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        sliver: isWide && state.variants.length > 1
                            ? SliverGrid.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 420,
                                      mainAxisSpacing: 16,
                                      crossAxisSpacing: 16,
                                      mainAxisExtent: 232,
                                    ),
                                itemCount: state.variants.length,
                                itemBuilder: (context, index) => _VariantCard(
                                  variant: state.variants[index],
                                  uiRegistry: uiRegistry,
                                  onTap: () => _handleVariantTap(
                                    context,
                                    ref,
                                    state.variants[index].gameId,
                                  ),
                                ),
                              )
                            : SliverList.separated(
                                itemCount: state.variants.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 16),
                                itemBuilder: (context, index) => _VariantCard(
                                  variant: state.variants[index],
                                  uiRegistry: uiRegistry,
                                  onTap: () => _handleVariantTap(
                                    context,
                                    ref,
                                    state.variants[index].gameId,
                                  ),
                                ),
                              ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleVariantTap(
    BuildContext context,
    WidgetRef ref,
    String gameId,
  ) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final selected = ref
        .read(homeControllerProvider.notifier)
        .selectVariant(gameId);
    if (selected == null) return;

    if (selected.mode == GameMode.levels) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => LevelListScreen(
            gameId: selected.gameId,
            onPlayLevel: (context, level) => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) =>
                    GameScreen(gameId: selected.gameId, config: level.config),
              ),
            ),
          ),
        ),
      );
      if (context.mounted) {
        await ref.read(homeControllerProvider.notifier).refresh();
      }
      return;
    }

    var resume = false;
    if (selected.hasSavedSession) {
      final choice = await _showResumeSessionDialog(context, ref);
      if (choice == null || !context.mounted) {
        return;
      }
      resume = choice;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(gameId: selected.gameId, resume: resume),
      ),
    );
    if (context.mounted) {
      await ref.read(homeControllerProvider.notifier).refresh();
    }
  }

  Future<bool?> _showResumeSessionDialog(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('resume_session_dialog'),
        title: Text(l10n.resumeSessionTitle),
        content: Text(l10n.resumeSessionMessage),
        actions: [
          OutlinedButton(
            key: const Key('resume_new_game_button'),
            onPressed: () {
              unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
              Navigator.of(dialogContext).pop(false);
            },
            child: Text(l10n.newGameAction),
          ),
          FilledButton(
            key: const Key('resume_continue_button'),
            onPressed: () {
              unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
  }
}

final class _ProgressWarningBanner extends StatelessWidget {
  final String message;

  const _ProgressWarningBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const Key('home_progress_warning_banner'),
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
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _VariantCard extends StatelessWidget {
  final VariantSummaryView variant;
  final VariantUiRegistry uiRegistry;
  final VoidCallback onTap;

  const _VariantCard({
    required this.variant,
    required this.uiRegistry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final copy = localizedVariantCopy(l10n, variant.gameId, uiRegistry);
    final modeLabel = localizedGameMode(l10n, variant.mode);
    final levelProgress = variant.levelProgress;
    final recordLabel = levelProgress != null
        ? l10n.levelProgressLabel(
            levelProgress.completedCount,
            levelProgress.levelCount,
            levelProgress.earnedStars,
            levelProgress.maxStars,
          )
        : variant.hasRecord
        ? l10n.bestScoreLabel(variant.bestScore)
        : l10n.noRecord;

    return Card(
      key: Key('variant_card_${variant.gameId}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.hexagon_outlined, color: colors.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      copy.title,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      modeLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              if (copy.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Flexible(
                  child: Text(
                    copy.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              if (variant.hasSavedSession) ...[
                const SizedBox(height: 10),
                Container(
                  key: Key('variant_resume_badge_${variant.gameId}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_circle_outline_rounded,
                        size: 16,
                        color: colors.onTertiaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.savedSessionBadge,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onTertiaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    size: 18,
                    color: colors.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      recordLabel,
                      key: Key('variant_record_${variant.gameId}'),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onTap,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.playAction),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
