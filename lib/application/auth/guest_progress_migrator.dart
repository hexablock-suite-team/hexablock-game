import '../ports/profile_progress_store.dart';
import 'profile_ids.dart';

/// Migrates local Guest **Progress** monotonically into a target **Account**'s
/// **Profile** and clears `'guest'` **Progress** immediately (`BR-G3`, `BR-G5`,
/// `AC-012-1`, `AC-013-1`, `AC-013-3`).
///
/// Leaves mid-session `SavedSession` checkpoints untouched so they remain
/// strictly local per **Profile** (`ADR-0012`).
final class GuestProgressMigrator {
  final IProfileProgressStore _profileProgressStore;

  const GuestProgressMigrator({required this._profileProgressStore});

  /// Merges every `'guest'` progress record into [accountProfileId] with
  /// `pendingSync = true` and deletes `'guest'` progress rows immediately.
  ///
  /// Returns the number of per-`gameId` records migrated.
  Future<int> migrateToAccount(String accountProfileId) async {
    if (accountProfileId.isEmpty || accountProfileId == ProfileIds.guest) {
      throw ArgumentError.value(
        accountProfileId,
        'accountProfileId',
        'Target profile must be an authenticated account ID.',
      );
    }

    final guestProgress = await _profileProgressStore.getAllForProfile(
      ProfileIds.guest,
    );
    if (guestProgress.isEmpty) {
      return 0;
    }

    final existingAccountProgress = await _profileProgressStore
        .getAllForProfile(accountProfileId);

    for (final entry in guestProgress.entries) {
      final gameId = entry.key;
      final guestRecord = entry.value;
      final existingRecord = existingAccountProgress[gameId];
      final merged = existingRecord == null
          ? guestRecord
          : existingRecord.merge(guestRecord);
      await _profileProgressStore.saveForProfile(
        accountProfileId,
        merged,
        pendingSync: true,
      );
    }

    await _profileProgressStore.clearProfile(ProfileIds.guest);
    return guestProgress.length;
  }
}
