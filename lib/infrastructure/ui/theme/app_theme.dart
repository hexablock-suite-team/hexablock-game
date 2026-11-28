import 'package:hexa/domain/variants/hexa_lines/hex_color.dart';
import 'package:material_ui/material_ui.dart';

/// High-contrast hex board and tile color tokens shared across light and dark
/// Material 3 themes.
@immutable
final class HexaPalette extends ThemeExtension<HexaPalette> {
  final Color hexOutline;
  final Color emptyCellFill;
  final Map<HexColor, Color> tileColors;

  const HexaPalette({
    required this.hexOutline,
    required this.emptyCellFill,
    required this.tileColors,
  });

  static const HexaPalette light = HexaPalette(
    hexOutline: Color(0xFF475569),
    emptyCellFill: Color(0xFFE2E8F0),
    tileColors: <HexColor, Color>{
      HexColor.red: Color(0xFFDC2626),
      HexColor.orange: Color(0xFFEA580C),
      HexColor.yellow: Color(0xFFCA8A04),
      HexColor.green: Color(0xFF16A34A),
      HexColor.cyan: Color(0xFF0891B2),
      HexColor.blue: Color(0xFF2563EB),
      HexColor.purple: Color(0xFF7C3AED),
    },
  );

  static const HexaPalette dark = HexaPalette(
    hexOutline: Color(0xFF94A3B8),
    emptyCellFill: Color(0xFF1E293B),
    tileColors: <HexColor, Color>{
      HexColor.red: Color(0xFFF87171),
      HexColor.orange: Color(0xFFFB923C),
      HexColor.yellow: Color(0xFFFACC15),
      HexColor.green: Color(0xFF4ADE80),
      HexColor.cyan: Color(0xFF22D3EE),
      HexColor.blue: Color(0xFF60A5FA),
      HexColor.purple: Color(0xFFA78BFA),
    },
  );

  Color colorFor(HexColor color) => tileColors[color]!;

  @override
  HexaPalette copyWith({
    Color? hexOutline,
    Color? emptyCellFill,
    Map<HexColor, Color>? tileColors,
  }) => HexaPalette(
    hexOutline: hexOutline ?? this.hexOutline,
    emptyCellFill: emptyCellFill ?? this.emptyCellFill,
    tileColors: tileColors ?? this.tileColors,
  );

  @override
  HexaPalette lerp(covariant ThemeExtension<HexaPalette>? other, double t) {
    if (other is! HexaPalette) return this;
    return HexaPalette(
      hexOutline: Color.lerp(hexOutline, other.hexOutline, t) ?? hexOutline,
      emptyCellFill:
          Color.lerp(emptyCellFill, other.emptyCellFill, t) ?? emptyCellFill,
      tileColors: <HexColor, Color>{
        for (final color in HexColor.values)
          color:
              Color.lerp(tileColors[color], other.tileColors[color], t) ??
              tileColors[color]!,
      },
    );
  }
}

/// Application Material 3 light and dark themes (`ThemeMode.system`).
abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF0F766E);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: const <ThemeExtension<dynamic>>[HexaPalette.light],
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: const <ThemeExtension<dynamic>>[HexaPalette.dark],
    );
  }
}
