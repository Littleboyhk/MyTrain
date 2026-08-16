import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/game_scores_store.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/games_theme.dart';
import '../../utils/haptics.dart';
import '../../widgets/games/arcade.dart';
import 'chess_screen.dart';
import 'game_2048_screen.dart';
import 'ludo_screen.dart';
import 'tic_tac_toe_screen.dart';

/// The Games tab: games, and the records behind them.
///
/// WHY THIS FEATURE IS OFFLINE-ONLY BY CONSTRUCTION. It exists for the dead zones
/// — long stretches where the app's own tracking has nothing to show because
/// there is no signal to fetch it with. A game that needed the network would be
/// unavailable exactly when it is wanted, so nothing under `screens/games/`
/// imports a service, a repository or Supabase. The only I/O in the feature is
/// one `shared_preferences` string (see [gameScoresProvider]).
///
/// AND WHY IT DOES NOT LOOK LIKE THE REST OF THE APP. No `GlassSurface`, no mesh,
/// no violet accents — this is an arcade, and the cards wear their own games'
/// colours. The full argument is in `games_theme.dart`; the surfaces are in
/// `widgets/games/arcade.dart`.
///
/// [embedded] follows the convention of [PnrStatusScreen] and [SettingsScreen]:
/// true when the dock hosts this as a tab (no back button, bottom padding for the
/// dock), false when pushed as a route.
///
/// THE BACKGROUND IS PAINTED IN BOTH CASES, which is a change from the other
/// embedded screens and the fix for a real seam. Those screens are translucent, so
/// they let the dock host's mesh show through on purpose. This one must cover it:
/// the dock host paints `MeshBackground` in the same `Positioned.fill` bounds as
/// the tab body, so an arcade that skipped its own background would sit the cards
/// on the app's violet mesh.
class GamesHubScreen extends ConsumerWidget {
  const GamesHubScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = L10n.of(context);
    final scores = ref.watch(gameScoresProvider);

