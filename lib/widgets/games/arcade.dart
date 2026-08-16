import 'package:flutter/material.dart';

import '../../theme/games_theme.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import '../pressable.dart';

/// The surfaces the games section is built from.
///
/// WHAT THESE REPLACE, AND WHY THEY ARE NOT `GlassSurface`. Every other screen in
/// the app is assembled from translucent blurred panels over a gradient mesh. The
/// games are deliberately not part of that system — see `games_theme.dart` — so
/// they need their own vocabulary of surfaces: flat, opaque, hard-edged.
///
/// A card here casts a SOLID OFFSET BLOCK rather than a soft shadow
/// (`blurRadius: 0`), which is the single detail that does most of the work: it
/// reads as a physical chip or an arcade button, and it is the opposite of glass in
/// one property. There is no [BackdropFilter] anywhere in this file, which also
/// means none of the games pay for one.
///
/// WHAT IS KEPT FROM THE APP. Motion and haptics, exactly as instructed: these use
/// [Pressable] for the press scale and the [Motion] tokens for timing. [Pressable]
/// carries a radiating glow suited to glass, so it is switched off here and the
/// plain brighten-on-hold is kept.

/// A flat, opaque page background.
///
/// FULL BLEED IS LOAD-BEARING, NOT COSMETIC. The games hub is also a dock tab, and
/// the dock host paints the app's mesh behind every tab in the same
/// `Positioned.fill` bounds. If this does not cover those bounds edge to edge, the
/// app's violet mesh shows through around the arcade, which is exactly the seam
/// this widget exists to close.
class ArcadeBackground extends StatelessWidget {
  const ArcadeBackground({
    super.key,
    required this.color,
    this.dotted = false,
    this.dotColor,
  });

  final Color color;

  /// A faint dot grid. Used on the hub's ink to give it some texture without
  /// reintroducing a gradient.
  final bool dotted;

  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    if (!dotted) return ColoredBox(color: color);
    return CustomPaint(
      painter: _DotGridPainter(
        background: color,
        dot: dotColor ?? GamesTheme.line,
      ),
      // A painter with no child has no size of its own; this keeps it filling
      // whatever it was given.
      child: const SizedBox.expand(),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.background, required this.dot});

  final Color background;
  final Color dot;

  /// Spacing chosen so the grid reads as texture at arm's length rather than as a
  /// pattern competing with the cards.
  static const double _step = 26;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()..color = dot;
    for (var y = _step / 2; y < size.height; y += _step) {
      for (var x = _step / 2; x < size.width; x += _step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter old) =>
      old.background != background || old.dot != dot;
}

/// A flat card with a solid offset block beneath it.
class ArcadeCard extends StatelessWidget {
  const ArcadeCard({
    super.key,
    required this.child,
    this.color = GamesTheme.panel,
    this.shadowColor = GamesTheme.cardShadow,
    this.borderColor,
    this.radius = GamesTheme.cardRadius,
    this.padding = const EdgeInsets.all(16),
    this.lift = GamesTheme.cardLift,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final Color shadowColor;
  final Color? borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// How far the solid block sits below the card. Zero for a flush panel.
  final double lift;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1.5),
        boxShadow: lift <= 0
            ? null
            : [
                // blurRadius 0 — a hard block, not a soft shadow. This is the
                // detail that makes the surface read as physical.
                BoxShadow(
                  color: shadowColor,
                  offset: Offset(0, lift),
                  blurRadius: 0,
                ),
              ],
      ),
      child: child,
    );

    if (onTap == null) return surface;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      // The radiating glow belongs to glass. The press scale and the brighten
      // overlay stay, because those are motion.
      enableGlow: false,
      child: surface,
    );
  }
}

/// A chunky action button.
class ArcadeButton extends StatelessWidget {
  const ArcadeButton({
    super.key,
    required this.label,
    required this.color,
    required this.textColor,
    this.shadowColor,
    this.onTap,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final Color color;
  final Color textColor;
  final Color? shadowColor;
  final VoidCallback? onTap;

  /// Fills the available width — used for the primary action on a setup panel.
  final bool expand;

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final button = ArcadeCard(
      color: color,
      shadowColor: shadowColor ?? _darken(color),
      radius: 999,
      lift: 3,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 26,
        vertical: compact ? 9 : 13,
      ),
      // No haptic call here: [Pressable] already ticks on tap-down, and firing a
      // second one turns every button press into a double tap you can feel.
      onTap: onTap,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: GamesText.action.copyWith(color: textColor),
      ),
    );

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }

  /// The offset block under a coloured button is that colour, driven down — so it
  /// reads as the same object's edge rather than as a drop shadow.
  static Color _darken(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0)).toColor();
  }
}

