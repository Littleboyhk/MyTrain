/// Full chess game state, turn flow, and game completion rules.
///
/// Pure Dart with zero Flutter dependencies.
library;

import 'chess_board.dart';
import 'chess_move.dart';
import 'chess_piece.dart';

enum ChessGameResult {
  ongoing,
  whiteCheckmate,
  blackCheckmate,
  stalemate,
  drawByFiftyMoves,
  drawByThreefold,
  drawByInsufficientMaterial;

  bool get isDraw =>
      this == stalemate ||
      this == drawByFiftyMoves ||
      this == drawByThreefold ||
      this == drawByInsufficientMaterial;

  bool get isCheckmate =>
      this == whiteCheckmate || this == blackCheckmate;
}

class ChessGame {
  final ChessBoard board;
  final PieceColor humanColor;
  final List<ChessMove> moveHistory;
  final Map<String, int> positionHistory;
  final ChessGameResult result;

  const ChessGame({
    required this.board,
    this.humanColor = PieceColor.white,
    this.moveHistory = const [],
    this.positionHistory = const {},
    this.result = ChessGameResult.ongoing,
  });

  factory ChessGame.newGame({PieceColor humanColor = PieceColor.white}) {
    final initialBoard = ChessBoard.initial();
    return ChessGame(
      board: initialBoard,
      humanColor: humanColor,
      moveHistory: const [],
      positionHistory: {initialBoard.positionSignature: 1},
      result: ChessGameResult.ongoing,
    );
  }

  factory ChessGame.fromBoard(
    ChessBoard board, {
    PieceColor humanColor = PieceColor.white,
    List<ChessMove> moveHistory = const [],
  }) {
    final sig = board.positionSignature;
    final game = ChessGame(
      board: board,
      humanColor: humanColor,
      moveHistory: moveHistory,
      positionHistory: {sig: 1},
      result: _evaluateResult(board, {sig: 1}),
    );
    return game;
  }

  PieceColor get turn => board.turn;
  bool get isHumanTurn => turn == humanColor;
  bool get isOver => result != ChessGameResult.ongoing;

  PieceColor? get winner => switch (result) {
        ChessGameResult.whiteCheckmate => PieceColor.white,
        ChessGameResult.blackCheckmate => PieceColor.black,
        _ => null,
      };

  bool get isCheck => board.isInCheck(board.turn);

  List<ChessMove> get legalMoves =>
      isOver ? const [] : board.generateLegalMoves();

  /// Captures made by [byColor] (i.e. opponent pieces that were captured).
  List<PieceType> capturedBy(PieceColor byColor) {
    final out = <PieceType>[];
    final oppSign = byColor.opponent.sign;
    final onBoardCounts = <PieceType, int>{};
    for (var i = 0; i < 64; i++) {
      final code = board.squares[i];
      if (code * oppSign > 0) {
        final type = PieceType.values[code.abs() - 1];
        onBoardCounts[type] = (onBoardCounts[type] ?? 0) + 1;
      }
    }

    const startingCounts = {
      PieceType.pawn: 8,
      PieceType.knight: 2,
      PieceType.bishop: 2,
      PieceType.rook: 2,
      PieceType.queen: 1,
    };

    for (final entry in startingCounts.entries) {
      final type = entry.key;
      final start = entry.value;
      final current = onBoardCounts[type] ?? 0;
      final lost = (start - current).clamp(0, 8);
      for (var k = 0; k < lost; k++) {
        out.add(type);
      }
    }

    out.sort((a, b) => b.value.compareTo(a.value));
    return out;
  }

  /// Positive for White advantage, negative for Black advantage.
  int get materialAdvantage {
    var whiteTotal = 0;
    var blackTotal = 0;
    for (var i = 0; i < 64; i++) {
      final code = board.squares[i];
      if (code == 0) continue;
      final type = PieceType.values[code.abs() - 1];
      if (type == PieceType.king) continue;
      if (code > 0) {
        whiteTotal += type.value;
      } else {
        blackTotal += type.value;
      }
    }
    return (whiteTotal - blackTotal) ~/ 100;
  }

  /// Plays [move] and returns the updated game.
  ChessGame play(ChessMove move) {
    if (isOver) return this;

    final nextBoard = board.applyMove(move);
    final nextHistory = [...moveHistory, move];
    final sig = nextBoard.positionSignature;
    final nextPositions = Map<String, int>.from(positionHistory);
    nextPositions[sig] = (nextPositions[sig] ?? 0) + 1;

    final nextResult = _evaluateResult(nextBoard, nextPositions);

    return ChessGame(
      board: nextBoard,
      humanColor: humanColor,
      moveHistory: nextHistory,
      positionHistory: nextPositions,
      result: nextResult,
    );
  }

  static ChessGameResult _evaluateResult(
    ChessBoard b,
    Map<String, int> positions,
  ) {
    final legalMoves = b.generateLegalMoves();
    if (legalMoves.isEmpty) {
      if (b.isInCheck(b.turn)) {
        return b.turn == PieceColor.white
            ? ChessGameResult.blackCheckmate
            : ChessGameResult.whiteCheckmate;
      } else {
        return ChessGameResult.stalemate;
      }
    }

    // 50-move rule: 100 halfmoves
    if (b.halfmoveClock >= 100) {
      return ChessGameResult.drawByFiftyMoves;
    }

    // Threefold repetition
    final sig = b.positionSignature;
    if ((positions[sig] ?? 0) >= 3) {
      return ChessGameResult.drawByThreefold;
    }

    // Insufficient material
    if (b.hasInsufficientMaterial) {
      return ChessGameResult.drawByInsufficientMaterial;
    }

    return ChessGameResult.ongoing;
  }
}
