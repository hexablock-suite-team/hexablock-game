import 'piece_source.dart';

/// Deterministic finite piece queue (typically configured by a level).
class FixedPieceSource<TPiece> implements IPieceSource<TPiece> {
  final List<TPiece> _queue;
  int _cursor = 0;

  FixedPieceSource(Iterable<TPiece> pieces)
    : _queue = List<TPiece>.unmodifiable(pieces);

  bool get hasNext => _cursor < _queue.length;

  int get remaining => _queue.length - _cursor;

  @override
  TPiece next() {
    if (!hasNext) {
      throw StateError('FixedPieceSource has no remaining pieces.');
    }
    return _queue[_cursor++];
  }
}