/// A flush panel: a card with no lift, for records and status blocks.
class ArcadePanel extends StatelessWidget {
  const ArcadePanel({
    super.key,
    required this.child,
    this.color = GamesTheme.panel,
    this.borderColor,
    this.radius = GamesTheme.cardRadius,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color color;
  final Color? borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ArcadeCard(
        color: color,
        borderColor: borderColor,
        radius: radius,
        padding: padding,
        lift: 0,
        child: child,
      );
}

/// A two-way selector.
///
/// Shared by Tic-Tac-Toe's "vs AI / 2 Players" and Ludo's difficulty, which are the
/// same control in two palettes. Keeps [Motion.pillSlide] so it moves exactly like
/// the pills elsewhere in the app — the timing is app-wide, only the colours are
/// not.
class ArcadeToggle extends StatelessWidget {
  const ArcadeToggle({
    super.key,
    required this.leftLabel,
    required this.rightLabel,
    required this.rightSelected,
    required this.onChanged,
    required this.trackColor,
    required this.activeColor,
    required this.activeTextColor,
    required this.inactiveTextColor,
  });

  final String leftLabel;
  final String rightLabel;
  final bool rightSelected;
  final ValueChanged<bool> onChanged;

  final Color trackColor;
  final Color activeColor;
  final Color activeTextColor;
  final Color inactiveTextColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: Motion.pillSlide,
              curve: Curves.easeOutCubic,
              alignment:
                  rightSelected ? Alignment.centerRight : Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                // heightFactor IS REQUIRED, and its absence was a real bug carried
                // over from the two toggles this replaced. With only a width
                // factor, the height constraint passed to a childless
                // [DecoratedBox] is loose, so the pill collapsed to zero height
                // and never appeared — leaving white "active" text on a pale
                // track. Rendering the screen is what caught it.
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                _tab(context, leftLabel, !rightSelected, false),
                _tab(context, rightLabel, rightSelected, true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, String label, bool active, bool isRight) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (active) return;
          Haptics.selection();
          onChanged(isRight);
        },
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: Motion.fast,
            // MERGED ONTO THE AMBIENT STYLE, not substituted for it.
            // [AnimatedDefaultTextStyle] replaces the default outright, and
            // [GamesText] carries no family — so setting it directly dropped the
            // font the user chose in Settings and fell back to the platform's.
            // Every other label in the games section inherits that family; these
            // should too.
            style: DefaultTextStyle.of(context).style.merge(
                  GamesText.action.copyWith(
                    fontSize: 13,
                    color: active ? activeTextColor : inactiveTextColor,
                  ),
                ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

/// An N-way segmented selector.
///
/// Generalises [ArcadeToggle] for 3 or more options while keeping the same
/// sliding motion, haptics, and arcade palette tokens.
class ArcadeSegmented<T> extends StatelessWidget {
  const ArcadeSegmented({
    super.key,
    required this.options,
    required this.labels,
    required this.selected,
    required this.onChanged,
    required this.trackColor,
    required this.activeColor,
    required this.activeTextColor,
    required this.inactiveTextColor,
  });

  final List<T> options;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  final Color trackColor;
  final Color activeColor;
  final Color activeTextColor;
  final Color inactiveTextColor;

  @override
  Widget build(BuildContext context) {
    final count = options.length;
    final selectedIndex = options.indexOf(selected).clamp(0, count - 1);
    final widthFactor = 1.0 / count;
    final alignX = count > 1 ? -1.0 + (selectedIndex / (count - 1)) * 2.0 : 0.0;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: Motion.pillSlide,
              curve: Curves.easeOutCubic,
              alignment: Alignment(alignX, 0.0),
              child: FractionallySizedBox(
                widthFactor: widthFactor,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < count; i++)
                  _tab(context, labels[i], options[i] == selected, options[i]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, String label, bool active, T value) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (active) return;
          Haptics.selection();
          onChanged(value);
        },
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: Motion.fast,
            style: DefaultTextStyle.of(context).style.merge(
                  GamesText.action.copyWith(
                    fontSize: 13,
                    color: active ? activeTextColor : inactiveTextColor,
                  ),
                ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

