import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Pure-Dart [IProgressRepository] adapter that dynamically scopes reads and
/// writes to the currently active **Profile** backed by an
/// [IProfileProgressStore] (`ADR-0012`, `BR-G5`).
///
/// Gameplay use cases continue calling [IProgressRepository] without knowing
/// about accounts or profiles. Authenticated writes automatically flag
/// `pendingSync = true` whenever local [Progress] changes, while Guest writes
/// stay clean (`pendingSync = false`).
final class ProfileScopedProgressRepository implements IProgressRepository {
  final IProfileProgressStore _store;
  final String Function() _activeProfileId;

  const ProfileScopedProgressRepository({
    required this._store,
    required this._activeProfileId,
  });

  @override
  Future<Progress?> get(String gameId) async {
    final all = await _store.getAllForProfile(_activeProfileId());
    return all[gameId];
  }

  @override
  Future<Map<String, Progress>> getAll() {
    return _store.getAllForProfile(_activeProfileId());
  }

  @override
  Future<void> save(Progress progress) async {
    final profileId = _activeProfileId();
    if (profileId == ProfileIds.guest) {
      await _store.saveForProfile(profileId, progress, pendingSync: false);
      return;
    }

    final existing = (await _store.getAllForProfile(profileId))[progress.gameId];
    if (existing == progress) {
      return;
    }
    await _store.saveForProfile(profileId, progress, pendingSync: true);
  }
}
