import 'package:flutter/material.dart';

import '../models/coach_position.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import 'coach_report_chips.dart';

/// Maximum text scaling factor inside the coach grid.
///
/// The grid is a fixed-geometry diagram: a car body's height is derived from its
/// column width, and the number/label slots above and below it are fixed so rows
/// cannot ratchet. Its labels are 2-4 character codes, so unbounded scaling has
/// nowhere to go. Applies ONLY to the tiles — every other label on the screen,
/// including the coach detail below the grid and the Semantics a screen reader
/// reads, scales without a ceiling.
const double kStripMaxTextScale = 1.5;

// ===========================================================================
// Coach classification palette
// ===========================================================================

/// Pastel classification palette for coach bodies.
///
/// SUPERSEDES A SATURATED PALETTE. These were previously mid-tone fills
/// (`#FACC15` sleeper, `#60A5FA` AC 3-tier, `#2DD4BF` AC 2-tier) chosen so that
/// adjacent coach types stayed tellable apart at a 62px tile carrying a white
/// label *inside* the body. That constraint is gone: the redesign moves the code
/// label OUT of the car and under it, so the fill no longer has to carry legible
/// text and can be as pale as the reference design asks for.
///
/// That also retires a recorded contrast defect. The old fills carried a 12.5px
/// bold white label — below the size WCAG counts as large text, so wanting 4.5:1
/// — and the amber sat at roughly 1.6:1 with the mid violets around 3:1. With the
/// label on the card background instead of the body, nothing is measured against
/// these fills at all.
///
/// STILL CHOSEN FOR ADJACENCY. What matters is the boundary between types that
/// actually end up next to each other. From the four verified rakes those are:
/// utility-general, general-sleeper, general-AC2, sleeper-pantry, pantry-AC3,
/// AC2-AC3, AC3-economy, economy-sleeper, AC1-AC2. Every one of those pairs is
/// separated by hue, not merely by lightness — which is why AC First gets its own
/// lavender rather than another shade of the AC aqua.
class CoachPalette {
  CoachPalette._();

  /// SLRD / SLR — luggage-and-brake vans that also carry seating. Light grey.
  static const Color slrd = Color(0xFFE8E9EC);

  /// GEN / GS / UR / D (general, unreserved) — light pink.
  static const Color general = Color(0xFFFADCE0);

  /// Sleeper (S1-S8) — tan / khaki.
  static const Color sleeper = Color(0xFFE8DBB0);

  /// AC 3-Tier (B1, B2...) — light blue.
  static const Color ac3 = Color(0xFFBFE3F5);

  /// AC 3-Tier Economy (M1, M2...) — teal / mint.
  static const Color ac3Eco = Color(0xFFB8E8E0);

  /// AC 2-Tier (A1, A2...) — cyan / aqua.
  ///
  /// Deliberately close to [ac3Eco] rather than identical: the two are the same
  /// family to a passenger, and 16332 runs `...B1-B2-M1-M2-M3...` with no A
  /// coach adjacent, so the pair never has to be told apart at a boundary.
  static const Color ac2 = Color(0xFFB4E4E8);

  /// Pantry car and pure brake/parcel vans (PC, LPR, HCP) — deeper rose.
  static const Color pantry = Color(0xFFE8A3A8);

  /// AC First Class (H1, HA) — pale lavender.
  ///
  /// NOT IN THE REFERENCE SPEC, which stops at "AC 2-Tier / First AC -> cyan".
  /// Given its own hue because 12627 and 16525 both run `...B5-H1-A1-A2...`, so
  /// first AC sits directly against AC 2-tier and sharing the aqua would erase
  /// the most expensive boundary on the rake.
  static const Color ac1 = Color(0xFFDCD6F5);

