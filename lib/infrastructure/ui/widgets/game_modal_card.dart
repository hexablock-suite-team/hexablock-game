import 'package:material_ui/material_ui.dart';

/// Shared rounded-rectangle button styles used across in-game modals
/// (Game Over, Victory, and Pause) to match the app's button language.
abstract final class GameModalButtonStyles {
  static const double borderRadius = 14.0;
  static const double minHeight = 50.0;

  static ButtonStyle primary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return FilledButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      minimumSize: const Size(0, minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      textStyle: theme.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }

  static ButtonStyle secondary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return OutlinedButton.styleFrom(
      backgroundColor: colors.surfaceContainerHighest.withValues(alpha: 0.45),
      foregroundColor: colors.onSurface,
      side: BorderSide(color: colors.outline.withValues(alpha: 0.55)),
      minimumSize: const Size(0, minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      textStyle: theme.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Shared centered modal card container used by Pause, Game Over, and Victory
/// overlays on the Game screen.
final class GameModalCard extends StatelessWidget {
  static const double maxWidth = 400.0;
  static const double borderRadius = 24.0;

  final List<Widget> children;

  const GameModalCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cardSurface = theme.brightness == Brightness.dark
        ? colors.surfaceContainerHigh
        : colors.surfaceContainerLowest;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: Card(
            elevation: 6,
            color: cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Evenly spaced row of modal result metric cards.
final class GameModalMetricRow extends StatelessWidget {
  final List<Widget> metrics;

  const GameModalMetricRow({super.key, required this.metrics});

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

/// Centered inset metric card displaying an uppercase caption above a bold
/// tabular-digit value inside a [GameModalCard].
final class GameModalMetricCard extends StatelessWidget {
  static const double borderRadius = 14.0;

  final String label;
  final String value;
  final Key? valueKey;
  final Color? valueColor;

  const GameModalMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.valueKey,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: valueColor ?? colors.onSurface,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
