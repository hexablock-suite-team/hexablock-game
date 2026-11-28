import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_progress_repository.dart';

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
  });
}
