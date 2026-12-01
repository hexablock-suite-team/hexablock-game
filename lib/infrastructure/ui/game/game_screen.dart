import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/settings/settings_screen.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Shared variant-agnostic Game screen shell (`ADR-0008`, `UC-003`, `UC-004`).
///
/// Renders the localized variant title, back navigation, score/best-score HUD,
/// non-blocking warnings, rejection feedback, and unexpected error banners,
/// while delegating board and control rendering to the [IVariantUiAdapter]
/// registered for [gameId] in [VariantUiRegistry].
final class GameScreen extends ConsumerStatefulWidget {
  static const double _maxContentWidth = 1040.0;

  final String gameId;
  final bool resume;

  const GameScreen({super.key, required this.gameId, this.resume = false});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

final class _GameScreenState extends ConsumerState<GameScreen> {
  IVariantUiAdapter? _adapter;
  IGameSessionController? _controller;
  GameViewState<Object?>? _state;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    final adapter = ref.read(variantUiRegistryProvider).tryGet(widget.gameId);
    _adapter = adapter;
    if (adapter == null) {
      return;
    }

    final controller = adapter.createController(ref);
    _controller = controller;
    _state = controller.state;
    controller.addListener(_onStateChanged);
    unawaited(controller.start(resume: widget.resume));
  }

  void _onStateChanged(GameViewState<Object?> next) {
    if (!mounted) return;
    setState(() {
      _state = next;
    });
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onStateChanged);
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _openSettings() async {
    unawaited(ref.read(audioServiceProvider).play(SoundCue.uiTap));
    final controller = _controller;
    final state = _state;
    final shouldPause =
        controller != null &&
        state != null &&
        !state.isLoading &&
        state.status == GameStatus.playing;
    if (shouldPause) {
      controller.pause();
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    if (!mounted) return;
    if (shouldPause && controller.state.status == GameStatus.playing) {
      controller.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uiRegistry = ref.watch(variantUiRegistryProvider);
    final copy = localizedVariantCopy(l10n, widget.gameId, uiRegistry);
    final adapter = _adapter;
    final controller = _controller;
    final state = _state;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('game_back_button'),
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.backToHomeTooltip,
          onPressed: () {
            unawaited(ref.read(audioServiceProvider).play(SoundCue.uiTap));
            Navigator.of(context).maybePop();
          },
        ),
        title: Text(copy.title),
        actions: [
          if (controller != null && state != null && state.supportsUndo)
            IconButton(
              key: const Key('game_undo_button'),
              icon: const Icon(Icons.undo_rounded),
              tooltip: l10n.undoTooltip,
              onPressed:
                  state.canUndo &&
                      !state.isResolving &&
                      !state.isLoading &&
                      !state.isPaused &&
                      state.status == GameStatus.playing
                  ? () => unawaited(controller.undo())
                  : null,
            ),
          IconButton(
            key: const Key('game_settings_button'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => unawaited(_openSettings()),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: GameScreen._maxContentWidth,
            ),
            child: adapter == null || controller == null || state == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.variantUnavailableMessage,
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: _GameHudBar(
                          scoreLabel: l10n.scoreLabel,
                          score: state.score,
                          bestLabel: l10n.bestLabel,
                          bestScore: state.bestScore,
                          accessory: adapter.buildHudAccessory(
                            context,
                            controller,
                          ),
                        ),
                      ),
                      if (state.persistenceWarningCode != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: _GameFeedbackBanner(
                            key: const Key('game_warning_banner'),
                            icon: Icons.warning_amber_rounded,
                            message: _localizeWarning(
                              l10n,
                              state.persistenceWarningCode!,
                            ),
                            backgroundColor: colors.errorContainer,
                            foregroundColor: colors.onErrorContainer,
                          ),
                        ),
                      if (state.errorCode != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: _GameFeedbackBanner(
                            key: const Key('game_error_banner'),
                            icon: Icons.error_outline_rounded,
                            message: _localizeError(l10n, state.errorCode!),
                            backgroundColor: colors.errorContainer,
                            foregroundColor: colors.onErrorContainer,
                          ),
                        ),
                      if (state.lastRejection != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: _GameFeedbackBanner(
                            key: const Key('game_rejection_banner'),
                            icon: Icons.info_outline_rounded,
                            message: _localizeRejection(
                              l10n,
                              state.lastRejection!,
                            ),
                            backgroundColor: colors.secondaryContainer,
                            foregroundColor: colors.onSecondaryContainer,
                          ),
                        ),
                      Expanded(
                        child: state.isLoading && state.boardView == null
                            ? const Center(child: CircularProgressIndicator())
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  adapter.buildPlayArea(
                                    context,
                                    controller,
                                    state,
                                  ),
                                  if (_shouldShowTerminalOverlay(state))
                                    _GameTerminalOverlay(
                                      status: state.status,
                                      finalScore: state.score,
                                      bestScore: state.bestScore,
                                      isNewBest: state.isNewBest,
                                      onPlayAgain: () {
                                        unawaited(
                                          ref
                                              .read(audioServiceProvider)
                                              .play(SoundCue.uiTap),
                                        );
                                        unawaited(controller.playAgain());
                                      },
                                      onHome: () {
                                        unawaited(
                                          ref
                                              .read(audioServiceProvider)
                                              .play(SoundCue.uiTap),
                                        );
                                        Navigator.of(context).pop();
                                      },
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  bool _shouldShowTerminalOverlay(GameViewState<Object?> state) {
    final isTerminal =
        state.status == GameStatus.lost || state.status == GameStatus.won;
    return isTerminal && !state.isResolving && !state.isLoading;
  }

  String _localizeWarning(AppLocalizations l10n, String code) {
    return switch (code) {
      GameWarningCodes.progressLoadFailed => l10n.progressLoadWarning,
      GameWarningCodes.progressSaveFailed => l10n.progressSaveWarning,
      GameWarningCodes.sessionSaveFailed => l10n.sessionSaveWarning,
      _ => l10n.progressLoadWarning,
    };
  }

  String _localizeError(AppLocalizations l10n, String code) {
    return switch (code) {
      GameErrorCodes.unexpectedTurnError => l10n.unexpectedTurnError,
      _ => l10n.unexpectedTurnError,
    };
  }

  String _localizeRejection(AppLocalizations l10n, Rejection rejection) {
    final custom = _adapter?.localizeRejection(l10n, rejection);
    if (custom != null) {
      return custom;
    }
    final code = rejection.code;
    if (code == Rejection.invalidMove.code) {
      return l10n.rejectionInvalidMove;
    }
    if (code == Rejection.engineGameOver.code ||
        code == Rejection.engineVictory.code) {
      return l10n.rejectionGameOver;
    }
    if (code == Rejection.engineResolving.code) {
      return l10n.rejectionResolving;
    }
    return l10n.rejectionInvalidMove;
  }
}

final class _GameHudBar extends StatelessWidget {
  final String scoreLabel;
  final int score;
  final String bestLabel;
  final int bestScore;
  final Widget? accessory;

  const _GameHudBar({
    required this.scoreLabel,
    required this.score,
    required this.bestLabel,
    required this.bestScore,
    this.accessory,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('game_hud_bar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _HudMetricTile(
                key: const Key('game_hud_score'),
                label: scoreLabel,
                value: '$score',
                icon: Icons.stars_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HudMetricTile(
                key: const Key('game_hud_best_score'),
                label: bestLabel,
                value: '$bestScore',
                icon: Icons.emoji_events_outlined,
              ),
            ),
          ],
        ),
        if (accessory != null) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: accessory!),
        ],
      ],
    );
  }
}

