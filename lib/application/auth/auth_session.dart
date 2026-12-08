import 'account.dart';

/// Immutable active **AuthSession** binding an [Account] and bearer token to
/// the local device until sign-out or expiration (`UC-012`–`UC-015`, `ADR-0012`).
final class AuthSession {
  final String accessToken;
  final Account account;
  final DateTime? expiresAt;

  const AuthSession({
    required this.accessToken,
    required this.account,
    this.expiresAt,
  });

  /// Returns `true` when [expiresAt] is set and [nowUtc] is at or past it.
  bool isExpiredAt(DateTime nowUtc) {
    final expiry = expiresAt;
    if (expiry == null) {
      return false;
    }
    return !nowUtc.toUtc().isBefore(expiry.toUtc());
  }

  AuthSession copyWith({
    String? accessToken,
    Account? account,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
  }) {
    return AuthSession(
      accessToken: accessToken ?? this.accessToken,
      account: account ?? this.account,
      expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSession &&
          other.accessToken == accessToken &&
          other.account == account &&
          other.expiresAt?.toUtc() == expiresAt?.toUtc();

  @override
  int get hashCode =>
      Object.hash(accessToken, account, expiresAt?.toUtc());

  /// Redacts [accessToken] so credentials are never leaked in logs (`RNF-09`).
  @override
  String toString() =>
      'AuthSession(account: $account, expiresAt: $expiresAt, '
      'hasToken: ${accessToken.isNotEmpty})';
}
