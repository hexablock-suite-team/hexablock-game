import 'package:material_ui/material_ui.dart';

/// Immutable vertical scroll state for a single digit column inside an
/// upward-rolling score carousel.
///
/// [outgoingChar] moves upward from `0` to `-lineHeight` while [incomingChar]
/// enters from `+lineHeight` to `0` as [fraction] progresses from `0.0` to
/// `1.0`. A `null` character represents an empty leading column before a new
/// digit place appears (e.g. `9 -> 15`).
@immutable
final class ScoreCarouselReel {
  final List<String?> digits;
  final String? outgoingChar;
  final String? incomingChar;
  final double fraction;

  const ScoreCarouselReel({
    required this.digits,
    required this.outgoingChar,
    required this.incomingChar,
    required this.fraction,
  });

  bool get isStationary => digits.length <= 1;

  /// Computes a reel snapshot for [digits] at normalized reel progress [t].
  factory ScoreCarouselReel.atProgress(List<String?> digits, double t) {
    assert(digits.isNotEmpty);
    final immutableDigits = List<String?>.unmodifiable(digits);
    if (immutableDigits.length == 1) {
      return ScoreCarouselReel(
        digits: immutableDigits,
        outgoingChar: immutableDigits.first,
        incomingChar: null,
        fraction: 0.0,
      );
    }

    final clamped = t.clamp(0.0, 1.0);
    if (clamped >= 1.0) {
      return ScoreCarouselReel(
        digits: immutableDigits,
        outgoingChar: immutableDigits.last,
        incomingChar: null,
        fraction: 0.0,
      );
    }

    final scaled = clamped * (immutableDigits.length - 1);
    final index = scaled.floor();
    final fraction = scaled - index;
    return ScoreCarouselReel(
      digits: immutableDigits,
      outgoingChar: immutableDigits[index],
      incomingChar: immutableDigits[index + 1],
      fraction: fraction,
    );
  }
}

/// Pure, deterministic frame snapshot for a per-digit upward-rolling score
/// carousel transitioning from `fromScore` to `toScore`.
@immutable
final class ScoreCarouselFrame {
  static const int _maxExactSteps = 10;
  static const int _maxNewDigitSteps = 6;
  static const double _maxStaggerSpread = 0.08;

  final List<ScoreCarouselReel> reels;
  final double progress;

  const ScoreCarouselFrame({required this.reels, required this.progress});

  /// Computes all digit reels (most-significant to least-significant) for a
  /// transition from [fromScore] to [toScore] at linear animation [progress]
  /// (`0.0..1.0`).
  factory ScoreCarouselFrame.compute({
    required int fromScore,
    required int toScore,
    required double progress,
  }) {
    final clamped = progress.clamp(0.0, 1.0);
    final toStr = '$toScore';

    if (fromScore < 0 || toScore <= fromScore || clamped >= 1.0) {
      return ScoreCarouselFrame(
        progress: clamped,
        reels: List<ScoreCarouselReel>.unmodifiable(<ScoreCarouselReel>[
          for (var i = 0; i < toStr.length; i++)
            ScoreCarouselReel.atProgress(<String?>[toStr[i]], 1.0),
        ]),
      );
    }

    final fromStr = '$fromScore';
    final columnCount = toStr.length;
    final lengthDiff = columnCount - fromStr.length;
    final reels = <ScoreCarouselReel>[];

    for (var col = 0; col < columnCount; col++) {
      final place = columnCount - 1 - col;
      final placeValue = _pow10(place);
      final fromIndex = col - lengthDiff;
      final fromDigit = fromIndex >= 0 ? int.parse(fromStr[fromIndex]) : null;
      final toDigit = int.parse(toStr[col]);
      final totalIncrements =
          (toScore ~/ placeValue) - (fromScore ~/ placeValue);

      final digits = _buildReelDigits(
        fromDigit: fromDigit,
        toDigit: toDigit,
        totalIncrements: totalIncrements,
      );

      final localT = _staggeredProgress(
        progress: clamped,
        column: col,
        columnCount: columnCount,
      );
      final easedT = Curves.easeOutCubic.transform(localT);
      reels.add(ScoreCarouselReel.atProgress(digits, easedT));
    }

    return ScoreCarouselFrame(
      reels: List<ScoreCarouselReel>.unmodifiable(reels),
      progress: clamped,
    );
  }

