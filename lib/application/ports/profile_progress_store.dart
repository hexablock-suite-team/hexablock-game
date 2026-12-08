import 'package:hexa/domain/domain.dart';

/// Explicit multi-**Profile** [Progress] persistence port consumed exclusively
/// by authentication and cloud-sync use cases (`ADR-0012`, `BR-G5`, `UC-016`).
///
/// Gameplay use cases must remain unaware of **Account**s and depend only on
/// [IProgressRepository], which is dynamically scoped to the active **Profile**.
abstract interface class IProfileProgressStore {
  /// Returns all persisted [Progress] records belonging to [profileId], keyed
  /// by canonical `gameId`.
  Future<Map<String, Progress>> getAllForProfile(String profileId);

  /// Persists [progress] under [profileId] with an explicit [pendingSync] flag.
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  });

  /// Deletes all [Progress] (and associated [LevelRecord]) records belonging to
  /// [profileId]. Used after Guest migration so a later **Account** never
  /// inherits migrated Guest records (`BR-G5`).
  Future<void> clearProfile(String profileId);

  /// Returns all [Progress] records for [profileId] currently flagged as
  /// pending cloud synchronization, keyed by canonical `gameId`.
  Future<Map<String, Progress>> getPendingSync(String profileId);

  /// Clears the `pending_sync` flag for `(profileId, gameId)` after confirmed
  /// cloud synchronization.
  Future<void> markSynced(String profileId, String gameId);
}
