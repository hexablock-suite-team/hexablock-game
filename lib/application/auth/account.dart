/// Role assigned to a registered **Account** (`UC-012`, `UC-013`, `ADR-0012`).
enum AccountRole { player, admin }

/// Immutable registered **Account** identity held in the application layer
/// (`ADR-0012`).
final class Account {
  final String id;
  final String username;
  final String email;
  final AccountRole role;

  const Account({
    required this.id,
    required this.username,
    required this.email,
    this.role = AccountRole.player,
  });

  Account copyWith({
    String? id,
    String? username,
    String? email,
    AccountRole? role,
  }) {
    return Account(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Account &&
          other.id == id &&
          other.username == username &&
          other.email == email &&
          other.role == role;

  @override
  int get hashCode => Object.hash(id, username, email, role);

  @override
  String toString() =>
      'Account(id: $id, username: $username, email: $email, role: ${role.name})';
}
