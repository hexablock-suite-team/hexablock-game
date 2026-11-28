import 'game_result.dart';
import 'progress.dart';

/// Strategy updating a variant's [Progress] from a finished [GameResult].
abstract interface class IProgressModel {
  Progress update(Progress current, GameResult result);
}
