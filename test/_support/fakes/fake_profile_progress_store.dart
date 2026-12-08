import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Deterministic pure-Dart in-memory [IProfileProgressStore] fake for
/// application, adapter, and widget tests (`ADR-0004`, `ADR-0012`).
final class FakeProfileProgressStore implements IProfileProgressStore {
  final Map<String, Map<String, Progress>> _progressByProfile =
      <String, Map<String, Progress>>{};
  final Map<String, Set<String>> _pendingSyncByProfile =
      <String, Set<String>>{};

  Object? readError;
  Object? writeError;
  Object? clearError;
  int clearCount = 0;

  FakeProfileProgressStore({
    Map<String, Map<String, Progress>> initialByProfile =
        const <String, Map<String, Progress>>{},
    Map<String, Set<String>> initialPendingSync =
        const <String, Set<String>>{},
  }) {
    for (final entry in initialByProfile.entries) {
      _progressByProfile[entry.key] = Map<String, Progress>.of(entry.value);
    }
    for (final entry in initialPendingSync.entries) {
      _pendingSyncByProfile[entry.key] = Set<String>.of(entry.value);
    }
  }

  /// Seeds [progress] under [profileId] without marking it pending unless
  /// specified.
  void seed(String profileId, Progress progress, {bool pendingSync = false}) {
    final bucket = _progressByProfile.putIfAbsent(
      profileId,
      () => <String, Progress>{},
    );
    bucket[progress.gameId] = progress;
    final pending = _pendingSyncByProfile.putIfAbsent(
      profileId,
      () => <String>{},
    );
    if (pendingSync) {
      pending.add(progress.gameId);
    } else {
      pending.remove(progress.gameId);
    }
  }

  /// Returns an unmodifiable snapshot of stored progress for [profileId].
  Map<String, Progress> snapshotForProfile(String profileId) =>
      Map<String, Progress>.unmodifiable(
        _progressByProfile[profileId] ?? const <String, Progress>{},
      );

  /// Returns the set of `gameId`s currently flagged `pending_sync` for
  /// [profileId].
  Set<String> pendingGameIdsForProfile(String profileId) =>
      Set<String>.unmodifiable(
        _pendingSyncByProfile[profileId] ?? const <String>{},
      );

  @override
  Future<Map<String, Progress>> getAllForProfile(String profileId) async {
    if (readError != null) {
      throw readError!;
    }
    return Map<String, Progress>.unmodifiable(
      _progressByProfile[profileId] ?? const <String, Progress>{},
    );
  }

  @override
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  }) async {
    if (writeError != null) {
      throw writeError!;
    }
    final bucket = _progressByProfile.putIfAbsent(
      profileId,
      () => <String, Progress>{},
    );
    bucket[progress.gameId] = progress;
    final pending = _pendingSyncByProfile.putIfAbsent(
      profileId,
      () => <String>{},
    );
    if (pendingSync) {
      pending.add(progress.gameId);
    } else {
      pending.remove(progress.gameId);
    }
  }

  @override
  Future<void> clearProfile(String profileId) async {
    if (clearError != null) {
      throw clearError!;
    }
    clearCount += 1;
    _progressByProfile.remove(profileId);
    _pendingSyncByProfile.remove(profileId);
  }

  @override
  Future<Map<String, Progress>> getPendingSync(String profileId) async {
    if (readError != null) {
      throw readError!;
    }
    final bucket = _progressByProfile[profileId] ?? const <String, Progress>{};
    final pendingIds = _pendingSyncByProfile[profileId] ?? const <String>{};
    return Map<String, Progress>.unmodifiable(<String, Progress>{
      for (final gameId in pendingIds)
        if (bucket.containsKey(gameId)) gameId: bucket[gameId]!,
    });
  }

  @override
  Future<void> markSynced(String profileId, String gameId) async {
    if (writeError != null) {
      throw writeError!;
    }
    _pendingSyncByProfile[profileId]?.remove(gameId);
  }
}
