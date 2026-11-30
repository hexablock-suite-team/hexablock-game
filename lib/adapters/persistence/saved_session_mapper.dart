import 'dart:convert';

import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';

import 'persistence_schema.dart';
import 'saved_session_format_exception.dart';
import 'session_state_codec_registry.dart';

/// Pure-Dart mapper translating between [SavedSession] domain/application
/// checkpoints and `saved_sessions` SQLite row maps (`UC-003 A1`, `UC-015 E1`,
/// `ADR-0009`).
final class SavedSessionMapper {
  final SessionStateCodecRegistry _codecs;

  const SavedSessionMapper({required this._codecs});

  /// Returns `true` when a state codec is registered for [gameId].
  bool supports(String gameId) => _codecs.contains(gameId);

  /// Encodes [savedSession] into a `saved_sessions` SQLite row map.
  ///
  /// Throws [SavedSessionFormatException] if no codec is registered for
  /// `savedSession.gameId`, if the state type does not match the codec, or if
  /// `savedSession.snapshot.rng` is not a [SeededRandomSnapshot] or `null`.
  Map<String, Object?> toRow<TState>(
    SavedSession<TState> savedSession, {
    String profileId = PersistenceSchema.defaultProfileId,
    required int updatedAtMs,
  }) {
    final codec = _codecs.tryGet<Object?>(savedSession.gameId);
    if (codec == null) {
      throw SavedSessionFormatException(
        'No session state codec registered for gameId "${savedSession.gameId}".',
      );
    }

    final rng = savedSession.snapshot.rng;
    final int? rngState;
    if (rng == null) {
      rngState = null;
    } else if (rng is SeededRandomSnapshot) {
      rngState = rng.state;
    } else {
      throw SavedSessionFormatException(
        'Unsupported RandomSnapshot type ${rng.runtimeType} for '
        'gameId "${savedSession.gameId}".',
      );
    }

    final session = savedSession.snapshot.session;
    final encodedState = codec.encodeState(session.state);

    return <String, Object?>{
      SavedSessionsTable.colProfileId: profileId,
      SavedSessionsTable.colGameId: savedSession.gameId,
      SavedSessionsTable.colSeed: savedSession.seed,
      SavedSessionsTable.colScore: session.score.value,
      SavedSessionsTable.colStatus: session.status.name,
      SavedSessionsTable.colMoveCount: session.moveCount,
      SavedSessionsTable.colRngState: rngState,
      SavedSessionsTable.colStateJson: jsonEncode(encodedState),
      SavedSessionsTable.colSchemaVersion:
          PersistenceSchema.sessionPayloadSchemaVersion,
      SavedSessionsTable.colUpdatedAt: updatedAtMs,
    };
  }

  /// Decodes and validates a `saved_sessions` SQLite [row] into a strongly
  /// typed [SavedSession<TState>].
  ///
  /// Throws [SavedSessionFormatException] on any missing/malformed field,
  /// unsupported `schema_version`, unknown `GameStatus`, invalid JSON,
  /// unregistered codec, corrupt variant state payload, or mismatched [TState].
  SavedSession<TState> fromRow<TState>(Map<String, Object?> row) {
    final schemaVersion = _readInt(row, SavedSessionsTable.colSchemaVersion);
    if (schemaVersion != PersistenceSchema.sessionPayloadSchemaVersion) {
      throw SavedSessionFormatException(
        'Unsupported saved session schema_version $schemaVersion '
        '(expected ${PersistenceSchema.sessionPayloadSchemaVersion}).',
      );
    }

    final gameId = _readNonEmptyString(row, SavedSessionsTable.colGameId);
    final seed = _readInt(row, SavedSessionsTable.colSeed);
    final score = _readInt(row, SavedSessionsTable.colScore);
    final moveCount = _readInt(row, SavedSessionsTable.colMoveCount);
    if (moveCount < 0) {
      throw SavedSessionFormatException(
        'Saved session move_count must be non-negative (got $moveCount).',
      );
    }

    final statusName = _readNonEmptyString(row, SavedSessionsTable.colStatus);
    final GameStatus status;
    try {
      status = GameStatus.values.byName(statusName);
    } on ArgumentError {
      throw SavedSessionFormatException(
        'Unknown GameStatus "$statusName" for gameId "$gameId".',
      );
    }

    final rawRng = row[SavedSessionsTable.colRngState];
    final SeededRandomSnapshot? rngSnapshot;
    if (rawRng == null) {
      rngSnapshot = null;
    } else if (rawRng is int) {
      try {
        rngSnapshot = SeededRandomSnapshot(rawRng);
      } on ArgumentError catch (error) {
        throw SavedSessionFormatException(
          'Invalid rng_state $rawRng for gameId "$gameId": ${error.message}',
        );
      }
    } else {
      throw SavedSessionFormatException(
        'Field "${SavedSessionsTable.colRngState}" must be an integer or null.',
      );
    }

    final rawStateJson = _readNonEmptyString(
      row,
      SavedSessionsTable.colStateJson,
    );
    final Object? decodedJson;
    try {
      decodedJson = jsonDecode(rawStateJson);
    } on FormatException catch (error) {
      throw SavedSessionFormatException(
        'Malformed state_json for gameId "$gameId": ${error.message}',
        error.source,
        error.offset,
      );
    }
    if (decodedJson is! Map<Object?, Object?>) {
      throw SavedSessionFormatException(
        'Field "${SavedSessionsTable.colStateJson}" must decode to a JSON object.',
      );
    }
    final stateMap = decodedJson.cast<String, Object?>();

    final codec = _codecs.tryGet<Object?>(gameId);
    if (codec == null) {
      throw SavedSessionFormatException(
        'No session state codec registered for gameId "$gameId".',
      );
    }

    final Object? decodedState;
    try {
      decodedState = codec.decode(stateMap);
    } on SavedSessionFormatException {
      rethrow;
    } on FormatException catch (error) {
      throw SavedSessionFormatException(
        'Failed to decode state_json for "$gameId": ${error.message}',
        error.source,
        error.offset,
      );
    } on ArgumentError catch (error) {
      throw SavedSessionFormatException(
        'Invalid state_json domain value for "$gameId": ${error.message}',
      );
    }

    if (decodedState is! TState) {
      throw SavedSessionFormatException(
        'Decoded state type ${decodedState.runtimeType} for "$gameId" '
        'does not match expected $TState.',
      );
    }

    return SavedSession<TState>(
      gameId: gameId,
      seed: seed,
      snapshot: GameSnapshot<TState>(
        session: GameSession<TState>(
          state: decodedState,
          score: Score(score),
          status: status,
          moveCount: moveCount,
        ),
        rng: rngSnapshot,
      ),
    );
  }

  int _readInt(Map<String, Object?> row, String column) {
    final value = row[column];
    if (value is! int) {
      throw SavedSessionFormatException(
        'Saved session field "$column" must be an integer.',
      );
    }
    return value;
  }

  String _readNonEmptyString(Map<String, Object?> row, String column) {
    final value = row[column];
    if (value is! String || value.isEmpty) {
      throw SavedSessionFormatException(
        'Saved session field "$column" must be a non-empty string.',
      );
    }
    return value;
  }
}
