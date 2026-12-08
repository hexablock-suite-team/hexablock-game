import 'dart:convert';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

void main() {
  group('ProgressSyncMapper and ProgressListResponseDto', () {
    const mapper = ProgressSyncMapper();

    test(
      'should_encode_progress_upsert_payload_reusing_progress_dto_schema_when_encoding_domain_progress',
      () {
        // Given
        final progress = Progress(
          gameId: 'hexa_fit',
          bestScore: 450,
          levelRecords: const <String, LevelRecord>{
            'level_01': LevelRecord(
              stars: 3,
              bestScore: 450,
              bestMoves: 5,
              bestElapsed: Duration(seconds: 19),
            ),
          },
        );

        // When
        final json = mapper.encodeUpsertRequest(progress);

        // Then
        expect(
          json,
          equals(const <String, Object?>{
            'gameId': 'hexa_fit',
            'bestScore': 450,
            'levelRecords': <String, Object?>{
              'level_01': <String, Object?>{
                'stars': 3,
                'bestScore': 450,
                'bestMoves': 5,
                'bestElapsedMs': 19000,
              },
            },
          }),
        );
      },
    );

    test(
      'should_decode_progress_list_items_and_merge_duplicates_monotonically_when_decoding_fetch_response',
      () {
        // Given — Server returns multiple variants plus extra achievedAt metadata and duplicate gameId
        final body = jsonEncode(const <String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'gameId': 'hexa_lines',
              'bestScore': 1800,
              'achievedAt': '2026-12-08T10:00:00Z',
            },
            <String, Object?>{
              'gameId': 'hexa_lines',
              'bestScore': 2500,
              'levelRecords': <String, Object?>{},
            },
            <String, Object?>{
              'gameId': 'hexa_fit',
              'bestScore': 300,
              'levelRecords': <String, Object?>{
                'level_01': <String, Object?>{
                  'stars': 2,
                  'bestScore': 300,
                  'bestMoves': 7,
                  'bestElapsedMs': 31000,
                },
              },
            },
          ],
        });

        // When
        final result = mapper.decodeFetchResponse(body);

        // Then
        expect(result.keys, unorderedEquals(<String>['hexa_lines', 'hexa_fit']));
        expect(
          result['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2500)),
        );
        expect(
          result['hexa_fit'],
          equals(
            Progress(
              gameId: 'hexa_fit',
              bestScore: 300,
              levelRecords: const <String, LevelRecord>{
                'level_01': LevelRecord(
                  stars: 2,
                  bestScore: 300,
                  bestMoves: 7,
                  bestElapsed: Duration(seconds: 31),
                ),
              },
            ),
          ),
        );
      },
    );

    test(
      'should_decode_single_progress_dto_when_decoding_upsert_response',
      () {
        // Given
        final body = jsonEncode(const <String, Object?>{
          'gameId': 'hexa_merge',
          'bestScore': 4096,
          'levelRecords': <String, Object?>{},
          'achievedAt': '2026-12-08T11:30:00Z',
        });

        // When
        final progress = mapper.decodeUpsertResponse(body);

        // Then
        expect(progress, equals(Progress.highScore('hexa_merge', 4096)));
      },
    );

    test(
      'should_throw_format_exception_when_progress_sync_response_is_malformed',
      () {
        // Given / When / Then
        expect(
          () => mapper.decodeFetchResponse('{"wrong":true}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeFetchResponse('{"items":[{"gameId":123}]}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeUpsertResponse('{"gameId":"","bestScore":10}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeUpsertResponse('not-json'),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_map_progress_sync_http_errors_to_typed_exceptions_when_server_returns_error_status',
      () {
        // Given / When / Then — 401 -> SessionExpiredException
        final expired = ProgressSyncErrorMapper.mapError(
          statusCode: 401,
          body: '{"message":"Token expired"}',
        );
        expect(expired, isA<SessionExpiredException>());

        // 400 -> ApiValidationException with field errors (AC-016-2)
        final validation = ProgressSyncErrorMapper.mapError(
          statusCode: 400,
          body:
              '{"message":"Unknown gameId","fieldErrors":{"gameId":"unknown"}}',
        );
        expect(
          validation,
          isA<ApiValidationException>()
              .having((e) => e.message, 'message', equals('Unknown gameId'))
              .having(
                (e) => e.fieldErrors['gameId'],
                'gameId error',
                equals('unknown'),
              ),
        );

        // 503 -> NetworkUnavailableException
        final unavailable = ProgressSyncErrorMapper.mapError(
          statusCode: 503,
          body: 'Service unavailable',
        );
        expect(unavailable, isA<NetworkUnavailableException>());
      },
    );
  });
}
