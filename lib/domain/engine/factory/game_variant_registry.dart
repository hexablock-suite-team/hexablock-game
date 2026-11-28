import 'game_variant.dart';

/// Central registry mapping canonical `gameId` strings to registered
/// [IGameVariant] definitions.
class GameVariantRegistry {
  final Map<String, IGameVariant> _variants = {};

  void register(IGameVariant variant) {
    if (_variants.containsKey(variant.gameId)) {
      throw ArgumentError.value(
        variant.gameId,
        'variant.gameId',
        'A variant with gameId "${variant.gameId}" is already registered.',
      );
    }
    _variants[variant.gameId] = variant;
  }

  IGameVariant get(String gameId) {
    final variant = _variants[gameId];
    if (variant == null) {
      throw StateError('No variant registered for gameId "$gameId".');
    }
    return variant;
  }

  IGameVariant? tryGet(String gameId) => _variants[gameId];

  bool contains(String gameId) => _variants.containsKey(gameId);

  List<IGameVariant> get all => List<IGameVariant>.unmodifiable(_variants.values);
}
