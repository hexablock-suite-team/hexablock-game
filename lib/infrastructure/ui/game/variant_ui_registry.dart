import 'variant_ui_adapter.dart';

/// Registry mapping canonical `gameId`s to their Flutter [IVariantUiAdapter]
/// implementations (`ADR-0008`), keeping [GameScreen] strictly Open/Closed.
final class VariantUiRegistry {
  final Map<String, IVariantUiAdapter> _adapters = <String, IVariantUiAdapter>{};

  void register(IVariantUiAdapter adapter) {
    if (_adapters.containsKey(adapter.gameId)) {
      throw ArgumentError.value(
        adapter.gameId,
        'adapter.gameId',
        'UI adapter already registered for gameId "${adapter.gameId}".',
      );
    }
    _adapters[adapter.gameId] = adapter;
  }

  IVariantUiAdapter? tryGet(String gameId) => _adapters[gameId];

  IVariantUiAdapter get(String gameId) {
    final adapter = _adapters[gameId];
    if (adapter == null) {
      throw StateError('No UI adapter registered for gameId "$gameId".');
    }
    return adapter;
  }

  bool contains(String gameId) => _adapters.containsKey(gameId);

  List<IVariantUiAdapter> get all =>
      List<IVariantUiAdapter>.unmodifiable(_adapters.values);
}
