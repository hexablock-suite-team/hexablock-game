import 'dart:async';

import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Deterministic pure-Dart in-memory [IProgressSyncApiClient] fake simulating
/// monotonic server-side merge, fault injection, and optional async gates
/// (`ADR-0004`, `ADR-0012`, `UC-016`).
final class FakeProgressSyncApiClient implements IProgressSyncApiClient {
  final Map<String, Progress> _remoteByGame;
  final List<Progress> upsertHistory = <Progress>[];

  Object? fetchError;
  Object? upsertError;
  final Map<String, Object> upsertErrorByGameId;
  Completer<void>? fetchGate;
  Completer<void>? upsertGate;

  int fetchCallCount = 0;
  int upsertCallCount = 0;
  String? lastAccessToken;

  FakeProgressSyncApiClient({
    Map<String, Progress> initialRemote = const <String, Progress>{},
    this.fetchError,
    this.upsertError,
    Map<String, Object>? upsertErrorByGameId,
    this.fetchGate,
    this.upsertGate,
  }) : _remoteByGame = Map<String, Progress>.of(initialRemote),
       upsertErrorByGameId = upsertErrorByGameId == null
           ? <String, Object>{}
           : Map<String, Object>.of(upsertErrorByGameId);

  /// Unmodifiable snapshot of remote progress currently held by the fake server.
  Map<String, Progress> get remoteSnapshot =>
      Map<String, Progress>.unmodifiable(_remoteByGame);

  /// Seeds or replaces a remote [Progress] entry without counting as an API call.
  void seedRemote(Progress progress) {
    _remoteByGame[progress.gameId] = progress;
  }

  @override
  Future<Map<String, Progress>> fetchProgress({
    required String accessToken,
  }) async {
    fetchCallCount += 1;
    lastAccessToken = accessToken;
    final gate = fetchGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    if (fetchError != null) {
      throw fetchError!;
    }
    return Map<String, Progress>.unmodifiable(_remoteByGame);
  }

  @override
  Future<Progress> upsertProgress({
    required String accessToken,
    required Progress progress,
  }) async {
    upsertCallCount += 1;
    lastAccessToken = accessToken;
    final gate = upsertGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    final perGameError = upsertErrorByGameId[progress.gameId];
    if (perGameError != null) {
      throw perGameError;
    }
    if (upsertError != null) {
      throw upsertError!;
    }
    upsertHistory.add(progress);
    final existing = _remoteByGame[progress.gameId];
    final merged = existing == null ? progress : existing.merge(progress);
    _remoteByGame[progress.gameId] = merged;
    return merged;
  }
}