  /// AC Executive (AE, EC, E) — the same violet as [ac1], carried darker.
  ///
  /// NOT IN THE REFERENCE SPEC. Deliberately the SAME HUE as [ac1] and separated
  /// by lightness instead: these are the two premium classes and reading as a
  /// tonal pair is right. Separated by lightness rather than hue because the
  /// hue wheel around them is already spoken for — 200-185-170 is the spec's AC
  /// band, 216 the neutrals, 352 general and pantry.
  ///
  /// IT WAS 0xFFCBC2F0, which was 0.1 DEGREES OF HUE and 0.05 lightness from
  /// [ac1] — indistinguishable, and 12951 runs `PC-H1-AE1-A1`, so the two sat
  /// side by side on a real rake. Now 0.10 of lightness apart.
  static const Color acExec = Color(0xFFB9AEE8);

  /// EOG (power car) — a step darker than [slrd].
  ///
  /// NOT IN THE REFERENCE SPEC. It sits in the same neutral band as [slrd] and
  /// [unknown], which is correct — none of the three is a passenger class — so
  /// the three are spaced by LIGHTNESS: 0.92 / 0.82 / 0.72. It was 0xFFD6DAE1,
  /// only 0.06 lighter than SLRD and 0.03 from the unknown grey, which put all
  /// three within a shade of each other.
  static const Color eog = Color(0xFFC9CFD9);

  /// A code not in the legend — neutral, so an unmapped coach degrades quietly
  /// instead of borrowing another class's colour.
  ///
  /// DELIBERATELY THE DARKEST OF THE THREE NEUTRALS, and darker than every
  /// pastel. A recorded defect: SLRD and an unmapped ZZ9 were both slate once, so
  /// side by side they read as the same category — telling the passenger "luggage
  /// van" when the truth is "we do not know". It was 0xFFDEE2E8, 0.03 of
  /// lightness from SLRD, which reintroduced exactly that. Now 0.20 apart, and
  /// visibly duller than any class colour.
  static const Color unknown = Color(0xFFAEB6C2);

  /// Locomotive body and its safety stripe.
  static const Color locoDark = Color(0xFF232B3B);
  static const Color locoOrange = Color(0xFFF97316);

  /// Wheels and the dashed track, shared by carriages and the loco.
  static const Color wheel = Color(0xFF3A4150);

  /// Returns the base pastel fill for a given [CoachType].
  ///
  /// Driven off the TYPE, so an unmapped code degrades to [unknown] instead of
  /// needing a palette entry. Prefer [colorForCoach] where a [CoachInfo] is in
  /// hand — see the note there.
  static Color colorFor(CoachType type) => switch (type) {
        CoachType.engine => locoDark,
        CoachType.powerCar => eog,
        CoachType.luggageBrake => slrd,
        CoachType.pantry => pantry,
        CoachType.general => general,
        CoachType.sleeper => sleeper,
        CoachType.ac1 => ac1,
        CoachType.acExecutive => acExec,
        CoachType.ac2 => ac2,
        CoachType.ac3 => ac3,
        CoachType.ac3Economy => ac3Eco,
        CoachType.unknown => unknown,
      };

  /// Fill for a specific coach, splitting the one family the type cannot.
  ///
  /// THE ONE PLACE FILL DEPENDS ON A RAW CODE, AND WHY. Everything else here is
  /// driven off [CoachType] on purpose, so an unmapped code can never fall
  /// through to a class colour it has not earned. But
  /// [CoachType.luggageBrake] covers four codes that the reference design draws
  /// two different ways: `SLRD` and `SLR` carry passenger seating and are the
  /// light grey van at the head of the rake, while `LPR` and `HCP` are pure
  /// brake/parcel vans and belong with the pantry rose.
  ///
  /// Scoped as tightly as that: only within `luggageBrake`, only for the two
  /// literal tokens, and anything else — including a luggage code nobody has
  /// seen yet — still resolves through [colorFor]. Widening this is how the
  /// "never colour off the code" guarantee gets lost, so add a legend entry in
  /// `coach_position.dart` instead.
  static Color colorForCoach(CoachInfo coach) =>
      resolve(coach.type, coach.code);

