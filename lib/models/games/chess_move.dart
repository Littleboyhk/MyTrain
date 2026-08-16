/// A chess move between squares on the 64-square board.
///
/// Pure Dart with zero Flutter dependencies.
library;

import 'chess_piece.dart';

class ChessMove {
  final int from;
  final int to;
  final PieceType piece;
  final PieceType? capturedPiece;
  final PieceType? promotion;
  final bool isCastling;
  final bool isEnPassant;

  const ChessMove({
    required this.from,
    required this.to,
    required this.piece,
    this.capturedPiece,
    this.promotion,
    this.isCastling = false,
    this.isEnPassant = false,
  });

  /// Standard algebraic square name: e.g. 0 -> 'a8', 63 -> 'h1'.
  static String squareName(int sq) {
    if (sq < 0 || sq > 63) return '??';
    final file = String.fromCharCode('a'.codeUnitAt(0) + (sq % 8));
    final rank = 8 - (sq ~/ 8);
    return '$file$rank';
  }

  /// Parses square name like 'e4' to 0..63 index.
  static int? parseSquare(String s) {
    if (s.length != 2) return null;
    final file = s.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final rank = int.tryParse(s[1]);
    if (file < 0 || file > 7 || rank == null || rank < 1 || rank > 8) return null;
    return (8 - rank) * 8 + file;
  }

  /// UCI notation (e.g. 'e2e4', 'e7e8q').
  String get uci {
    final base = '${squareName(from)}${squareName(to)}';
    if (promotion != null) {
      return '$base${promotion!.symbol.toLowerCase()}';
    }
    return base;
  }

  @override
  bool operator ==(Object other) =>
      other is ChessMove &&
      other.from == from &&
      other.to == to &&
      other.piece == piece &&
      other.capturedPiece == capturedPiece &&
      other.promotion == promotion &&
      other.isCastling == isCastling &&
      other.isEnPassant == isEnPassant;

  @override
  int get hashCode => Object.hash(
        from,
        to,
        piece,
        capturedPiece,
        promotion,
        isCastling,
        isEnPassant,
      );

  @override
  String toString() => uci;
}
