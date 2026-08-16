import 'package:flutter/material.dart';

import '../../models/games/tic_tac_toe_board.dart';
import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';

/// The 3x3 board.
///
/// MARKS ARE PAINTED, NOT TYPED. An `X` and an `O` set as text would inherit the
/// app font and sit slightly off-centre in their cells, at whatever weight the
/// user's font choice happens to be — and Settings lets them pick Lora, which has
/// a very different `O`. Painting them keeps the two marks optically balanced.
///
/// THE COLOURS ARE NO LONGER THE APP'S. This used to draw violet and green marks
/// on a glass panel with hairline rules, which read as a control in a train app.
/// It is now a paper board: white sheet, heavy near-black rules, and one strong
/// colour each for X and O — see `games_theme.dart` for why the games section
/// deliberately left the glass system.
class TicTacToeGrid extends StatelessWidget {
  const TicTacToeGrid({
    super.key,
    required this.board,
    required this.onTap,
    this.enabled = true,
  });

  final TicTacToeBoard board;

  /// Called with the flat cell index. The screen decides whether the move is
  /// legal — this widget only reports the tap.
  final ValueChanged<int> onTap;

  /// False while the AI is thinking or the game is over, so a tap cannot queue a
  /// move the rules have not allowed yet.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final line = board.winningLine;

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        final cell = side / TicTacToeBoard.size;

        return SizedBox(
          width: side,
          height: side,
          child: Stack(
            children: [
              // The grid rules, drawn as four inner lines rather than as cell
              // borders — cell borders double up and read twice as heavy.
              const Positioned.fill(
                child: CustomPaint(
                  painter: _GridPainter(color: TicTacToePalette.rule),
                ),
              ),
              for (var i = 0; i < TicTacToeBoard.cellCount; i++)
                Positioned(
                  left: (i % TicTacToeBoard.size) * cell,
                  top: (i ~/ TicTacToeBoard.size) * cell,
                  width: cell,
                  height: cell,
                  child: _Cell(
                    mark: board.cells[i],
                    size: cell,
                    // A cell in the winning line stays full strength; the rest
                    // fade back so the line reads instantly.
                    dimmed: line != null && !line.contains(i),
                    onTap: enabled && board.cells[i] == Mark.empty
                        ? () {
                            Haptics.tap();
                            onTap(i);
                          }
                        : null,
                  ),
                ),
              if (line != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(line),
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: Motion.medium,
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => CustomPaint(
                        painter: _StrikePainter(
                          line: line,
                          progress: t,
                          // The winner's own colour rather than a house accent, so
                          // the struck line says WHO won without being read.
                          color: board.cells[line.first] == Mark.x
                              ? TicTacToePalette.markX
                              : TicTacToePalette.markO,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.mark,
    required this.size,
    required this.dimmed,
    this.onTap,
  });

  final Mark mark;
  final double size;
  final bool dimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: dimmed ? 0.35 : 1.0,
        duration: Motion.fast,
        child: mark == Mark.empty
            ? const SizedBox.shrink()
            : TweenAnimationBuilder<double>(
                // Keyed on the mark so placing one animates it in, and a New
                // Game (which empties the cell) does not animate anything out.
                key: ValueKey(mark),
                tween: Tween<double>(begin: 0.5, end: 1.0),
                duration: Motion.fast,
                curve: Curves.easeOutBack,
                builder: (context, t, _) => Transform.scale(
                  scale: t,
                  child: CustomPaint(
                    painter: _MarkPainter(
                      mark: mark,
                      color: mark == Mark.x
                          ? TicTacToePalette.markX
                          : TicTacToePalette.markO,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The two vertical and two horizontal rules, inset so they do not touch the
/// board edge — a full-bleed grid reads as a table.
class _GridPainter extends CustomPainter {
  const _GridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      // HEAVY, WHERE THE GLASS VERSION USED A 1.8 HAIRLINE. A classic board is
      // drawn with a pen; a hairline reads as a data table.
      ..strokeWidth = size.width * 0.022
      ..strokeCap = StrokeCap.round;

    final third = size.width / 3;
    final inset = size.width * 0.06;

    for (var i = 1; i < 3; i++) {
      canvas.drawLine(
        Offset(third * i, inset),
        Offset(third * i, size.height - inset),
        paint,
      );
      canvas.drawLine(
        Offset(inset, third * i),
        Offset(size.width - inset, third * i),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => old.color != color;
}

/// An X or an O, centred in its cell.
class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.mark, required this.color});

  final Mark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      // Heavier than the 1.8 grid so the marks sit in front of it.
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;

    final pad = size.width * 0.28;

    if (mark == Mark.x) {
      canvas.drawLine(
        Offset(pad, pad),
        Offset(size.width - pad, size.height - pad),
        paint,
      );
      canvas.drawLine(
        Offset(size.width - pad, pad),
        Offset(pad, size.height - pad),
        paint,
      );
    } else if (mark == Mark.o) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        (size.width - pad * 2) / 2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.mark != mark || old.color != color;
}

/// The stroke through a winning line, drawn from the first cell's centre to the
/// third's and animated in.
class _StrikePainter extends CustomPainter {
  _StrikePainter({
    required this.line,
    required this.progress,
    required this.color,
  });

  final List<int> line;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / TicTacToeBoard.size;
    Offset centreOf(int index) => Offset(
          (index % TicTacToeBoard.size) * cell + cell / 2,
          (index ~/ TicTacToeBoard.size) * cell + cell / 2,
        );

    final start = centreOf(line.first);
    final end = centreOf(line.last);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(start, Offset.lerp(start, end, progress)!, paint);
  }

  @override
  bool shouldRepaint(covariant _StrikePainter old) =>
      old.progress != progress || old.line != line || old.color != color;
}
