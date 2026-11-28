/// Reusable bounded-generic contract for cell values capable of merging.
abstract interface class IMergeable<T> {
  bool canMerge(T other);

  T merge(T other);
}
