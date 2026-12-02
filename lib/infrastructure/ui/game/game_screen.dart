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
/// pause button and menu (`UC-007`), non-blocking warnings, rejection
/// feedback, and unexpected error banners,
/// while delegating board and control rendering to the [IVariantUiAdapter]
/// registered for [gameId] in [VariantUiRegistry].
final class GameScreen extends ConsumerStatefulWidget {
  static const double _maxContentWidth = 1040.0;

  final String gameId;
  final bool resume;

  /// What to play, e.g. the **Level** chosen in a level list; `null` lets the
  /// variant start its default session.
  final IGameConfig? config;

  const GameScreen({
    super.key,
    required this.gameId,
    this.resume = false,
    this.config,
  });

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

final class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  IVariantUiAdapter? _adapter;
  IGameSessionController? _controller;
  GameViewState<Object?>? _state;

  /// Ticks the HUD clock once per second while a **Level** is being played.
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initController();
  }

  /// Auto-pauses when the app leaves the foreground; play stays paused on
  /// return until the player taps Resume (`UC-007`, `AC-007-2`).
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.paused) {
      _controller?.pause();
    }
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
    _syncClockTimer(controller.state);
    unawaited(controller.start(resume: widget.resume, config: widget.config));
  }

  void _onStateChanged(GameViewState<Object?> next) {
    if (!mounted) return;
    setState(() {
      _state = next;
    });
    _syncClockTimer(next);
  }

  /// Runs the HUD clock only while a level is in active play; elapsed time
  /// itself comes from the session's timed capability.
  void _syncClockTimer(GameViewState<Object?> state) {
    final shouldTick =
        state.level != null &&
        state.elapsed != null &&
        !state.isLoading &&
        !state.isPaused &&
        state.status == GameStatus.playing;
    if (!shouldTick) {
      _clockTimer?.cancel();
      _clockTimer = null;
      return;
    }
    _clockTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => _controller?.refreshElapsed(),
    );
  }

  Future<void> _startNextLevel(IGameSessionController controller) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final message = AppLocalizations.of(context)!.nextLevelUnavailableMessage;
    final opened = await controller.startNextLevel();
    if (opened || !mounted) return;
    // UC-011 E1: back to the level list with an error.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    navigator.pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onStateChanged);
      controller.dispose();
    }
    super.dispose();
  }

  void _playUiTap() {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
  }

  Future<void> _openSettings() async {
    _playUiTap();
    final controller = _controller;
    final state = _state;
    final wasAlreadyPaused = state?.isPaused ?? false;
    final shouldAutoPause =
        controller != null && !wasAlreadyPaused && (state?.canPause ?? false);
    if (shouldAutoPause) {
      controller.pause();
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    if (!mounted) return;
    if (shouldAutoPause && controller.state.canPause) {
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
            _playUiTap();
            Navigator.of(context).maybePop();
          },
        ),
        title: Text(copy.title),
        actions: [
          if (controller != null && state != null && _canPause(state))
            IconButton(
              key: const Key('game_pause_button'),
              icon: const Icon(Icons.pause_rounded),
              tooltip: l10n.pauseTooltip,
              onPressed: () {
                _playUiTap();
                controller.pause();
              },
            ),
          if (controller != null && state != null && state.supportsUndo)
            IconButton(
              key: const Key('game_undo_button'),
              icon: const Icon(Icons.undo_rounded),
              tooltip: l10n.undoTooltip,
              onPressed:
                  state.canUndo &&
                      !state.isResolving &&
                      !state.isPaused &&
                      !state.isLoading &&
                      state.status == GameStatus.playing
                  ? () => unawaited(controller.undo())
                  : null,
            ),
          if (controller != null && state != null && state.supportsUndo)
            IconButton(
              key: const Key('game_redo_button'),
              icon: const Icon(Icons.redo_rounded),
              tooltip: l10n.redoTooltip,
              onPressed:
                  state.canRedo &&
                      !state.isResolving &&
                      !state.isPaused &&
                      !state.isLoading &&
                      state.status == GameStatus.playing
                  ? () => unawaited(controller.redo())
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
                          metrics: state.level == null
                              ? [
                                  _HudMetricTile(
                                    key: const Key('game_hud_score'),
                                    label: l10n.scoreLabel,
                                    value: '${state.score}',
                                    icon: Icons.stars_rounded,
                                  ),
                                  _HudMetricTile(
                                    key: const Key('game_hud_best_score'),
                                    label: l10n.bestLabel,
                                    value: '${state.bestScore}',
                                    icon: Icons.emoji_events_outlined,
                                  ),
                                ]
                              : [
                                  _HudMetricTile(
                                    key: const Key('game_hud_level'),
                                    valueKey: const Key('game_hud_level_value'),
                                    label: l10n.hudLevelLabel,
                                    value: '${state.level!.order ?? '-'}',
                                    icon: Icons.flag_outlined,
                                  ),
                                  ..._parMetrics(
                                    l10n,
                                    colors,
                                    state,
                                    keyPrefix: 'game_hud',
                                  ),
                                ],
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
                                  // Hidden, not disposed, while paused so the
                                  // board keeps its state for Resume.
                                  Visibility(
                                    visible: !state.isPaused,
                                    maintainState: true,
                                    child: adapter.buildPlayArea(
                                      context,
                                      controller,
                                      state,
                                    ),
                                  ),
                                  if (state.isPaused)
                                    _GamePauseMenu(
                                      onResume: () {
                                        _playUiTap();
                                        controller.resume();
                                      },
                                      onExit: () {
                                        _playUiTap();
                                        Navigator.of(context).maybePop();
                                      },
                                    ),
                                  if (_shouldShowTerminalOverlay(state))
                                    _GameTerminalOverlay(
                                      status: state.status,
                                      finalScore: state.score,
                                      bestScore: state.bestScore,
                                      isNewBest: state.isNewBest,
                                      level: state.level == null
                                          ? null
                                          : _LevelResult(
                                              view: state.level!,
                                              metrics: _parMetrics(
                                                l10n,
                                                colors,
                                                state,
                                                keyPrefix: 'level_result',
                                              ),
                                              onNextLevel: () {
                                                _playUiTap();
                                                unawaited(
                                                  _startNextLevel(controller),
                                                );
                                              },
                                            ),
                                      onPlayAgain: () {
                                        _playUiTap();
                                        unawaited(controller.playAgain());
                                      },
                                      onHome: () {
                                        _playUiTap();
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

  /// Time and moves of a level against **Par**, each in the warning color
  /// once its Par is exceeded.
  List<Widget> _parMetrics(
    AppLocalizations l10n,
    ColorScheme colors,
    GameViewState<Object?> state, {
    required String keyPrefix,
  }) {
    final level = state.level!;
    final parTime = level.parTime;
    return [
      _HudMetricTile(
        key: Key('${keyPrefix}_time'),
        valueKey: Key('${keyPrefix}_time_value'),
        label: l10n.hudTimeLabel,
        value: _againstPar(
          _formatClock(state.elapsed ?? Duration.zero),
          parTime == null ? null : _formatClock(parTime),
        ),
        icon: Icons.timer_outlined,
        valueColor: level.isOverParTime(state.elapsed) ? colors.error : null,
      ),
      _HudMetricTile(
        key: Key('${keyPrefix}_moves'),
        valueKey: Key('${keyPrefix}_moves_value'),
        label: l10n.hudMovesLabel,
        value: _againstPar('${state.moveCount}', level.parMoves?.toString()),
        icon: Icons.swap_horiz_rounded,
        valueColor: level.isOverParMoves(state.moveCount) ? colors.error : null,
      ),
    ];
  }

  static String _againstPar(String value, String? par) =>
      par == null ? value : '$value / $par';

  /// `mm:ss`, e.g. `00:42` or `01:30`.
  static String _formatClock(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Pause is offered only during active play, never on result screens.
  bool _canPause(GameViewState<Object?> state) =>
      state.status == GameStatus.playing && !state.isLoading && !state.isPaused;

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
  final List<Widget> metrics;
  final Widget? accessory;

  const _GameHudBar({required this.metrics, this.accessory});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('game_hud_bar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _MetricRow(metrics: metrics),
        if (accessory != null) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: accessory!),
        ],
      ],
    );
  }
}

/// Evenly spaced row of HUD or result tiles.
final class _MetricRow extends StatelessWidget {
  final List<Widget> metrics;

  const _MetricRow({required this.metrics});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < metrics.length; i++) ...[
        if (i > 0) const SizedBox(width: 12),
        Expanded(child: metrics[i]),
      ],
    ],
  );
}

