import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_scores_store.dart';
import '../../l10n/app_localizations.dart';
import '../../models/games/chess_ai.dart';
import '../../models/games/chess_game.dart';
import '../../models/games/chess_move.dart';
import '../../models/games/chess_piece.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../../widgets/games/arcade.dart';
import '../../widgets/games/chess_board_view.dart';
import '../../widgets/games/chess_piece_painter.dart';

enum _ChessPhase {
  setup,
  awaitingHumanMove,
  awaitingPromotion,
  aiThinking,
  gameOver,
}

enum ChessMode {
  vsAi,
  passAndPlay,
}

class ChessScreen extends ConsumerStatefulWidget {
  const ChessScreen({super.key});

  @override
  ConsumerState<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends ConsumerState<ChessScreen> {
  _ChessPhase _phase = _ChessPhase.setup;

  // Setup options
  ChessMode _mode = ChessMode.vsAi;
  ChessDifficulty _difficulty = ChessDifficulty.intermediate;
  PieceColor _selectedSide = PieceColor.white;
  bool _randomSide = false;

  // Active game state
  late ChessGame _game;
  int? _selectedSquare;
  List<ChessMove> _legalMovesFromSelected = const [];
  ChessMove? _lastMove;
  (int, int)? _pendingPromotion;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _start() {
    Haptics.confirm();
    if (_mode == ChessMode.vsAi) {
      final humanColor = _randomSide
          ? (Random().nextBool() ? PieceColor.white : PieceColor.black)
          : _selectedSide;

      _game = ChessGame.newGame(humanColor: humanColor);
      _selectedSquare = null;
      _legalMovesFromSelected = const [];
      _lastMove = null;
      _pendingPromotion = null;

      if (_game.isHumanTurn) {
        setState(() => _phase = _ChessPhase.awaitingHumanMove);
      } else {
        setState(() => _phase = _ChessPhase.aiThinking);
        _runAiTurn();
      }
    } else {
      // Pass & Play (2 Players)
      _game = ChessGame.newGame(humanColor: PieceColor.white);
      _selectedSquare = null;
      _legalMovesFromSelected = const [];
      _lastMove = null;
      _pendingPromotion = null;
      setState(() => _phase = _ChessPhase.awaitingHumanMove);
    }
  }

  void _onSquareTap(int sq) {
    if (_phase != _ChessPhase.awaitingHumanMove) return;

    final clickedPiece = _game.board.pieceAt(sq);
    final activeColor = _mode == ChessMode.passAndPlay ? _game.turn : _game.humanColor;
    final isTurnPiece = clickedPiece != null && clickedPiece.color == activeColor;

    // 1. If clicking own piece: select it
    if (isTurnPiece) {
      setState(() {
        _selectedSquare = sq;
        _legalMovesFromSelected =
            _game.legalMoves.where((m) => m.from == sq).toList();
      });
      return;
    }

    // 2. If a piece is currently selected and clicking a valid destination
    if (_selectedSquare != null) {
      final matchingMoves =
          _legalMovesFromSelected.where((m) => m.to == sq).toList();

      if (matchingMoves.isEmpty) {
        // Deselect
        setState(() {
          _selectedSquare = null;
          _legalMovesFromSelected = const [];
        });
        return;
      }

      // Check if this is a pawn promotion move
      final promoMoves =
          matchingMoves.where((m) => m.promotion != null).toList();
      if (promoMoves.isNotEmpty) {
        setState(() {
          _pendingPromotion = (_selectedSquare!, sq);
          _phase = _ChessPhase.awaitingPromotion;
        });
        return;
      }

      // Standard move
      _applyHumanMove(matchingMoves.first);
    }
  }

  void _onPromotionSelected(PieceType promoType) {
    if (_pendingPromotion == null) return;
    final (from, to) = _pendingPromotion!;

    final matching = _game.legalMoves.firstWhere(
      (m) => m.from == from && m.to == to && m.promotion == promoType,
      orElse: () => ChessMove(
        from: from,
        to: to,
        piece: PieceType.pawn,
        promotion: promoType,
      ),
    );

    _pendingPromotion = null;
    _applyHumanMove(matching);
  }

  void _applyHumanMove(ChessMove move) {
    Haptics.tap();
    final nextGame = _game.play(move);

    setState(() {
      _lastMove = move;
      _game = nextGame;
      _selectedSquare = null;
      _legalMovesFromSelected = const [];
    });

    if (nextGame.isOver) {
      _handleGameOver(nextGame);
    } else {
      if (_mode == ChessMode.vsAi) {
        setState(() => _phase = _ChessPhase.aiThinking);
        _runAiTurn();
      } else {
        setState(() => _phase = _ChessPhase.awaitingHumanMove);
      }
    }
  }

  Future<void> _runAiTurn() async {
    // Artificial thinking pause for human pacing
    await Future<void>.delayed(Motion.medium);
    if (_disposed || _phase != _ChessPhase.aiThinking) return;

    final move = await ChessAi.findBestMoveAsync(_game.board, _difficulty);
    if (_disposed || _phase != _ChessPhase.aiThinking) return;

    if (move != null) {
      Haptics.tap();
      final nextGame = _game.play(move);
      setState(() {
        _lastMove = move;
        _game = nextGame;
      });

      if (nextGame.isOver) {
        _handleGameOver(nextGame);
      } else {
        setState(() => _phase = _ChessPhase.awaitingHumanMove);
      }
    } else {
      // Fallback
      final nextGame = _game.play(_game.legalMoves.first);
      setState(() {
        _game = nextGame;
      });
      if (nextGame.isOver) {
        _handleGameOver(nextGame);
      } else {
        setState(() => _phase = _ChessPhase.awaitingHumanMove);
      }
    }
  }

  void _handleGameOver(ChessGame finishedGame) {
    if (_mode == ChessMode.vsAi) {
      final notifier = ref.read(gameScoresProvider.notifier);
      final result = finishedGame.result;

      if (result.isCheckmate) {
        if (finishedGame.winner == finishedGame.humanColor) {
          Haptics.confirm();
          notifier.recordChess(ChessResult.win);
        } else {
          Haptics.tap();
          notifier.recordChess(ChessResult.loss);
        }
      } else if (result.isDraw) {
        Haptics.confirm();
        notifier.recordChess(ChessResult.draw);
      }
    } else {
      Haptics.confirm();
    }

    setState(() => _phase = _ChessPhase.gameOver);
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);

    return Scaffold(
      backgroundColor: GamesTheme.ink,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ArcadeBackground(color: GamesTheme.ink, dotted: true),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(context, t),
                Expanded(
                  child: _phase == _ChessPhase.setup
                      ? _setupView(t)
                      : _gameplayView(t),
                ),
              ],
            ),
          ),
          if (_phase == _ChessPhase.awaitingPromotion)
            Positioned.fill(
              child: _promotionModal(t),
            ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, L10n t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: GamesTheme.textOnInk,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              t.chessName,
              style: GamesText.title.copyWith(color: GamesTheme.textOnInk),
            ),
          ),
          if (_phase != _ChessPhase.setup)
            TextButton(
              onPressed: () {
                Haptics.tap();
                setState(() => _phase = _ChessPhase.setup);
              },
              child: Text(
                t.chessNewGame,
                style: GamesText.action
                    .copyWith(color: GamesTheme.danger, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _setupView(L10n t) {
    final isVsAi = _mode == ChessMode.vsAi;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        ArcadePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.chessSetupTitle,
                style: GamesText.display.copyWith(color: GamesTheme.textOnInk),
              ),
              const SizedBox(height: 8),
              Text(
                t.chessSetupBody,
                style:
                    GamesText.body.copyWith(color: GamesTheme.textMutedOnInk),
              ),
              const SizedBox(height: 24),

              // Mode Selector
              Text(
                'MODE',
                style: GamesText.overline
                    .copyWith(color: GamesTheme.textMutedOnInk),
              ),
              const SizedBox(height: 8),
              ArcadeToggle(
                leftLabel: 'vs AI',
                rightLabel: '2 Players',
                rightSelected: _mode == ChessMode.passAndPlay,
                onChanged: (isPassAndPlay) {
                  setState(() {
                    _mode = isPassAndPlay ? ChessMode.passAndPlay : ChessMode.vsAi;
                  });
                },
                trackColor: GamesTheme.panel,
                activeColor: ChessPalette.boardDark,
                activeTextColor: ChessPalette.boardLight,
                inactiveTextColor: GamesTheme.textMutedOnInk,
              ),

              if (isVsAi) ...[
                const SizedBox(height: 24),

                // Difficulty Selector
                Text(
                  t.chessDifficulty,
                  style: GamesText.overline
                      .copyWith(color: GamesTheme.textMutedOnInk),
                ),
                const SizedBox(height: 8),
                ArcadeSegmented<ChessDifficulty>(
                  options: ChessDifficulty.values,
                  labels: [t.chessCasual, t.chessIntermediate, t.chessSharp],
                  selected: _difficulty,
                  onChanged: (d) => setState(() => _difficulty = d),
                  trackColor: GamesTheme.panel,
                  activeColor: ChessPalette.boardDark,
                  activeTextColor: ChessPalette.boardLight,
                  inactiveTextColor: GamesTheme.textMutedOnInk,
                ),
                const SizedBox(height: 24),

                // Side / Color Choice
                Text(
                  t.chessSide,
                  style: GamesText.overline
                      .copyWith(color: GamesTheme.textMutedOnInk),
                ),
                const SizedBox(height: 8),
                ArcadeSegmented<int>(
                  options: const [0, 1, 2],
                  labels: [t.chessWhite, t.chessRandom, t.chessBlack],
                  selected: _randomSide ? 1 : (_selectedSide == PieceColor.white ? 0 : 2),
                  onChanged: (idx) {
                    setState(() {
                      if (idx == 1) {
                        _randomSide = true;
                      } else {
                        _randomSide = false;
                        _selectedSide = idx == 0 ? PieceColor.white : PieceColor.black;
                      }
                    });
                  },
                  trackColor: GamesTheme.panel,
                  activeColor: ChessPalette.boardDark,
                  activeTextColor: ChessPalette.boardLight,
                  inactiveTextColor: GamesTheme.textMutedOnInk,
                ),
              ],

              const SizedBox(height: 32),

              // Start Button
              ArcadeButton(
                label: t.chessStart,
                color: ChessPalette.boardDark,
                textColor: ChessPalette.boardLight,
                onTap: _start,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _gameplayView(L10n t) {
    final kingInCheckSq =
        _game.isCheck ? _game.board.findKing(_game.turn) : null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: _statusHeader(t),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: _materialAdvantageBar(),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ChessBoardView(
                  board: _game.board,
                  perspective: PieceColor.white,
                  selectedSquare: _selectedSquare,
                  legalMovesFromSelected: _legalMovesFromSelected,
                  lastMove: _lastMove,
                  checkedKingSquare: kingInCheckSq,
                  onSquareTap: _onSquareTap,
                  isInteractive: _phase == _ChessPhase.awaitingHumanMove,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _statusHeader(L10n t) {
    String message = '';
    Color badgeColor = GamesTheme.panelRaised;
    Color textColor = GamesTheme.textOnInk;

    final isPassAndPlay = _mode == ChessMode.passAndPlay;

    switch (_game.result) {
      case ChessGameResult.whiteCheckmate:
        if (isPassAndPlay) {
          message = 'Checkmate — White wins!';
          badgeColor = ChessPalette.boardDark;
        } else {
          message = _game.humanColor == PieceColor.white
              ? t.chessYouWinCheckmate
              : t.chessAiWinsCheckmate;
          badgeColor = _game.humanColor == PieceColor.white
              ? ChessPalette.boardDark
              : GamesTheme.danger;
        }
      case ChessGameResult.blackCheckmate:
        if (isPassAndPlay) {
          message = 'Checkmate — Black wins!';
          badgeColor = ChessPalette.boardDark;
        } else {
          message = _game.humanColor == PieceColor.black
              ? t.chessYouWinCheckmate
              : t.chessAiWinsCheckmate;
          badgeColor = _game.humanColor == PieceColor.black
              ? ChessPalette.boardDark
              : GamesTheme.danger;
        }
      case ChessGameResult.stalemate:
        message = t.chessDrawStalemate;
      case ChessGameResult.drawByFiftyMoves:
        message = t.chessDrawFiftyMoves;
      case ChessGameResult.drawByThreefold:
        message = t.chessDrawThreefold;
      case ChessGameResult.drawByInsufficientMaterial:
        message = t.chessDrawInsufficient;
      case ChessGameResult.ongoing:
        if (_phase == _ChessPhase.aiThinking) {
          message = t.chessAiThinking;
        } else if (_game.isCheck) {
          final inCheckColor = _game.turn == PieceColor.white ? 'White' : 'Black';
          message = isPassAndPlay
              ? '$inCheckColor is in check!'
              : '${t.chessYourTurn} · ${t.chessCheck}';
          badgeColor = GamesTheme.danger;
        } else {
          if (isPassAndPlay) {
            message = _game.turn == PieceColor.white ? 'White to move' : 'Black to move';
          } else {
            message = t.chessYourTurn;
          }
        }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GamesTheme.line),
      ),
      child: Center(
        child: Text(
          message,
          style: GamesText.action.copyWith(color: textColor, fontSize: 14),
        ),
      ),
    );
  }

  Widget _materialAdvantageBar() {
    final whiteLost = _game.capturedBy(PieceColor.black);
    final blackLost = _game.capturedBy(PieceColor.white);
    final diff = _game.materialAdvantage;

    return Row(
      children: [
        // White lost pieces
        Expanded(
          child: Wrap(
            spacing: 2,
            children: [
              for (final p in whiteLost)
                ChessPieceWidget(
                  piece: ChessPiece(p, PieceColor.white),
                  size: 18,
                ),
            ],
          ),
        ),
        // Material delta badge
        if (diff != 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: GamesTheme.panelRaised,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              diff > 0 ? '+$diff' : '$diff',
              style: GamesText.action.copyWith(
                fontSize: 12,
                color: GamesTheme.textOnInk,
              ),
            ),
          ),
        // Black lost pieces
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 2,
              alignment: WrapAlignment.end,
              children: [
                for (final p in blackLost)
                  ChessPieceWidget(
                    piece: ChessPiece(p, PieceColor.black),
                    size: 18,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _promotionModal(L10n t) {
    const promoChoices = [
      PieceType.queen,
      PieceType.rook,
      PieceType.bishop,
      PieceType.knight,
    ];

    final promotingColor = _game.turn;

    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: Center(
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: GamesTheme.panelRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GamesTheme.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.chessPromotionTitle,
                style: GamesText.title.copyWith(color: GamesTheme.textOnInk),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final type in promoChoices)
                    GestureDetector(
                      onTap: () => _onPromotionSelected(type),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: ChessPalette.boardLight,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: ChessPalette.boardBorder,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: ChessPieceWidget(
                            piece: ChessPiece(type, promotingColor),
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension ChessL10n on L10n {
  String get chessName => 'Chess';
  String get chessTagline => 'Classic strategy vs AI or friend';
  String get chessSetupTitle => 'Chess';
  String get chessSetupBody =>
      'Play against the offline engine or pass and play on one device with a friend.';
  String get chessMode => 'MODE';
  String get chessVsAi => 'vs AI';
  String get chessPassAndPlay => '2 Players';
  String get chessDifficulty => 'DIFFICULTY';
  String get chessCasual => 'Casual';
  String get chessIntermediate => 'Intermediate';
  String get chessSharp => 'Sharp';
  String get chessSide => 'PLAY AS';
  String get chessWhite => 'White (1st)';
  String get chessRandom => 'Random';
  String get chessBlack => 'Black (2nd)';
  String get chessStart => 'Start Game';
  String get chessNewGame => 'New Game';
  String get chessYourTurn => 'Your turn';
  String get chessAiThinking => 'Engine is thinking…';
  String get chessCheck => 'Check!';
  String get chessYouWinCheckmate => 'Checkmate — You win!';
  String get chessAiWinsCheckmate => 'Checkmate — Engine wins!';
  String get chessDrawStalemate => 'Draw by Stalemate';
  String get chessDrawFiftyMoves => 'Draw by 50-Move Rule';
  String get chessDrawThreefold => 'Draw by Repetition';
  String get chessDrawInsufficient => 'Draw by Insufficient Material';
  String get chessPromotionTitle => 'Pawn Promotion';
  String get chessRecordWins => 'WINS';
  String get chessRecordDraws => 'DRAWS';
}
