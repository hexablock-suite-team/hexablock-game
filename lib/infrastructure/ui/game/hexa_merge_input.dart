import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:hexa/domain/domain.dart';
import 'package:material_ui/material_ui.dart';

/// Minimum board drag distance (in logical pixels) required before a swipe is
/// interpreted as a Hexa Merge directional slide, preventing accidental taps.
const double defaultHexaMergeMinSwipeDistance = 28.0;

/// Quantizes a screen-space drag [delta] into one of the six pointy-top axial
/// directions defined by `ADR-0005` (`E=0°`, `SE=60°`, `SW=120°`, `W=180°`,
/// `NW=240°`, `NE=300°`, with `+y` screen-down).
///
/// Returns `null` when [delta] is non-finite or shorter than [minDistance].
HexDirection? quantizeHexSwipe(
  Offset delta, {
  double minDistance = defaultHexaMergeMinSwipeDistance,
}) {
  if (!delta.dx.isFinite || !delta.dy.isFinite) {
    return null;
  }
  if (delta.distance + 1e-9 < minDistance) {
    return null;
  }

  final angleDeg =
      (math.atan2(delta.dy, delta.dx) * 180.0 / math.pi + 360.0) % 360.0;
  final sectorIndex = ((angleDeg + 30.0) ~/ 60.0) % HexDirection.values.length;
  return HexDirection.values[sectorIndex];
}

/// Detects pan/drag gestures over the Hexa Merge board area and quantizes them
/// into one of the six `ADR-0005` pointy-top axial directions (`UC-004`).
final class HexaMergeSwipeDetector extends StatefulWidget {
  final bool enabled;
  final ValueChanged<HexDirection> onSwipeDirection;
  final double minSwipeDistance;
  final Widget child;

  const HexaMergeSwipeDetector({
    super.key = const Key('hexa_merge_swipe_detector'),
    required this.enabled,
    required this.onSwipeDirection,
    this.minSwipeDistance = defaultHexaMergeMinSwipeDistance,
    required this.child,
  });

  @override
  State<HexaMergeSwipeDetector> createState() => _HexaMergeSwipeDetectorState();
}

final class _HexaMergeSwipeDetectorState extends State<HexaMergeSwipeDetector> {
  Offset? _dragStartGlobal;
  Offset? _dragLastGlobal;
  bool _dragAccepted = false;

  void _handlePanStart(DragStartDetails details) {
    _dragAccepted = widget.enabled;
    if (!_dragAccepted) {
      _resetDrag();
      return;
    }
    _dragStartGlobal = details.globalPosition;
    _dragLastGlobal = details.globalPosition;
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_dragAccepted) {
      return;
    }
    _dragLastGlobal = details.globalPosition;
  }

  void _handlePanEnd(DragEndDetails details) {
    final start = _dragStartGlobal;
    final end = _dragLastGlobal;
    final accepted = _dragAccepted;
    _resetDrag();

    if (!accepted || !widget.enabled || start == null || end == null) {
      return;
    }

    final direction = quantizeHexSwipe(
      end - start,
      minDistance: widget.minSwipeDistance,
    );
    if (direction != null) {
      widget.onSwipeDirection(direction);
    }
  }

  void _resetDrag() {
    _dragStartGlobal = null;
    _dragLastGlobal = null;
    _dragAccepted = false;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: _handlePanStart,
      onPanUpdate: _handlePanUpdate,
      onPanEnd: _handlePanEnd,
      onPanCancel: _resetDrag,
      child: widget.child,
    );
  }
}

/// High-level Hexa Merge keyboard shortcut action resolved from a key press.
sealed class HexaMergeKeyAction {
  const HexaMergeKeyAction();
}

/// Requests a directional [Slide] along [direction] (`UC-004`).
final class HexaMergeSlideAction extends HexaMergeKeyAction {
  final HexDirection direction;

  const HexaMergeSlideAction(this.direction);

  @override
  bool operator ==(Object other) =>
      other is HexaMergeSlideAction && other.direction == direction;

  @override
  int get hashCode => direction.hashCode;

  @override
  String toString() => 'HexaMergeSlideAction($direction)';
}

/// Requests a single-step Undo (`UC-005`).
final class HexaMergeUndoAction extends HexaMergeKeyAction {
  const HexaMergeUndoAction();

  @override
  bool operator ==(Object other) => other is HexaMergeUndoAction;

  @override
  int get hashCode => (HexaMergeUndoAction).hashCode;

  @override
  String toString() => 'HexaMergeUndoAction()';
}

/// Resolves a desktop/web key press into a [HexaMergeKeyAction], or `null` when
/// the key or modifier combination does not match a Hexa Merge shortcut.
///
/// Bindings:
/// - `Q` / Numpad `7` -> [HexDirection.nw]
/// - `E` / Numpad `9` -> [HexDirection.ne]
/// - `A` / Numpad `4` -> [HexDirection.w]
/// - `D` / Numpad `6` -> [HexDirection.e]
/// - `Z` / Numpad `1` -> [HexDirection.sw]
/// - `C` / Numpad `3` -> [HexDirection.se]
/// - `Ctrl+Z` / `Cmd+Z` -> [HexaMergeUndoAction]
HexaMergeKeyAction? resolveHexaMergeKeyAction(
  LogicalKeyboardKey key, {
  bool isControlPressed = false,
  bool isMetaPressed = false,
  bool isAltPressed = false,
  bool isShiftPressed = false,
}) {
  if (isAltPressed) {
    return null;
  }

  if (isControlPressed || isMetaPressed) {
    if (key == LogicalKeyboardKey.keyZ && !isShiftPressed) {
      return const HexaMergeUndoAction();
    }
    return null;
  }

  final direction = _slideDirectionForKey(key);
  return direction == null ? null : HexaMergeSlideAction(direction);
}

