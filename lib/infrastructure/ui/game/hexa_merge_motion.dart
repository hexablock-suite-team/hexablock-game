import 'dart:async';
import 'dart:math' as math;

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:material_ui/material_ui.dart';

import 'hexa_merge_board_surface.dart';

/// Returns the unit screen-space direction vector (`+x` East, `+y` Down) for
/// [direction], matching `ADR-0005` pointy-top axial directions.
Offset hexaMergeDirectionUnitVector(HexDirection direction) {
  final angleRad = direction.index * (math.pi / 3.0);
  return Offset(math.cos(angleRad), math.sin(angleRad));
}

/// Computes a damped directional nudge/shake offset along [direction] for
/// normalized [progress] in `[0.0, 1.0]`.
///
/// Nudges in [direction] first, rebounds gently, and returns strictly to
/// [Offset.zero] at `progress <= 0.0` and `progress >= 1.0`.
Offset hexaMergeShakeOffset(
  HexDirection direction,
  double progress, {
  double amplitude = 10.0,
}) {
  if (progress <= 0.0 || progress >= 1.0) {
    return Offset.zero;
  }
  final decay = 1.0 - progress;
  final wave = math.sin(progress * math.pi * 2.0) * decay;
  return hexaMergeDirectionUnitVector(direction) * (amplitude * wave);
}

/// Immutable sliding tile descriptor interpolated between [from] and [to] at
/// eased factor [t] in `[0.0, 1.0]`.
@immutable
final class HexaMergeSlidingTile {
  final Coord from;
  final Coord to;
  final int value;
  final double t;

  const HexaMergeSlidingTile({
    required this.from,
    required this.to,
    required this.value,
    required this.t,
  });
}

/// Immutable stationary, popping, or spawning tile descriptor anchored at
/// [coord] with visual [scale] and [opacity].
@immutable
final class HexaMergeStyledTile {
  final Coord coord;
  final int value;
  final double scale;
  final double opacity;

  const HexaMergeStyledTile({
    required this.coord,
    required this.value,
    this.scale = 1.0,
    this.opacity = 1.0,
  });
}

/// Immutable animation frame derived from [HexaMergeBoardView] and normalized
/// progress in `[0.0, 1.0]`, separating static hidden coordinates from active
/// slide, merge-pop, and spawn overlay elements.
@immutable
final class HexaMergeMotionFrame {
  /// Fraction of the resolution timeline dedicated to sliding tiles from
  /// `from -> to` before merge-pop and spawn-in begin.
  static const double slidePhaseEnd = 0.62;

  static const HexaMergeMotionFrame idle = HexaMergeMotionFrame._(
    isIdle: true,
    hiddenStaticCoords: <Coord>{},
    anchorTiles: <HexaMergeStyledTile>[],
    slidingTiles: <HexaMergeSlidingTile>[],
    poppingTiles: <HexaMergeStyledTile>[],
    spawningTile: null,
  );

  final bool isIdle;
  final Set<Coord> hiddenStaticCoords;
  final List<HexaMergeStyledTile> anchorTiles;
  final List<HexaMergeSlidingTile> slidingTiles;
  final List<HexaMergeStyledTile> poppingTiles;
  final HexaMergeStyledTile? spawningTile;

  const HexaMergeMotionFrame._({
    required this.isIdle,
    required this.hiddenStaticCoords,
    required this.anchorTiles,
    required this.slidingTiles,
    required this.poppingTiles,
    required this.spawningTile,
  });