    return Scaffold(
      backgroundColor: GamesTheme.ink,
      body: Stack(
        children: [
          const Positioned.fill(
            child: ArcadeBackground(color: GamesTheme.ink, dotted: true),
          ),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(18, 8, 18, embedded ? 120 : 32),
              children: [
                _header(context, t),
                const SizedBox(height: 24),
                Text(
                  t.gamesSectionPlay,
                  style: GamesText.overline
                      .copyWith(color: GamesTheme.textMutedOnInk),
                ),
                const SizedBox(height: 12),
                _GameCard(
                  title: t.game2048Name,
                  tagline: t.game2048Tagline,
                  trailingLabel: t.gamesBestScore,
                  trailingValue: '${scores.best2048}',
                  // Each card IS its game: the 2048 card is the 2048 tile gold, so
                  // the palette is recognisable before the title is read.
                  color: Game2048Palette.tiles[2048]!,
                  ink: Game2048Palette.tileInk,
                  icon: const _Tile2048Glyph(),
                  onTap: () => _open(context, const Game2048Screen()),
                ),
                const SizedBox(height: 14),
                _GameCard(
                  title: t.ticTacToeName,
                  tagline: t.ticTacToeTagline,
                  trailingLabel: t.ticTacToeRecordWins,
                  trailingValue: '${scores.ticTacToeWins}',
                  color: TicTacToePalette.board,
                  ink: TicTacToePalette.text,
                  icon: const _GridGlyph(),
                  onTap: () => _open(context, const TicTacToeScreen()),
                ),
                const SizedBox(height: 14),
                _GameCard(
                  title: t.ludoName,
                  tagline: t.ludoTagline,
                  trailingLabel: t.ludoRecordWins,
                  trailingValue: '${scores.ludoWins}',
                  color: LudoPalette.path,
                  ink: LudoPalette.text,
                  icon: const _LudoGlyph(),
                  onTap: () => _open(context, const LudoScreen()),
                ),
                const SizedBox(height: 14),
                _GameCard(
                  title: t.chessName,
                  tagline: t.chessTagline,
                  trailingLabel: t.chessRecordWins,
                  trailingValue: '${scores.chessWins}',
                  color: ChessPalette.boardDark,
                  ink: ChessPalette.text,
                  icon: const _ChessGlyph(),
                  onTap: () => _open(context, const ChessScreen()),
                ),
                const SizedBox(height: 28),
                Text(
                  t.gamesSectionRecords,
                  style: GamesText.overline
                      .copyWith(color: GamesTheme.textMutedOnInk),
                ),
                const SizedBox(height: 12),
                _RecordsCard(scores: scores),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Haptics.selection();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  Widget _header(BuildContext context, L10n t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (!embedded) ...[
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                color: GamesTheme.textOnInk,
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                t.gamesTitle,
                style: GamesText.display.copyWith(color: GamesTheme.textOnInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          t.gamesSubtitle,
          style: GamesText.body.copyWith(color: GamesTheme.textMutedOnInk),
        ),
      ],
    );
  }
}

/// One game entry: glyph, name, tagline, and the single number worth surfacing.
///
/// THE CARD WEARS THE GAME, which is the whole idea. [color] is a colour lifted
/// straight out of that game's board and [ink] is the text colour that clears
/// contrast on it — 2048's gold with dark brown, Tic-Tac-Toe's paper with near
/// black, Ludo's cream. Three flat blocks of unmistakable colour, rather than three
/// identical glass panels distinguished by a small accent.
class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.tagline,
    required this.trailingLabel,
    required this.trailingValue,
    required this.color,
    required this.ink,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String tagline;
  final String trailingLabel;
  final String trailingValue;

  /// The game's own surface colour.
  final Color color;

  /// Text and glyph colour that passes contrast on [color].
  final Color ink;

  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ArcadeCard(
      color: color,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                // A window cut into the card rather than a tinted chip: the glyph
                // sits on the card's own colour, held by an ink rule.
                color: ink.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ink.withValues(alpha: 0.35), width: 1.5),
              ),
              child: Center(child: icon),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: GamesText.title.copyWith(color: ink)),
                const SizedBox(height: 3),
                Text(
                  tagline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GamesText.body.copyWith(
                    // Not a separate muted token: the same ink held back, so the
                    // pairing cannot drift out of contrast on a coloured card.
                    color: ink.withValues(alpha: 0.72),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                trailingLabel,
                style: GamesText.overline.copyWith(
                  fontSize: 9.5,
                  color: ink.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                trailingValue,
                style: GamesText.numeral.copyWith(fontSize: 22, color: ink),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Every game's record, and the reset control.
class _RecordsCard extends ConsumerWidget {
  const _RecordsCard({required this.scores});

  final GameScores scores;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = L10n.of(context);

    return ArcadePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Each row is tinted by the game it belongs to, so three records in
              // one panel stay readable as three games.
              _stat(t.gamesBestScore, '${scores.best2048}',
                  Game2048Palette.tiles[2048]!),
              _divider(),
              _stat(
                t.gamesHighestTile,
                scores.highestTile2048 == 0 ? '—' : '${scores.highestTile2048}',
                Game2048Palette.tiles[2048]!,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: GamesTheme.line, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat(t.ticTacToeRecordWins, '${scores.ticTacToeWins}',
                  TicTacToePalette.markO),
              _divider(),
              _stat(t.ticTacToeRecordDraws, '${scores.ticTacToeDraws}',
                  GamesTheme.textOnInk),
              _divider(),
              _stat(t.ticTacToeRecordLosses, '${scores.ticTacToeLosses}',
                  TicTacToePalette.markX),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: GamesTheme.line, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              // Wins over games PLAYED rather than a win/loss/draw triple: Ludo
              // cannot be drawn, so the pair says everything a third column would.
              _stat(t.ludoRecordWins, '${scores.ludoWins}',
                  LudoPalette.seatYellow),
              _divider(),
              _stat(t.ludoRecordPlayed, '${scores.ludoGamesPlayed}',
                  LudoPalette.seatYellow),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: GamesTheme.line, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat(t.chessRecordWins, '${scores.chessWins}',
                  ChessPalette.squareSelected),
              _divider(),
              _stat(t.chessRecordDraws, '${scores.chessDraws}',
                  GamesTheme.textOnInk),
              _divider(),
              _stat(t.ticTacToeRecordLosses, '${scores.chessLosses}',
                  ChessPalette.boardDark),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            (scores.ticTacToePlayed == 0 && scores.chessPlayed == 0)
                ? t.gamesNoRecordsYet
                : t.ticTacToeAiNote,
            style: GamesText.body.copyWith(
              color: GamesTheme.textMutedOnInk,
              fontSize: 11.5,
            ),
          ),
          if (scores.best2048 > 0 ||
              scores.ticTacToePlayed > 0 ||
              scores.ludoGamesPlayed > 0 ||
              scores.chessPlayed > 0) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _confirmReset(context, ref, t),
                child: Text(
                  t.gamesResetRecords,
                  style: GamesText.action.copyWith(
                    color: GamesTheme.danger,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _divider() => const SizedBox(
        width: 1,
        height: 26,
        child: ColoredBox(color: GamesTheme.line),
      );

  Widget _stat(String label, String value, Color accent) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GamesText.numeral.copyWith(fontSize: 21, color: accent),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GamesText.overline.copyWith(
              fontSize: 9,
              color: GamesTheme.textMutedOnInk,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref, L10n t) async {
    Haptics.tap();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        // The dialog belongs to the arcade too, not to the glass system it would
        // otherwise inherit from the app's theme.
        backgroundColor: GamesTheme.panelRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GamesTheme.cardRadius),
        ),
        title: Text(
          t.gamesResetConfirmTitle,
          style: GamesText.title.copyWith(color: GamesTheme.textOnInk),
        ),
        content: Text(
          t.gamesResetConfirmBody,
          style: GamesText.body.copyWith(color: GamesTheme.textMutedOnInk),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              t.gamesCancel,
              style: GamesText.action.copyWith(color: GamesTheme.textMutedOnInk),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              t.gamesResetConfirmAction,
              style: GamesText.action.copyWith(color: GamesTheme.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      Haptics.confirm();
      ref.read(gameScoresProvider.notifier).reset();
    }
  }
}

/// A pair of stacked tiles, for the 2048 card.
class _Tile2048Glyph extends StatelessWidget {
  const _Tile2048Glyph();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(
          painter: _TilesPainter(color: Game2048Palette.tileInk),
        ),
      );
}

/// A 3x3 grid, for the Tic-Tac-Toe card.
class _GridGlyph extends StatelessWidget {
  const _GridGlyph();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(painter: _NoughtsPainter(color: TicTacToePalette.rule)),
      );
}

/// Four quadrants and a centre, for the Ludo card — the board reduced to the one
/// shape that is unmistakably it.
class _LudoGlyph extends StatelessWidget {
  const _LudoGlyph();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(painter: _LudoPainter()),
      );
}

/// A mini chess knight/crown glyph for the Chess card.
class _ChessGlyph extends StatelessWidget {
  const _ChessGlyph();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(painter: _ChessKnightPainter()),
      );
}

class _ChessKnightPainter extends CustomPainter {
  const _ChessKnightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = ChessPalette.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = ChessPalette.pieceWhite
      ..style = PaintingStyle.fill;

