import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_lines` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaLinesSessionController implements IGameSessionController {
  final GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>
  viewModel;
  final HexaLinesPresenter presenter;
  final Map<
    GameSessionStateListener,
    GameStateListener<HexaLinesBoardView>
  >
  _listenerMap =
      <GameSessionStateListener, GameStateListener<HexaLinesBoardView>>{};

  HexaLinesSessionController({
    required this.viewModel,
    this.presenter = const HexaLinesPresenter(),
  });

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
  Future<void> start({bool resume = false}) async {
    await viewModel.start(resume: resume);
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

  /// Computes a live placement preview for [slotIndex] anchored at [origin]
  /// through pure-Dart [HexaLinesPresenter] validation (`ADR-0003`).
  HexaLinesPlacementPreview previewPlacement(int slotIndex, Coord origin) {
    final engine = viewModel.engine;
    if (engine == null) {
      return const HexaLinesPlacementPreview.empty();
    }
    return presenter.previewPlacement(engine.session.state, slotIndex, origin);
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
/// with tactile drag-and-drop (upward touch offset + live translucent ghost
/// snap preview) and tap-to-place controls, line-clear highlight window
/// coordinated with `isResolving` (`UC-004 A2`), and active [Streak] badge
/// across responsive mobile and desktop/web viewports.
final class HexaLinesUiAdapter implements IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Upward touch offset applied to dragged pieces so the player's finger
  /// never obscures the piece or snapped target cells (`UC-004`).
  static const Offset dragTouchOffset = Offset(0.0, -80.0);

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
    final persistSessionUseCase = ref.read(persistSessionUseCaseProvider);
    final startGameUseCase = StartGameUseCase<HexColor, PlacePiece, LinesState>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
      savedSessionRepository: ref.read(savedSessionRepositoryProvider),
      persistSessionUseCase: persistSessionUseCase,
    );
    final submitMoveUseCase =
        SubmitMoveUseCase<HexColor, PlacePiece, LinesState>(
          recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
          persistSessionUseCase: persistSessionUseCase,
        );
    final viewModel =
        GameViewModel<HexColor, PlacePiece, LinesState, HexaLinesBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          submitMoveUseCase: submitMoveUseCase,
          presenter: _presenter,
        );
    return HexaLinesSessionController(
      viewModel: viewModel,
      presenter: _presenter,
    );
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
  static const double _boardPadding = 8.0;
  static const double _dragOverlayPadding = 4.0;

  final GlobalKey _playAreaKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();

  HexGeometry? _boardGeometry;
  int? _selectedSlot;
  int? _draggingSlot;
  Offset? _dragPointerGlobal;
  Coord? _dragTargetOrigin;
  HexaLinesPlacementPreview? _dragPreview;
  bool _isDragOverBoard = false;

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
      _resetDragFields();
    }

    if (widget.state.isResolving) {
      _resetDragFields();
    }

    final selected = _selectedSlot;
    if (selected != null &&
        (selected < 0 ||
            selected >= widget.boardView.tray.length ||
            widget.boardView.tray[selected] == null)) {
      _selectedSlot = null;
    }

    final dragging = _draggingSlot;
    if (dragging != null &&
        (dragging < 0 ||
            dragging >= widget.boardView.tray.length ||
            widget.boardView.tray[dragging] == null)) {
      _resetDragFields();
    }

    _syncResolutionHighlight();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    super.dispose();
  }

  void _resetDragFields() {
    _draggingSlot = null;
    _dragPointerGlobal = null;
    _dragTargetOrigin = null;
    _dragPreview = null;
    _isDragOverBoard = false;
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

  void _onTrayPanStart(int index, DragStartDetails details) {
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
      _selectedSlot = null;
      _updateDragState(index, details.globalPosition);
    });
  }

  void _onTrayPanUpdate(int index, DragUpdateDetails details) {
    if (widget.state.isResolving) {
      if (_draggingSlot != null) {
        setState(_resetDragFields);
      }
      return;
    }
    if (_draggingSlot != index) {
      return;
    }
    setState(() {
      _updateDragState(index, details.globalPosition);
    });
  }

  void _onTrayPanEnd(int index, DragEndDetails details) {
    if (_draggingSlot != index) {
      return;
    }
    final targetOrigin = _dragTargetOrigin;
    final wasOverBoard = _isDragOverBoard;
    setState(_resetDragFields);

    if (!widget.state.isResolving && wasOverBoard && targetOrigin != null) {
      unawaited(_submitSlotPlacement(index, targetOrigin));
    }
  }

  void _onTrayPanCancel(int index) {
    if (_draggingSlot != index) {
      return;
    }
    setState(_resetDragFields);
  }

  void _updateDragState(int slotIndex, Offset pointerGlobal) {
    _draggingSlot = slotIndex;
    _dragPointerGlobal = pointerGlobal;
    _dragTargetOrigin = null;
    _dragPreview = null;
    _isDragOverBoard = false;

    final boardRenderObject = _boardKey.currentContext?.findRenderObject();
    if (boardRenderObject is! RenderBox || !boardRenderObject.hasSize) {
      return;
    }

    final geometry =
        _boardGeometry ??
        HexGeometry.fitRadius(
          radius: widget.boardView.boardRadius,
          viewportSize: boardRenderObject.size,
          padding: _boardPadding,
        );
    final anchorGlobal = pointerGlobal + HexaLinesUiAdapter.dragTouchOffset;
    final boardLocal = boardRenderObject.globalToLocal(anchorGlobal);
    final origin = geometry.pixelToAxial(boardLocal);

    final preview = widget.controller.previewPlacement(slotIndex, origin);
    if (preview.isEmpty) {
      return;
    }

    final boardCoordSet = widget.boardView.boardCoords.toSet();
    final isOverBoard = preview.cells.keys.any(boardCoordSet.contains);
    if (!isOverBoard) {
      return;
    }

    _dragTargetOrigin = origin;
    _dragPreview = preview;
    _isDragOverBoard = true;
  }

  void _onBoardCellTap(Coord coord) {
    if (widget.state.isResolving) {
      return;
    }
    final slotIndex = _selectedSlot;
    if (slotIndex == null) {
      return;
    }
    unawaited(_submitSlotPlacement(slotIndex, coord));
  }

  Future<void> _submitSlotPlacement(int slotIndex, Coord origin) async {
    await widget.controller.submitPlacePiece(slotIndex, origin);
    if (!mounted) return;
    final latest = widget.controller.state;
    if (latest.lastRejection == null && latest.errorCode == null) {
      setState(() {
        _selectedSlot = null;
      });
    }
  }

  Widget? _buildDraggedPieceOverlay(HexaPalette palette) {
    final slotIndex = _draggingSlot;
    final pointerGlobal = _dragPointerGlobal;
    if (slotIndex == null || pointerGlobal == null) {
      return null;
    }
    if (slotIndex < 0 || slotIndex >= widget.boardView.tray.length) {
      return null;
    }
    final piece = widget.boardView.tray[slotIndex];
    if (piece == null) {
      return null;
    }

    final playAreaObject = _playAreaKey.currentContext?.findRenderObject();
    if (playAreaObject is! RenderBox || !playAreaObject.hasSize) {
      return null;
    }

    final anchorGlobal = pointerGlobal + HexaLinesUiAdapter.dragTouchOffset;
    final anchorLocal = playAreaObject.globalToLocal(anchorGlobal);
    final effectiveHexSize = (_boardGeometry?.hexSize ?? 22.0).clamp(
      14.0,
      42.0,
    );
    final overlaySize = HexGeometry.coordsBoundingSize(
      piece.cells.keys,
      hexSize: effectiveHexSize,
      padding: _dragOverlayPadding,
    );
    final previewGeometry = HexGeometry.fitCoords(
      coords: piece.cells.keys,
      viewportSize: overlaySize,
      padding: _dragOverlayPadding,
      maxHexSize: effectiveHexSize,
    );
    final anchorInOverlay = previewGeometry.axialToPixel(const Coord(0, 0));

    return Positioned(
      left: anchorLocal.dx - anchorInOverlay.dx,
      top: anchorLocal.dy - anchorInOverlay.dy,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9,
          child: SizedBox(
            key: const Key('dragged_piece_overlay'),
            width: overlaySize.width,
            height: overlaySize.height,
            child: HexPiecePreview(
              cells: <Coord, Color>{
                for (final entry in piece.cells.entries)
                  entry.key: palette.colorFor(entry.value),
              },
              maxHexSize: effectiveHexSize,
              padding: _dragOverlayPadding,
            ),
          ),
        ),
      ),
    );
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
    final boardCoordSet = boardView.boardCoords.toSet();

    final cellColors = <Coord, Color>{
      for (final entry in boardView.occupiedCells.entries)
        entry.key: palette.colorFor(entry.value),
    };

    final activePreview = _isDragOverBoard ? _dragPreview : null;
    final previewIsValid = activePreview?.isValid;
    final previewCellColors = activePreview == null
        ? const <Coord, Color>{}
        : <Coord, Color>{
            for (final entry in activePreview.cells.entries)
              if (boardCoordSet.contains(entry.key))
                entry.key: activePreview.isValid
                    ? palette.colorFor(entry.value).withValues(alpha: 0.42)
                    : theme.colorScheme.error.withValues(alpha: 0.45),
          };

    final draggedOverlay = _buildDraggedPieceOverlay(palette);

    return Stack(
      key: _playAreaKey,
      clipBehavior: Clip.none,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth > widget.wideBreakpoint &&
                constraints.maxWidth > constraints.maxHeight;

            final boardWidget = SizedBox(
              key: _boardKey,
              child: HexBoardWidget(
                radius: boardView.boardRadius,
                coords: boardView.boardCoords,
                cellColors: cellColors,
                previewCellColors: previewCellColors,
                previewIsValid: previewIsValid,
                highlightedCoords: _highlightedCoords,
                padding: _boardPadding,
                onCellTap: _onBoardCellTap,
                onGeometryChanged: (geometry) {
                  _boardGeometry = geometry;
                },
              ),
            );

            final trayPanel = _HexaLinesTray(
              label: l10n.trayLabel,
              streakText: boardView.streak > 1
                  ? l10n.streakLabel(boardView.streak)
                  : null,
              tray: boardView.tray,
              selectedSlot: _selectedSlot,
              draggingSlot: _draggingSlot,
              isInputLocked: widget.state.isResolving,
              onSlotTap: _onTraySlotTap,
              onSlotPanStart: _onTrayPanStart,
              onSlotPanUpdate: _onTrayPanUpdate,
              onSlotPanEnd: _onTrayPanEnd,
              onSlotPanCancel: _onTrayPanCancel,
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
        ),
        ?draggedOverlay,
      ],
    );
  }
}

final class _HexaLinesTray extends StatelessWidget {
  final String label;
  final String? streakText;
  final List<Piece<HexColor>?> tray;
  final int? selectedSlot;
  final int? draggingSlot;
  final bool isInputLocked;
  final ValueChanged<int> onSlotTap;
  final void Function(int index, DragStartDetails details) onSlotPanStart;
  final void Function(int index, DragUpdateDetails details) onSlotPanUpdate;
  final void Function(int index, DragEndDetails details) onSlotPanEnd;
  final ValueChanged<int> onSlotPanCancel;
  final HexaPalette palette;
  final bool vertical;

  const _HexaLinesTray({
    required this.label,
    required this.streakText,
    required this.tray,
    required this.selectedSlot,
    required this.draggingSlot,
    required this.isInputLocked,
    required this.onSlotTap,
    required this.onSlotPanStart,
    required this.onSlotPanUpdate,
    required this.onSlotPanEnd,
    required this.onSlotPanCancel,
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
      final isDragging = draggingSlot == index && piece != null;
      final isInteractive = piece != null && !isInputLocked;
      final borderColor = (isSelected || isDragging)
          ? colors.primary
          : colors.outlineVariant;
      final fillColor = isSelected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLow;

      final slotCard = Semantics(
        selected: isSelected,
        button: piece != null,
        child: GestureDetector(
          key: Key('tray_slot_$index'),
          behavior: HitTestBehavior.opaque,
          onPanStart: isInteractive
              ? (details) => onSlotPanStart(index, details)
              : null,
          onPanUpdate: isInteractive
              ? (details) => onSlotPanUpdate(index, details)
              : null,
          onPanEnd: isInteractive
              ? (details) => onSlotPanEnd(index, details)
              : null,
          onPanCancel: isInteractive ? () => onSlotPanCancel(index) : null,
          child: Material(
            color: fillColor,
            elevation: isSelected ? 4 : 0,
            shadowColor: colors.shadow,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: isInteractive ? () => onSlotTap(index) : null,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: borderColor,
                    width: (isSelected || isDragging) ? 2.5 : 1.0,
                  ),
                ),
                padding: const EdgeInsets.all(8),
                child: piece == null
                    ? const SizedBox.expand()
                    : Opacity(
                        opacity: isDragging ? 0.25 : 1.0,
                        child: HexPiecePreview(
                          cells: <Coord, Color>{
                            for (final entry in piece.cells.entries)
                              entry.key: palette.colorFor(entry.value),
                          },
                        ),
                      ),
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
