import 'package:hexa/adapters/persistence/hexa_lines_session_state_codec.dart';
import 'package:hexa/adapters/persistence/hexa_merge_session_state_codec.dart';
import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:hexa/adapters/persistence/saved_session_format_exception.dart';
import 'package:hexa/adapters/persistence/saved_session_mapper.dart';
import 'package:hexa/adapters/persistence/session_state_codec_registry.dart';
import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

final class _UnsupportedRandomSnapshot extends RandomSnapshot {
  const _UnsupportedRandomSnapshot();
}

void main() {
  group('SavedSessionMapper', () {
    late SessionStateCodecRegistry codecs;
    late SavedSessionMapper mapper;
    const timestampMs = 1764500000123;

    setUp(() {
      codecs = SessionStateCodecRegistry()
        ..register(const HexaLinesSessionStateCodec())
        ..register(const HexaMergeSessionStateCodec());
      mapper = SavedSessionMapper(codecs: codecs);
    });

    SavedSession<LinesState> buildLinesSession() {
      final rng = SeededRandom(4242);
      for (var i = 0; i < 6; i++) {
        rng.nextInt(100);
      }
      final state = LinesState(
        board: HexBoard<HexColor>.hexagon(
          radius: 4,
          cells: <Coord, HexColor>{const Coord(0, 0): HexColor.green},
        ),
        tray: <Piece<HexColor>?>[
          Piece<HexColor>(<Coord, HexColor>{const Coord(0, 0): HexColor.red}),
          null,
          Piece<HexColor>(<Coord, HexColor>{
            const Coord(0, 0): HexColor.blue,
            const Coord(1, 0): HexColor.blue,
          }),
        ],
        streak: 2,
      );
      return SavedSession<LinesState>(
        gameId: HexaLinesFactory.defaultGameId,
        seed: 4242,
        snapshot: GameSnapshot<LinesState>(
          session: GameSession<LinesState>(
            state: state,
            score: const Score(340),
            status: GameStatus.playing,
            moveCount: 7,
          ),
          rng: rng.snapshot(),
        ),
      );
    }

    test(
      'should_round_trip_saved_session_with_seeded_random_snapshot_when_mapped_to_row',
      () {
        // Given
        final saved = buildLinesSession();

        // When
        final row = mapper.toRow(
          saved,
          profileId: 'user_7',
          updatedAtMs: timestampMs,
        );
        final restored = mapper.fromRow<LinesState>(row);

        // Then
        expect(row[SavedSessionsTable.colProfileId], equals('user_7'));
        expect(row[SavedSessionsTable.colGameId], equals('hexa_lines'));
        expect(row[SavedSessionsTable.colSeed], equals(4242));
        expect(row[SavedSessionsTable.colScore], equals(340));
        expect(row[SavedSessionsTable.colStatus], equals('playing'));
        expect(row[SavedSessionsTable.colMoveCount], equals(7));
        expect(
          row[SavedSessionsTable.colRngState],
          equals((saved.snapshot.rng! as SeededRandomSnapshot).state),
        );
        expect(
          row[SavedSessionsTable.colSchemaVersion],
          equals(PersistenceSchema.sessionPayloadSchemaVersion),
        );
        expect(row[SavedSessionsTable.colUpdatedAt], equals(timestampMs));
        expect(restored, equals(saved));
      },
    );

    test(
      'should_round_trip_saved_session_with_null_rng_when_mapped_to_row',
      () {
        // Given
        final saved = SavedSession<MergeState<Tile>>(
          gameId: HexaMergeFactory.defaultGameId,
          seed: 99,
          snapshot: GameSnapshot<MergeState<Tile>>(
            session: GameSession<MergeState<Tile>>(
              state: MergeState<Tile>(
                board: HexBoard<Tile>.hexagon(
                  radius: 2,
                  cells: <Coord, Tile>{
                    const Coord(0, 0): Tile(8),
                    const Coord(0, -1): Tile(16),
                  },
                ),
                target: Tile(2048),
              ),
              score: const Score(128),
              status: GameStatus.playing,
              moveCount: 4,
            ),
            rng: null,
          ),
        );

        // When
        final row = mapper.toRow(saved, updatedAtMs: timestampMs);
        final restored = mapper.fromRow<MergeState<Tile>>(row);

        // Then
        expect(
          row[SavedSessionsTable.colProfileId],
          equals(PersistenceSchema.defaultProfileId),
        );
        expect(row[SavedSessionsTable.colRngState], isNull);
        expect(restored, equals(saved));
        expect(restored.snapshot.rng, isNull);
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_state_json_is_malformed',
      () {
        // Given
        final validRow = mapper.toRow(
          buildLinesSession(),
          updatedAtMs: timestampMs,
        );
        final badJsonRow = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colStateJson] = '{not valid json';
        final nonObjectJsonRow = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colStateJson] = '[1, 2, 3]';

        // When / Then
        expect(
          () => mapper.fromRow<LinesState>(badJsonRow),
          throwsA(isA<SavedSessionFormatException>()),
        );
        expect(
          () => mapper.fromRow<LinesState>(nonObjectJsonRow),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_schema_version_or_status_is_unsupported',
      () {
        // Given
        final validRow = mapper.toRow(
          buildLinesSession(),
          updatedAtMs: timestampMs,
        );
        final mismatchedSchema = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colSchemaVersion] =
              PersistenceSchema.sessionPayloadSchemaVersion + 1;
        final unknownStatus = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colStatus] = 'corrupted_status';

        // When / Then
        expect(
          () => mapper.fromRow<LinesState>(mismatchedSchema),
          throwsA(isA<SavedSessionFormatException>()),
        );
        expect(
          () => mapper.fromRow<LinesState>(unknownStatus),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_required_fields_or_rng_or_payload_are_invalid',
      () {
        // Given
        final validRow = mapper.toRow(
          buildLinesSession(),
          updatedAtMs: timestampMs,
        );
        final missingSeed = Map<String, Object?>.of(validRow)
          ..remove(SavedSessionsTable.colSeed);
        final negativeMoveCount = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colMoveCount] = -1;
        final invalidRngState = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colRngState] = -5;
        final badStatePayload = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colStateJson] =
              '{"boardRadius": 2, "cells": [{"q": 9, "r": 9, "color": "red"}], "tray": [], "streak": 0}';
        final unregisteredGameId = Map<String, Object?>.of(validRow)
          ..[SavedSessionsTable.colGameId] = 'unknown_variant';

        // When / Then
        for (final badRow in [
          missingSeed,
          negativeMoveCount,
          invalidRngState,
          badStatePayload,
          unregisteredGameId,
        ]) {
          expect(
            () => mapper.fromRow<LinesState>(badRow),
            throwsA(isA<SavedSessionFormatException>()),
          );
        }
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_decoded_state_does_not_match_requested_type',
      () {
        // Given
        final linesRow = mapper.toRow(
          buildLinesSession(),
          updatedAtMs: timestampMs,
        );

        // When / Then
        expect(
          () => mapper.fromRow<MergeState<Tile>>(linesRow),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_encoding_unregistered_game_id_or_unsupported_rng_snapshot',
      () {
        // Given
        final validLines = buildLinesSession();
        const unregisteredSession = SavedSession<String>(
          gameId: 'unregistered_variant',
          seed: 1,
          snapshot: GameSnapshot<String>(
            session: GameSession<String>(
              state: 'state',
              score: Score.zero,
              status: GameStatus.playing,
              moveCount: 1,
            ),
          ),
        );
        final unsupportedRngSession = SavedSession<LinesState>(
          gameId: validLines.gameId,
          seed: validLines.seed,
          snapshot: GameSnapshot<LinesState>(
            session: validLines.snapshot.session,
            rng: const _UnsupportedRandomSnapshot(),
          ),
        );

        // When / Then
        expect(mapper.supports('hexa_lines'), isTrue);
        expect(mapper.supports('unregistered_variant'), isFalse);
        expect(
          () => mapper.toRow(unregisteredSession, updatedAtMs: timestampMs),
          throwsA(isA<SavedSessionFormatException>()),
        );
        expect(
          () => mapper.toRow(unsupportedRngSession, updatedAtMs: timestampMs),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );
  });
}
