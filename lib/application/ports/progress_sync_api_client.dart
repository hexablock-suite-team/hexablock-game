import 'package:hexa/domain/domain.dart';

/// Outbound cloud **Progress** synchronization API port (`UC-016`, `RF-011`,
/// `ADR-0012`).
///
/// Implemented in `lib/infrastructure/network/` via `package:http` when
/// `API_BASE_URL` is configured, or an explicit offline fallback when unset.
abstract interface class IProgressSyncApiClient {
  /// Fetches all cloud [Progress] records belonging to the authenticated
  /// **Account**, keyed by canonical `gameId` (`GET /progress`).
  ///
  /// Throws [SessionExpiredException] on HTTP `401`,
  /// [NetworkUnavailableException] when offline or on transport/5xx errors.
  Future<Map<String, Progress>> fetchProgress({required String accessToken});

  /// Upserts [progress] idempotently (`PUT /progress`) and returns the
  /// canonical server-merged [Progress].
  ///
  /// Throws [ApiValidationException] on HTTP `400`/`422` (e.g. missing or
  /// unknown `gameId` per `AC-016-2`), [SessionExpiredException] on HTTP `401`,
  /// and [NetworkUnavailableException] on transport/5xx errors.
  Future<Progress> upsertProgress({
    required String accessToken,
    required Progress progress,
  });
}