  /// Estimates the visually reached score at linear [progress] so rapid
  /// consecutive score gains chain smoothly without jumping backward.
  static int estimatedScore({
    required int fromScore,
    required int toScore,
    required double progress,
  }) {
    if (toScore <= fromScore) {
      return toScore;
    }
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    return (fromScore + (toScore - fromScore) * eased).round().clamp(
      fromScore,
      toScore,
    );
  }

  static List<String?> _buildReelDigits({
    required int? fromDigit,
    required int toDigit,
    required int totalIncrements,
  }) {
    if (fromDigit != null && totalIncrements <= 0) {
      return <String?>['$toDigit'];
    }

    if (fromDigit == null) {
      if (toDigit == 0) {
        return const <String?>[null, '0'];
      }
      final start = toDigit <= _maxNewDigitSteps
          ? 1
          : toDigit - _maxNewDigitSteps + 1;
      return <String?>[null, for (var d = start; d <= toDigit; d++) '$d'];
    }

    final int steps;
    if (totalIncrements <= _maxExactSteps) {
      steps = totalIncrements;
    } else {
      final modDiff = (toDigit - fromDigit + 10) % 10;
      if (modDiff == 0) {
        steps = 10;
      } else if (modDiff <= 3) {
        steps = modDiff + 10;
      } else {
        steps = modDiff;
      }
    }

    return <String?>[
      for (var s = 0; s <= steps; s++) '${(fromDigit + s) % 10}',
    ];
  }

  static double _staggeredProgress({
    required double progress,
    required int column,
    required int columnCount,
  }) {
    if (columnCount <= 1 || progress <= 0.0 || progress >= 1.0) {
      return progress;
    }
    final delay = (column / (columnCount - 1)) * _maxStaggerSpread;
    const span = 1.0 - _maxStaggerSpread;
    return ((progress - delay) / span).clamp(0.0, 1.0);
  }

  static int _pow10(int exponent) {
    var result = 1;
    for (var i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }
}

/// Pure, deterministic visual transform for the floating `+$delta` score-gain
/// indicator: crisp pop-in, readable upward drift, and smooth fade-out.
@immutable
final class ScoreDeltaPopupFrame {
  static const double _enterEnd = 0.18;
  static const double _holdEnd = 0.68;

  final double opacity;
  final double scale;
  final double dy;

  const ScoreDeltaPopupFrame({
    required this.opacity,
    required this.scale,
    required this.dy,
  });

  factory ScoreDeltaPopupFrame.compute(double progress) {
    final p = progress.clamp(0.0, 1.0);
    if (p <= _enterEnd) {
      final t = p / _enterEnd;
      final eased = Curves.easeOutCubic.transform(t);
      final back = Curves.easeOutBack.transform(t);
      return ScoreDeltaPopupFrame(
        opacity: eased.clamp(0.0, 1.0),
        scale: 0.78 + 0.22 * back,
        dy: 5.0 * (1.0 - eased),
      );
    }

    if (p <= _holdEnd) {
      final t = (p - _enterEnd) / (_holdEnd - _enterEnd);
      return ScoreDeltaPopupFrame(opacity: 1.0, scale: 1.0, dy: -5.0 * t);
    }

    final t = (p - _holdEnd) / (1.0 - _holdEnd);
    final fade = 1.0 - Curves.easeInCubic.transform(t);
    final drift = Curves.easeInOut.transform(t);
    return ScoreDeltaPopupFrame(
      opacity: fade.clamp(0.0, 1.0),
      scale: 1.0,
      dy: -5.0 - 6.0 * drift,
    );
  }
}