  /// [colorForCoach] for callers holding a loose type + code rather than the
  /// parsed model.
  static Color resolve(CoachType type, String code) {
    if (type == CoachType.luggageBrake) {
      final upper = code.toUpperCase();
      if (upper == 'LPR' || upper == 'HCP') return pantry;
    }
    return colorFor(type);
  }

  /// The same classification colour, pushed to a mid-tone where a pastel would
  /// disappear.
  ///
  /// WHY THIS EXISTS. These fills are chosen to be read as large filled shapes on
  /// a near-white card. Used as ink — an icon, a rule, a small glyph — on that
  /// same light surface, `#E8E9EC` is effectively invisible. So anything that
  /// wants to carry a coach's identity in a *foreground* colour darkens it first.
  /// In dark mode the pastel is already the high-contrast end and is returned
  /// unchanged.
  static Color accentFor(Color fill, {required bool dark}) {
    if (dark) return fill;
    final hsl = HSLColor.fromColor(fill);
    return hsl
        .withLightness(0.42)
        // Pastels are pale AND washed out; darkening alone yields mud, so the
        // hue has to be brought back up with it.
        .withSaturation((hsl.saturation * 2.2).clamp(0.30, 0.80))
        .toColor();
  }

  /// The window band: the coach's own fill lifted toward white.  ///
  /// A TINT OF THE BODY rather than a flat off-white, which is what gives the
  /// reference design its subtle two-tone banding — an off-white band would read
  /// the same on every coach and flatten the classification the fills carry.
  /// Saturation is pulled back harder than lightness is pushed up so the band
  /// reads as light falling on the glass, not as a second colour.
  static Color bandFor(Color fill) {
    final hsl = HSLColor.fromColor(fill);
    return hsl
        .withLightness((hsl.lightness * 1.18).clamp(0.0, 0.97))
        .withSaturation((hsl.saturation * 0.55).clamp(0.0, 1.0))
        .toColor();
  }
}

/// Dynamic label ink based on luminance for optimal WCAG contrast.
///
/// Retained because the palette is no longer the only thing that decides ink: a
/// future fill that is darker than these pastels must not silently keep dark
/// text. Measuring the fill means a palette change cannot reintroduce a contrast
/// defect on its own.
Color inkOn(Color fill) =>
    fill.computeLuminance() > 0.45 ? const Color(0xFF0F172A) : Colors.white;

// ===========================================================================
// Coach car
// ===========================================================================

/// Geometry of one tile, so the grid and its tests can agree on the numbers
/// without reaching into the painter.
class CoachCarMetrics {
  CoachCarMetrics._();

  /// Fixed slot for the position number ABOVE the car.
  static const double numberSlot = 17;

  /// Gap between the number and the car roof.
  static const double numberGap = 3;

  /// Gap between the car's wheels and the code label.
  static const double labelGap = 6;

  /// Fixed slot for the coach code BELOW the car.
  static const double labelSlot = 20;

  /// Width-to-height ratio of the car body, per the reference design.
  static const double bodyAspect = 2.0;

  /// Wheel diameter as a fraction of the car graphic's height.
  ///
  /// PUBLIC BECAUSE THE TRACK IS POSITIONED AGAINST IT. The wheels sit at the
  /// very bottom of the car's paint box and the row's dashed track is placed at
  /// that same baseline, so the number has to be readable from outside the
  /// painter — by the grid, and by the tests that assert the rail runs under the
  /// wheels rather than across the car.
  static const double wheelFraction = 0.20;

  /// Bounds on the derived body height, so a very narrow or very wide column
  /// still produces a carriage rather than a sliver or a slab.
  static const double minBodyHeight = 22;
  static const double maxBodyHeight = 34;

  /// Height of the car graphic for a given tile width, wheels included.
  static double bodyHeightFor(double width) =>
      (width / bodyAspect).clamp(minBodyHeight, maxBodyHeight);

  /// Full intrinsic height of a tile at [width] — number, car, label and gaps.
  static double tileHeightFor(double width) =>
      numberSlot +
      numberGap +
      bodyHeightFor(width) +
      labelGap +
      labelSlot;
}

