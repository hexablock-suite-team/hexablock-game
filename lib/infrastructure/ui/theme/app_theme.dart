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

/// Foreground and background color pair for a single Hexa Merge tile tier.
@immutable
final class HexaMergeTileStyle {
  final Color background;
  final Color foreground;

  const HexaMergeTileStyle({
    required this.background,
    required this.foreground,
  });

  HexaMergeTileStyle lerp(HexaMergeTileStyle other, double t) =>
      HexaMergeTileStyle(
        background: Color.lerp(background, other.background, t) ?? background,
        foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HexaMergeTileStyle &&
          other.background == background &&
          other.foreground == foreground;

  @override
  int get hashCode => Object.hash(background, foreground);
}

/// Dedicated Material 3 light and dark power-of-two tile color and foreground
/// text contrast palette (`2` through `2048+`) for Hexa Merge.
@immutable
final class HexaMergePalette extends ThemeExtension<HexaMergePalette> {
  final Map<int, HexaMergeTileStyle> tileStyles;
  final HexaMergeTileStyle overflowStyle;

  const HexaMergePalette({
    required this.tileStyles,
    required this.overflowStyle,
  });

  static const HexaMergePalette light = HexaMergePalette(
    tileStyles: <int, HexaMergeTileStyle>{
      2: HexaMergeTileStyle(
        background: Color(0xFFF1F5F9),
        foreground: Color(0xFF0F172A),
      ),
      4: HexaMergeTileStyle(
        background: Color(0xFFE0F2FE),
        foreground: Color(0xFF0C4A6E),
      ),
      8: HexaMergeTileStyle(
        background: Color(0xFFFED7AA),
        foreground: Color(0xFF7C2D12),
      ),
      16: HexaMergeTileStyle(
        background: Color(0xFFFDBA74),
        foreground: Color(0xFF431407),
      ),
      32: HexaMergeTileStyle(
        background: Color(0xFFC2410C),
        foreground: Color(0xFFFFFFFF),
      ),
      64: HexaMergeTileStyle(
        background: Color(0xFFB91C1C),
        foreground: Color(0xFFFFFFFF),
      ),
      128: HexaMergeTileStyle(
        background: Color(0xFFFEF08A),
        foreground: Color(0xFF713F12),
      ),
      256: HexaMergeTileStyle(
        background: Color(0xFFFDE047),
        foreground: Color(0xFF422006),
      ),
      512: HexaMergeTileStyle(
        background: Color(0xFF0F766E),
        foreground: Color(0xFFFFFFFF),
      ),
      1024: HexaMergeTileStyle(
        background: Color(0xFF1D4ED8),
        foreground: Color(0xFFFFFFFF),
      ),
      2048: HexaMergeTileStyle(
        background: Color(0xFF6D28D9),
        foreground: Color(0xFFFFFFFF),
      ),
    },
    overflowStyle: HexaMergeTileStyle(
      background: Color(0xFF0F172A),
      foreground: Color(0xFFFDE047),
    ),
  );

  static const HexaMergePalette dark = HexaMergePalette(
    tileStyles: <int, HexaMergeTileStyle>{
      2: HexaMergeTileStyle(
        background: Color(0xFF334155),
        foreground: Color(0xFFF8FAFC),
      ),
      4: HexaMergeTileStyle(
        background: Color(0xFF075985),
        foreground: Color(0xFFF0F9FF),
      ),
      8: HexaMergeTileStyle(
        background: Color(0xFF9A3412),
        foreground: Color(0xFFFFF7ED),
      ),
      16: HexaMergeTileStyle(
        background: Color(0xFFC2410C),
        foreground: Color(0xFFFFFFFF),
      ),
      32: HexaMergeTileStyle(
        background: Color(0xFFB91C1C),
        foreground: Color(0xFFFFFFFF),
      ),
      64: HexaMergeTileStyle(
        background: Color(0xFF991B1B),
        foreground: Color(0xFFFEF2F2),
      ),
      128: HexaMergeTileStyle(
        background: Color(0xFFFDE047),
        foreground: Color(0xFF422006),
      ),
      256: HexaMergeTileStyle(
        background: Color(0xFFFACC15),
        foreground: Color(0xFF422006),
      ),
      512: HexaMergeTileStyle(
        background: Color(0xFF2DD4BF),
        foreground: Color(0xFF042F2E),
      ),
      1024: HexaMergeTileStyle(
        background: Color(0xFF60A5FA),
        foreground: Color(0xFF0F172A),
      ),
      2048: HexaMergeTileStyle(
        background: Color(0xFFC084FC),
        foreground: Color(0xFF1E1B4B),
      ),
    },
    overflowStyle: HexaMergeTileStyle(
      background: Color(0xFFF8FAFC),
      foreground: Color(0xFF0F172A),
    ),
  );

  HexaMergeTileStyle styleFor(int value) => tileStyles[value] ?? overflowStyle;

  @override
  HexaMergePalette copyWith({
    Map<int, HexaMergeTileStyle>? tileStyles,
    HexaMergeTileStyle? overflowStyle,
  }) => HexaMergePalette(
    tileStyles: tileStyles ?? this.tileStyles,
    overflowStyle: overflowStyle ?? this.overflowStyle,
  );

  @override
  HexaMergePalette lerp(
    covariant ThemeExtension<HexaMergePalette>? other,
    double t,
  ) {
    if (other is! HexaMergePalette) return this;
    final keys = <int>{...tileStyles.keys, ...other.tileStyles.keys};
    return HexaMergePalette(
      tileStyles: <int, HexaMergeTileStyle>{
        for (final key in keys)
          key: (tileStyles[key] ?? overflowStyle).lerp(
            other.tileStyles[key] ?? other.overflowStyle,
            t,
          ),
      },
      overflowStyle: overflowStyle.lerp(other.overflowStyle, t),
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
      extensions: const <ThemeExtension<dynamic>>[
        HexaPalette.light,
        HexaMergePalette.light,
      ],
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
      extensions: const <ThemeExtension<dynamic>>[
        HexaPalette.dark,
        HexaMergePalette.dark,
      ],
    );
  }
}
