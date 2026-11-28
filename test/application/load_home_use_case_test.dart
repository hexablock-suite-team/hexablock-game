import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_state.dart';

final class _FakeVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _FakeVariant({required this.gameId, required this.mode});
}

void main() {
  group('LoadHomeUseCase', () {
    test(
      'should_return_all_registered_variants_via_use_case_contract_when_invoked',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'fake_endless', mode: GameMode.endless),
          );
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'fake_endless': Progress.highScore('fake_endless', 300),
          },
        );
        final IUseCase<NoParams, HomeSummary> useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: progressRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants, const <VariantHomeItem>[
          VariantHomeItem(
            gameId: 'fake_endless',
            mode: GameMode.endless,
            bestScore: 300,
            hasRecord: true,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_expose_has_saved_session_flag_per_variant_when_saved_session_repository_provided',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'variant_saved', mode: GameMode.endless),
          )
          ..register(
            const _FakeVariant(gameId: 'variant_fresh', mode: GameMode.endless),
          );
        final savedSession = SavedSession<FakeState>(
          gameId: 'variant_saved',
          seed: 42,
          snapshot: GameSnapshot<FakeState>(
            session: GameSession<FakeState>(
              state: FakeState(
                board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
              ),
              score: const Score(10),
              status: GameStatus.playing,
              moveCount: 1,
            ),
          ),
        );
        final savedSessionRepo = FakeSavedSessionRepository(
          initial: <String, SavedSession<Object?>>{
            'variant_saved': savedSession,
          },
        );
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants, const <VariantHomeItem>[
          VariantHomeItem(
            gameId: 'variant_saved',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: true,
          ),
          VariantHomeItem(
            gameId: 'variant_fresh',
            mode: GameMode.endless,
            bestScore: 0,
            hasRecord: false,
            hasSavedSession: false,
          ),
        ]);
      },
    );

    test(
      'should_default_has_saved_session_to_false_non_blockingly_when_saved_session_read_fails',
      () async {
        // Given
        final registry = GameVariantRegistry()
          ..register(
            const _FakeVariant(gameId: 'fake_endless', mode: GameMode.endless),
          );
        final savedSessionRepo = FakeSavedSessionRepository(
          readError: StateError('session store unavailable'),
        );
        final useCase = LoadHomeUseCase(
          registry: registry,
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
        );

        // When
        final summary = await useCase(const NoParams());

        // Then
        expect(summary.progressLoadFailed, isFalse);
        expect(summary.variants.single.hasSavedSession, isFalse);
      },
    );
  });
}
