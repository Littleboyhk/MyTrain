/// Immutable chess board state, move generator, and rules engine.
///
/// Pure Dart with zero Flutter dependencies.
library;

import 'dart:typed_data';

import 'chess_move.dart';
import 'chess_piece.dart';

class ChessBoard {
  final Int8List squares;
  final PieceColor turn;

  /// Castling rights bits:
  /// bit 0 (1): White Kingside (O-O)
  /// bit 1 (2): White Queenside (O-O-O)
  /// bit 2 (4): Black Kingside (O-O)
  /// bit 3 (8): Black Queenside (O-O-O)
  final int castlingRights;

  /// Square that can be captured en-passant on the current turn, or null.
  final int? enPassantSquare;

  /// Halfmoves since last capture or pawn advance (for 50-move rule).
  final int halfmoveClock;

  /// Fullmove counter (starts at 1, increments after Black's move).
  final int fullmoveNumber;

  const ChessBoard({
    required this.squares,
    this.turn = PieceColor.white,
    this.castlingRights = 15,
    this.enPassantSquare,
    this.halfmoveClock = 0,
    this.fullmoveNumber = 1,
  });

  /// Standard initial chess position.
  factory ChessBoard.initial() {
    final s = Int8List(64);
    // Black back rank (row 0: a8..h8)
    s[0] = -4; // r
    s[1] = -2; // n
    s[2] = -3; // b
    s[3] = -5; // q
    s[4] = -6; // k
    s[5] = -3; // b
    s[6] = -2; // n
    s[7] = -4; // r
    // Black pawns (row 1: a7..h7)
    for (var i = 8; i < 16; i++) {
      s[i] = -1;
    }
    // White pawns (row 6: a2..h2)
    for (var i = 48; i < 56; i++) {
      s[i] = 1;
    }
    // White back rank (row 7: a1..h1)
    s[56] = 4; // R
    s[57] = 2; // N
    s[58] = 3; // B
    s[59] = 5; // Q
    s[60] = 6; // K
    s[61] = 3; // B
    s[62] = 2; // N
    s[63] = 4; // R

    return ChessBoard(squares: s);
  }

  /// Custom board setup for testing and puzzles.
  factory ChessBoard.fromSetup({
    required Map<int, ChessPiece> pieces,
    PieceColor turn = PieceColor.white,
    bool whiteKingSide = false,
    bool whiteQueenSide = false,
    bool blackKingSide = false,
    bool blackQueenSide = false,
    int? enPassantSquare,
    int halfmoveClock = 0,
    int fullmoveNumber = 1,
  }) {
    final s = Int8List(64);
    for (final entry in pieces.entries) {
      if (entry.key >= 0 && entry.key < 64) {
        s[entry.key] = entry.value.code;
      }
    }
    var rights = 0;
    if (whiteKingSide) rights |= 1;
    if (whiteQueenSide) rights |= 2;
    if (blackKingSide) rights |= 4;
    if (blackQueenSide) rights |= 8;

    return ChessBoard(
      squares: s,
      turn: turn,
      castlingRights: rights,
      enPassantSquare: enPassantSquare,
      halfmoveClock: halfmoveClock,
      fullmoveNumber: fullmoveNumber,
    );
  }

  ChessPiece? pieceAt(int sq) {
    if (sq < 0 || sq > 63) return null;
    return ChessPiece.fromCode(squares[sq]);
  }

  int findKing(PieceColor color) {
    final target = color == PieceColor.white ? 6 : -6;
    for (var i = 0; i < 64; i++) {
      if (squares[i] == target) return i;
    }
    return -1;
  }