  /// Computes the active motion overlay frame for [boardView] at normalized
  /// [progress] (`0.0` start -> `1.0` complete).
  factory HexaMergeMotionFrame.compute({
    required HexaMergeBoardView boardView,
    required double progress,
  }) {
    final clamped = progress.clamp(0.0, 1.0);
    final hasAnyMotion =
        boardView.lastMovements.isNotEmpty ||
        boardView.lastMergedCoords.isNotEmpty ||
        boardView.lastSpawnedCoord != null;
    if (!hasAnyMotion) {
      return idle;
    }

    if (clamped < slidePhaseEnd && boardView.lastMovements.isNotEmpty) {
      final rawSlideT = (clamped / slidePhaseEnd).clamp(0.0, 1.0);
      final easedT = Curves.easeOutCubic.transform(rawSlideT);

      final hidden = <Coord>{
        for (final movement in boardView.lastMovements) movement.to,
        ...boardView.lastMergedCoords,
        if (boardView.lastSpawnedCoord != null) boardView.lastSpawnedCoord!,
      };

      final incomingCounts = <Coord, int>{};
      final incomingValues = <Coord, int>{};
      for (final movement in boardView.lastMovements) {
        incomingCounts[movement.to] = (incomingCounts[movement.to] ?? 0) + 1;
        incomingValues[movement.to] = movement.tile.value;
      }

      // If a merge happened onto a leading tile that stayed stationary at the
      // destination coordinate, only one movement targets that coordinate.
      // Keep rendering the waiting pre-merge tile underneath the sliding tile.
      final anchors = <HexaMergeStyledTile>[];
      for (final mergedCoord in boardView.lastMergedCoords) {
        if ((incomingCounts[mergedCoord] ?? 0) == 1) {
          final mergedValue = boardView.tiles[mergedCoord];
          final anchorValue =
              incomingValues[mergedCoord] ??
              (mergedValue != null && mergedValue >= 4
                  ? mergedValue ~/ 2
                  : null);
          if (anchorValue != null) {
            anchors.add(
              HexaMergeStyledTile(coord: mergedCoord, value: anchorValue),
            );
          }
        }
      }

      final sliding = <HexaMergeSlidingTile>[
        for (final movement in boardView.lastMovements)
          HexaMergeSlidingTile(
            from: movement.from,
            to: movement.to,
            value: movement.tile.value,
            t: easedT,
          ),
      ];

      return HexaMergeMotionFrame._(
        isIdle: false,
        hiddenStaticCoords: Set<Coord>.unmodifiable(hidden),
        anchorTiles: List<HexaMergeStyledTile>.unmodifiable(anchors),
        slidingTiles: List<HexaMergeSlidingTile>.unmodifiable(sliding),
        poppingTiles: const <HexaMergeStyledTile>[],
        spawningTile: null,
      );
    }

    final phaseStart = boardView.lastMovements.isNotEmpty ? slidePhaseEnd : 0.0;
    final phaseSpan = math.max(1e-6, 1.0 - phaseStart);
    final u = ((clamped - phaseStart) / phaseSpan).clamp(0.0, 1.0);

    final hidden = <Coord>{
      ...boardView.lastMergedCoords,
      if (boardView.lastSpawnedCoord != null) boardView.lastSpawnedCoord!,
    };

    final popScale = 1.0 + 0.18 * math.sin(u * math.pi);
    final popping = <HexaMergeStyledTile>[
      for (final mergedCoord in boardView.lastMergedCoords)
        if (boardView.tiles[mergedCoord] != null)
          HexaMergeStyledTile(
            coord: mergedCoord,
            value: boardView.tiles[mergedCoord]!,
            scale: popScale,
          ),
    ];

    HexaMergeStyledTile? spawning;
    final spawnedCoord = boardView.lastSpawnedCoord;
    if (spawnedCoord != null && boardView.tiles[spawnedCoord] != null) {
      final easedSpawn = Curves.easeOutCubic.transform(u);
      spawning = HexaMergeStyledTile(
        coord: spawnedCoord,
        value: boardView.tiles[spawnedCoord]!,
        scale: 0.25 + 0.75 * easedSpawn,
        opacity: Curves.easeOut.transform(u),
      );
    }

    if (popping.isEmpty && spawning == null) {
      return idle;
    }

    return HexaMergeMotionFrame._(
      isIdle: false,
      hiddenStaticCoords: Set<Coord>.unmodifiable(hidden),
      anchorTiles: const <HexaMergeStyledTile>[],
      slidingTiles: const <HexaMergeSlidingTile>[],
      poppingTiles: List<HexaMergeStyledTile>.unmodifiable(popping),
      spawningTile: spawning,
    );
  }
}

/// Modular board motion wrapper composing [HexaMergeBoardSurface] with:
/// - Smooth `from -> to` slide interpolation, merge-pop, and spawn appear
///   animations coordinated with `isResolving` and [onResolutionComplete]
///   (`UC-004 A2`).
/// - Instantaneous cancellation on Undo, Play Again, or reset (`UC-005`).
/// - Brief directional nudge/shake along [rejectedDirection] on blocked slides
///   (`UC-004 A1`).
final class HexaMergeAnimatedBoard extends StatefulWidget {
  final HexaMergeBoardView boardView;
  final bool isResolving;
  final int moveCount;
  final bool hasTurnFeedback;
  final HexDirection? rejectedDirection;
  final int rejectionVersion;
  final Duration slideAnimationDuration;
  final Duration shakeDuration;
  final double padding;
  final VoidCallback onResolutionComplete;

  const HexaMergeAnimatedBoard({
    super.key,
    required this.boardView,
    required this.isResolving,
    required this.moveCount,
    required this.hasTurnFeedback,
    required this.rejectedDirection,
    required this.rejectionVersion,
    required this.slideAnimationDuration,
    required this.shakeDuration,
    required this.onResolutionComplete,
    this.padding = 8.0,
  });

