import 'piece_source.dart';
import 'random_source.dart';

/// Draws pieces uniformly from a non-empty catalog using an [IRandomSource].
class RandomPieceSource<TPiece> implements IPieceSource<TPiece> {
  final List<TPiece> _catalog;
  final IRandomSource rng;

  RandomPieceSource({
    required List<TPiece> catalog,
    required this.rng,
  }) : _catalog = List<TPiece>.unmodifiable(catalog) {
    if (_catalog.isEmpty) {
      throw ArgumentError.value(catalog, 'catalog', 'Must not be empty.');
    }
  }

  @override
  TPiece next() => _catalog[rng.nextInt(_catalog.length)];
}
