/// Variant-specific presentation projection isolating board/control mapping
/// from the generic [GameViewModel] (`ADR-0008`).
abstract interface class IVariantPresenter<TState, TBoardView> {
  /// Projects a domain [state] into an immutable presentation snapshot.
  TBoardView present(TState state);
}
