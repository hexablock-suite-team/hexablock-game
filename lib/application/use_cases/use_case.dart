/// Uniform async use-case contract (`ADR-0008`), allowing future library-free
/// AOP decorators (`RNF-08`) and async storage ports without signature changes.
abstract interface class IUseCase<TInput, TOutput> {
  Future<TOutput> call(TInput input);
}

/// Marker parameter object for use cases that accept no arguments.
final class NoParams {
  const NoParams();
}
