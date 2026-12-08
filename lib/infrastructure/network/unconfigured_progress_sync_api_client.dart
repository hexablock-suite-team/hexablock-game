import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Explicit offline fallback [IProgressSyncApiClient] wired when `API_BASE_URL`
/// is not configured (`ADR-0012`, `UC-016 E1`, `BR-G1`).
///
/// Surfaces [NetworkUnavailableException] cleanly so offline play and pending
/// sync tracking work safely without crashing or touching the network.
final class UnconfiguredProgressSyncApiClient
    implements IProgressSyncApiClient {
  const UnconfiguredProgressSyncApiClient();

  @override
  Future<Map<String, Progress>> fetchProgress({
    required String accessToken,
  }) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }

  @override
  Future<Progress> upsertProgress({
    required String accessToken,
    required Progress progress,
  }) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }
}
