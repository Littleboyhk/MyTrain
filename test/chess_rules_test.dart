import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/games/chess_board.dart';
import 'package:my_train/models/games/chess_game.dart';
import 'package:my_train/models/games/chess_move.dart';
import 'package:my_train/models/games/chess_piece.dart';

void main() {
  group('Standard Initial Position and Move Generation', () {
    test('initial position has exactly 20 legal moves for White', () {
      final board = ChessBoard.initial();
      final moves = board.generateLegalMoves();

      // 16 pawn moves (8 single + 8 double) + 4 knight moves
      expect(moves, hasLength(20));
      expect(board.isInCheck(PieceColor.white), isFalse);
      expect(board.isInCheck(PieceColor.black), isFalse);
    });

    test('pawn double step sets enPassantSquare', () {
      final board = ChessBoard.initial();
      // e2 -> e4 (index 52 -> 36)
      final e4Move = ChessMove(from: 52, to: 36, piece: PieceType.pawn);
      final next = board.applyMove(e4Move);

      expect(next.enPassantSquare, 44); // e3
      expect(next.turn, PieceColor.black);
    });
  });

  group('Castling Legality and Restrictions', () {
    test('White can castle both Kingside and Queenside when paths are clear', () {
      // e1 King, a1/h1 Rooks, empty back rank between them
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          56: const ChessPiece(PieceType.rook, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        whiteKingSide: true,
        whiteQueenSide: true,
      );

      final moves = board.generateLegalMoves();
      final castlingMoves = moves.where((m) => m.isCastling).toList();
      expect(castlingMoves, hasLength(2));
      expect(castlingMoves.any((m) => m.to == 62), isTrue); // O-O
      expect(castlingMoves.any((m) => m.to == 58), isTrue); // O-O-O
    });

    test('Castling is forbidden while king is in check', () {
      // White king on e1 (60), Black rook on e8 (4) delivering check
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          4: const ChessPiece(PieceType.rook, PieceColor.black),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        whiteKingSide: true,
      );

      expect(board.isInCheck(PieceColor.white), isTrue);
      final moves = board.generateLegalMoves();
      expect(moves.any((m) => m.isCastling), isFalse);
    });

    test('Castling is forbidden if king passes through an attacked square', () {
      // White king on e1 (60), Black rook on f8 (5) attacking f1 (61)
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          5: const ChessPiece(PieceType.rook, PieceColor.black),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        whiteKingSide: true,
      );

      expect(board.isSquareAttacked(61, PieceColor.black), isTrue);
      final moves = board.generateLegalMoves();
      expect(moves.any((m) => m.isCastling), isFalse);
    });

    test('Castling is forbidden if king lands on an attacked square', () {
      // White king on e1 (60), Black rook on g8 (6) attacking g1 (62)
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          6: const ChessPiece(PieceType.rook, PieceColor.black),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        whiteKingSide: true,
      );

      expect(board.isSquareAttacked(62, PieceColor.black), isTrue);
      final moves = board.generateLegalMoves();
      expect(moves.any((m) => m.isCastling), isFalse);
    });

    test('Moving king or rook revokes castling rights', () {
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        whiteKingSide: true,
      );

      // Move King e1 -> e2
      final kingMove = ChessMove(from: 60, to: 52, piece: PieceType.king);
      final afterKing = board.applyMove(kingMove);
      expect(afterKing.castlingRights & 1, 0);

      // Move Rook h1 -> h2
      final rookMove = ChessMove(from: 63, to: 55, piece: PieceType.rook);
      final afterRook = board.applyMove(rookMove);
      expect(afterRook.castlingRights & 1, 0);
    });
  });

  group('En Passant Timing and Discovery Checks', () {
    test('En passant is valid immediately after 2-square pawn push', () {
      // White pawn on e5 (28), Black pawn on d7 (11)
      final board = ChessBoard.fromSetup(
        pieces: {
          28: const ChessPiece(PieceType.pawn, PieceColor.white),
          11: const ChessPiece(PieceType.pawn, PieceColor.black),
          60: const ChessPiece(PieceType.king, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.black,
      );

      // Black plays d7 -> d5 (11 -> 27)
      final d5 = ChessMove(from: 11, to: 27, piece: PieceType.pawn);
      final afterD5 = board.applyMove(d5);

      expect(afterD5.enPassantSquare, 19); // d6

      final whiteMoves = afterD5.generateLegalMoves();
      final epMove = whiteMoves.firstWhere((m) => m.isEnPassant);
      expect(epMove.from, 28);
      expect(epMove.to, 19);

      // Apply en passant capture
      final afterEp = afterD5.applyMove(epMove);
      expect(afterEp.squares[27], 0); // Black pawn on d5 removed!
      expect(afterEp.squares[19], 1); // White pawn on d6
      expect(afterEp.enPassantSquare, isNull);
    });

    test('En passant expires if not taken immediately', () {
      final board = ChessBoard.fromSetup(
        pieces: {
          28: const ChessPiece(PieceType.pawn, PieceColor.white),
          11: const ChessPiece(PieceType.pawn, PieceColor.black),
          60: const ChessPiece(PieceType.king, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.black,
      );

      // Black d7 -> d5
      final d5 = ChessMove(from: 11, to: 27, piece: PieceType.pawn);
      final afterD5 = board.applyMove(d5);

      // White plays king move instead of en passant: e1 -> e2
      final kMove = ChessMove(from: 60, to: 52, piece: PieceType.king);
      final afterK = afterD5.applyMove(kMove);

      expect(afterK.enPassantSquare, isNull);

      // Black makes a king move: e8 -> d8
      final bkMove = ChessMove(from: 4, to: 3, piece: PieceType.king);
      final afterBK = afterK.applyMove(bkMove);

      // White cannot play en passant now
      final whiteMoves = afterBK.generateLegalMoves();
      expect(whiteMoves.any((m) => m.isEnPassant), isFalse);
    });

    test('En passant is illegal if it exposes king along rank (discovery pin)', () {
      // White King on e5 (28), White Pawn on f5 (29), Black Pawn on g5 (30), Black Rook on h5 (31)
      // Rank 5: [.., K(e5), P(f5), p(g5), r(h5)]
      final board = ChessBoard.fromSetup(
        pieces: {
          28: const ChessPiece(PieceType.king, PieceColor.white),
          29: const ChessPiece(PieceType.pawn, PieceColor.white),
          14: const ChessPiece(PieceType.pawn, PieceColor.black), // g7
          31: const ChessPiece(PieceType.rook, PieceColor.black), // h5
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.black,
      );

      // Black plays g7 -> g5 (14 -> 30)
      final g5 = ChessMove(from: 14, to: 30, piece: PieceType.pawn);
      final afterG5 = board.applyMove(g5);

      // Taking en passant f5xg6 would remove both pawns from rank 5, exposing White king to h5 rook!
      final whiteMoves = afterG5.generateLegalMoves();
      expect(whiteMoves.any((m) => m.isEnPassant), isFalse,
          reason: 'En passant discovery check must be filtered out as illegal');
    });
  });

  group('Pinned Pieces and Absolute Pins', () {
    test('Piece pinned to the king cannot move off the pin line', () {
      // White King on e1 (60), White Knight on e4 (36), Black Queen on e8 (4)
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          36: const ChessPiece(PieceType.knight, PieceColor.white),
          4: const ChessPiece(PieceType.queen, PieceColor.black),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
      );

      final moves = board.generateLegalMoves();
      // Knight has zero legal moves because it is absolutely pinned
      expect(moves.where((m) => m.piece == PieceType.knight), isEmpty);
    });

    test('Pinned rook can move along the line of pin towards attacker', () {
      // White King on e1 (60), White Rook on e4 (36), Black Rook on e8 (4)
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          36: const ChessPiece(PieceType.rook, PieceColor.white),
          4: const ChessPiece(PieceType.rook, PieceColor.black),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
      );

      final moves = board.generateLegalMoves();
      final rookMoves = moves.where((m) => m.piece == PieceType.rook).toList();
      // Rook can only move vertically on the e-file
      for (final m in rookMoves) {
        expect(m.to % 8, 4); // file 'e'
      }
      expect(rookMoves.any((m) => m.to == 4), isTrue); // can capture pinning rook
    });
  });

  group('Pawn Promotion', () {
    test('Pawn on 7th rank offers promotions to Queen, Rook, Bishop, Knight', () {
      // White pawn on e7 (12), empty e8 (4)
      final board = ChessBoard.fromSetup(
        pieces: {
          12: const ChessPiece(PieceType.pawn, PieceColor.white),
          60: const ChessPiece(PieceType.king, PieceColor.white),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
      );

      final moves = board.generateLegalMoves();
      final promos = moves.where((m) => m.promotion != null).toList();
      expect(promos, hasLength(4));
      expect(promos.map((m) => m.promotion).toSet(), {
        PieceType.queen,
        PieceType.rook,
        PieceType.bishop,
        PieceType.knight,
      });

      // Apply Queen promotion
      final qPromo = promos.firstWhere((m) => m.promotion == PieceType.queen);
      final after = board.applyMove(qPromo);
      expect(after.squares[4], 5); // White Queen
      expect(after.squares[12], 0);
    });
  });

  group('Checkmate, Stalemate and Game Completion', () {
    test('Fool\'s Mate is detected as Black Checkmate win', () {
      var game = ChessGame.newGame();
      // 1. f3 e5 2. g4 Qh4#
      game = game.play(const ChessMove(from: 53, to: 45, piece: PieceType.pawn)); // f3
      game = game.play(const ChessMove(from: 12, to: 28, piece: PieceType.pawn)); // e5
      game = game.play(const ChessMove(from: 54, to: 38, piece: PieceType.pawn)); // g4
      game = game.play(const ChessMove(from: 3, to: 39, piece: PieceType.queen)); // Qh4#

      expect(game.isOver, isTrue);
      expect(game.result, ChessGameResult.blackCheckmate);
      expect(game.winner, PieceColor.black);
      expect(game.isCheck, isTrue);
    });

    test('Stalemate position is detected as Draw', () {
      // White King on a6 (16), White Queen on c7 (10), Black King on a8 (0)
      final board = ChessBoard.fromSetup(
        pieces: {
          16: const ChessPiece(PieceType.king, PieceColor.white),
          10: const ChessPiece(PieceType.queen, PieceColor.white),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.black,
      );

      final game = ChessGame.fromBoard(board);
      expect(game.board.isInCheck(PieceColor.black), isFalse);
      expect(game.isOver, isTrue);
      expect(game.result, ChessGameResult.stalemate);
      expect(game.winner, isNull);
    });

    test('50-move rule triggers draw after 100 halfmoves with no pawn push or capture', () {
      final board = ChessBoard.fromSetup(
        pieces: {
          56: const ChessPiece(PieceType.king, PieceColor.white),
          63: const ChessPiece(PieceType.rook, PieceColor.white),
          0: const ChessPiece(PieceType.king, PieceColor.black),
        },
        turn: PieceColor.white,
        halfmoveClock: 100,
      );

      final game = ChessGame.fromBoard(board);
      expect(game.isOver, isTrue);
      expect(game.result, ChessGameResult.drawByFiftyMoves);
    });

    test('Threefold repetition triggers draw on 3rd identical position', () {
      var game = ChessGame.newGame();

      // Knights dance back and forth: 1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8
      game = game.play(const ChessMove(from: 62, to: 45, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 6, to: 21, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 45, to: 62, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 21, to: 6, piece: PieceType.knight)); // 2nd time

      game = game.play(const ChessMove(from: 62, to: 45, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 6, to: 21, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 45, to: 62, piece: PieceType.knight));
      game = game.play(const ChessMove(from: 21, to: 6, piece: PieceType.knight)); // 3rd time

      expect(game.isOver, isTrue);
      expect(game.result, ChessGameResult.drawByThreefold);
    });
  });

  group('Insufficient Material Rules', () {
    test('K vs K is Insufficient Material', () {
      final board = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
      );
      final game = ChessGame.fromBoard(board);
      expect(game.isOver, isTrue);
      expect(game.result, ChessGameResult.drawByInsufficientMaterial);
    });

    test('K+B vs K and K+N vs K are Insufficient Material', () {
      final kbBoard = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          61: const ChessPiece(PieceType.bishop, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
      );
      expect(ChessGame.fromBoard(kbBoard).result,
          ChessGameResult.drawByInsufficientMaterial);

      final knBoard = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          62: const ChessPiece(PieceType.knight, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
        },
      );
      expect(ChessGame.fromBoard(knBoard).result,
          ChessGameResult.drawByInsufficientMaterial);
    });

    test('K+B vs K+B on SAME square color is Insufficient Material', () {
      // White Bishop on c1 (58: 58 ~/ 8 = 7, 58 % 8 = 2 -> 9%2 = 1 dark)
      // Black Bishop on f8 (5: 5 ~/ 8 = 0, 5 % 8 = 5 -> 5%2 = 1 dark)
      final sameColorBishops = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          58: const ChessPiece(PieceType.bishop, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
          5: const ChessPiece(PieceType.bishop, PieceColor.black),
        },
      );
      expect(ChessGame.fromBoard(sameColorBishops).result,
          ChessGameResult.drawByInsufficientMaterial);
    });

    test('K+B vs K+B on OPPOSITE square colors is NOT automatic draw', () {
      // White Bishop on c1 (58: dark), Black Bishop on c8 (2: light)
      final oppositeColorBishops = ChessBoard.fromSetup(
        pieces: {
          60: const ChessPiece(PieceType.king, PieceColor.white),
          58: const ChessPiece(PieceType.bishop, PieceColor.white),
          4: const ChessPiece(PieceType.king, PieceColor.black),
          2: const ChessPiece(PieceType.bishop, PieceColor.black),
        },
      );
      expect(ChessGame.fromBoard(oppositeColorBishops).result,
          ChessGameResult.ongoing);
    });
  });
}