/// One illustrated vehicle in the rake: position number above, car graphic,
/// coach code below.
///
/// Reusable by design — the grid supplies [width] from its column maths, so the
/// same widget can be dropped into any layout that can name a tile width.
///
/// Takes the code and class rather than a [CoachInfo] so it can be driven from
/// anywhere; use [CoachCarWidget.fromInfo] where the model is in hand.
class CoachCarWidget extends StatelessWidget {
  const CoachCarWidget({
    super.key,
    required this.coachCode,
    required this.coachClass,
    required this.width,
    this.positionNumber,
    this.isEngine = false,
    this.fill,
    this.selected = false,
    this.reportCount = 0,
    this.onTap,
    this.semanticLabel,
  });

  /// Builds a tile from the parsed model, including the SLRD/LPR fill split.
  factory CoachCarWidget.fromInfo(
    CoachInfo coach, {
    Key? key,
    required double width,
    bool selected = false,
    int reportCount = 0,
    VoidCallback? onTap,
  }) {
    final isEngine = coach.type == CoachType.engine;
    return CoachCarWidget(
      key: key,
      coachCode: coach.code,
      coachClass: coach.type,
      width: width,
      // The engine is the reference point, not a position, so it carries no
      // number — matching the reference design.
      positionNumber: isEngine ? null : coach.index + 1,
      isEngine: isEngine,
      fill: CoachPalette.colorForCoach(coach),
      selected: selected,
      reportCount: reportCount,
      onTap: onTap,
      semanticLabel: coach.fullLabel,
    );
  }

  final String coachCode;
  final CoachType coachClass;

  /// Tile width, from the grid's column maths. The car's height derives from it.
  final double width;

  /// Shown above the car. Null draws an empty slot, which is what keeps the
  /// engine's roofline level with the carriages beside it.
  final int? positionNumber;

  final bool isEngine;

  /// Body fill. Defaults to the palette entry for [coachClass]; pass it
  /// explicitly to apply [CoachPalette.colorForCoach]'s code-aware split.
  final Color? fill;

  final bool selected;
  final int reportCount;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final bodyFill = fill ?? CoachPalette.resolve(coachClass, coachCode);
    final bodyHeight = CoachCarMetrics.bodyHeightFor(width);

    // Selection ring in the card's own ink rather than an accent glow. A
    // 26-blur indigo glow was what the horizontal strip used; against flat
    // pastels on a near-white card it reads as a smudge, and the scale/slide
    // that came with it is what used to clip tiles against their container.
    final ringColor = g.isDark ? Colors.white : const Color(0xFF0F172A);