final class _HudMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _HudMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _GameFeedbackBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color backgroundColor;
  final Color foregroundColor;

  const _GameFeedbackBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: foregroundColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: foregroundColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _GameTerminalOverlay extends StatelessWidget {
  final GameStatus status;
  final int finalScore;
  final int bestScore;
  final bool isNewBest;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  const _GameTerminalOverlay({
    required this.status,
    required this.finalScore,
    required this.bestScore,
    required this.isNewBest,
    required this.onPlayAgain,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isVictory = status == GameStatus.won;

    return ColoredBox(
      key: const Key('game_over_overlay'),
      color: colors.scrim.withValues(alpha: 0.54),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Card(
              elevation: 6,
              color: colors.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      isVictory
                          ? Icons.emoji_events_rounded
                          : Icons.flag_rounded,
                      size: 48,
                      color: isVictory ? colors.tertiary : colors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isVictory ? l10n.victoryTitle : l10n.gameOverTitle,
                      key: const Key('game_over_title'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isNewBest) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: Container(
                          key: const Key('game_over_new_record_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                                color: colors.onTertiaryContainer,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.newRecordBadge,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.onTertiaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _HudMetricTile(
                            key: const Key('game_over_final_score'),
                            label: l10n.finalScoreLabel,
                            value: '$finalScore',
                            icon: Icons.stars_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _HudMetricTile(
                            key: const Key('game_over_best_score'),
                            label: l10n.bestScoreTitle,
                            value: '$bestScore',
                            icon: Icons.emoji_events_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('game_over_play_again_button'),
                      onPressed: onPlayAgain,
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(l10n.playAgainAction),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('game_over_home_button'),
                      onPressed: onHome,
                      icon: const Icon(Icons.home_outlined),
                      label: Text(l10n.homeAction),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