final class _HudMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Key? valueKey;

  /// Overrides the value color, e.g. the warning color once **Par** is
  /// exceeded.
  final Color? valueColor;

  const _HudMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.valueKey,
    this.valueColor,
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
                  key: valueKey,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: valueColor,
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

/// Pause menu covering the board while paused (`UC-007`). Settings lives in
/// the [GameScreen] AppBar.
final class _GamePauseMenu extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onExit;

  const _GamePauseMenu({required this.onResume, required this.onExit});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ColoredBox(
      key: const Key('game_pause_menu'),
      color: colors.surface,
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
                      Icons.pause_circle_outline_rounded,
                      size: 48,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.pausedTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('game_pause_resume_button'),
                      onPressed: onResume,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.resumeAction),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('game_pause_exit_button'),
                      onPressed: onExit,
                      icon: const Icon(Icons.logout_rounded),
                      label: Text(l10n.exitAction),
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

/// Level section of the result overlay (`UC-010`, `UC-011`).
final class _LevelResult {
  final GameLevelView view;
  final List<Widget> metrics;
  final VoidCallback onNextLevel;

  const _LevelResult({
    required this.view,
    required this.metrics,
    required this.onNextLevel,
  });
}

final class _GameTerminalOverlay extends StatelessWidget {
  final GameStatus status;
  final int finalScore;
  final int bestScore;
  final bool isNewBest;

