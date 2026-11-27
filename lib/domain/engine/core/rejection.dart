/// Machine-readable domain reason explaining why a [Move] was not accepted.
///
/// Carries no localized UI strings; outer layers map [code] and [details]
/// into localized messages.
final class Rejection {
  final String code;
  final Map<String, Object?> details;

  const Rejection(this.code, {this.details = const {}});

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Rejection ||
        other.code != code ||
        other.details.length != details.length) {
      return false;
    }
    for (final entry in details.entries) {
      if (!other.details.containsKey(entry.key) ||
          other.details[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    code,
    Object.hashAllUnordered(
      details.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  @override
  String toString() => 'Rejection($code, details: $details)';
}
