/// Port reading the raw level catalog document (ADR-0011); implemented in
/// infrastructure (bundled asset) and by in-memory fakes in tests.
abstract interface class ILevelDocumentSource {
  Future<String> read();
}