  /// True if [sq] is attacked by any piece belonging to [byColor].
  bool isSquareAttacked(int sq, PieceColor byColor) {
    if (sq < 0 || sq > 63) return false;
    final r = sq ~/ 8;
    final c = sq % 8;
    final sign = byColor.sign;

    // 1. Pawn attacks (pawn on attacking side attacking sq)
    final pawnRow = byColor == PieceColor.white ? r + 1 : r - 1;
    if (pawnRow >= 0 && pawnRow < 8) {
      if (c > 0 && squares[pawnRow * 8 + c - 1] == sign * 1) return true;
      if (c < 7 && squares[pawnRow * 8 + c + 1] == sign * 1) return true;
    }

    // 2. Knight attacks
    const knOffsets = [-17, -15, -10, -6, 6, 10, 15, 17];
    for (final off in knOffsets) {
      final dest = sq + off;
      if (dest >= 0 && dest < 64) {
        final dr = (dest ~/ 8) - r;
        final dc = (dest % 8) - c;
        if ((dr.abs() == 1 && dc.abs() == 2) || (dr.abs() == 2 && dc.abs() == 1)) {
          if (squares[dest] == sign * 2) return true;
        }
      }
    }

    // 3. King attacks (adjacent 1-step)
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          if (squares[nr * 8 + nc] == sign * 6) return true;
        }
      }
    }

    // 4. Straight rays (Rook / Queen)
    const straightDirs = [(-1, 0), (1, 0), (0, -1), (0, 1)];
    for (final (dr, dc) in straightDirs) {
      var nr = r + dr;
      var nc = c + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = squares[nr * 8 + nc];
        if (p != 0) {
          if (p == sign * 4 || p == sign * 5) return true;
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    // 5. Diagonal rays (Bishop / Queen)
    const diagDirs = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
    for (final (dr, dc) in diagDirs) {
      var nr = r + dr;
      var nc = c + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = squares[nr * 8 + nc];
        if (p != 0) {
          if (p == sign * 3 || p == sign * 5) return true;
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    return false;
  }

  bool isInCheck(PieceColor color) {
    final kingSq = findKing(color);
    if (kingSq == -1) return true;
    return isSquareAttacked(kingSq, color.opponent);
  }

  /// Generates all pseudo-legal moves for the active [turn].
  List<ChessMove> generatePseudoLegalMoves() {
    final moves = <ChessMove>[];
    final sign = turn.sign;
    final forward = turn == PieceColor.white ? -8 : 8;
    final startPawnRow = turn == PieceColor.white ? 6 : 1;
    final promoRow = turn == PieceColor.white ? 0 : 7;
    final oppColor = turn.opponent;

    for (var i = 0; i < 64; i++) {
      final code = squares[i];
      if (code * sign <= 0) continue;
      final type = PieceType.values[code.abs() - 1];
      final r = i ~/ 8;
      final c = i % 8;

      switch (type) {
        case PieceType.pawn:
          final oneStep = i + forward;
          if (oneStep >= 0 && oneStep < 64 && squares[oneStep] == 0) {
            if (oneStep ~/ 8 == promoRow) {
              for (final promo in const [
                PieceType.queen,
                PieceType.rook,
                PieceType.bishop,
                PieceType.knight,
              ]) {
                moves.add(ChessMove(
                  from: i,
                  to: oneStep,
                  piece: PieceType.pawn,
                  promotion: promo,
                ));
              }
            } else {
              moves.add(ChessMove(from: i, to: oneStep, piece: PieceType.pawn));
              if (r == startPawnRow) {
                final twoStep = i + forward * 2;
                if (squares[twoStep] == 0) {
                  moves.add(ChessMove(from: i, to: twoStep, piece: PieceType.pawn));
                }
              }
            }
          }

          // Pawn captures
          for (final dc in const [-1, 1]) {
            final targetCol = c + dc;
            if (targetCol >= 0 && targetCol < 8) {
              final targetSq = i + forward + dc;
              if (targetSq >= 0 && targetSq < 64) {
                final destPiece = squares[targetSq];
                if (destPiece * sign < 0) {
                  final capType = PieceType.values[destPiece.abs() - 1];
                  if (targetSq ~/ 8 == promoRow) {
                    for (final promo in const [
                      PieceType.queen,
                      PieceType.rook,
                      PieceType.bishop,
                      PieceType.knight,
                    ]) {
                      moves.add(ChessMove(
                        from: i,
                        to: targetSq,
                        piece: PieceType.pawn,
                        capturedPiece: capType,
                        promotion: promo,
                      ));
                    }
                  } else {
                    moves.add(ChessMove(
                      from: i,
                      to: targetSq,
                      piece: PieceType.pawn,
                      capturedPiece: capType,
                    ));
                  }
                } else if (targetSq == enPassantSquare) {
                  moves.add(ChessMove(
                    from: i,
                    to: targetSq,
                    piece: PieceType.pawn,
                    capturedPiece: PieceType.pawn,
                    isEnPassant: true,
                  ));
                }
              }
            }
          }

        case PieceType.knight:
          const knOffsets = [-17, -15, -10, -6, 6, 10, 15, 17];
          for (final off in knOffsets) {
            final dest = i + off;
            if (dest >= 0 && dest < 64) {
              final dr = (dest ~/ 8) - r;
              final dc = (dest % 8) - c;
              if ((dr.abs() == 1 && dc.abs() == 2) || (dr.abs() == 2 && dc.abs() == 1)) {
                final destCode = squares[dest];
                if (destCode * sign <= 0) {
                  moves.add(ChessMove(
                    from: i,
                    to: dest,
                    piece: PieceType.knight,
                    capturedPiece: destCode != 0
                        ? PieceType.values[destCode.abs() - 1]
                        : null,
                  ));
                }
              }
            }
          }

        case PieceType.bishop:
        case PieceType.rook:
        case PieceType.queen:
          final dirs = <(int, int)>[];
          if (type == PieceType.rook || type == PieceType.queen) {
            dirs.addAll(const [(-1, 0), (1, 0), (0, -1), (0, 1)]);
          }
          if (type == PieceType.bishop || type == PieceType.queen) {
            dirs.addAll(const [(-1, -1), (-1, 1), (1, -1), (1, 1)]);
          }

          for (final (dr, dc) in dirs) {
            var nr = r + dr;
            var nc = c + dc;
            while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
              final dest = nr * 8 + nc;
              final destCode = squares[dest];
              if (destCode == 0) {
                moves.add(ChessMove(from: i, to: dest, piece: type));
              } else {
                if (destCode * sign < 0) {
                  moves.add(ChessMove(
                    from: i,
                    to: dest,
                    piece: type,
                    capturedPiece: PieceType.values[destCode.abs() - 1],
                  ));
                }
                break;
              }
              nr += dr;
              nc += dc;
            }
          }

        case PieceType.king:
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              if (dr == 0 && dc == 0) continue;
              final nr = r + dr;
              final nc = c + dc;
              if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
                final dest = nr * 8 + nc;
                final destCode = squares[dest];
                if (destCode * sign <= 0) {
                  moves.add(ChessMove(
                    from: i,
                    to: dest,
                    piece: PieceType.king,
                    capturedPiece: destCode != 0
                        ? PieceType.values[destCode.abs() - 1]
                        : null,
                  ));
                }
              }
            }
          }

          // Castling
          if (turn == PieceColor.white && i == 60) {
            // Kingside (O-O): e1 (60) -> g1 (62), f1 (61) and g1 (62) empty, h1 (63) is white rook
            if ((castlingRights & 1) != 0 &&
                squares[61] == 0 &&
                squares[62] == 0 &&
                squares[63] == 4) {
              if (!isSquareAttacked(60, oppColor) &&
                  !isSquareAttacked(61, oppColor) &&
                  !isSquareAttacked(62, oppColor)) {
                moves.add(const ChessMove(
                  from: 60,
                  to: 62,
                  piece: PieceType.king,
                  isCastling: true,
                ));
              }
            }
            // Queenside (O-O-O): e1 (60) -> c1 (58), d1 (59), c1 (58), b1 (57) empty, a1 (56) is white rook
            if ((castlingRights & 2) != 0 &&
                squares[59] == 0 &&
                squares[58] == 0 &&
                squares[57] == 0 &&
                squares[56] == 4) {
              if (!isSquareAttacked(60, oppColor) &&
                  !isSquareAttacked(59, oppColor) &&
                  !isSquareAttacked(58, oppColor)) {
                moves.add(const ChessMove(
                  from: 60,
                  to: 58,
                  piece: PieceType.king,
                  isCastling: true,
                ));
              }
            }
          } else if (turn == PieceColor.black && i == 4) {
            // Kingside (O-O): e8 (4) -> g8 (6), f8 (5) and g8 (6) empty, h8 (7) is black rook
            if ((castlingRights & 4) != 0 &&
                squares[5] == 0 &&
                squares[6] == 0 &&
                squares[7] == -4) {
              if (!isSquareAttacked(4, oppColor) &&
                  !isSquareAttacked(5, oppColor) &&
                  !isSquareAttacked(6, oppColor)) {
                moves.add(const ChessMove(
                  from: 4,
                  to: 6,
                  piece: PieceType.king,
                  isCastling: true,
                ));
              }
            }
            // Queenside (O-O-O): e8 (4) -> c8 (2), d8 (3), c8 (2), b8 (1) empty, a8 (0) is black rook
            if ((castlingRights & 8) != 0 &&
                squares[3] == 0 &&
                squares[2] == 0 &&
                squares[1] == 0 &&
                squares[0] == -4) {
              if (!isSquareAttacked(4, oppColor) &&
                  !isSquareAttacked(3, oppColor) &&
                  !isSquareAttacked(2, oppColor)) {
                moves.add(const ChessMove(
                  from: 4,
                  to: 2,
                  piece: PieceType.king,
                  isCastling: true,
                ));
              }
            }
          }
      }
    }

    return moves;
  }

  /// Generates all strictly legal moves (no move leaving the king in check).
  List<ChessMove> generateLegalMoves() {
    final pseudo = generatePseudoLegalMoves();
    final legal = <ChessMove>[];
    for (final move in pseudo) {
      final nextBoard = applyMove(move);
      if (!nextBoard.isInCheck(turn)) {
        legal.add(move);
      }
    }
    return legal;
  }

  /// Applies [move] and produces the new board state.
  ChessBoard applyMove(ChessMove move) {
    final nextSquares = Int8List.fromList(squares);
    final movingCode = squares[move.from];
    final sign = turn.sign;
    var nextCastling = castlingRights;
    int? nextEp;

    nextSquares[move.from] = 0;

    if (move.promotion != null) {
      nextSquares[move.to] = sign * (move.promotion!.index + 1);
    } else if (move.isCastling) {
      nextSquares[move.to] = movingCode;
      if (move.to == 62) {
        nextSquares[63] = 0;
        nextSquares[61] = 4; // White kingside rook
      } else if (move.to == 58) {
        nextSquares[56] = 0;
        nextSquares[59] = 4; // White queenside rook
      } else if (move.to == 6) {
        nextSquares[7] = 0;
        nextSquares[5] = -4; // Black kingside rook
      } else if (move.to == 2) {
        nextSquares[0] = 0;
        nextSquares[3] = -4; // Black queenside rook
      }
    } else if (move.isEnPassant) {
      nextSquares[move.to] = movingCode;
      final capturedPawnSq = turn == PieceColor.white ? move.to + 8 : move.to - 8;
      nextSquares[capturedPawnSq] = 0;
    } else {
      nextSquares[move.to] = movingCode;
      // Double pawn push sets en-passant square for immediate next turn
      if (move.piece == PieceType.pawn && (move.to - move.from).abs() == 16) {
        nextEp = (move.from + move.to) ~/ 2;
      }
    }

    // Update castling rights if King or Rook moved or was captured
    if (move.piece == PieceType.king) {
      if (turn == PieceColor.white) {
        nextCastling &= ~3; // Clear WK & WQ
      } else {
        nextCastling &= ~12; // Clear BK & BQ
      }
    }
    // Rooks moving from original corners
    if (move.from == 63) nextCastling &= ~1;
    if (move.from == 56) nextCastling &= ~2;
    if (move.from == 7) nextCastling &= ~4;
    if (move.from == 0) nextCastling &= ~8;
    // Rooks captured on original corners
    if (move.to == 63) nextCastling &= ~1;
    if (move.to == 56) nextCastling &= ~2;
    if (move.to == 7) nextCastling &= ~4;
    if (move.to == 0) nextCastling &= ~8;

    final isPawnOrCapture = move.piece == PieceType.pawn || move.capturedPiece != null;
    final nextHalfmoves = isPawnOrCapture ? 0 : halfmoveClock + 1;
    final nextFullmoves = turn == PieceColor.black ? fullmoveNumber + 1 : fullmoveNumber;

    return ChessBoard(
      squares: nextSquares,
      turn: turn.opponent,
      castlingRights: nextCastling,
      enPassantSquare: nextEp,
      halfmoveClock: nextHalfmoves,
      fullmoveNumber: nextFullmoves,
    );
  }

  /// Compact position signature string for threefold repetition detection.
  String get positionSignature {
    final buffer = StringBuffer();
    for (var i = 0; i < 64; i++) {
      buffer.write('${squares[i]},');
    }
    buffer.write('${turn.name},');
    buffer.write('$castlingRights,');
    buffer.write('${enPassantSquare ?? -1}');
    return buffer.toString();
  }

  /// Checks for insufficient material:
  /// - K vs K
  /// - K+B vs K
  /// - K+N vs K
  /// - K+B vs K+B with both bishops on same-color squares
  bool get hasInsufficientMaterial {
    final whitePieces = <(PieceType, int)>[];
    final blackPieces = <(PieceType, int)>[];

    for (var i = 0; i < 64; i++) {
      final code = squares[i];
      if (code == 0) continue;
      final type = PieceType.values[code.abs() - 1];
      if (type == PieceType.king) continue;
      // If there's any pawn, rook, or queen, material is sufficient to mate
      if (type == PieceType.pawn || type == PieceType.rook || type == PieceType.queen) {
        return false;
      }
      if (code > 0) {
        whitePieces.add((type, i));
      } else {
        blackPieces.add((type, i));
      }
    }

    // K vs K
    if (whitePieces.isEmpty && blackPieces.isEmpty) return true;

    // K+B vs K or K+N vs K
    if (whitePieces.length == 1 && blackPieces.isEmpty) {
      final type = whitePieces.first.$1;
      return type == PieceType.bishop || type == PieceType.knight;
    }
    if (blackPieces.length == 1 && whitePieces.isEmpty) {
      final type = blackPieces.first.$1;
      return type == PieceType.bishop || type == PieceType.knight;
    }

    // K+B vs K+B
    if (whitePieces.length == 1 && blackPieces.length == 1) {
      final (wType, wSq) = whitePieces.first;
      final (bType, bSq) = blackPieces.first;
      if (wType == PieceType.bishop && bType == PieceType.bishop) {
        final wColor = (wSq ~/ 8 + wSq % 8) % 2;
        final bColor = (bSq ~/ 8 + bSq % 8) % 2;
        // Same square color bishops cannot force checkmate
        return wColor == bColor;
      }
    }

    return false;
  }
}
