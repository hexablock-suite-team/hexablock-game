/// Pure-Dart JSON request DTO for `POST /auth/register` (`UC-012`, `RF-002`,
/// `ADR-0012`).
final class RegisterRequestDto {
  final String username;
  final String email;
  final String password;

  const RegisterRequestDto({
    required this.username,
    required this.email,
    required this.password,
  });

  Map<String, Object?> toJson() => <String, Object?>{
    'username': username,
    'email': email,
    'password': password,
  };

  /// Redacts [password] so credentials are never leaked in logs (`BR-012-2`,
  /// `RNF-09`).
  @override
  String toString() =>
      'RegisterRequestDto(username: $username, email: $email, '
      'hasPassword: ${password.isNotEmpty})';
}
