import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../pressable.dart';

/// The die: a painted face, a tumble on the way to it, and a tap to roll.
///
/// PIPS ARE PAINTED, NOT TYPED, for the reason `tic_tac_toe_grid.dart` sets out
/// about its X and O: a numeral would inherit whichever font the user picked in
/// Settings (Lora is on the list) and sit off-centre at a weight nobody chose. Six
/// dots in the conventional arrangement also read faster than a digit, which
/// matters when the number decides what the player may do next.
///
/// THE VALUE IS ALREADY DECIDED WHEN THE TUMBLE STARTS. The screen rolls, then
/// shows it; this widget spins through arbitrary faces for [Motion.ludoDiceRoll]
/// and lands on the real one. Animating a decision that has been made is the honest
/// way round — deciding at the end of an animation invites the value to change if
/// the widget rebuilds mid-flight.
///
/// It is a WHITE DIE WITH DARK PIPS rather than the glass pill it used to be: this
/// is the object everyone already knows, and the games section is no longer part of
/// the app's glass system.
class LudoDice extends StatefulWidget {
  const LudoDice({
    super.key,
    required this.value,
    required this.rolling,
    this.onRoll,
    this.accent,
    this.size = 62,
  });

  /// The face to show, or null before the first roll of a turn.
  final int? value;

  /// True while the tumble should run.
  final bool rolling;

  /// Null when it is not this player's moment to roll — the button then reads as
  /// disabled rather than doing nothing.
  final VoidCallback? onRoll;

  final Color? accent;

  final double size;

  @override
  State<LudoDice> createState() => _LudoDiceState();
}

class _LudoDiceState extends State<LudoDice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.ludoDiceRoll,
  );

  /// The face being shown mid-tumble. Only used while [LudoDice.rolling].
  int _shown = 1;

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _shown = widget.value ?? 1;
    _controller.addListener(_onTick);
    if (widget.rolling) _controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(LudoDice old) {
    super.didUpdateWidget(old);
    if (widget.rolling && !old.rolling) {
      _controller.forward(from: 0);
    } else if (!widget.rolling && old.rolling) {
      _controller.stop();
      setState(() => _shown = widget.value ?? _shown);
    } else if (!widget.rolling && widget.value != old.value) {
      setState(() => _shown = widget.value ?? _shown);
    }
  }

  void _onTick() {
    if (!widget.rolling) return;
    // Six changes over the roll: fast enough to read as tumbling, slow enough
    // that each face registers.
    final step = (_controller.value * 6).floor();
    final face = 1 + ((step + _random.nextInt(2)) % 6);
    if (face != _shown) setState(() => _shown = face);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent ?? LudoPalette.marking;
    final face = widget.rolling ? _shown : widget.value;
    final enabled = widget.onRoll != null;

    final die = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // A short tilt and a lift, settling with the spring curve the rest of the
        // app uses for arrivals.
        final t = widget.rolling ? _controller.value : 1.0;
        final wobble = widget.rolling ? sin(t * pi * 3) * 0.16 : 0.0;
        final lift = widget.rolling ? sin(t * pi) * 0.08 : 0.0;
        return Transform.rotate(
          angle: wobble,
          child: Transform.scale(scale: 1 + lift, child: child),
        );
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: LudoPalette.diceFace,
          borderRadius: BorderRadius.circular(widget.size * 0.22),
          border: Border.all(color: LudoPalette.diceEdge, width: 1.5),
          boxShadow: [
            // A hard block, matching the arcade cards — a die is an object.
            BoxShadow(
              color: LudoPalette.diceEdge,
              offset: const Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: CustomPaint(
          painter: _DiePainter(
            value: face,
            // The active seat's colour tints the pips, so the die says whose roll
            // it is without a label.
            pip: enabled ? LudoPalette.dicePip : accent,
            muted: LudoPalette.textMuted,
          ),
        ),
      ),
    );

    if (!enabled) return Opacity(opacity: 0.65, child: die);

    return Pressable(
      // Pressable's own tick is suppressed so the roll keeps the weightier
      // `confirm` it had before this restyle — haptics are unchanged by design.
      haptics: false,
      onTap: () {
        Haptics.confirm();
        widget.onRoll!();
      },
      glowColor: accent,
      enableGlow: false,
      borderRadius: BorderRadius.circular(widget.size * 0.22),
      child: die,
    );
  }
}

class _DiePainter extends CustomPainter {
  _DiePainter({required this.value, required this.pip, required this.muted});

  /// Null draws an empty die — before the first roll of a turn, when there is no
  /// face to report.
  final int? value;
  final Color pip;
  final Color muted;

  /// Pip layout in thirds of the face, the conventional arrangement.
  static const Map<int, List<(double, double)>> _layout = {
    1: [(0.5, 0.5)],
    2: [(0.28, 0.28), (0.72, 0.72)],
    3: [(0.26, 0.26), (0.5, 0.5), (0.74, 0.74)],
    4: [(0.28, 0.28), (0.72, 0.28), (0.28, 0.72), (0.72, 0.72)],
    5: [(0.27, 0.27), (0.73, 0.27), (0.5, 0.5), (0.27, 0.73), (0.73, 0.73)],
    6: [
      (0.28, 0.24),
      (0.72, 0.24),
      (0.28, 0.5),
      (0.72, 0.5),
      (0.28, 0.76),
      (0.72, 0.76),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final face = value;
    if (face == null) {
      // An empty die still has to look like a die, or the control reads as broken.
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        size.width * 0.06,
        Paint()..color = muted.withValues(alpha: 0.45),
      );
      return;
    }

    final radius = size.width * 0.085;
    final paint = Paint()..color = pip;
    for (final (x, y) in _layout[face] ?? const <(double, double)>[]) {
      canvas.drawCircle(Offset(size.width * x, size.height * y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DiePainter old) =>
      old.value != value || old.pip != pip || old.muted != muted;
}
