import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Fixed per-piece palette indexed by [FitPoolPieceView.colorIndex] /
/// [FitPlacedPieceView.colorIndex] (one entry per [FitBoardView.paletteSize]),
/// so a piece keeps its color in the pool and on the board.
const List<Color> hexaFitPieceColors = <Color>[
  Color(0xFFE53935),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF8E24AA),
  Color(0xFFFB8C00),
  Color(0xFF00ACC1),
  Color(0xFFD81B60),
  Color(0xFF6D4C41),
  Color(0xFF7CB342),
];

Color _pieceColor(int colorIndex) {
  assert(hexaFitPieceColors.length == FitBoardView.paletteSize);
  return hexaFitPieceColors[colorIndex];
}

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_fit` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaFitSessionController implements IGameSessionController {
  final GameViewModel<PieceId, FitMove, FitState, FitBoardView> viewModel;
  final IClock clock;
  final IAudioService? audioService;
  final Map<GameSessionStateListener, GameStateListener<FitBoardView>>
  _listenerMap = <GameSessionStateListener, GameStateListener<FitBoardView>>{};

  HexaFitSessionController({
    required this.viewModel,
    required this.clock,
    this.audioService,
  });

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<FitBoardView> next) => listener(next);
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

  /// Starts the **Level** in [config]. [resume] is ignored: level-based play
  /// has no **SavedSession**, so every start is a clean attempt.
  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    await viewModel.start(config: config, clock: clock);
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain(clock: clock);
  }

  @override
  Future<void> undo() async {
    await viewModel.undo();
  }

  @override
  Future<void> redo() async {
    await viewModel.redo();
  }

  @override
  Future<bool> startNextLevel() => viewModel.startNextLevel();

  @override
  void refreshElapsed() {
    viewModel.refreshElapsed();
  }

  @override
  void pause() {
    viewModel.pause();
  }

  @override
  void resume() {
    viewModel.resume();
  }

  /// Places pool piece [pieceId] with its `(0,0)` anchor at [origin].
  Future<void> placePiece(int pieceId, Coord origin) async {
    await viewModel.submitMove(
      FitPlacePiece(pieceId: PieceId(pieceId), origin: origin),
    );
  }

  /// Rotates pool piece [pieceId] by [steps] × 60° (positive = clockwise).
  Future<void> rotatePiece(int pieceId, int steps) async {
    await viewModel.submitMove(
      FitRotatePiece(pieceId: PieceId(pieceId), steps: steps),
    );
  }

  /// Returns placed piece [pieceId] to the **Piece Pool**.
  Future<void> removePiece(int pieceId) async {
    await viewModel.submitMove(FitRemovePiece(pieceId: PieceId(pieceId)));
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

/// Registered [IVariantUiAdapter] for `hexa_fit` (`ADR-0008`).
///
/// Renders the level **Shape** on a hex canvas, the **Piece Pool** with
/// reduced-size pieces in stable per-piece colors, drag-and-drop placement with
/// snap-to-hex and a valid/invalid preview, tap-to-rotate pool pieces with
/// ⟳/⟲ buttons on the selected one, and tap-to-remove placed pieces.
final class HexaFitUiAdapter extends IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Upward touch offset applied to dragged pieces so the finger never hides
  /// the piece or its snapped target cells (same as Hexa Lines).
  static const Offset dragTouchOffset = Offset(0.0, -80.0);

  final HexaFitFactory? _factory;
  final HexaFitPresenter _presenter;

  /// Uses [factory] when given; otherwise the `hexa_fit` factory registered in
  /// [gameVariantRegistryProvider], so **Par** comes from the level catalog.
  /// A missing or mistyped registration fails loudly.
  const HexaFitUiAdapter({
    this._factory,
    this._presenter = const HexaFitPresenter(),
  });

  @override
  String get gameId => HexaFitFactory.defaultGameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaFitTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaFitDescription;

  @override
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) =>
      switch (rejection.code) {
        HexaFitRules.outOfShapeCode => l10n.rejectionHexaFitOutOfShape,
        HexaFitRules.overlapCode => l10n.rejectionHexaFitOverlap,
        _ => null,
      };

  HexaFitFactory _resolveFactory(WidgetRef ref) =>
      _factory ??
      ref.read(gameVariantRegistryProvider).get(gameId) as HexaFitFactory;

  @override
  IGameSessionController createController(WidgetRef ref) {
    final factory = _resolveFactory(ref);
    final audioService = ref.read(audioServiceProvider);
    // Level-based play has no SavedSession: no session persistence, so
    // leaving a level mid-play discards the attempt.
    final startGameUseCase = createStartGameUseCase<PieceId, FitMove, FitState>(
      ref,
      persistSession: false,
    );
    final viewModel = GameViewModel<PieceId, FitMove, FitState, FitBoardView>(
      gameId: factory.gameId,
      factory: factory,
      startGameUseCase: startGameUseCase,
      submitMoveUseCase: SubmitMoveUseCase<PieceId, FitMove, FitState>(
        recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
      ),
      locateLevelUseCase: ref.read(locateLevelUseCaseProvider),
      findLevelUseCase: ref.read(findLevelUseCaseProvider),
      presenter: _presenter,
      audioService: audioService,
    );
    return HexaFitSessionController(
      viewModel: viewModel,
      clock: ref.read(clockProvider),
      audioService: audioService,
    );
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state,
  ) {
    final boardView = state.boardView;
    if (boardView is! FitBoardView || controller is! HexaFitSessionController) {
      return const SizedBox.shrink();
    }
    return _HexaFitPlayArea(
      controller: controller,
      state: state,
      boardView: boardView,
      audioService: controller.audioService,
      wideBreakpoint: _wideBreakpoint,
    );
  }
}

final class _HexaFitPlayArea extends StatefulWidget {
  final HexaFitSessionController controller;
  final GameViewState<Object?> state;
  final FitBoardView boardView;
  final IAudioService? audioService;
  final double wideBreakpoint;

  const _HexaFitPlayArea({
    required this.controller,
    required this.state,
    required this.boardView,
    required this.audioService,
    required this.wideBreakpoint,
  });

  @override
  State<_HexaFitPlayArea> createState() => _HexaFitPlayAreaState();
}

final class _HexaFitPlayAreaState extends State<_HexaFitPlayArea> {
  static const double _boardPadding = 8.0;
  static const double _dragOverlayPadding = 4.0;

  final GlobalKey _playAreaKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();

  HexGeometry? _boardGeometry;
  int? _selectedPiece;
  int? _draggingPiece;
  Offset? _dragPointerGlobal;
  Coord? _dragTargetOrigin;
  FitPlacementPreview? _dragPreview;

  bool get _isLocked =>
      widget.state.isResolving ||
      widget.state.isLoading ||
      widget.state.status != GameStatus.playing;

  FitPoolPieceView? _poolPiece(int? pieceId) =>
      pieceId == null ? null : widget.boardView.poolPiece(pieceId);

  @override
  void didUpdateWidget(covariant _HexaFitPlayArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_poolPiece(_selectedPiece) == null) _selectedPiece = null;
    if (_poolPiece(_draggingPiece) == null) _resetDrag();
  }

  void _resetDrag() {
    _draggingPiece = null;
    _dragPointerGlobal = null;
    _dragTargetOrigin = null;
    _dragPreview = null;
  }

  void _playCue(SoundCue cue) {
    unawaited(widget.audioService?.playSafely(cue));
  }

  void _onPoolPieceTap(int pieceId) {
    if (_isLocked) return;
    setState(() => _selectedPiece = pieceId);
    unawaited(widget.controller.rotatePiece(pieceId, 1));
  }

  void _rotateSelected(int steps) {
    final selected = _selectedPiece;
    if (_isLocked || selected == null) return;
    unawaited(widget.controller.rotatePiece(selected, steps));
  }

  void _onPanStart(int pieceId, DragStartDetails details) {
    if (_isLocked) return;
    setState(() {
      _selectedPiece = pieceId;
      _updateDrag(pieceId, details.globalPosition);
    });
    _playCue(HexaFitSoundCues.piecePickup);
  }

  void _onPanUpdate(int pieceId, DragUpdateDetails details) {
    if (_draggingPiece != pieceId) return;
    setState(() => _updateDrag(pieceId, details.globalPosition));
  }

  void _onPanEnd(int pieceId) {
    if (_draggingPiece != pieceId) return;
    final origin = _dragTargetOrigin;
    setState(_resetDrag);
    if (!_isLocked && origin != null) {
      // Invalid drops over the board are submitted too, so the player gets
      // the localized rejection while the piece stays in the pool. A drop
      // entirely off the board is a cancel and submits nothing.
      unawaited(widget.controller.placePiece(pieceId, origin));
    } else {
      _playCue(HexaFitSoundCues.pieceSnapBack);
    }
  }

  void _onPanCancel(int pieceId) {
    if (_draggingPiece != pieceId) return;
    setState(_resetDrag);
    _playCue(HexaFitSoundCues.pieceSnapBack);
  }

  void _updateDrag(int pieceId, Offset pointerGlobal) {
    _draggingPiece = pieceId;
    _dragPointerGlobal = pointerGlobal;
    _dragTargetOrigin = null;
    _dragPreview = null;

    final boardBox = _boardKey.currentContext?.findRenderObject();
    if (boardBox is! RenderBox || !boardBox.hasSize) return;
    final geometry =
        _boardGeometry ??
        HexGeometry.fitRadius(
          radius: widget.boardView.boardRadius,
          viewportSize: boardBox.size,
          padding: _boardPadding,
        );
    final anchorLocal = boardBox.globalToLocal(
      pointerGlobal + HexaFitUiAdapter.dragTouchOffset,
    );
    final origin = geometry.pixelToAxial(anchorLocal);
    final preview = widget.boardView.previewPlacement(pieceId, origin);
    final canvas = widget.boardView.canvasCoords.toSet();
    if (preview.isEmpty || !preview.coords.any(canvas.contains)) return;
    _dragTargetOrigin = origin;
    _dragPreview = preview;
  }

  void _onBoardCellTap(Coord coord) {
    if (_isLocked) return;
    final pieceId = widget.boardView.pieceAt(coord);
    if (pieceId == null) return;
    unawaited(widget.controller.removePiece(pieceId));
  }

  Widget? _buildDraggedOverlay() {
    final piece = _poolPiece(_draggingPiece);
    final pointerGlobal = _dragPointerGlobal;
    final playAreaBox = _playAreaKey.currentContext?.findRenderObject();
    if (piece == null ||
        pointerGlobal == null ||
        playAreaBox is! RenderBox ||
        !playAreaBox.hasSize) {
      return null;
    }
    final hexSize = (_boardGeometry?.hexSize ?? 22.0).clamp(10.0, 42.0);
    final size = HexGeometry.coordsBoundingSize(
      piece.offsets,
      hexSize: hexSize,
      padding: _dragOverlayPadding,
    );
    final geometry = HexGeometry.fitCoords(
      coords: piece.offsets,
      viewportSize: size,
      padding: _dragOverlayPadding,
      maxHexSize: hexSize,
    );
    final anchorInOverlay = geometry.axialToPixel(const Coord(0, 0));
    final anchorLocal = playAreaBox.globalToLocal(
      pointerGlobal + HexaFitUiAdapter.dragTouchOffset,
    );
    final color = _pieceColor(piece.colorIndex);
    return Positioned(
      left: anchorLocal.dx - anchorInOverlay.dx,
      top: anchorLocal.dy - anchorInOverlay.dy,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9,
          child: SizedBox(
            key: const Key('hexa_fit_dragged_piece'),
            width: size.width,
            height: size.height,
            child: HexPiecePreview(
              cells: {for (final offset in piece.offsets) offset: color},
              maxHexSize: hexSize,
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
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final boardView = widget.boardView;
    final shape = boardView.shapeCoords.toSet();
    final canvas = boardView.canvasCoords;

    // Cells outside the Shape blend into the background so the Shape reads as
    // an outlined target area.
    final cellColors = <Coord, Color>{
      for (final coord in canvas)
        if (!shape.contains(coord)) coord: colors.surface,
      for (final piece in boardView.placedPieces)
        for (final coord in piece.coords) coord: _pieceColor(piece.colorIndex),
    };

    final preview = _dragPreview;
    final draggingColor = _poolPiece(_draggingPiece)?.colorIndex;
    final previewCellColors = preview == null || draggingColor == null
        ? const <Coord, Color>{}
        : <Coord, Color>{
            for (final coord in preview.coords)
              coord: preview.isValid
                  ? _pieceColor(draggingColor).withValues(alpha: 0.45)
                  : colors.error.withValues(alpha: 0.45),
          };

    final overlay = _buildDraggedOverlay();

    return Stack(
      key: _playAreaKey,
      clipBehavior: Clip.none,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth > widget.wideBreakpoint &&
                constraints.maxWidth > constraints.maxHeight;
            final board = SizedBox(
              key: _boardKey,
              child: HexBoardWidget(
                radius: boardView.boardRadius,
                coords: canvas,
                cellColors: cellColors,
                previewCellColors: previewCellColors,
                previewIsValid: preview?.isValid,
                padding: _boardPadding,
                onCellTap: _onBoardCellTap,
                onGeometryChanged: (geometry) => _boardGeometry = geometry,
              ),
            );
            final pool = _HexaFitPiecePool(
              label: l10n.piecePoolLabel,
              pieces: boardView.poolPieces,
              selectedPiece: _selectedPiece,
              draggingPiece: _draggingPiece,
              isLocked: _isLocked,
              rotateClockwiseTooltip: l10n.rotateClockwiseTooltip,
              rotateCounterClockwiseTooltip: l10n.rotateCounterClockwiseTooltip,
              onTap: _onPoolPieceTap,
              onRotate: _rotateSelected,
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              onPanCancel: _onPanCancel,
            );
            if (isWide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: board),
                    const SizedBox(width: 20),
                    SizedBox(width: 280, child: pool),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: board),
                  const SizedBox(height: 12),
                  pool,
                ],
              ),
            );
          },
        ),
        ?overlay,
      ],
    );
  }
}

final class _HexaFitPiecePool extends StatelessWidget {
  static const double _pieceExtent = 64.0;

  final String label;
  final List<FitPoolPieceView> pieces;
  final int? selectedPiece;
  final int? draggingPiece;
  final bool isLocked;
  final String rotateClockwiseTooltip;
  final String rotateCounterClockwiseTooltip;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onRotate;
  final void Function(int pieceId, DragStartDetails details) onPanStart;
  final void Function(int pieceId, DragUpdateDetails details) onPanUpdate;
  final ValueChanged<int> onPanEnd;
  final ValueChanged<int> onPanCancel;

  const _HexaFitPiecePool({
    required this.label,
    required this.pieces,
    required this.selectedPiece,
    required this.draggingPiece,
    required this.isLocked,
    required this.rotateClockwiseTooltip,
    required this.rotateCounterClockwiseTooltip,
    required this.onTap,
    required this.onRotate,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onPanCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      key: const Key('hexa_fit_piece_pool'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final piece in pieces) _buildPiece(context, piece)],
          ),
        ],
      ),
    );
  }

  Widget _buildPiece(BuildContext context, FitPoolPieceView piece) {
    final colors = Theme.of(context).colorScheme;
    final id = piece.pieceId;
    final isSelected = selectedPiece == id;
    final isDragging = draggingPiece == id;
    final color = _pieceColor(piece.colorIndex);

    final card = GestureDetector(
      key: Key('hexa_fit_pool_piece_$id'),
      behavior: HitTestBehavior.opaque,
      onTap: isLocked ? null : () => onTap(id),
      onPanStart: isLocked ? null : (details) => onPanStart(id, details),
      onPanUpdate: isLocked ? null : (details) => onPanUpdate(id, details),
      onPanEnd: isLocked ? null : (_) => onPanEnd(id),
      onPanCancel: isLocked ? null : () => onPanCancel(id),
      child: Container(
        width: _pieceExtent,
        height: _pieceExtent,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.primaryContainer.withValues(alpha: 0.45)
              : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? colors.primary : colors.outlineVariant,
            width: isSelected ? 2.5 : 1.0,
          ),
        ),
        child: Opacity(
          opacity: isDragging ? 0.25 : 1.0,
          child: HexPiecePreview(
            cells: {for (final offset in piece.offsets) offset: color},
            maxHexSize: 12.0,
            padding: 2.0,
          ),
        ),
      ),
    );

    // The tree shape must not depend on selection: selecting a piece on pan
    // start would otherwise re-parent the detector and drop the live drag.
    return Semantics(
      button: true,
      selected: isSelected,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          card,
          if (isSelected)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RotateButton(
                  key: const Key('hexa_fit_rotate_ccw_button'),
                  icon: Icons.rotate_left_rounded,
                  tooltip: rotateCounterClockwiseTooltip,
                  onPressed: isLocked ? null : () => onRotate(-1),
                ),
                _RotateButton(
                  key: const Key('hexa_fit_rotate_cw_button'),
                  icon: Icons.rotate_right_rounded,
                  tooltip: rotateClockwiseTooltip,
                  onPressed: isLocked ? null : () => onRotate(1),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

final class _RotateButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _RotateButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, size: 20),
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    onPressed: onPressed,
  );
}