  @override
  State<HexaMergeAnimatedBoard> createState() => _HexaMergeAnimatedBoardState();
}

final class _HexaMergeAnimatedBoardState extends State<HexaMergeAnimatedBoard>
    with TickerProviderStateMixin {
  late final AnimationController _resolutionController;
  late final AnimationController _shakeController;

  int? _resolvingMoveCount;
  bool _isSyncingResolution = false;
  bool _isSyncingShake = false;
  HexDirection? _activeShakeDirection;
  int _lastHandledRejectionVersion = 0;

  @override
  void initState() {
    super.initState();
    _resolutionController = AnimationController(
      vsync: this,
      duration: widget.slideAnimationDuration,
    )..addStatusListener(_onResolutionStatusChanged);
    _shakeController = AnimationController(
      vsync: this,
      duration: widget.shakeDuration,
    )..addStatusListener(_onShakeStatusChanged);
    _lastHandledRejectionVersion = widget.rejectionVersion;
    _syncResolutionAnimation();
  }

  @override
  void didUpdateWidget(covariant HexaMergeAnimatedBoard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.slideAnimationDuration != oldWidget.slideAnimationDuration) {
      _resolutionController.duration = widget.slideAnimationDuration;
    }
    if (widget.shakeDuration != oldWidget.shakeDuration) {
      _shakeController.duration = widget.shakeDuration;
    }

    // Undo, Play Again, or resolution cancellation restores immediately without
    // reverse animation (UC-005).
    if (widget.moveCount < oldWidget.moveCount ||
        (!widget.isResolving && oldWidget.isResolving)) {
      _cancelResolutionAnimation();
    }

    if (widget.moveCount != oldWidget.moveCount ||
        widget.rejectedDirection == null) {
      _cancelShakeAnimation();
    }

    if (widget.rejectionVersion != _lastHandledRejectionVersion) {
      _lastHandledRejectionVersion = widget.rejectionVersion;
      if (widget.rejectedDirection != null) {
        _startShakeAnimation(widget.rejectedDirection!);
      }
    }

    _syncResolutionAnimation();
  }

  @override
  void dispose() {
    _resolutionController.removeStatusListener(_onResolutionStatusChanged);
    _resolutionController.dispose();
    _shakeController.removeStatusListener(_onShakeStatusChanged);
    _shakeController.dispose();
    super.dispose();
  }

  void _syncResolutionAnimation() {
    if (!widget.isResolving) {
      _resolvingMoveCount = null;
      return;
    }
    if (!widget.hasTurnFeedback) {
      return;
    }
    if (_resolvingMoveCount == widget.moveCount) {
      return;
    }

    _cancelShakeAnimation();
    _resolvingMoveCount = widget.moveCount;
    _isSyncingResolution = true;
    try {
      _resolutionController.forward(from: 0.0);
    } finally {
      _isSyncingResolution = false;
    }
  }

  void _cancelResolutionAnimation() {
    _resolvingMoveCount = null;
    if (_resolutionController.isAnimating ||
        _resolutionController.value != 0.0) {
      _resolutionController.stop();
      _resolutionController.reset();
    }
  }

  void _onResolutionStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncingResolution) {
      scheduleMicrotask(_completeResolution);
    } else {
      _completeResolution();
    }
  }

  void _completeResolution() {
    if (!mounted) {
      return;
    }
    _resolutionController.reset();
    _resolvingMoveCount = null;
    widget.onResolutionComplete();
  }

  void _startShakeAnimation(HexDirection direction) {
    _activeShakeDirection = direction;
    _isSyncingShake = true;
    try {
      _shakeController.forward(from: 0.0);
    } finally {
      _isSyncingShake = false;
    }
  }

  void _cancelShakeAnimation() {
    _activeShakeDirection = null;
    if (_shakeController.isAnimating || _shakeController.value != 0.0) {
      _shakeController.stop();
      _shakeController.reset();
    }
  }

  void _onShakeStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (!mounted) {
      return;
    }
    if (_isSyncingShake) {
      _activeShakeDirection = null;
      _shakeController.reset();
      return;
    }
    setState(() {
      _activeShakeDirection = null;
      _shakeController.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hexaPalette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final mergePalette =
        theme.extension<HexaMergePalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaMergePalette.dark
            : HexaMergePalette.light);
    final textDirection = Directionality.of(context);

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        _resolutionController,
        _shakeController,
      ]),
      builder: (context, _) {
        final isAnimatingResolution =
            widget.isResolving &&
            _resolvingMoveCount == widget.moveCount &&
            _resolutionController.isAnimating;
        final frame = isAnimatingResolution
            ? HexaMergeMotionFrame.compute(
                boardView: widget.boardView,
                progress: _resolutionController.value,
              )
            : HexaMergeMotionFrame.idle;

        final shakeDirection = _activeShakeDirection;
        final shakeOffset =
            shakeDirection != null && _shakeController.isAnimating
            ? hexaMergeShakeOffset(shakeDirection, _shakeController.value)
            : Offset.zero;

        return Transform.translate(
          key: const Key('hexa_merge_board_shake'),
          offset: shakeOffset,
          child: Stack(
            fit: StackFit.expand,
            children: [
              HexaMergeBoardSurface(
                boardView: widget.boardView,
                padding: widget.padding,
                hiddenCoords: frame.hiddenStaticCoords,
              ),
              if (!frame.isIdle)
                Positioned.fill(
                  child: IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final geometry = HexGeometry.fitRadius(
                          radius: widget.boardView.boardRadius,
                          viewportSize: size,
                          padding: widget.padding,
                        );
                        return CustomPaint(
                          key: const Key('hexa_merge_motion_overlay'),
                          size: size,
                          painter: HexaMergeMotionPainter(
                            geometry: geometry,
                            frame: frame,
                            palette: mergePalette,
                            hexOutline: hexaPalette.hexOutline,
                            textDirection: textDirection,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Transient [CustomPainter] rendering sliding, merge-popping, and spawning
/// Hexa Merge tiles aligned via shared [HexGeometry].
final class HexaMergeMotionPainter extends CustomPainter {
  final HexGeometry geometry;
  final HexaMergeMotionFrame frame;
  final HexaMergePalette palette;
  final Color hexOutline;
  final TextDirection textDirection;

  const HexaMergeMotionPainter({
    required this.geometry,
    required this.frame,
    required this.palette,
    required this.hexOutline,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.hexSize <= 0.0 || frame.isIdle) {
      return;
    }

    for (final anchor in frame.anchorTiles) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(anchor.coord),
        value: anchor.value,
        scale: anchor.scale,
        opacity: anchor.opacity,
      );
    }

    for (final sliding in frame.slidingTiles) {
      final fromCenter = geometry.axialToPixel(sliding.from);
      final toCenter = geometry.axialToPixel(sliding.to);
      final center = Offset.lerp(fromCenter, toCenter, sliding.t)!;
      _paintTile(
        canvas: canvas,
        center: center,
        value: sliding.value,
        scale: 1.0,
        opacity: 1.0,
      );
    }

    for (final popping in frame.poppingTiles) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(popping.coord),
        value: popping.value,
        scale: popping.scale,
        opacity: popping.opacity,
      );
    }

    final spawning = frame.spawningTile;
    if (spawning != null) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(spawning.coord),
        value: spawning.value,
        scale: spawning.scale,
        opacity: spawning.opacity,
      );
    }
  }

  void _paintTile({
    required Canvas canvas,
    required Offset center,
    required int value,
    required double scale,
    required double opacity,
  }) {
    if (scale <= 0.0 || opacity <= 0.0) {
      return;
    }

    final inset = (geometry.hexSize * 0.06).clamp(1.0, 2.5);
    final radius = math.max(0.0, (geometry.hexSize - inset) * scale);
    final strokeWidth = (geometry.hexSize * 0.07).clamp(1.1, 2.2);
    final style = palette.styleFor(value);
    final clampedOpacity = opacity.clamp(0.0, 1.0);

    final path = _hexPathAt(center, radius);
    final fillPaint = Paint()
      ..color = style.background.withValues(
        alpha: style.background.a * clampedOpacity,
      )
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = hexOutline.withValues(alpha: hexOutline.a * clampedOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    final label = '$value';
    final scaleFactor = switch (label.length) {
      <= 2 => 0.62,
      3 => 0.50,
      _ => 0.40,
    };
    final fontSize = (geometry.hexSize * scaleFactor * scale).clamp(4.0, 56.0);
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: style.foreground.withValues(
            alpha: style.foreground.a * clampedOpacity,
          ),
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: textDirection,
      maxLines: 1,
    )..layout(maxWidth: geometry.hexSize * 1.65 * scale);

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2.0,
        center.dy - textPainter.height / 2.0,
      ),
    );
  }

  static Path _hexPathAt(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (math.pi / 180.0) * (60.0 * i - 30.0);
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant HexaMergeMotionPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.frame != frame ||
      oldDelegate.palette != palette ||
      oldDelegate.hexOutline != hexOutline ||
      oldDelegate.textDirection != textDirection;
}
