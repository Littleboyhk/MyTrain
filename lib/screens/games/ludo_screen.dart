import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_scores_store.dart';
import '../../l10n/app_localizations.dart';
import '../../models/games/ludo_board.dart';
import '../../models/games/ludo_bot.dart';
import '../../models/games/ludo_game.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../../widgets/games/arcade.dart';
import '../../widgets/games/ludo_board_view.dart';
import '../../widgets/games/ludo_dice.dart';

/// What the screen is currently waiting for.
///
/// AN ENUM RATHER THAN A BOOL, WHICH IS THE LESSON FROM TIC-TAC-TOE. That screen
/// gates input with a single `_aiThinking` flag, which is enough for a game whose
/// every move is one tap. Ludo has a roll, a choice of piece, a multi-square
/// animation and an opponent that may take several turns in a row — four separate
/// moments when a tap must be ignored, and they are not the same moment. One flag
/// covering all of them is how a queued tap moves a piece twice.
enum LudoPhase {
  /// Before the first roll: choosing opponents and difficulty.
  setup,

  /// The human's turn, waiting for the dice to be tapped.
  awaitingRoll,

  /// The die is tumbling. Nothing is tappable, including the die.
  rolling,

  /// The roll allows more than one move; the human picks a piece.
  awaitingPieceChoice,

  /// A piece is hopping. The rules have NOT been applied yet — see
  /// `_animateAndApply`.
  animating,

  /// A bot's deliberate pause before it rolls.
  botThinking,

  /// Somebody is home.
  gameOver,
}

/// Ludo against bots.
///
/// Offline like the rest of `screens/games/` — no service, no repository, no
/// Supabase. The only I/O in the feature is the one `shared_preferences` string
/// behind [gameScoresProvider].
///
/// SETUP IS THE FIRST STATE OF THIS SCREEN, not a route or a sheet in front of it.
/// The hub stays a flat list of games, "New Game" can come straight back here, and
/// the configuration lives next to the game it configures.
class LudoScreen extends ConsumerStatefulWidget {
  const LudoScreen({super.key, this.initialGame});

  /// Starts on this position instead of the setup panel.
  ///
  /// A TEST SEAM, and the reason one is warranted: the claim "finishing a game
  /// records it" is about the last move of a game, and reaching that state through
  /// the UI means simulating a full match — hundreds of turns of real dice and real
  /// animation. Seeding a nearly-finished board makes the same claim provable in
  /// milliseconds. Production code passes nothing and gets the setup panel.
  @visibleForTesting
  final LudoGame? initialGame;

  @override
  ConsumerState<LudoScreen> createState() => _LudoScreenState();
}

class _LudoScreenState extends ConsumerState<LudoScreen> {
  /// Null until [_startGame]; the setup panel is showing until then.
  LudoGame? _game;

  LudoPhase _phase = LudoPhase.setup;

  int _seatCount = 2;
  final Map<LudoSeat, bool> _isSeatHuman = {
    LudoSeat.red: true,
    LudoSeat.yellow: false,
    LudoSeat.green: false,
    LudoSeat.blue: false,
  };

  LudoBot _bot = LudoBot.casual;
  bool _sharp = false;

  final Random _random = Random();

  /// The piece currently hopping, and the square it is drawn on right now.
  int? _flightPiece;
  int? _flightCell;

  /// The piece the human has picked up, during [LudoPhase.awaitingPieceChoice].
  int? _selectedPiece;

  /// A short explanation of something that just happened to the turn — a forfeit,
  /// a pass, a capture. Cleared on the next roll.
  String? _notice;

  /// Guards every awaited step. A new game, or leaving the screen, increments it,
  /// which makes an in-flight animation or bot turn abandon itself instead of
  /// writing into a game that no longer exists.
  int _run = 0;

  /// Set once the finished game has been counted, so a rebuild cannot record it
  /// twice — the same guard `tic_tac_toe_screen.dart` uses.
  bool _recorded = false;

  List<LudoSeat> _activeSeatsFor(int count) {
    final seats = <LudoSeat>[LudoSeat.red];
    if (count >= 3) seats.add(LudoSeat.green);
    seats.add(LudoSeat.yellow);
    if (count >= 4) seats.add(LudoSeat.blue);
    seats.sort((a, b) => a.index.compareTo(b.index));
    return seats;
  }

