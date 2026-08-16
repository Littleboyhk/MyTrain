/// Minimax + Alpha-Beta chess AI engine with Piece-Square positional heuristics.
///
/// Pure Dart with zero Flutter dependencies. Supports isolate execution via [findBestMoveAsync].
library;

import 'dart:isolate';
import 'dart:math';

import 'chess_board.dart';
import 'chess_move.dart';
import 'chess_piece.dart';

enum ChessDifficulty {
  casual(depth: 2, blunderChance: 0.22),
  intermediate(depth: 3, blunderChance: 0.0),
  sharp(depth: 4, blunderChance: 0.0);

  final int depth;
  final double blunderChance;

  const ChessDifficulty({required this.depth, required this.blunderChance});
}

class ChessAi {
  const ChessAi._();

  // ---------------------------------------------------------------------------
  // Piece-Square Tables (from White's perspective; flipped for Black)
  // ---------------------------------------------------------------------------
  static const List<int> _pawnTable = [
     0,  0,  0,  0,  0,  0,  0,  0,
    50, 50, 50, 50, 50, 50, 50, 50,
    10, 10, 20, 30, 30, 20, 10, 10,
     5,  5, 10, 25, 25, 10,  5,  5,
     0,  0,  0, 20, 20,  0,  0,  0,
     5, -5,-10,  0,  0,-10, -5,  5,
     5, 10, 10,-20,-20, 10, 10,  5,
     0,  0,  0,  0,  0,  0,  0,  0,
  ];

  static const List<int> _knightTable = [
    -50,-40,-30,-30,-30,-30,-40,-50,
    -40,-20,  0,  0,  0,  0,-20,-40,
    -30,  0, 10, 15, 15, 10,  0,-30,
    -30,  5, 15, 20, 20, 15,  5,-30,
    -30,  0, 15, 20, 20, 15,  0,-30,
    -30,  5, 10, 15, 15, 10,  5,-30,
    -40,-20,  0,  5,  5,  0,-20,-40,
    -50,-40,-30,-30,-30,-30,-40,-50,
  ];

  static const List<int> _bishopTable = [
    -20,-10,-10,-10,-10,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5, 10, 10,  5,  0,-10,
    -10,  5,  5, 10, 10,  5,  5,-10,
    -10,  0, 10, 10, 10, 10,  0,-10,
    -10, 10, 10, 10, 10, 10, 10,-10,
    -10,  5,  0,  0,  0,  0,  5,-10,
    -20,-10,-10,-10,-10,-10,-10,-20,
  ];

  static const List<int> _rookTable = [
      0,  0,  0,  0,  0,  0,  0,  0,
      5, 10, 10, 10, 10, 10, 10,  5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
      0,  0,  0,  5,  5,  0,  0,  0,
  ];

  static const List<int> _queenTable = [
    -20,-10,-10, -5, -5,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5,  5,  5,  5,  0,-10,
     -5,  0,  5,  5,  5,  5,  0, -5,
      0,  0,  5,  5,  5,  5,  0, -5,
    -10,  5,  5,  5,  5,  5,  0,-10,
    -10,  0,  5,  0,  0,  0,  0,-10,
    -20,-10,-10, -5, -5,-10,-10,-20,
  ];

  static const List<int> _kingTableMidgame = [
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -20,-30,-30,-40,-40,-30,-30,-20,
    -10,-20,-20,-20,-20,-20,-20,-10,
     20, 20,  0,  0,  0,  0, 20, 20,
     20, 30, 10,  0,  0, 10, 30, 20,
  ];

  /// Static board evaluation: positive favors White, negative favors Black.
  static int evaluate(ChessBoard board) {
    var score = 0;
    for (var i = 0; i < 64; i++) {
      final code = board.squares[i];
      if (code == 0) continue;
      final type = PieceType.values[code.abs() - 1];
      final isWhite = code > 0;
      final sq = isWhite ? i : (63 - i); // Flip square index for Black

      final pieceVal = type.value;
      var posVal = 0;
      switch (type) {
        case PieceType.pawn:
          posVal = _pawnTable[sq];
        case PieceType.knight:
          posVal = _knightTable[sq];
        case PieceType.bishop:
          posVal = _bishopTable[sq];
        case PieceType.rook:
          posVal = _rookTable[sq];
        case PieceType.queen:
          posVal = _queenTable[sq];
        case PieceType.king:
          posVal = _kingTableMidgame[sq];
      }

      if (isWhite) {
        score += pieceVal + posVal;
      } else {
        score -= pieceVal + posVal;
      }
    }
    return score;
  }

