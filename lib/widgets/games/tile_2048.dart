import 'package:flutter/material.dart';

import '../../theme/games_theme.dart';
import '../../theme/motion.dart';

/// One 2048 tile.
///
/// TILE COLOUR IS THE ORIGINAL GAME'S, AND THAT REVERSES WHAT THIS FILE USED TO
/// SAY. The previous note argued the opposite and it is worth keeping rather than
/// deleting, because it was right at the time:
///
///   > TILE COLOUR IS DERIVED FROM THE APP'S ACCENT RAMP, not from the original
///   > game's beige-and-orange palette. 2048's own colours would be the one warm
///   > thing in a violet/indigo glass app and would read as a third-party widget
///   > dropped into the screen.
///
/// That reasoning holds only while the games are meant to belong to the app's
/// visual system. They are now deliberately not: the Games section has its own
/// identity and each game wears its own classic palette (see `games_theme.dart`).
/// Under that direction the same argument inverts — a violet 2048 is the thing that
/// reads as a widget in a train app, and the warm ramp is what makes it 2048. So
/// the fills are Gabriele Cirulli's originals, exactly.
///
/// THE ONE THING NOT TAKEN FROM THE ORIGINAL IS THE NUMERALS. It prints white from
/// the 8 upward, which measures about 1.8:1 against `#f2b179` — unreadable, and not
/// something to copy for authenticity's sake. [Game2048Palette.tileInk] is used
/// across the whole ramp instead and never drops below 3.5:1.
class Tile2048 extends StatelessWidget {
  const Tile2048({
    super.key,
    required this.value,
    required this.size,
  });

  /// Tile value. `0` renders the empty well rather than a tile.
  final int value;

  /// Edge length in logical pixels, computed by the board from its own width so
  /// the grid stays square on every screen.
  final double size;

  /// Numerals shrink as they get longer so a 4-digit tile still fits its square.
  static double fontSizeFor(int value, double tileSize) {
    final digits = value.toString().length;
    final base = tileSize * 0.42;
    return switch (digits) {
      1 || 2 => base,
      3 => base * 0.82,
      _ => base * 0.66,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (value == 0) {
      return SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Game2048Palette.emptyCell,
            borderRadius: BorderRadius.circular(size * 0.14),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Game2048Palette.tileFill(value),
          // Flatter than the glass version's 0.18: the original's tiles are barely
          // rounded, and no border or glow — a tile is a flat chip on a flat board.
          borderRadius: BorderRadius.circular(size * 0.14),
        ),
        child: Center(
          child: Text(
            '$value',
            maxLines: 1,
            style: GamesText.numeral.copyWith(
              // The size has to track the tile so a 1024 fits; weight and tracking
              // come from the token.
              fontSize: fontSizeFor(value, size),
              color: Game2048Palette.inkFor(value),
            ),
          ),
        ),
      ),
    );
  }
}

/// The merge pop, as its own widget so the scale animation has somewhere to live.
///
/// A tile that was just formed by a merge briefly overshoots. Implemented with a
/// one-shot [TweenAnimationBuilder] keyed on the merge, rather than a controller
/// per tile: sixteen controllers on a 4x4 board is a lot of machinery for a
/// 120ms scale.
class MergePop extends StatelessWidget {
  const MergePop({
    super.key,
    required this.child,
    required this.trigger,
  });

  final Widget child;

  /// Changes whenever this cell was merged into. Any new value restarts the pop.
  final Object trigger;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween<double>(begin: 0.80, end: 1.0),
      duration: Motion.instant,
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        child: child,
      ),
      child: child,
    );
  }
}
