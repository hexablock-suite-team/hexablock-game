import 'package:material_ui/material_ui.dart';

/// Shared radial inset (in logical pixels) applied to pointy-top hex cells so
/// static board cells and animated overlay tiles stay visually aligned.
double hexCellInset(double hexSize) => (hexSize * 0.06).clamp(1.0, 2.5);

/// Shared outline stroke width (in logical pixels) for pointy-top hex cells.
double hexCellStrokeWidth(double hexSize) => (hexSize * 0.07).clamp(1.1, 2.2);

/// Adaptive font scale factor for centered cell labels based on character count
/// (1–2 digits, 3 digits, or 4+ digits).
double hexCellLabelScaleFactor(String label) => switch (label.length) {
  <= 2 => 0.62,
  3 => 0.50,
  _ => 0.40,
};

/// Paints a centered, adaptively scaled bold cell [label] inside a pointy-top
/// hex cell at pixel [center].
///
/// Shared between static board rendering (`HexBoardWidget`) and animated tile
/// overlays (`HexaMergeMotionPainter`) so typography never drifts visually.
void paintHexCellLabel({
  required Canvas canvas,
  required Offset center,
  required double hexSize,
  required String label,
  required Color color,
  required TextDirection textDirection,
  double scale = 1.0,
  double minFontSize = 8.0,
  double maxFontSize = 48.0,
}) {
  if (label.isEmpty || hexSize <= 0.0 || scale <= 0.0) {
    return;
  }

  final scaleFactor = hexCellLabelScaleFactor(label);
  final fontSize = (hexSize * scaleFactor * scale).clamp(
    minFontSize,
    maxFontSize,
  );
  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.0,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: textDirection,
    maxLines: 1,
  );
  try {
    painter.layout(maxWidth: hexSize * 1.65 * scale);
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2.0, center.dy - painter.height / 2.0),
    );
  } finally {
    painter.dispose();
  }
}
