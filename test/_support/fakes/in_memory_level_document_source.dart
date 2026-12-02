import 'package:hexa/adapters/levels/level_document_source.dart';

/// Hand-written in-memory [ILevelDocumentSource] returning a fixed document,
/// optionally failing to simulate an unreadable source.
final class InMemoryLevelDocumentSource implements ILevelDocumentSource {
  final String document;
  Object? readError;

  InMemoryLevelDocumentSource(this.document, {this.readError});

  @override
  Future<String> read() async {
    if (readError != null) {
      throw readError!;
    }
    return document;
  }
}