    return Semantics(
      button: onTap != null,
      selected: selected,
      label: semanticLabel ?? coachCode,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: kStripMaxTextScale,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: CoachCarMetrics.numberSlot,
                  child: positionNumber == null
                      ? null
                      : Center(
                          // Scaled to the fixed slot rather than allowed to
                          // overflow it: the grid's row height is derived, so a
                          // taller number would push the label into the row
                          // below instead of just looking bigger.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$positionNumber',
                              maxLines: 1,
                              style: AppText.label.copyWith(
                                color: selected
                                    ? (g.isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A))
                                    : (g.isDark
                                        ? g.textMuted
                                        : const Color(0xFF8A8A8E)),
                                fontSize: 13,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: CoachCarMetrics.numberGap),
                SizedBox(
                  width: width,
                  height: bodyHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: isEngine
                              ? _LocoPainter(
                                  body: CoachPalette.locoDark,
                                  stripe: CoachPalette.locoOrange,
                                  wheel: CoachPalette.wheel,
                                  ring: selected ? ringColor : null,
                                )
                              : _CoachCarPainter(
                                  fill: bodyFill,
                                  band: CoachPalette.bandFor(bodyFill),
                                  wheel: CoachPalette.wheel,
                                  ring: selected ? ringColor : null,
                                ),
                        ),
                      ),
                      if (reportCount > 0)
                        Positioned(
                          // Notches the roofline corner while staying INSIDE the
                          // tile's own bounds. The strip's badge hung at
                          // `top: -5, right: -5`, outside every box that could
                          // have contained it, and a scrollable clipped it square.
                          top: -4,
                          right: 0,
                          child: CoachReportBadge(count: reportCount, size: 14),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: CoachCarMetrics.labelGap),
                SizedBox(
                  height: CoachCarMetrics.labelSlot,
                  child: Center(
                    // Scales a 4-character code down inside a narrow column
                    // rather than ellipsing it — "SLRD" truncated to "SLR" would
                    // name a different coach.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        coachCode,
                        maxLines: 1,
                        softWrap: false,
                        style: AppText.label.copyWith(
                          color: g.isDark
                              ? Colors.white
                              : const Color(0xFF13131A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The carriage graphic: rounded body, inset window band with rounded end caps,
/// four wheels resting on the track line.
///
/// A painter rather than nested Containers because the whole shape is one pass
/// over four colours, and the grid draws up to 23 of them — but also because the
/// wheels have to land on an exact baseline the row's dashed track is positioned
/// against, which is far easier to state in paint coordinates than to assemble
/// out of padding.
class _CoachCarPainter extends CustomPainter {
  const _CoachCarPainter({
    required this.fill,
    required this.band,
    required this.wheel,
    this.ring,
  });

  final Color fill;
  final Color band;
  final Color wheel;

  /// Selection ring, or null when at rest.
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final wheelD = size.height * CoachCarMetrics.wheelFraction;
    // The body stops short of the bottom so the wheels show beneath it.
    final bodyH = size.height - wheelD * 0.62;
    final bodyRect = Rect.fromLTWH(0, 0, size.width, bodyH);
    final radius = Radius.circular(bodyH * 0.34);
    final body = RRect.fromRectAndRadius(bodyRect, radius);

    canvas.drawRRect(body, Paint()..color = fill);

    // A hairline darker edge, so a pale coach on a pale card still has a
    // silhouette. Derived from the fill so it cannot clash with it.
    final hsl = HSLColor.fromColor(fill);
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = hsl
            .withLightness((hsl.lightness * 0.80).clamp(0.0, 1.0))
            .toColor(),
    );

    // Window band across the upper-middle, full width minus a side margin.
    final sideInset = size.width * 0.085;
    final bandTop = bodyH * 0.24;
    final bandH = bodyH * 0.30;
    final bandRect = Rect.fromLTWH(
      sideInset,
      bandTop,
      size.width - sideInset * 2,
      bandH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bandRect, Radius.circular(bandH * 0.42)),
      Paint()..color = band,
    );

    // End lights: small circles embedded at each end of the band, brighter than
    // the band itself so they read as the ovals in the reference.
    final lightR = (bandH * 0.34).clamp(1.2, 3.4);
    final lightY = bandRect.center.dy;
    final lightPaint = Paint()..color = Colors.white.withValues(alpha: 0.92);
    canvas.drawCircle(
        Offset(bandRect.left + lightR * 1.1, lightY), lightR, lightPaint);
    canvas.drawCircle(
        Offset(bandRect.right - lightR * 1.1, lightY), lightR, lightPaint);

    // Four wheels along the bottom edge, resting ON the track baseline.
    final wheelPaint = Paint()..color = wheel;
    final wheelY = size.height - wheelD / 2;
    // Grouped as two bogies of two, which is what a coach actually rides on.
    final inset = size.width * 0.16;
    final span = size.width - inset * 2;
    for (final t in const [0.0, 0.16, 0.84, 1.0]) {
      canvas.drawCircle(
        Offset(inset + span * t, wheelY),
        wheelD / 2,
        wheelPaint,
      );
    }

    if (ring != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bodyRect.inflate(1.5), radius),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring!,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoachCarPainter old) =>
      old.fill != fill ||
      old.band != band ||
      old.wheel != wheel ||
      old.ring != ring;
}

/// The locomotive graphic.
///
/// DELIBERATELY NOT A ROUNDED RECTANGLE. It has to read as a loco rather than
/// another carriage, so the leading edge is a raked nose, the body is charcoal
/// instead of a pastel, and it carries a single cab window and an orange safety
/// stripe across the nose. Its wheels sit on the same baseline as every carriage
/// in the row.
class _LocoPainter extends CustomPainter {
  const _LocoPainter({
    required this.body,
    required this.stripe,
    required this.wheel,
    this.ring,
  });

  final Color body;
  final Color stripe;
  final Color wheel;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final wheelD = size.height * CoachCarMetrics.wheelFraction;
    final bodyH = size.height - wheelD * 0.62;
    final r = bodyH * 0.22;

    // Nose rake: the front third slopes back from the bottom to the roofline.
    final noseW = size.width * 0.30;
    final roofDrop = bodyH * 0.30;

    final path = Path()
      ..moveTo(0, bodyH - r)
      ..lineTo(0, roofDrop + r)
      // Raked windscreen up to the roof.
      ..quadraticBezierTo(0, roofDrop, noseW * 0.34, roofDrop * 0.42)
      ..quadraticBezierTo(noseW * 0.62, 0, noseW, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, bodyH - r)
      ..quadraticBezierTo(size.width, bodyH, size.width - r, bodyH)
      ..lineTo(r, bodyH)
      ..quadraticBezierTo(0, bodyH, 0, bodyH - r)
      ..close();

    canvas.drawPath(path, Paint()..color = body);

    // Everything inside the silhouette is clipped to it, so the stripe and the
    // window follow the nose rake instead of overhanging it.
    canvas.save();
    canvas.clipPath(path);

    // Diagonal safety stripe across the nose.
    final stripeW = size.width * 0.13;
    final stripePath = Path()
      ..moveTo(noseW * 0.30, bodyH)
      ..lineTo(noseW * 0.30 + stripeW, bodyH)
      ..lineTo(noseW * 0.30 + stripeW + bodyH * 0.55, 0)
      ..lineTo(noseW * 0.30 + bodyH * 0.55, 0)
      ..close();
    canvas.drawPath(stripePath, Paint()..color = stripe);

    // Cab window, behind the nose.
    final winH = bodyH * 0.26;
    final winRect = Rect.fromLTWH(
      size.width * 0.60,
      bodyH * 0.24,
      size.width * 0.28,
      winH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(winRect, Radius.circular(winH * 0.38)),
      Paint()..color = Colors.white.withValues(alpha: 0.82),
    );

    canvas.restore();

    // Wheels on the carriages' baseline, so the rake sits level on the track.
    final wheelPaint = Paint()..color = wheel;
    final wheelY = size.height - wheelD / 2;
    final inset = size.width * 0.24;
    final span = size.width - inset * 1.5;
    for (final t in const [0.0, 0.22, 0.62]) {
      canvas.drawCircle(
          Offset(inset + span * t, wheelY), wheelD / 2, wheelPaint);
    }

    if (ring != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring!,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LocoPainter old) =>
      old.body != body ||
      old.stripe != stripe ||
      old.wheel != wheel ||
      old.ring != ring;
}

// ===========================================================================
// Dashed track line
// ===========================================================================

/// The dashed grey track a row of coaches rests on.
///
/// One per row, spanning the row's full inner width and positioned so it passes
/// UNDER the wheels rather than across the car bodies — the same invariant the
/// horizontal strip had, and the one that broke there when the tiles were padded
/// without moving the rail.
class CoachTrackLine extends StatelessWidget {
  const CoachTrackLine({super.key, this.dash = 5, this.gap = 4});

  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return IgnorePointer(
      child: CustomPaint(
        painter: _DashedLinePainter(
          color: g.railTieIdle.withValues(alpha: g.isDark ? 0.55 : 0.42),
          dash: dash,
          gap: gap,
        ),
        // A 2dp-tall strip; the painter centres the stroke in it.
        child: const SizedBox(height: 2, width: double.infinity),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter old) =>
      old.color != color || old.dash != dash || old.gap != gap;
}