  /// Sorts moves with captures first (MVV-LVA) for optimal alpha-beta pruning.
  static void _orderMoves(List<ChessMove> moves, ChessBoard board) {
    moves.sort((a, b) {
      final aCap = a.capturedPiece?.value ?? 0;
      final bCap = b.capturedPiece?.value ?? 0;
      final aPromo = a.promotion?.value ?? 0;
      final bPromo = b.promotion?.value ?? 0;

      final aScore = aCap * 10 - a.piece.value ~/ 100 + aPromo;
      final bScore = bCap * 10 - b.piece.value ~/ 100 + bPromo;
      return bScore.compareTo(aScore);
    });
  }

  /// Minimax search with alpha-beta pruning.
  static int _alphaBeta(
    ChessBoard board,
    int depth,
    int alpha,
    int beta,
    bool maximizing,
  ) {
    if (depth == 0) {
      return evaluate(board);
    }

    final legalMoves = board.generateLegalMoves();
    if (legalMoves.isEmpty) {
      if (board.isInCheck(board.turn)) {
        // Checkmate score scaled by depth to favor faster mates
        return maximizing ? -99999 + (10 - depth) : 99999 - (10 - depth);
      }
      return 0; // Stalemate
    }

    _orderMoves(legalMoves, board);

    if (maximizing) {
      var maxEval = -10000000;
      for (final move in legalMoves) {
        final next = board.applyMove(move);
        final ev = _alphaBeta(next, depth - 1, alpha, beta, false);
        maxEval = max(maxEval, ev);
        alpha = max(alpha, ev);
        if (beta <= alpha) break; // Beta cutoff
      }
      return maxEval;
    } else {
      var minEval = 10000000;
      for (final move in legalMoves) {
        final next = board.applyMove(move);
        final ev = _alphaBeta(next, depth - 1, alpha, beta, true);
        minEval = min(minEval, ev);
        beta = min(beta, ev);
        if (beta <= alpha) break; // Alpha cutoff
      }
      return minEval;
    }
  }

  /// Synchronous move search (can be run directly or inside isolate).
  static ChessMove? findBestMove(
    ChessBoard board,
    ChessDifficulty difficulty, {
    Random? random,
  }) {
    final legalMoves = board.generateLegalMoves();
    if (legalMoves.isEmpty) return null;

    final rand = random ?? Random();
    _orderMoves(legalMoves, board);

    final isWhite = board.turn == PieceColor.white;
    final scoredMoves = <(ChessMove, int)>[];

    for (final move in legalMoves) {
      final next = board.applyMove(move);
      final score = _alphaBeta(
        next,
        difficulty.depth - 1,
        -10000000,
        10000000,
        !isWhite,
      );
      scoredMoves.add((move, score));
    }

    if (isWhite) {
      scoredMoves.sort((a, b) => b.$2.compareTo(a.$2));
    } else {
      scoredMoves.sort((a, b) => a.$2.compareTo(b.$2));
    }

    // Casual difficulty: chance to pick 2nd or 3rd best move if not blundering heavily
    if (difficulty.blunderChance > 0 &&
        scoredMoves.length > 1 &&
        rand.nextDouble() < difficulty.blunderChance) {
      final candidateIndex = rand.nextInt(min(scoredMoves.length, 3));
      return scoredMoves[candidateIndex].$1;
    }

    return scoredMoves.first.$1;
  }

  /// Runs move search in a background isolate to ensure the UI thread stays 100% responsive.
  static Future<ChessMove?> findBestMoveAsync(
    ChessBoard board,
    ChessDifficulty difficulty, {
    Random? random,
  }) async {
    final seed = random?.nextInt(1000000) ?? Random().nextInt(1000000);
    return Isolate.run(
      () => findBestMove(board, difficulty, random: Random(seed)),
    );
  }
}
