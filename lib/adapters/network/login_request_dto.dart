/// Pure-Dart JSON request DTO for `POST /auth/login` (`UC-013`, `ADR-0012`).
final class LoginRequestDto {
  final String identifier;
  final String password;

  const LoginRequestDto({required this.identifier, required this.password});

  Map<String, Object?> toJson() => <String, Object?>{
    'identifier': identifier,
    'password': password,
  };

  /// Redacts [password] so credentials are never leaked in logs (`RNF-09`).
  @override
  String toString() =>
      'LoginRequestDto(identifier: $identifier, '
      'hasPassword: ${password.isNotEmpty})';
}
