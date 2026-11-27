import '../../internal/value_equality.dart';

/// Machine-readable domain reason explaining why a [Move] was not accepted.
///
/// Carries no localized UI strings; outer layers map [code] and [details]
/// into localized messages.
final class Rejection {
  static const Rejection enginePaused = Rejection('engine.paused');
  static const Rejection engineResolving = Rejection('engine.resolving');
  static const Rejection engineVictory = Rejection('engine.victory');
  static const Rejection engineGameOver = Rejection('engine.game_over');
  static const Rejection invalidMove = Rejection('rules.invalid_move');
  static const Rejection timeExpired = Rejection('rules.time_expired');

  final String code;
  final Map<String, Object?> details;

  const Rejection(this.code, {this.details = const {}});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Rejection &&
          other.code == code &&
          mapContentEquals(details, other.details);

  @override
  int get hashCode => Object.hash(code, mapContentHash(details));

  @override
  String toString() => 'Rejection($code, details: $details)';
}
