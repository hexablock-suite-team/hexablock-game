import 'package:material_ui/material_ui.dart';

/// Shared rounded-background icon button chrome used for top-bar Back and
/// Settings actions across Home, Level List, Game, and Settings screens, as
/// well as Undo and Redo controls in the shared Game action bar.
final class RoundedChromeIconButton extends StatelessWidget {
  static const double borderRadius = 12.0;

  /// Key applied directly to the underlying [IconButton] so callers and widget
  /// tests can inspect `IconButton` properties (`onPressed`, `tooltip`, `style`).
  final Key? buttonKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double iconSize;

  const RoundedChromeIconButton({
    super.key,
    this.buttonKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 20.0,
  });

  static ButtonStyle _styleFor(ColorScheme colors) => IconButton.styleFrom(
    backgroundColor: colors.surfaceContainerHigh,
    foregroundColor: colors.onSurface,
    disabledBackgroundColor: colors.surfaceContainer.withValues(alpha: 0.65),
    disabledForegroundColor: colors.onSurfaceVariant.withValues(alpha: 0.38),
    minimumSize: const Size(42, 42),
    padding: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: BorderSide(color: colors.outlineVariant),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      key: buttonKey,
      icon: Icon(icon, size: iconSize),
      tooltip: tooltip,
      style: _styleFor(colors),
      onPressed: onPressed,
    );
  }
}
