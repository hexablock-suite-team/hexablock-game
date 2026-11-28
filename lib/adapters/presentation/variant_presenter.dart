import 'package:hexa/domain/domain.dart';

/// Variant-specific presentation projection isolating board/control mapping
/// from the generic [GameViewModel] (`ADR-0008`).
abstract class IVariantPresenter<TState, TBoardView> {
  const IVariantPresenter();

  /// Projects a domain [state] and optional [lastEvents] from the latest turn
  /// into an immutable presentation snapshot.
  TBoardView present(
    TState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  });

  /// Returns `true` when [events] from an accepted turn require a transient UI
  /// resolution feedback window during which `isResolving` remains locked until
  /// `completeResolution()` is invoked (`UC-004 A2`, `ADR-0008`).
  bool hasResolutionFeedback(List<IDomainEvent> events) => false;
}