  /// Level section and level buttons; `null` for endless sessions, which keep
  /// the score tiles and Play again / Home.
  final _LevelResult? level;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  const _GameTerminalOverlay({
    required this.status,
    required this.finalScore,
    required this.bestScore,
    required this.isNewBest,
    this.level,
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
                    if (level != null)
                      ..._buildLevelSection(context, level!, isVictory)
                    else
                      ..._buildEndlessSection(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildLevelSection(
    BuildContext context,
    _LevelResult level,
    bool isVictory,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stars = level.view.stars;
    final hasNext = isVictory && level.view.hasNextLevel;
    return [
      if (isVictory && stars != null) ...[
        const SizedBox(height: 12),
        Semantics(
          label: l10n.levelStarsLabel(
            stars,
            LevelProgressSummary.maxStarsPerLevel,
          ),
          excludeSemantics: true,
          child: Row(
            key: const Key('level_result_stars'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < LevelProgressSummary.maxStarsPerLevel; i++)
                Icon(
                  i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 40,
                  color: colors.tertiary,
                ),
            ],
          ),
        ),
      ],
      if (isVictory && level.view.isNewRecord) ...[
        const SizedBox(height: 12),
        const _NewRecordBadge(key: Key('level_result_new_record_badge')),
      ],
      const SizedBox(height: 20),
      _MetricRow(metrics: level.metrics),
      if (isVictory && level.view.isLastLevel) ...[
        const SizedBox(height: 16),
        Text(
          l10n.allLevelsCompletedMessage,
          key: const Key('level_result_all_completed'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.tertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
      const SizedBox(height: 24),
      if (hasNext) ...[
        FilledButton.icon(
          key: const Key('level_next_button'),
          onPressed: level.onNextLevel,
          icon: const Icon(Icons.skip_next_rounded),
          label: Text(l10n.nextLevelAction),
        ),
        const SizedBox(height: 10),
      ],
      // Retry is the primary action when there is no next level.
      (hasNext ? OutlinedButton.icon : FilledButton.icon)(
        key: const Key('level_retry_button'),
        onPressed: onPlayAgain,
        icon: const Icon(Icons.replay_rounded),
        label: Text(l10n.retryAction),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const Key('level_levels_button'),
        onPressed: onHome,
        icon: const Icon(Icons.grid_view_rounded),
        label: Text(l10n.levelsAction),
      ),
    ];
  }

  List<Widget> _buildEndlessSection(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return [
      if (isNewBest) ...[
        const SizedBox(height: 12),
        const _NewRecordBadge(key: Key('game_over_new_record_badge')),
      ],
      const SizedBox(height: 20),
      _MetricRow(
        metrics: [
          _HudMetricTile(
            key: const Key('game_over_final_score'),
            label: l10n.finalScoreLabel,
            value: '$finalScore',
            icon: Icons.stars_rounded,
          ),
          _HudMetricTile(
            key: const Key('game_over_best_score'),
            label: l10n.bestScoreTitle,
            value: '$bestScore',
            icon: Icons.emoji_events_outlined,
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
    ];
  }
}

/// "New record" pill shown on the result overlay.
final class _NewRecordBadge extends StatelessWidget {
  const _NewRecordBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
    );
  }
}
