import 'package:hexa/domain/domain.dart';

import '../ports/level_catalog_repository.dart';
import 'use_case.dart';

/// Identifies one **Level** of a level-based variant.
typedef LevelRef = ({String gameId, String levelId});

/// Generic use case resolving the config that starts a **Level**
/// (`UC-002`, `ADR-0011`); `null` when the level is unknown, invalid or the
/// catalog cannot be read.
final class FindLevelUseCase implements IUseCase<LevelRef, IGameConfig?> {
  final ILevelCatalogRepository _catalogRepository;

  const FindLevelUseCase({required this._catalogRepository});

  @override
  Future<IGameConfig?> call(LevelRef input) async {
    try {
      return await _catalogRepository.findLevel(input.gameId, input.levelId);
    } catch (_) {
      return null;
    }
  }
}
