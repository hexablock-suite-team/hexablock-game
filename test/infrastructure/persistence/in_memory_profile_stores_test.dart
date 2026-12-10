import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/persistence/in_memory_auth_session_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_saved_session_repository.dart';

import '../../_support/mothers/hexa_merge_mother.dart';
import '../../_support/mothers/progress_mother.dart';
import '../../_support/mothers/session_mother.dart';

void main() {
  group('In-memory multi-profile persistence stores', () {
    test(
      'should_isolate_progress_and_track_pending_sync_per_profile_when_switching_active_profile',
      () async {
        // Given
        var activeProfile = ProfileIds.guest;
        final repo = InMemoryProgressRepository(
          activeProfileId: () => activeProfile,
        );

        // When — Save guest progress, then switch to Account A and save progress
        await repo.save(
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 400),
        );
        activeProfile = 'acc_a';
        await repo.save(
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 2200),
        );
        await repo.saveForProfile(
          'acc_b',
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 9999),
          pendingSync: false,
        );

        // Then
        expect(await repo.getPendingSync(ProfileIds.guest), isEmpty);
        expect(
          (await repo.getPendingSync('acc_a')).keys,
          equals(<String>['hexa_lines']),
        );
        expect(await repo.getPendingSync('acc_b'), isEmpty);
        expect((await repo.get('hexa_lines'))?.bestScore, equals(2200));

        // When — Mark Account A synced and clear Guest profile
        await repo.markSynced('acc_a', 'hexa_lines');
        await repo.clearProfile(ProfileIds.guest);

        // Then
        expect(await repo.getPendingSync('acc_a'), isEmpty);
        expect(await repo.getAllForProfile(ProfileIds.guest), isEmpty);
        expect(
          (await repo.getAllForProfile('acc_b'))['hexa_lines']?.bestScore,
          equals(9999),
        );
      },
    );

    test(
      'should_isolate_saved_sessions_by_active_profile_when_switching_profiles',
      () async {
        // Given
        var activeProfile = ProfileIds.guest;
        final repo = InMemorySavedSessionRepository(
          activeProfileId: () => activeProfile,
        );
        final guestSession = SessionMother.hexaMerge(
          board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 2),
          target: Tile(2048),
          score: 32,
          moveCount: 1,
          seed: 7,
        );
        final accountSession = SessionMother.hexaMerge(
          board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 4),
          target: Tile(2048),
          score: 128,
          moveCount: 5,
          seed: 9,
        );

        // When
        await repo.save(guestSession);
        activeProfile = 'acc_a';
        final visibleBeforeSave = await repo.hasSavedSession('hexa_merge');
        await repo.save(accountSession);
        final loadedAccount = await repo.load<MergeState<Tile>>('hexa_merge');
        activeProfile = ProfileIds.guest;
        final loadedGuest = await repo.load<MergeState<Tile>>('hexa_merge');

        // Then
        expect(visibleBeforeSave, isFalse);
        expect(loadedAccount?.snapshot.session.score, equals(const Score(128)));
        expect(loadedGuest?.snapshot.session.score, equals(const Score(32)));
      },
    );

    test(
      'should_save_load_and_clear_auth_session_when_using_in_memory_auth_repo',
      () async {
        // Given
        final repo = InMemoryAuthSessionRepository();
        const session = AuthSession(
          accessToken: 'jwt-web',
          account: Account(
            id: 'acc_web',
            username: 'web_player',
            email: 'web@example.com',
          ),
        );

        // When
        final initial = await repo.load();
        await repo.save(session);
        final saved = await repo.load();
        await repo.clear();
        final cleared = await repo.load();

        // Then
        expect(initial, isNull);
        expect(saved, equals(session));
        expect(cleared, isNull);
      },
    );
  });
}