    // Base
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.82, w * 0.64, h * 0.12),
        const Radius.circular(2),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.82, w * 0.64, h * 0.12),
        const Radius.circular(2),
      ),
      stroke,
    );

    // Knight head path
    final path = Path()
      ..moveTo(w * 0.26, h * 0.82)
      ..cubicTo(w * 0.26, h * 0.62, w * 0.22, h * 0.44, w * 0.32, h * 0.26)
      ..lineTo(w * 0.44, h * 0.12)
      ..lineTo(w * 0.50, h * 0.20)
      ..cubicTo(w * 0.62, h * 0.22, w * 0.74, h * 0.30, w * 0.80, h * 0.42)
      ..lineTo(w * 0.68, h * 0.50)
      ..cubicTo(w * 0.58, h * 0.46, w * 0.52, h * 0.48, w * 0.48, h * 0.56)
      ..cubicTo(w * 0.50, h * 0.68, w * 0.66, h * 0.74, w * 0.74, h * 0.82)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    canvas.drawCircle(Offset(w * 0.46, h * 0.34), w * 0.05, Paint()..color = ChessPalette.text);
  }

  @override
  bool shouldRepaint(covariant _ChessKnightPainter old) => false;
}


class _TilesPainter extends CustomPainter {
  _TilesPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1.5, 1.5, size.width * 0.52, size.height * 0.52),
        const Radius.circular(3),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.40, size.height * 0.40,
            size.width * 0.58, size.height * 0.58),
        const Radius.circular(3),
      ),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _TilesPainter old) => old.color != color;
}

/// The board as a glyph: the four seats' corners and a centre diamond.
///
/// Four real colours rather than one accent, because that is what makes a 22dp
/// square read as Ludo and not as a window frame.
class _LudoPainter extends CustomPainter {
  const _LudoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final block = size.width * 0.38;
    final gap = size.width - block;

    // Clockwise from top-left, matching LudoSeat order.
    const corners = [
      (0.0, 0.0, LudoPalette.seatRed),
      (1.0, 0.0, LudoPalette.seatGreen),
      (1.0, 1.0, LudoPalette.seatYellow),
      (0.0, 1.0, LudoPalette.seatBlue),
    ];
    for (final (fx, fy, colour) in corners) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(fx * gap, fy * gap, block, block),
          const Radius.circular(2.5),
        ),
        Paint()..color = colour,
      );
    }

    // The centre, rotated 45° — the home triangles.
    final centre = Offset(size.width / 2, size.height / 2);
    final arm = size.width * 0.17;
    canvas.drawPath(
      Path()
        ..moveTo(centre.dx, centre.dy - arm)
        ..lineTo(centre.dx + arm, centre.dy)
        ..lineTo(centre.dx, centre.dy + arm)
        ..lineTo(centre.dx - arm, centre.dy)
        ..close(),
      Paint()
        ..color = LudoPalette.marking
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LudoPainter old) => false;
}

class _NoughtsPainter extends CustomPainter {
  _NoughtsPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final third = size.width / 3;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(third * i, 2), Offset(third * i, size.height - 2), paint);
      canvas.drawLine(Offset(2, third * i), Offset(size.width - 2, third * i), paint);
    }
    // One X and one O so the glyph reads as the game, not as a table.
    canvas.drawLine(const Offset(3.2, 3.2), Offset(third - 1.2, third - 1.2), paint);
    canvas.drawLine(Offset(third - 1.2, 3.2), Offset(3.2, third - 1.2), paint);
    canvas.drawCircle(
      Offset(size.width - third / 2, size.height - third / 2),
      third / 2 - 1.6,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _NoughtsPainter old) => old.color != color;
}
