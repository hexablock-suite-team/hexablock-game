/// Validation errors for registration usernames (`UC-012 E1`).
enum UsernameValidationError { empty }

/// Validation errors for registration email addresses (`UC-012 E1`).
enum EmailValidationError { empty, invalidFormat }

/// Validation errors for registration and login passwords (`UC-012 E1`, `UC-013`).
enum PasswordValidationError { empty, tooShort }

/// Validation errors for login identifiers (username or email) (`UC-013`).
enum IdentifierValidationError { empty }

/// Pure-Dart client-side credential format validator (`UC-012 E1`, `UC-013`,
/// `ADR-0012`).
///
/// Returns typed validation error enums instead of localized copy so UI layers
/// can map errors cleanly in English and Spanish (`BR-G2`).
abstract final class CredentialValidator {
  static const int minPasswordLength = 8;

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static UsernameValidationError? validateUsername(String username) {
    if (username.trim().isEmpty) {
      return UsernameValidationError.empty;
    }
    return null;
  }

  static EmailValidationError? validateEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      return EmailValidationError.empty;
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return EmailValidationError.invalidFormat;
    }
    return null;
  }

  static PasswordValidationError? validateRegisterPassword(String password) {
    if (password.trim().isEmpty) {
      return PasswordValidationError.empty;
    }
    if (password.length < minPasswordLength) {
      return PasswordValidationError.tooShort;
    }
    return null;
  }

  static IdentifierValidationError? validateIdentifier(String identifier) {
    if (identifier.trim().isEmpty) {
      return IdentifierValidationError.empty;
    }
    return null;
  }

  static PasswordValidationError? validateLoginPassword(String password) {
    if (password.trim().isEmpty) {
      return PasswordValidationError.empty;
    }
    return null;
  }
}
