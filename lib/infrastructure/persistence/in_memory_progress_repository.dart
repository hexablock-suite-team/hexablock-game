import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Volatile multi-**Profile** in-memory store implementing both
/// [IProgressRepository] (dynamically scoped to the active **Profile**) and
/// [IProfileProgressStore] (`ADR-0001`, `ADR-0012`, `BR-G5`).
final class InMemoryProgressRepository
    implements IProgressRepository, IProfileProgressStore {
  final Map<String, Map<String, Progress>> _byProfile =
      <String, Map<String, Progress>>{};
  final Map<String, Set<String>> _pendingSyncByProfile =
      <String, Set<String>>{};
  final String Function() _activeProfileId;

  InMemoryProgressRepository({
    Map<String, Progress>? initial,
    Map<String, Map<String, Progress>>? initialByProfile,
    String Function()? activeProfileId,
  }) : _activeProfileId = activeProfileId ?? _defaultProfileId {
    if (initial != null && initial.isNotEmpty) {
      _byProfile[ProfileIds.guest] = Map<String, Progress>.of(initial);
    }
    if (initialByProfile != null) {
      for (final entry in initialByProfile.entries) {
        _byProfile[entry.key] = Map<String, Progress>.of(entry.value);
      }
    }
  }

  static String _defaultProfileId() => ProfileIds.guest;

  @override
  Future<Progress?> get(String gameId) async {
    return _byProfile[_activeProfileId()]?[gameId];
  }

  @override
  Future<Map<String, Progress>> getAll() async {
    return getAllForProfile(_activeProfileId());
  }

  @override
  Future<void> save(Progress progress) async {
    final profileId = _activeProfileId();
    if (profileId == ProfileIds.guest) {
      await saveForProfile(profileId, progress, pendingSync: false);
      return;
    }

    final existing = _byProfile[profileId]?[progress.gameId];
    if (existing == progress) {
      return;
    }
    await saveForProfile(profileId, progress, pendingSync: true);
  }

  @override
  Future<Map<String, Progress>> getAllForProfile(String profileId) async {
    final records = _byProfile[profileId];
    if (records == null || records.isEmpty) {
      return const <String, Progress>{};
    }
    return Map<String, Progress>.unmodifiable(records);
  }

  @override
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  }) async {
    _byProfile.putIfAbsent(profileId, () => <String, Progress>{})[progress
        .gameId] = progress;
    if (pendingSync) {
      _pendingSyncByProfile
          .putIfAbsent(profileId, () => <String>{})
          .add(progress.gameId);
    } else {
      _pendingSyncByProfile[profileId]?.remove(progress.gameId);
    }
  }

  @override
  Future<void> clearProfile(String profileId) async {
    _byProfile.remove(profileId);
    _pendingSyncByProfile.remove(profileId);
  }

  @override
  Future<Map<String, Progress>> getPendingSync(String profileId) async {
    final pendingIds = _pendingSyncByProfile[profileId];
    final records = _byProfile[profileId];
    if (pendingIds == null || pendingIds.isEmpty || records == null) {
      return const <String, Progress>{};
    }
    final result = <String, Progress>{};
    for (final gameId in pendingIds) {
      final progress = records[gameId];
      if (progress != null) {
        result[gameId] = progress;
      }
    }
    return Map<String, Progress>.unmodifiable(result);
  }

  @override
  Future<void> markSynced(String profileId, String gameId) async {
    _pendingSyncByProfile[profileId]?.remove(gameId);
  }
}
