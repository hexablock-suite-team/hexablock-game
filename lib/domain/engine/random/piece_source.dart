/// Strategy providing the next piece to a game variant.
abstract interface class IPieceSource<TPiece> {
  TPiece next();
}
