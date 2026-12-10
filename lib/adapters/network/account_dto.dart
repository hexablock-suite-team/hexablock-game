import 'package:hexa/application/application.dart';

/// Pure-Dart JSON DTO mapping REST account payloads to and from [Account]
/// (`UC-012`, `UC-013`, `ADR-0012`).
final class AccountDto {
  final String id;
  final String username;
  final String email;
  final String role;

  const AccountDto({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
  });

  factory AccountDto.fromApplication(Account account) => AccountDto(
    id: account.id,
    username: account.username,
    email: account.email,
    role: account.role.name,
  );

  factory AccountDto.fromJson(Map<String, Object?> json) {
    final id = _requireNonEmptyString(json, 'id');
    final username = _requireNonEmptyString(json, 'username');
    final email = _requireNonEmptyString(json, 'email');
    final rawRole = json['role'];
    final role = switch (rawRole) {
      null => AccountRole.player.name,
      final String value => _normalizeRole(value),
      _ => throw const FormatException('Account role must be a string'),
    };
    return AccountDto(id: id, username: username, email: email, role: role);
  }

  Account toApplication() {
    final parsedRole = switch (role.toLowerCase()) {
      'player' => AccountRole.player,
      'admin' => AccountRole.admin,
      _ => throw FormatException('Unsupported account role: $role'),
    };
    return Account(
      id: id,
      username: username,
      email: email,
      role: parsedRole,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'username': username,
    'email': email,
    'role': role,
  };

  static String _requireNonEmptyString(
    Map<String, Object?> json,
    String key,
  ) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing or invalid required string "$key"');
    }
    return value;
  }

  static String _normalizeRole(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized != 'player' && normalized != 'admin') {
      throw FormatException('Unsupported account role: $raw');
    }
    return normalized;
  }
}
