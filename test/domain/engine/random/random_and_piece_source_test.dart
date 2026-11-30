import 'package:hexa/domain/engine/random/fixed_piece_source.dart';
import 'package:hexa/domain/engine/random/random_piece_source.dart';
import 'package:hexa/domain/engine/random/seeded_random.dart';
import 'package:test/test.dart';

void main() {
  group('SeededRandom', () {
    test('should_produce_identical_sequence_when_initialized_with_same_seed', () {
      // Given
      final first = SeededRandom(42);
      final second = SeededRandom(42);

      // When
      final firstSeq = List.generate(30, (_) => first.nextInt(1000));
      final secondSeq = List.generate(30, (_) => second.nextInt(1000));

      // Then
      expect(first.seed, equals(42));
      expect(firstSeq, equals(secondSeq));
    });

    test('should_produce_different_sequences_when_initialized_with_different_seeds', () {
      // Given
      final first = SeededRandom(1);
      final second = SeededRandom(2);

      // When
      final firstSeq = List.generate(20, (_) => first.nextInt(100000));
      final secondSeq = List.generate(20, (_) => second.nextInt(100000));

      // Then
      expect(firstSeq, isNot(equals(secondSeq)));
    });

    test('should_stay_within_zero_to_bound_exclusive_when_generating_integers', () {
      // Given
      final rng = SeededRandom(99);

      // When / Then
      for (var i = 0; i < 200; i++) {
        final value = rng.nextInt(7);
        expect(value, inInclusiveRange(0, 6));
      }
      expect(rng.nextInt(1), equals(0));
    });

    test('should_throw_argument_error_when_bound_is_non_positive', () {
      // Given
      final rng = SeededRandom(7);

      // When / Then
      expect(() => rng.nextInt(0), throwsArgumentError);
      expect(() => rng.nextInt(-5), throwsArgumentError);
    });

    test('should_replay_exact_future_sequence_when_snapshot_is_restored', () {
      // Given
      final rng = SeededRandom(12345);
      for (var i = 0; i < 10; i++) {
        rng.nextInt(100);
      }
      final snapshot = rng.snapshot();
      final expected = List.generate(25, (_) => rng.nextInt(1000));

      // When
      rng.restore(snapshot);
      final replayed = List.generate(25, (_) => rng.nextInt(1000));

      // Then
      expect(replayed, equals(expected));
    });

    test('should_keep_snapshot_immutable_when_rng_advances_further', () {
      // Given
      final rng = SeededRandom(2026);
      final snapA = rng.snapshot();
      final afterSnapA = List.generate(5, (_) => rng.nextInt(500));
      final snapB = rng.snapshot();
      final afterSnapB = List.generate(5, (_) => rng.nextInt(500));

      // When
      rng.restore(snapA);
      final replayA = List.generate(5, (_) => rng.nextInt(500));
      rng.restore(snapB);
      final replayB = List.generate(5, (_) => rng.nextInt(500));

      // Then
      expect(replayA, equals(afterSnapA));
      expect(replayB, equals(afterSnapB));
    });

    test(
      'should_replay_exact_future_sequence_when_seeded_random_snapshot_reconstructed_from_state',
      () {
        // Given
        final original = SeededRandom(987654);
        for (var i = 0; i < 15; i++) {
          original.nextInt(256);
        }
        final SeededRandomSnapshot captured = original.snapshot();
        final persistedState = captured.state;
        final expectedDraws = List.generate(30, (_) => original.nextInt(10000));

        // When
        final reconstructed = SeededRandomSnapshot(persistedState);
        final fresh = SeededRandom(987654)..restore(reconstructed);
        final resumedDraws = List.generate(30, (_) => fresh.nextInt(10000));

        // Then
        expect(reconstructed, equals(captured));
        expect(reconstructed.hashCode, equals(captured.hashCode));
        expect(resumedDraws, equals(expectedDraws));
      },
    );

    test(
      'should_throw_argument_error_when_seeded_random_snapshot_state_is_out_of_uint32_range',
      () {
        // Given / When / Then
        expect(() => SeededRandomSnapshot(-1), throwsArgumentError);
        expect(() => SeededRandomSnapshot(0x100000000), throwsArgumentError);
        expect(SeededRandomSnapshot(0).state, equals(0));
        expect(SeededRandomSnapshot(0xFFFFFFFF).state, equals(0xFFFFFFFF));
      },
    );
  });

  group('RandomPieceSource', () {
    test('should_draw_reproducibly_from_catalog_when_backed_by_seeded_random', () {
      // Given
      const catalog = ['I', 'L', 'O', 'T'];
      final sourceA = RandomPieceSource<String>(
        catalog: catalog,
        rng: SeededRandom(77),
      );
      final sourceB = RandomPieceSource<String>(
        catalog: catalog,
        rng: SeededRandom(77),
      );

      // When
      final drawsA = List.generate(20, (_) => sourceA.next());
      final drawsB = List.generate(20, (_) => sourceB.next());

      // Then
      expect(drawsA, equals(drawsB));
      expect(drawsA.every(catalog.contains), isTrue);
    });

    test('should_throw_argument_error_when_catalog_is_empty', () {
      // Given / When / Then
      expect(
        () => RandomPieceSource<String>(catalog: const [], rng: SeededRandom(1)),
        throwsArgumentError,
      );
    });
  });

  group('FixedPieceSource', () {
    test('should_yield_pieces_in_order_and_track_remaining_when_drawn', () {
      // Given
      final source = FixedPieceSource<String>(['P1', 'P2', 'P3']);

      // When / Then
      expect(source.hasNext, isTrue);
      expect(source.remaining, equals(3));

      expect(source.next(), equals('P1'));
      expect(source.remaining, equals(2));

      expect(source.next(), equals('P2'));
      expect(source.remaining, equals(1));

      expect(source.next(), equals('P3'));
      expect(source.hasNext, isFalse);
      expect(source.remaining, equals(0));
    });

    test('should_throw_state_error_when_next_is_called_after_exhaustion', () {
      // Given
      final source = FixedPieceSource<String>(['only']);
      source.next();

      // When / Then
      expect(source.hasNext, isFalse);
      expect(() => source.next(), throwsStateError);
    });

    test('should_not_mutate_when_caller_modifies_original_list', () {
      // Given
      final items = ['A', 'B'];
      final source = FixedPieceSource<String>(items);

      // When
      items.add('C');
      items[0] = 'Z';

      // Then
      expect(source.remaining, equals(2));
      expect(source.next(), equals('A'));
      expect(source.next(), equals('B'));
    });
  });
}
