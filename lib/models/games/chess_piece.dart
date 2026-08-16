/// Chess piece types and color models.
///
/// Pure Dart with zero Flutter dependencies.
library;

enum PieceType {
  pawn,
  knight,
  bishop,
  rook,
  queen,
  king;

  int get value => switch (this) {
        pawn => 100,
        knight => 320,
        bishop => 330,
        rook => 500,
        queen => 900,
        king => 20000,
      };

  String get symbol => switch (this) {
        pawn => 'P',
        knight => 'N',
        bishop => 'B',
        rook => 'R',
        queen => 'Q',
        king => 'K',
      };
}

enum PieceColor {
  white,
  black;

  PieceColor get opponent =>
      this == PieceColor.white ? PieceColor.black : PieceColor.white;

  int get sign => this == PieceColor.white ? 1 : -1;
}

class ChessPiece {
  final PieceType type;
  final PieceColor color;

  const ChessPiece(this.type, this.color);

  int get code => color.sign * (type.index + 1);

  static ChessPiece? fromCode(int code) {
    if (code == 0) return null;
    final color = code > 0 ? PieceColor.white : PieceColor.black;
    final type = PieceType.values[code.abs() - 1];
    return ChessPiece(type, color);
  }

  @override
  bool operator ==(Object other) =>
      other is ChessPiece && other.type == type && other.color == color;

  @override
  int get hashCode => Object.hash(type, color);

  @override
  String toString() =>
      color == PieceColor.white ? type.symbol : type.symbol.toLowerCase();
}
