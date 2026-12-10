import 'dart:async';

import '../use_cases/record_game_result_use_case.dart';
import '../use_cases/sync_progress_use_case.dart';
import '../use_cases/use_case.dart';

/// Library-free AOP decorator over `IUseCase<RecordGameResultInput,
/// RecordGameResultOutput>` that fires a non-blocking background cloud sync
/// after local **Progress** is persisted (`UC-004`, `UC-009`, `UC-016`,
/// `RNF-08`, `ADR-0012`).
///
/// Keeps [RecordGameResultUseCase] completely unaware of **Account**s and
/// network sync while ensuring every game completion or abandon with a new
/// record triggers background synchronization without blocking overlays or
/// navigation.
final class PostResultSyncDecorator
    implements IUseCase<RecordGameResultInput, RecordGameResultOutput> {
  final IUseCase<RecordGameResultInput, RecordGameResultOutput> _inner;
  final Future<SyncProgressOutput?> Function() _onGameResultRecorded;

  const PostResultSyncDecorator({
    required this._inner,
    required this._onGameResultRecorded,
  });

  @override
  Future<RecordGameResultOutput> call(RecordGameResultInput input) async {
    final output = await _inner(input);
    unawaited(_triggerSafely());
    return output;
  }

  Future<void> _triggerSafely() async {
    try {
      await _onGameResultRecorded();
    } on Object {
      // Background sync must never throw unhandled errors back into gameplay.
    }
  }
}
