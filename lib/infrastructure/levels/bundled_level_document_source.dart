import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:hexa/adapters/levels/level_document_source.dart';

/// Reads the bundled level catalog document from the Flutter asset bundle
/// (ADR-0010).
final class BundledLevelDocumentSource implements ILevelDocumentSource {
  static const String defaultAssetPath = 'assets/levels/levels.json';

  final AssetBundle _bundle;
  final String _assetPath;

  BundledLevelDocumentSource({
    AssetBundle? bundle,
    this._assetPath = defaultAssetPath,
  }) : _bundle = bundle ?? rootBundle;

  @override
  Future<String> read() => _bundle.loadString(_assetPath, cache: false);
}
