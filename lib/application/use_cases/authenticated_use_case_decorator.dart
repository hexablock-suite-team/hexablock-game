import '../auth/auth_exceptions.dart';
import '../ports/auth_session_repository.dart';
import 'use_case.dart';

/// Library-free AOP decorator over [IUseCase] enforcing an active, non-expired
/// [AuthSession] before invocation and handling HTTP `401`
/// ([SessionExpiredException]) centrally (`RNF-08`, `UC-014 A2`, `UC-016 E2`,
/// `ADR-0012`).
///
/// When the stored [AuthSession] is missing or locally expired, or when the
/// wrapped use case throws [SessionExpiredException]:
/// 1. Clears the persisted [AuthSession] via [IAuthSessionRepository.clear]
///    without touching local **Progress** rows (`UC-016 E2`).
/// 2. Invokes [onSessionExpired] so the presentation layer switches the active
///    **Profile** back to `'guest'` and exposes the localized "Session expired"
///    prompt (`UC-014 A2`).
/// 3. Throws [SessionExpiredException].
final class AuthenticatedUseCaseDecorator<TInput, TOutput>
    implements IUseCase<TInput, TOutput> {
  final IUseCase<TInput, TOutput> _inner;
  final IAuthSessionRepository _authSessionRepository;
  final void Function()? _onSessionExpired;
  final DateTime Function() _nowUtc;

  AuthenticatedUseCaseDecorator({
    required IUseCase<TInput, TOutput> inner,
    required IAuthSessionRepository authSessionRepository,
    void Function()? onSessionExpired,
    DateTime Function()? nowUtc,
  }) : _inner = inner,
       _authSessionRepository = authSessionRepository,
       _onSessionExpired = onSessionExpired,
       _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  @override
  Future<TOutput> call(TInput input) async {
    final session = await _authSessionRepository.load();
    if (session == null || session.isExpiredAt(_nowUtc())) {
      await _handleExpiredSession();
      throw const SessionExpiredException();
    }

    try {
      return await _inner(input);
    } on SessionExpiredException {
      await _handleExpiredSession();
      rethrow;
    }
  }

  Future<void> _handleExpiredSession() async {
    try {
      await _authSessionRepository.clear();
    } on Object {
      // Ensure active profile still reverts to guest and UI is notified.
    }
    _onSessionExpired?.call();
  }
}
