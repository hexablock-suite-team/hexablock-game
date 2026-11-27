import 'game_result.dart';

/// Strategy awarding stars for a winning level [GameResult].
abstract interface class IStarRule {
  int calculateStars(GameResult result);
}
