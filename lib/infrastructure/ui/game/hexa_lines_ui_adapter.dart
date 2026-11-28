import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_lines` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaLinesSessionController implements IGameSessionController {
  final GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>
  viewModel;
  final Map<
    GameSessionStateListener,
    GameStateListener<HexaLinesBoardView>
  >
  _listenerMap =
      <GameSessionStateListener, GameStateListener<HexaLinesBoardView>>{};

  HexaLinesSessionController({required this.viewModel});

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<HexaLinesBoardView> next) => listener(next);
    _listenerMap[listener] = wrapped;
    viewModel.addListener(wrapped);
  }

  @override
  void removeListener(GameSessionStateListener listener) {
    final wrapped = _listenerMap.remove(listener);
    if (wrapped != null) {
      viewModel.removeListener(wrapped);
    }
  }

  @override
  Future<void> startNewGame() async {
    await viewModel.start();
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain();
  }

  /// Submits a [PlacePiece] move for [slotIndex] anchored at axial [origin].
  Future<void> submitPlacePiece(int slotIndex, Coord origin) async {
    await viewModel.submitMove(
      PlacePiece(slotIndex: slotIndex, origin: origin),
    );
  }

  @override
  void completeResolution() {
    viewModel.completeResolution();
  }

  @override
  void dispose() {
    _listenerMap.clear();
    viewModel.dispose();
  }
}

/// Registered [IVariantUiAdapter] for `hexa_lines` (`ADR-0008`).
///
/// Renders the shared pointy-top [HexBoardWidget], interactive 3-slot [Tray]
/// with tap-to-place controls, line-clear highlight window coordinated with
/// `isResolving` (`UC-004 A2`), and active [Streak] badge across responsive
/// mobile and desktop/web viewports.
final class HexaLinesUiAdapter implements IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Default duration of the cleared-line visual highlight window (~250–300ms).
  static const Duration defaultHighlightDuration = Duration(milliseconds: 280);

  final HexaLinesFactory _factory;
  final HexaLinesPresenter _presenter;
  final Duration highlightDuration;

  HexaLinesUiAdapter({
    HexaLinesFactory? factory,
    this._presenter = const HexaLinesPresenter(),
    this.highlightDuration = defaultHighlightDuration,
  }) : _factory = factory ?? HexaLinesFactory();

  @override
  String get gameId => _factory.gameId;

  @override
  IGameSessionController createController(WidgetRef ref) {
    final startGameUseCase = StartGameUseCase<HexColor, PlacePiece, LinesState>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
    );
    final submitMoveUseCase =
        SubmitMoveUseCase<HexColor, PlacePiece, LinesState>(
          recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
        );
    final viewModel =
        GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          submitMoveUseCase: submitMoveUseCase,
          presenter: _presenter,
        );
    return HexaLinesSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  ) {
    final boardView = state.boardView;
    if (boardView is! HexaLinesBoardView ||
        controller is! HexaLinesSessionController) {
      return const SizedBox.shrink();
    }

    return _HexaLinesPlayArea(
      controller: controller,
      state: state,
      boardView: boardView,
      highlightDuration: highlightDuration,
      wideBreakpoint: _wideBreakpoint,
    );
  }
}

final class _HexaLinesPlayArea extends StatefulWidget {
  final HexaLinesSessionController controller;
  final GameViewState<Object?> state;
  final HexaLinesBoardView boardView;
  final Duration highlightDuration;
  final double wideBreakpoint;

  const _HexaLinesPlayArea({
    required this.controller,
    required this.state,
    required this.boardView,
    required this.highlightDuration,
    required this.wideBreakpoint,
  });

  @override
  State<_HexaLinesPlayArea> createState() => _HexaLinesPlayAreaState();
}

final class _HexaLinesPlayAreaState extends State<_HexaLinesPlayArea> {
  int? _selectedSlot;
  Set<Coord> _highlightedCoords = const <Coord>{};
  int? _highlightedMoveCount;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _syncResolutionHighlight();
  }

  @override
  void didUpdateWidget(covariant _HexaLinesPlayArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.moveCount == 0 && oldWidget.state.moveCount != 0) {
      _cancelHighlight();
      _selectedSlot = null;
      _highlightedMoveCount = null;
    }

    final selected = _selectedSlot;
    if (selected != null &&
        (selected < 0 ||
            selected >= widget.boardView.tray.length ||
            widget.boardView.tray[selected] == null)) {
      _selectedSlot = null;
    }

    _syncResolutionHighlight();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    super.dispose();
  }

  void _cancelHighlight() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    _highlightedCoords = const <Coord>{};
  }

  void _syncResolutionHighlight() {
    if (!widget.state.isResolving) {
      return;
    }
    if (_highlightedMoveCount == widget.state.moveCount) {
      return;
    }
    final cleared = _extractClearedCoords(widget.state.lastEvents);
    if (cleared.isEmpty) {
      return;
    }

    _highlightTimer?.cancel();
    _highlightedMoveCount = widget.state.moveCount;
    _highlightedCoords = cleared;
    _highlightTimer = Timer(widget.highlightDuration, _completeHighlight);
  }

  void _completeHighlight() {
    _highlightTimer = null;
    if (!mounted) return;
    setState(() {
      _highlightedCoords = const <Coord>{};
    });
    widget.controller.completeResolution();
  }

  Set<Coord> _extractClearedCoords(List<IDomainEvent> events) {
    final coords = <Coord>{};
    for (final event in events) {
      if (event is LineCleared) {
        coords.addAll(event.line.coords);
      }
    }
    return coords;
  }

  void _onTraySlotTap(int index) {
    if (widget.state.isResolving) {
      return;
    }
    if (index < 0 || index >= widget.boardView.tray.length) {
      return;
    }
    if (widget.boardView.tray[index] == null) {
      return;
    }
    setState(() {
      _selectedSlot = _selectedSlot == index ? null : index;
    });
  }

  void _onBoardCellTap(Coord coord) {
    if (widget.state.isResolving) {
      return;
    }
    final slotIndex = _selectedSlot;
    if (slotIndex == null) {
      return;
    }
    unawaited(_submitSelectedSlot(slotIndex, coord));
  }

  Future<void> _submitSelectedSlot(int slotIndex, Coord origin) async {
    await widget.controller.submitPlacePiece(slotIndex, origin);
    if (!mounted) return;
    final latest = widget.controller.state;
    if (latest.lastRejection == null && latest.errorCode == null) {
      setState(() {
        _selectedSlot = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final l10n = AppLocalizations.of(context)!;
    final boardView = widget.boardView;

    final cellColors = <Coord, Color>{
      for (final entry in boardView.occupiedCells.entries)
        entry.key: palette.colorFor(entry.value),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide =
            constraints.maxWidth > widget.wideBreakpoint &&
            constraints.maxWidth > constraints.maxHeight;

        final boardWidget = HexBoardWidget(
          radius: boardView.boardRadius,
          coords: boardView.boardCoords,
          cellColors: cellColors,
          highlightedCoords: _highlightedCoords,
          onCellTap: _onBoardCellTap,
        );

        final trayPanel = _HexaLinesTray(
          label: l10n.trayLabel,
          streakText: boardView.streak > 1
              ? l10n.streakLabel(boardView.streak)
              : null,
          tray: boardView.tray,
          selectedSlot: _selectedSlot,
          isInputLocked: widget.state.isResolving,
          onSlotTap: _onTraySlotTap,
          palette: palette,
          vertical: isWide,
        );

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: boardWidget),
                const SizedBox(width: 20),
                SizedBox(width: 260, child: trayPanel),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: boardWidget),
              const SizedBox(height: 12),
              SizedBox(height: 148, child: trayPanel),
            ],
          ),
        );
      },
    );
  }
}

final class _HexaLinesTray extends StatelessWidget {
  final String label;
  final String? streakText;
  final List<Piece<HexColor>?> tray;
  final int? selectedSlot;
  final bool isInputLocked;
  final ValueChanged<int> onSlotTap;
  final HexaPalette palette;
  final bool vertical;

  const _HexaLinesTray({
    required this.label,
    required this.streakText,
    required this.tray,
    required this.selectedSlot,
    required this.isInputLocked,
    required this.onSlotTap,
    required this.palette,
    required this.vertical,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final slots = List<Widget>.generate(tray.length, (index) {
      final piece = tray[index];
      final isSelected = selectedSlot == index && piece != null;
      final borderColor = isSelected ? colors.primary : colors.outlineVariant;
      final fillColor = isSelected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLow;

      final slotCard = Semantics(
        selected: isSelected,
        button: piece != null,
        child: Material(
          color: fillColor,
          elevation: isSelected ? 4 : 0,
          shadowColor: colors.shadow,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: Key('tray_slot_$index'),
            borderRadius: BorderRadius.circular(14),
            onTap: (piece == null || isInputLocked)
                ? null
                : () => onSlotTap(index),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: borderColor,
                  width: isSelected ? 2.5 : 1.0,
                ),
              ),
              padding: const EdgeInsets.all(8),
              child: piece == null
                  ? const SizedBox.expand()
                  : HexPiecePreview(
                      cells: <Coord, Color>{
                        for (final entry in piece.cells.entries)
                          entry.key: palette.colorFor(entry.value),
                      },
                    ),
            ),
          ),
        ),
      );
      return Expanded(
        child: Padding(
          padding: vertical
              ? EdgeInsets.only(bottom: index < tray.length - 1 ? 10 : 0)
              : EdgeInsets.only(right: index < tray.length - 1 ? 10 : 0),
          child: slotCard,
        ),
      );
    });

    return Container(
      key: const Key('hexa_lines_tray'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (streakText != null) ...[
                const SizedBox(width: 8),
                _StreakBadge(label: streakText!),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: vertical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: slots,
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: slots,
                  ),
          ),
        ],
      ),
    );
  }
}

final class _StreakBadge extends StatelessWidget {
  final String label;

  const _StreakBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      key: const Key('hexa_lines_streak_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 16,
            color: colors.onTertiaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onTertiaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