  bool _isHuman(LudoSeat seat) => _isSeatHuman[seat] ?? false;

  int get _activeHumanCount =>
      (_game?.seats ?? _activeSeatsFor(_seatCount)).where(_isHuman).length;

  bool get _isMultiplayer => _activeHumanCount > 1;

  bool get _hasAnyBot =>
      (_game?.seats ?? _activeSeatsFor(_seatCount)).any((s) => !_isHuman(s));

  @override
  void initState() {
    super.initState();
    final seeded = widget.initialGame;
    if (seeded != null) {
      _game = seeded;
      _phase = seeded.isOver ? LudoPhase.gameOver : LudoPhase.awaitingRoll;
    }
  }

  @override
  void dispose() {
    _run++;
    super.dispose();
  }

  bool _alive(int run) => mounted && run == _run;

  Future<void> _delay(Duration duration) => Future<void>.delayed(duration);

  // ---------------------------------------------------------------------------
  // Turn flow
  // ---------------------------------------------------------------------------

  void _startGame() {
    Haptics.confirm();
    setState(() {
      _run++;
      final seats = _activeSeatsFor(_seatCount);
      _game = LudoGame.newGame(seats: seats);
      _bot = _sharp ? LudoBot.sharp : LudoBot.casual;
      _flightPiece = null;
      _flightCell = null;
      _selectedPiece = null;
      _notice = null;
      _recorded = false;
      if (_isHuman(_game!.turn)) {
        _phase = LudoPhase.awaitingRoll;
      } else {
        _phase = LudoPhase.botThinking;
        _advanceTurn(_run);
      }
    });
  }

  void _backToSetup() {
    Haptics.selection();
    setState(() {
      _run++;
      _game = null;
      _phase = LudoPhase.setup;
      _flightPiece = null;
      _flightCell = null;
      _selectedPiece = null;
      _notice = null;
      _recorded = false;
    });
  }

  /// The human tapped the die.
  Future<void> _humanRoll() async {
    if (_phase != LudoPhase.awaitingRoll || _game == null) return;
    final run = _run;

    if (!await _rollFor(run)) return;
    final game = _game!;
    // The roll was spent on a pass; hand over.
    if (game.dice == null) {
      await _advanceTurn(run);
      return;
    }

    final moves = game.legalMoves;
    if (moves.length == 1) {
      // ONE LEGAL MOVE IS NOT A DECISION. Making the player tap it is busywork,
      // and at this board size the tap is fiddly — most turns early in a game are
      // forced.
      if (!await _animateAndApply(moves.single, run)) return;
      await _advanceTurn(run);
      return;
    }
    setState(() {
      _phase = LudoPhase.awaitingPieceChoice;
      _selectedPiece = null;
    });
  }

  /// Rolls for whoever's turn it is, showing the tumble, and passes the turn when
  /// the roll cannot be used.
  ///
  /// Returns false when the screen moved on underneath — the caller must then stop.
  Future<bool> _rollFor(int run, {bool isBot = false}) async {
    setState(() {
      _notice = null;
      _phase = LudoPhase.rolling;
      _game = _game!.rollWith(_random);
    });

    await _delay(isBot ? const Duration(milliseconds: 300) : Motion.ludoDiceRoll);
    if (!_alive(run)) return false;

    final game = _game!;
    if (!game.mustPass) return true;

    // A turn that evaporates with no explanation looks broken, so the reason is
    // shown before the turn actually changes hands.
    setState(() => _notice = _passNotice(game));
    Haptics.selection();
    await _delay(Motion.slow);
    if (!_alive(run)) return false;

    setState(() => _game = game.passTurn());
    return true;
  }

