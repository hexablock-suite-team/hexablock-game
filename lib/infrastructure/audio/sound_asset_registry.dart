import 'package:hexa/application/application.dart';

/// Composition-root registry mapping logical [SoundCue] IDs to bundled asset
/// paths (`ADR-0010`), allowing audio assets to be swapped or extended without
/// modifying callers.
final class SoundAssetRegistry {
  final Map<String, String> _assets = <String, String>{};

  void register(SoundCue cue, String assetPath) {
    if (_assets.containsKey(cue.id)) {
      throw ArgumentError.value(
        cue.id,
        'cue.id',
        'Audio asset already registered for cue "${cue.id}".',
      );
    }
    _assets[cue.id] = assetPath;
  }

  String? tryGet(SoundCue cue) => _assets[cue.id];

  bool contains(SoundCue cue) => _assets.containsKey(cue.id);
}
