import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/glass_quality.dart';
import '../theme/glass_theme.dart';

/// Full-screen animated "aurora": a base gradient plus four heavily-blurred,
/// slowly drifting colour orbs (indigo, violet, teal, rose). Glass needs
/// colour behind it to refract, so this sits globally behind every route
/// (injected via `MaterialApp.builder`).
///
/// LIGHT ONLY. The orbs are a light-theme effect. `GlassTheme.dark` defines its
/// mesh as pure `#000000` at all three stops — "signature pure black" — and the
/// orbs were painting over exactly that: anchored to the corners, but at
/// 0.8–0.95 of the viewport and spread by a 70-sigma blur, their tails
/// overlapped in the middle of the screen and summed into a violet haze in the
/// empty area below the search field. Dimming them does not fix it, because the
/// haze is the sum of four overlapping tails rather than any one orb being too
/// strong. So dark mode renders the flat black mesh and nothing else.
///
/// PERFORMANCE — READ BEFORE CHANGING. Because this is mounted behind every
/// route and its orbs move on every tick, the full-screen
/// `ImageFilter.blur(70, 70)` is recomputed **every frame, on every screen, for
/// as long as the app is open**. That makes it the app's single largest GPU cost
/// and the one that is present from launch regardless of what the user is doing —
/// which is exactly the shape of "idle jank, scroll-independent" on a mid-range
/// device.
///
/// So it is gated on [GlassQuality]. When frame timings say the device cannot
/// keep up, the animation stops and the orbs render as plain static
/// `RadialGradient`s with no filter at all. A radial gradient is already soft, so
/// the aurora still reads as an aurora — it simply stops paying for a per-frame
/// blur pass to achieve softness it mostly had anyway.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    GlassQuality.instance.ensureMonitoring();

    final g = context.glass;

    // Dark mode: the flat black mesh, nothing over it. Also stop the ticker —
    // it exists only to drift the orbs, and on dark there are none to drift, so
    // this drops both the vsync tick and the per-frame full-screen blur pass
    // described above for anyone on the dark theme.
    if (g.isDark) {
      if (_c.isAnimating) _c.stop();
      return Stack(
        children: [
          Positioned.fill(child: _base(g)),
          widget.child,
        ],
      );
    }

    return ValueListenableBuilder<bool>(
      valueListenable: GlassQuality.instance.blurEnabled,
      builder: (context, blurAllowed, _) {
        // Stop burning a vsync tick per frame the moment the effect it drives is
        // no longer being drawn.
        if (blurAllowed) {
          if (!_c.isAnimating) _c.repeat();
        } else if (_c.isAnimating) {
          _c.stop();
        }

        // The aurora is atmosphere, not content. Derive its strength from the
        // theme token so the utility surfaces stay visually quieter than the
        // original decorative treatment.
        final double oHi = (g.blobOpacity * 0.36).clamp(0.0, 1.0);
        final double oLo = (g.blobOpacity * 0.24).clamp(0.0, 1.0);

        return Stack(
          children: [
            // Base gradient — the app's actual backdrop.
            Positioned.fill(child: _base(g)),
            Positioned.fill(
              child: IgnorePointer(
                child: ClipRect(
                  child: RepaintBoundary(
                    child: blurAllowed
                        ? _animatedOrbs(g, oHi, oLo)
                        : _staticOrbs(g, oHi, oLo),
                  ),
                ),
              ),
            ),
            widget.child,
          ],
        );
      },
    );
  }

  /// The app's actual backdrop. On dark this is pure black at all three stops,
  /// so it reads as a flat fill rather than a gradient.
  Widget _base(GlassTheme g) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: g.mesh,
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
    );
  }

  /// Full-quality path: drifting orbs behind one shared blur layer.
  Widget _animatedOrbs(GlassTheme g, double oHi, double oLo) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final double t = _c.value * 2 * math.pi;
        return ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: GlassBlur.auroraSigma,
            sigmaY: GlassBlur.auroraSigma,
          ),
          child: Stack(children: _orbs(g, oHi, oLo, t: t)),
        );
      },
    );
  }

  /// Degraded path: the same four orbs, parked at their base positions, with no
  /// blur filter and no animation.
  ///
  /// Costs one gradient fill per orb on paint and nothing thereafter. The orbs
  /// are `RadialGradient`s that already fade to fully transparent, so dropping
  /// the blur softens the look less than it sounds — it mainly removes the
  /// bleed between neighbouring orbs.
  Widget _staticOrbs(GlassTheme g, double oHi, double oLo) {
    return Stack(children: _orbs(g, oHi, oLo, t: 0));
  }

  /// The four orbs. [t] is the drift phase; 0 parks them at their base points.
  List<Widget> _orbs(
    GlassTheme g,
    double oHi,
    double oLo, {
    required double t,
  }) {
    return [
      _orb(
        color: GlassTheme.accentIndigo,
        opacity: oHi,
        base: const Alignment(-0.9, -0.95),
        t: t,
        phase: 0.0,
        size: 0.95,
      ),
      _orb(
        color: g.blobViolet,
        opacity: oHi,
        base: const Alignment(0.95, -0.6),
        t: t,
        phase: 1.7,
        size: 0.85,
      ),
      _orb(
        color: const Color(0xFF2DD4BF), // teal
        opacity: oLo,
        base: const Alignment(-0.7, 0.9),
        t: t,
        phase: 3.1,
        size: 0.9,
      ),
      _orb(
        color: g.blobPink, // rose
        opacity: oLo,
        base: const Alignment(0.85, 0.95),
        t: t,
        phase: 4.6,
        size: 0.8,
      ),
    ];
  }

  Widget _orb({
    required Color color,
    required double opacity,
    required Alignment base,
    required double t,
    required double phase,
    required double size,
  }) {
    final double dx = math.sin(t + phase) * 0.28;
    final double dy = math.cos(t + phase * 0.7) * 0.24;
    return Align(
      alignment: Alignment(
        (base.x + dx).clamp(-1.5, 1.5),
        (base.y + dy).clamp(-1.5, 1.5),
      ),
      child: FractionallySizedBox(
        widthFactor: size,
        heightFactor: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: opacity),
                color.withValues(alpha: opacity * 0.5),
                color.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}