  /// Walks the piece square by square, THEN applies the move.
  ///
  /// THE ORDER IS DELIBERATE. Applying first and animating afterwards would mean
  /// drawing a board that disagrees with the rules for the length of the
  /// animation — the captured piece already home, the turn already changed — and
  /// every widget would need to know which parts to disbelieve. Instead the game
  /// state changes exactly once, at the end, and until then the only thing
  /// overridden is where one piece is DRAWN.
  ///
  /// Returns false when the screen moved on underneath.
  Future<bool> _animateAndApply(LudoMove move, int run) async {
    final game = _game!;
    final path = LudoGeometry.pathCells(move.seat, move.from, move.to);

    setState(() {
      _phase = LudoPhase.animating;
      _selectedPiece = null;
      _flightPiece = move.pieceId;
      _flightCell = game.board.cellOf(move.pieceId);
    });

    for (final cell in path) {
      setState(() => _flightCell = cell);
      await _delay(Motion.ludoPieceHop);
      if (!_alive(run)) return false;
    }

    final next = game.play(move);
    setState(() {
      _game = next;
      _flightPiece = null;
      _flightCell = null;
      if (move.captures) _notice = L10n.of(context).ludoCaptured;
    });

    if (move.captures || move.finishes) {
      Haptics.confirm();
    } else {
      Haptics.tap();
    }

    // Let a capture register before the next roll starts on top of it. The notice
    // is cleared when the turn settles, so this pause is the whole time it has.
    if (move.captures) {
      await _delay(Motion.medium);
      if (!_alive(run)) return false;
    }
    return true;
  }

  /// Advances the turn loop until the next human player is ready to roll, or the game ends.
  Future<void> _advanceTurn(int run) async {
    while (_alive(run)) {
      final game = _game;
      if (game == null) return;

      if (game.isOver) {
        _finish(game);
        return;
      }
      if (_isHuman(game.turn)) {
        setState(() {
          _phase = LudoPhase.awaitingRoll;
          _notice = null;
        });
        return;
      }

      setState(() => _phase = LudoPhase.botThinking);
      await _delay(Motion.fast);
      if (!_alive(run)) return;

      if (!await _rollFor(run, isBot: true)) return;
      final rolled = _game!;
      if (rolled.dice == null) continue; // the roll was passed

      final move = _bot.choose(rolled, random: _random);
      if (move == null) {
        setState(() => _game = rolled.passTurn());
        continue;
      }
      if (!await _animateAndApply(move, run)) return;
    }
  }

  void _onPieceTap(int pieceId) {
    if (_phase != LudoPhase.awaitingPieceChoice) return;
    final game = _game;
    if (game == null || !_isHuman(game.turn)) return;

    final move = _moveFor(pieceId);
    if (move == null) return;

    if (_selectedPiece == pieceId) {
      _commit(move);
      return;
    }
    setState(() => _selectedPiece = pieceId);
  }

  void _onDestinationTap() {
    final selected = _selectedPiece;
    if (selected == null || _phase != LudoPhase.awaitingPieceChoice) return;
    final move = _moveFor(selected);
    if (move != null) _commit(move);
  }

  Future<void> _commit(LudoMove move) async {
    final run = _run;
    if (!await _animateAndApply(move, run)) return;
    await _advanceTurn(run);
  }

  LudoMove? _moveFor(int pieceId) {
    for (final move in _game?.legalMoves ?? const <LudoMove>[]) {
      if (move.pieceId == pieceId) return move;
    }
    return null;
  }

  void _finish(LudoGame game) {
    setState(() => _phase = LudoPhase.gameOver);
    if (_recorded) return;
    _recorded = true;
    Haptics.confirm();
    // Only record vs-AI scores when exactly 1 human is playing against bots
    if (_activeHumanCount == 1 && _hasAnyBot) {
      final humanSeat = game.seats.firstWhere(_isHuman, orElse: () => LudoSeat.red);
      ref
          .read(gameScoresProvider.notifier)
          .recordLudo(won: game.winner == humanSeat);
    }
  }

  // ---------------------------------------------------------------------------
  // Copy
  // ---------------------------------------------------------------------------

  String _seatLabel(L10n t, LudoSeat seat) => switch (seat) {
        LudoSeat.red => t.ludoSeatRed,
        LudoSeat.green => t.ludoSeatGreen,
        LudoSeat.yellow => t.ludoSeatYellow,
        LudoSeat.blue => t.ludoSeatBlue,
      };

  String _passNotice(LudoGame game) {
    final t = L10n.of(context);
    return switch (game.passReason) {
      LudoPassReason.threeSixes => t.ludoThreeSixes,
      LudoPassReason.noLegalMove => t.ludoNoMove,
      LudoPassReason.none => '',
    };
  }