HexDirection? _slideDirectionForKey(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.numpad7) {
    return HexDirection.nw;
  }
  if (key == LogicalKeyboardKey.keyE || key == LogicalKeyboardKey.numpad9) {
    return HexDirection.ne;
  }
  if (key == LogicalKeyboardKey.keyA || key == LogicalKeyboardKey.numpad4) {
    return HexDirection.w;
  }
  if (key == LogicalKeyboardKey.keyD || key == LogicalKeyboardKey.numpad6) {
    return HexDirection.e;
  }
  if (key == LogicalKeyboardKey.keyZ || key == LogicalKeyboardKey.numpad1) {
    return HexDirection.sw;
  }
  if (key == LogicalKeyboardKey.keyC || key == LogicalKeyboardKey.numpad3) {
    return HexDirection.se;
  }
  return null;
}

/// Route-scoped keyboard shortcut wrapper for the Hexa Merge play area
/// (`UC-004`, `UC-005`).
///
/// Manages a dedicated [FocusNode] with `autofocus: true` and
/// `skipTraversal: true` so keyboard controls activate cleanly when entering
/// `GameScreen` and automatically reclaim focus after same-route Undo
/// completion or terminal overlay dismissal (Play Again) without stealing focus
/// from modal dialogs, active AppBar controls, or back navigation.
final class HexaMergeKeyboardHandler extends StatefulWidget {
  final bool slideEnabled;
  final bool undoEnabled;
  final ValueChanged<HexDirection> onSlide;
  final VoidCallback onUndo;
  final Widget child;

  const HexaMergeKeyboardHandler({
    super.key = const Key('hexa_merge_keyboard_handler'),
    required this.slideEnabled,
    required this.undoEnabled,
    required this.onSlide,
    required this.onUndo,
    required this.child,
  });

  @override
  State<HexaMergeKeyboardHandler> createState() =>
      _HexaMergeKeyboardHandlerState();
}

final class _HexaMergeKeyboardHandlerState
    extends State<HexaMergeKeyboardHandler> {
  late final FocusNode _focusNode;
  bool _reclaimScheduled = false;
  bool _reclaimForceFromSameRoute = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(
      debugLabel: 'HexaMergeKeyboardHandler',
      skipTraversal: true,
    );
    FocusManager.instance.addListener(_onFocusManagerChanged);
  }

  @override
  void didUpdateWidget(covariant HexaMergeKeyboardHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    final resumedActivePlay = !oldWidget.slideEnabled && widget.slideEnabled;
    final undoCompleted =
        oldWidget.undoEnabled && !widget.undoEnabled && widget.slideEnabled;
    if (resumedActivePlay || undoCompleted) {
      _scheduleReclaimFocus(onlyWhenUnfocusedScope: false);
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusManagerChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusManagerChanged() {
    if (!mounted || !widget.slideEnabled || _focusNode.hasFocus) {
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    final scope = _focusNode.enclosingScope;
    if (primary == null || primary == scope) {
      _scheduleReclaimFocus(onlyWhenUnfocusedScope: true);
    }
  }

  void _scheduleReclaimFocus({required bool onlyWhenUnfocusedScope}) {
    if (!onlyWhenUnfocusedScope) {
      _reclaimForceFromSameRoute = true;
    }
    if (_reclaimScheduled) {
      return;
    }
    _reclaimScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reclaimScheduled = false;
      final forceFromSameRoute = _reclaimForceFromSameRoute;
      _reclaimForceFromSameRoute = false;
      _reclaimFocusIfEligible(onlyWhenUnfocusedScope: !forceFromSameRoute);
    });
  }

  void _reclaimFocusIfEligible({required bool onlyWhenUnfocusedScope}) {
    final alreadyFocused = onlyWhenUnfocusedScope
        ? _focusNode.hasFocus
        : _focusNode.hasPrimaryFocus;
    if (!mounted || !widget.slideEnabled || alreadyFocused) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }
    if (onlyWhenUnfocusedScope) {
      final primary = FocusManager.instance.primaryFocus;
      final scope = _focusNode.enclosingScope;
      if (primary != null && primary != scope) {
        return;
      }
    }
    _focusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final keyboard = HardwareKeyboard.instance;
    final action = resolveHexaMergeKeyAction(
      event.logicalKey,
      isControlPressed: keyboard.isControlPressed,
      isMetaPressed: keyboard.isMetaPressed,
      isAltPressed: keyboard.isAltPressed,
      isShiftPressed: keyboard.isShiftPressed,
    );
    if (action == null) {
      return KeyEventResult.ignored;
    }

    return switch (action) {
      HexaMergeSlideAction(:final direction) => _handleSlide(direction),
      HexaMergeUndoAction() => _handleUndo(),
    };
  }

  KeyEventResult _handleSlide(HexDirection direction) {
    if (!widget.slideEnabled) {
      return KeyEventResult.ignored;
    }
    widget.onSlide(direction);
    return KeyEventResult.handled;
  }

  KeyEventResult _handleUndo() {
    if (!widget.undoEnabled) {
      return KeyEventResult.ignored;
    }
    widget.onUndo();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      skipTraversal: true,
      onKeyEvent: _handleKeyEvent,
      child: widget.child,
    );
  }
}
