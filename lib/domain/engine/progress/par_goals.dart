import '../factory/game_config.dart';

/// Optional capability of [ILevelGoals] that define **Par**: a target move
/// count and elapsed play time. Shared presentation reads Par through this
/// interface so it never needs to know which variant authored the goals.
abstract interface class IParGoals implements ILevelGoals {
  int get parMoves;

  Duration get parTime;
}