  /// The line above the board.
  String _statusText(L10n t, LudoGame game) {
    final notice = _notice;
    if (notice != null && notice.isNotEmpty) return notice;

    if (game.isOver || _phase == LudoPhase.gameOver) {
      final winner = game.winner;
      if (winner == null) return '';
      if (!_isMultiplayer) {
        return _isHuman(winner)
            ? t.ludoYouWin
            : t.ludoYouLose(_seatLabel(t, winner));
      } else {
        return '${_seatLabel(t, winner)} wins!';
      }
    }

    final isHuman = _isHuman(game.turn);
    final botLabel = t.ludoBotTurn(_seatLabel(t, game.turn));
    final humanTurnLabel = _isMultiplayer
        ? '${_seatLabel(t, game.turn)} to roll'
        : t.ludoYourTurn;

    return switch (_phase) {
      LudoPhase.setup => '',
      LudoPhase.awaitingRoll => isHuman ? humanTurnLabel : botLabel,
      LudoPhase.rolling => t.ludoRolling,
      LudoPhase.awaitingPieceChoice => t.ludoTapPiece,
      LudoPhase.animating => isHuman ? t.ludoMoving : botLabel,
      LudoPhase.botThinking => botLabel,
      LudoPhase.gameOver => '',
    };
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final game = _game;

    return Scaffold(
      backgroundColor: LudoPalette.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ArcadeBackground(color: LudoPalette.background),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: game == null
                  ? _setup(context, t)
                  : _play(context, t, game),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, L10n t, {bool showNewGame = false}) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: LudoPalette.text,
        ),
        Expanded(
          child: Text(
            t.ludoName,
            style: GamesText.display.copyWith(color: LudoPalette.text),
          ),
        ),
        if (showNewGame)
          ArcadeButton(
            label: t.gamesNewGame,
            color: LudoPalette.marking,
            textColor: LudoPalette.path,
            compact: true,
            onTap: _backToSetup,
          ),
      ],
    );
  }

  Widget _setup(BuildContext context, L10n t) {
    return Column(
      children: [
        _topBar(context, t),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: SingleChildScrollView(
                child: ArcadeCard(
                  color: LudoPalette.path,
                  shadowColor: LudoPalette.pathLine,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.ludoSetupTitle,
                        style: GamesText.display.copyWith(
                          fontSize: 22,
                          color: LudoPalette.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.ludoSetupBody,
                        style: GamesText.body.copyWith(color: LudoPalette.text),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'SEATS',
                        style: GamesText.overline
                            .copyWith(color: LudoPalette.textMuted),
                      ),
                      const SizedBox(height: 10),
                      _seatCountToggle(t),
                      const SizedBox(height: 20),
                      Text(
                        'PLAYERS',
                        style: GamesText.overline
                            .copyWith(color: LudoPalette.textMuted),
                      ),
                      const SizedBox(height: 10),
                      _seatPlayersPicker(t),
                      if (_hasAnyBot) ...[
                        const SizedBox(height: 22),
                        Text(
                          t.ludoDifficulty,
                          style: GamesText.overline
                              .copyWith(color: LudoPalette.textMuted),
                        ),
                        const SizedBox(height: 10),
                        _difficultyToggle(t),
                      ],
                      const SizedBox(height: 26),
                      ArcadeButton(
                        label: t.ludoStart,
                        color: LudoPalette.seatRed,
                        textColor: LudoPalette.path,
                        expand: true,
                        onTap: _startGame,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 2 / 3 / 4 seats segmented choice pill.
  Widget _seatCountToggle(L10n t) {
    return ArcadeSegmented<int>(
      options: const [2, 3, 4],
      labels: const ['2 seats', '3 seats', '4 seats'],
      selected: _seatCount,
      onChanged: (count) {
        setState(() {
          _seatCount = count;
        });
      },
      trackColor: LudoPalette.background,
      activeColor: LudoPalette.marking,
      activeTextColor: LudoPalette.path,
      inactiveTextColor: LudoPalette.textMuted,
    );
  }

  /// Per-seat player toggles (Human vs Bot).
  Widget _seatPlayersPicker(L10n t) {
    final activeSeats = _activeSeatsFor(_seatCount);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final seat in activeSeats)
          _seatPlayerChip(t, seat),
      ],
    );
  }

  Widget _seatPlayerChip(L10n t, LudoSeat seat) {
    final isHuman = _isHuman(seat);
    final colour = ludoSeatColor(seat);

    return GestureDetector(
      onTap: () {
        Haptics.selection();
        setState(() {
          _isSeatHuman[seat] = !isHuman;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isHuman ? LudoPalette.marking : LudoPalette.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: colour,
            width: 1.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: colour,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_seatLabel(t, seat)}: ${isHuman ? 'Human' : 'Bot'}',
              style: GamesText.action.copyWith(
                fontSize: 12.5,
                color: isHuman ? LudoPalette.path : LudoPalette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Casual / Sharp, as the sliding pill for bot difficulty.
  Widget _difficultyToggle(L10n t) {
    return ArcadeToggle(
      leftLabel: t.ludoCasual,
      rightLabel: t.ludoSharp,
      rightSelected: _sharp,
      onChanged: (right) => setState(() => _sharp = right),
      trackColor: LudoPalette.background,
      activeColor: LudoPalette.marking,
      activeTextColor: LudoPalette.path,
      inactiveTextColor: LudoPalette.textMuted,
    );
  }

  Widget _play(BuildContext context, L10n t, LudoGame game) {
    final movable = _phase == LudoPhase.awaitingPieceChoice
        ? {for (final move in game.legalMoves) move.pieceId}
        : const <int>{};

    final selected = _selectedPiece;
    final selectedMove = selected == null ? null : _moveFor(selected);
    final destination = selectedMove == null
        ? null
        : LudoGeometry.cellOf(selectedMove.seat, selectedMove.to);

    return Column(
      children: [
        _topBar(context, t, showNewGame: true),
        const SizedBox(height: 10),
        Text(
          _statusText(t, game),
          textAlign: TextAlign.center,
          style: GamesText.title.copyWith(color: LudoPalette.text),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AspectRatio(
                aspectRatio: 1,
                child: ArcadeCard(
                  color: LudoPalette.path,
                  borderColor: LudoPalette.marking,
                  shadowColor: LudoPalette.pathLine,
                  radius: 14,
                  padding: const EdgeInsets.all(6),
                  child: LudoBoardView(
                    game: game,
                    pieceCells: _pieceCells(game),
                    movablePieces: movable,
                    selectedPiece: selected,
                    destinationCell: destination,
                    onPieceTap: _onPieceTap,
                    onDestinationTap: _onDestinationTap,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (game.isOver)
          ArcadeButton(
            label: t.gamesPlayAgain,
            color: game.winner == null
                ? LudoPalette.marking
                : ludoSeatColor(game.winner!),
            textColor: game.winner == LudoSeat.yellow
                ? LudoPalette.text
                : LudoPalette.path,
            onTap: _startGame,
          )
        else
          _controls(t, game),
      ],
    );
  }

  /// Where each piece is DRAWN.
  Map<int, int> _pieceCells(LudoGame game) {
    final out = <int, int>{};
    for (final seat in game.seats) {
      for (final id in LudoBoard.piecesOf(seat)) {
        out[id] = game.board.cellOf(id);
      }
    }
    final flying = _flightPiece;
    final at = _flightCell;
    if (flying != null && at != null) out[flying] = at;
    return out;
  }

  Widget _controls(L10n t, LudoGame game) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final seat in game.seats) ...[
          _seatChip(game, seat),
          const SizedBox(width: 8),
        ],
        const SizedBox(width: 4),
        LudoDice(
          value: game.dice,
          rolling: _phase == LudoPhase.rolling,
          accent: ludoSeatColor(game.turn),
          onRoll: _phase == LudoPhase.awaitingRoll && _isHuman(game.turn)
              ? _humanRoll
              : null,
        ),
      ],
    );
  }

  /// A seat's progress: its colour, and how many pieces are home.
  ///
  /// The active seat's chip is FILLED with its colour and the others are outlined,
  /// which is a stronger signal than the old opacity step and survives the pale
  /// yellow.
  Widget _seatChip(LudoGame game, LudoSeat seat) {
    final colour = ludoSeatColor(seat);
    final active = game.turn == seat && !game.isOver;
    final textColor = active
        ? (seat == LudoSeat.yellow ? LudoPalette.text : LudoPalette.path)
        : LudoPalette.text;

    return AnimatedContainer(
      duration: Motion.fast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: active ? colour : LudoPalette.path,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? LudoPalette.tokenOutline : LudoPalette.pathLine,
          width: active ? 1.6 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: colour,
              shape: BoxShape.circle,
              border: Border.all(color: LudoPalette.tokenOutline, width: 1),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${game.board.homeCount(seat)}/${LudoBoard.piecesPerSeat}',
            style: GamesText.action.copyWith(
              fontSize: 12,
              color: textColor,
              fontWeight: active ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
