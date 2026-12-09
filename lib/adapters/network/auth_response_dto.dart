import 'package:hexa/application/application.dart';

import 'account_dto.dart';

/// Pure-Dart JSON DTO mapping REST authentication responses (`POST /auth/login`
/// and `POST /auth/register`) into [AuthSession] (`UC-012`, `UC-013`,
/// `ADR-0012`).
final class AuthResponseDto {
  final String accessToken;
  final String? expiresAt;
  final AccountDto account;

  const AuthResponseDto({
    required this.accessToken,
    required this.account,
    this.expiresAt,
  });

  factory AuthResponseDto.fromJson(Map<String, Object?> json) {
    final rawToken = json['accessToken'];
    if (rawToken is! String || rawToken.trim().isEmpty) {
      throw const FormatException('Missing or invalid "accessToken"');
    }

    final rawAccount = json['account'];
    if (rawAccount is! Map<Object?, Object?>) {
      throw const FormatException('Missing or invalid "account" object');
    }
    final accountMap = <String, Object?>{
      for (final entry in rawAccount.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };

    final rawExpiresAt = json['expiresAt'];
    String? expiresAt;
    if (rawExpiresAt != null) {
      if (rawExpiresAt is! String || rawExpiresAt.trim().isEmpty) {
        throw const FormatException('Invalid "expiresAt" value');
      }
      // Validate ISO-8601 syntax eagerly so corrupt timestamps fail fast.
      DateTime.parse(rawExpiresAt);
      expiresAt = rawExpiresAt;
    }

    return AuthResponseDto(
      accessToken: rawToken,
      expiresAt: expiresAt,
      account: AccountDto.fromJson(accountMap),
    );
  }

  AuthSession toApplication() {
    final parsedExpiry = expiresAt == null
        ? null
        : DateTime.parse(expiresAt!).toUtc();
    return AuthSession(
      accessToken: accessToken,
      expiresAt: parsedExpiry,
      account: account.toApplication(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'accessToken': accessToken,
    if (expiresAt != null) 'expiresAt': expiresAt,
    'account': account.toJson(),
  };

  /// Redacts [accessToken] so bearer credentials are never leaked in logs
  /// (`RNF-09`).
  @override
  String toString() =>
      'AuthResponseDto(account: ${account.username}, expiresAt: $expiresAt, '
      'hasToken: ${accessToken.isNotEmpty})';
}
