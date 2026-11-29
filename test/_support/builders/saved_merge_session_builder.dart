import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import 'board_builder.dart';

/// Pure-Dart test builder for deterministic Hexa Merge [SavedSession] fixtures.
///
/// Safe to import from both pure-Dart (`test/adapters/`) and Flutter widget
/// (`test/widget/`) test suites.
SavedSession<MergeState<Tile>> buildSavedMergeSession({
  required Map<Coord, Tile> cells,
  int boardRadius = 2,
  Tile? target,
  int score = 0,
  int moveCount = 1,
  int seed = 42,
  GameStatus status = GameStatus.playing,
}) {
  final board = BoardBuilder.hex<Tile>(
    radius: boardRadius,
  ).withCells(cells).buildHex();
  final rng = SeededRandom(seed);
  return SavedSession<MergeState<Tile>>(
    gameId: HexaMergeFactory.defaultGameId,
    seed: seed,
    snapshot: GameSnapshot<MergeState<Tile>>(
      session: GameSession<MergeState<Tile>>(
        state: MergeState<Tile>(board: board, target: target ?? Tile(2048)),
        score: Score(score),
        status: status,
        moveCount: moveCount,
      ),
      rng: rng.snapshot(),
    ),
  );
}
