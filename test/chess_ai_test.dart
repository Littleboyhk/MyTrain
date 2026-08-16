import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/chess_ai.dart';
import 'package:my_train/models/games/chess_board.dart';
import 'package:my_train/models/games/chess_piece.dart';

void main() {
  group('Chess AI Tactical Evaluation', () {
    test('AI finds immediate mate in 1', () {
      // White King on g1 (62), White Queen on d1 (59), Black King on h8 (7), Black pawns on g7 (14), h7 (15)
      // Back-rank mate: Qd1 -> d8# (59 -> 3)
      final board = ChessBoard.fromSetup(
        pieces: {
          62: const ChessPiece(PieceType.king, PieceColor.white),
          59: const ChessPiece(PieceType.queen, PieceColor.white),
          7: const ChessPiece(PieceType.king, PieceColor.black),
          14: const ChessPiece(PieceType.pawn, PieceColor.black),
          15: const ChessPiece(PieceType.pawn, PieceColor.black),
        },
        turn: PieceColor.white,
      );

      final move = ChessAi.findBestMove(board, ChessDifficulty.sharp);
      expect(move, isNotNull);
      expect(move!.from, 59);
      expect(move.to, 3); // Qd8#
    });

    test('AI captures hanging queen over pawn', () {
      // White Queen on d4 (35), Black has undefended hanging Queen on d8 (3) and Pawn on a7 (8)
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          35: const ChessPiece(PieceType.queen, PieceColor.white),
          15: const ChessPiece(PieceType.king, PieceColor.black), // King on h7 (safe)
          3: const ChessPiece(PieceType.queen, PieceColor.black), // hanging
          8: const ChessPiece(PieceType.pawn, PieceColor.black),
        },
        turn: PieceColor.white,
      );

      final move = ChessAi.findBestMove(board, ChessDifficulty.sharp);
      expect(move, isNotNull);
      expect(move!.to, 3); // Qxd8
    });

    test('AI plays legal moves across all 3 difficulty presets', () {
      final board = ChessBoard.initial();
      for (final diff in ChessDifficulty.values) {
        final move = ChessAi.findBestMove(board, diff);
        expect(move, isNotNull);
        expect(board.generateLegalMoves().contains(move), isTrue);
      }
    });

    test('Isolate-based async search executes and returns legal move', () async {
      final board = ChessBoard.initial();
      final move = await ChessAi.findBestMoveAsync(board, ChessDifficulty.sharp);
      expect(move, isNotNull);
      expect(board.generateLegalMoves().contains(move), isTrue);
    });
  });
}
