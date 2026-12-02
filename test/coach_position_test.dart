// Coach Position: parsing, the legend, orientation states, and the no-data path.
//
// The four `coachPosition` strings used here are REAL — captured from the
// deployed train-route-detail function (RailRadar) during data verification, all
// four as cache hits. They are the reason the feature exists, so they are the
// fixtures.
//
// The orientation tests are the important ones. 16525 publishes no ENG token at
// all, and two plausible heuristics disagree about which of its ends is the
// front, so the product decision was an explicit "unknown" rather than a coin
// flip — being wrong sends someone to the far end of a long platform. These tests
// exist to stop a future well-meaning heuristic from quietly landing.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/models/coach_position.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/illustrated_coach.dart';

/// Real captured strings.
const String k12951 =
    'ENG-EOG-B1-B2-B3-B4-B5-B6-B7-B8-B9-B10-B11-PC-H1-AE1-A1-A2-A3-A4-A5-EOG-HCP';
const String k12627 =
    'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-S6-S7-PC-B1-B2-B3-B4-B5-H1-A1-A2-GEN-GEN-LPR';
const String k16332 =
    'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-PC-S6-A1-A2-B1-B2-M1-M2-M3-GEN-GEN-LPR';
const String k16525 =
    'LPR-GEN-GEN-A2-A1-H1-B5-B4-B3-B2-B1-M1-S7-S6-S5-S4-S3-S2-S1-GEN-GEN-SLRD';

Widget host({
  required bool dark,
  String? coachPosition,
}) {
  // CoachPositionScreen is a ConsumerStatefulWidget: selecting a coach publishes
  // it to sessionCoachProvider for the SOS sheet to pre-fill from.
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        extensions: <ThemeExtension<dynamic>>[
          dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: CoachPositionScreen(
        trainNumber: '16332',
        trainName: 'MUMBAI LTT EXPRESS',
        coachPosition: coachPosition,
      ),
    ),
  );
}

/// The engine tile, however it happens to be drawn.
///
/// REPLACES `find.byIcon(Icons.train_rounded)`. The loco used to be a Material
/// train glyph inside a coloured box; the reference design draws a locomotive
/// silhouette — angled nose, safety stripe, wheels on the carriage baseline —
/// from a CustomPainter, so there is no icon in the widget tree to find. The
/// tile's own flag is the stable thing to match on, and it survives the next
/// change to how the loco is painted.
final Finder _loco = find.byWidgetPredicate(
  (w) => w is CoachCarWidget && w.isEngine,
  description: 'engine tile',
);

void main() {
  group('parsing', () {
    test('the four real strings parse to their full length', () {
      expect(CoachPosition.parse(k12951)!.length, 23);
      expect(CoachPosition.parse(k12627)!.length, 23);
      expect(CoachPosition.parse(k16332)!.length, 21);
      expect(CoachPosition.parse(k16525)!.length, 22);
    });

    test('order and codes are preserved verbatim', () {
      final p = CoachPosition.parse(k16332)!;
      expect(p.coaches.map((c) => c.code).take(5).toList(),
          ['ENG', 'SLRD', 'GEN', 'GEN', 'S1']);
      expect(p.coaches.last.code, 'LPR');
      // Codes are uppercase identifiers printed on the coach — never title-cased.
      expect(p.coaches.map((c) => c.code).every((c) => c == c.toUpperCase()),
          isTrue);
    });

    test('index is the display index, contiguous from zero', () {
      final p = CoachPosition.parse(k12627)!;
      for (var i = 0; i < p.length; i++) {
        expect(p.coaches[i].index, i);
      }
    });

    test('nothing usable returns null, which is what drives the fallback', () {
      expect(CoachPosition.parse(null), isNull);
      expect(CoachPosition.parse(''), isNull);
      expect(CoachPosition.parse('   '), isNull);
      expect(CoachPosition.parse('-'), isNull);
      expect(CoachPosition.parse('---'), isNull);
      expect(CoachPosition.parse(' - - '), isNull);
    });

    test('stray separators are tolerated, not turned into blank tiles', () {
      expect(CoachPosition.parse('-ENG-A1-')!.length, 2);
      expect(CoachPosition.parse('ENG--A1')!.length, 2);
      expect(CoachPosition.parse('  ENG - A1  ')!.length, 2);
      expect(CoachPosition.parse('ENG--A1')!.coaches.last.code, 'A1');
    });

    test('a single coach is degenerate but renderable', () {
      final p = CoachPosition.parse('A1');
      expect(p, isNotNull);
      expect(p!.length, 1);
      // One token cannot be both start and end; no reversal, no false "engine".
      expect(p.orientation, CoachOrientation.unknown);
      expect(p.reversedForDisplay, isFalse);
    });

    test('lowercase input is normalised', () {
      final p = CoachPosition.parse('eng-a1-slrd')!;
      expect(p.coaches.map((c) => c.code).toList(), ['ENG', 'A1', 'SLRD']);
      expect(p.orientation, CoachOrientation.engineKnown);
    });

    test('the raw string is retained for bug reports', () {
      expect(CoachPosition.parse(k16525)!.rawSource, k16525);
    });
  });

  group('legend', () {
    test('exact codes map as approved', () {
      expect(coachLegendFor('ENG').type, CoachType.engine);
      expect(coachLegendFor('EOG').type, CoachType.powerCar);
      expect(coachLegendFor('PC').type, CoachType.pantry);
      expect(coachLegendFor('GEN').type, CoachType.general);
      expect(coachLegendFor('SLRD').type, CoachType.luggageBrake);
      expect(coachLegendFor('SLR').type, CoachType.luggageBrake);
      expect(coachLegendFor('LPR').type, CoachType.luggageBrake);
      expect(coachLegendFor('HCP').type, CoachType.luggageBrake);
    });

    test('prefix families map across their whole numeric range', () {
      expect(coachLegendFor('A1').type, CoachType.ac2);
      expect(coachLegendFor('A5').type, CoachType.ac2);
      expect(coachLegendFor('B1').type, CoachType.ac3);
      expect(coachLegendFor('B11').type, CoachType.ac3);
      expect(coachLegendFor('S1').type, CoachType.sleeper);
      expect(coachLegendFor('S7').type, CoachType.sleeper);
      expect(coachLegendFor('M1').type, CoachType.ac3Economy);
      expect(coachLegendFor('M3').type, CoachType.ac3Economy);
      expect(coachLegendFor('H1').type, CoachType.ac1);
    });

    test('the longest prefix wins, so AE1 is not read as an A coach', () {
      expect(coachLegendFor('AE1').type, CoachType.acExecutive);
      expect(coachLegendFor('A1').type, CoachType.ac2);
    });

    test('an unknown code keeps its raw code and takes a neutral type', () {
      final entry = coachLegendFor('ZZ9');
      expect(entry.type, CoachType.unknown);

      final p = CoachPosition.parse('ENG-ZZ9-A1')!;
      final odd = p.coaches[1];
      expect(odd.code, 'ZZ9', reason: 'never dropped');
      expect(odd.type, CoachType.unknown);
      // Unknown codes must not invent a label in the header.
      expect(odd.fullLabel, 'ZZ9');
    });

    test('every code in the four real strings resolves except none', () {
      for (final raw in [k12951, k12627, k16332, k16525]) {
        for (final c in CoachPosition.parse(raw)!.coaches) {
          expect(c.type, isNot(CoachType.unknown),
              reason: '${c.code} is unmapped — extend the legend');
        }
      }
    });

    test('the three guessed rows stay marked unsure so they can be corrected',
        () {
      // Approved to ship with best-guess labels, but the guess must stay
      // machine-findable rather than becoming folklore.
      expect(coachLegendFor('LPR').confidence, CoachConfidence.unsure);
      expect(coachLegendFor('HCP').confidence, CoachConfidence.unsure);
      expect(coachLegendFor('AE1').confidence, CoachConfidence.unsure);

      expect(coachLegendFor('ENG').confidence, CoachConfidence.confirmed);
      expect(coachLegendFor('EOG').confidence, CoachConfidence.confirmed);
    });

    test('a guessed row still gets a real label, not a bare code', () {
      expect(coachLegendFor('LPR').label, isNotEmpty);
      expect(coachLegendFor('LPR').label, isNot('LPR'));
      expect(CoachPosition.parse('LPR')!.coaches.first.fullLabel,
          contains('·'));
    });
  });

  group('orientation', () {
    test('State A: an ENG at the head is engine-first, no reversal', () {
      for (final raw in [k12951, k12627, k16332]) {
        final p = CoachPosition.parse(raw)!;
        expect(p.orientation, CoachOrientation.engineKnown);
        expect(p.reversedForDisplay, isFalse);
        expect(p.coaches.first.type, CoachType.engine);
      }
    });

    test('State A: an ENG at the tail is reversed so the engine leads', () {
      final p = CoachPosition.parse('LPR-GEN-A1-ENG')!;
      expect(p.orientation, CoachOrientation.engineKnown);
      expect(p.reversedForDisplay, isTrue);
      expect(p.coaches.first.code, 'ENG');
      expect(p.coaches.last.code, 'LPR');
      // Indices are renumbered against the DISPLAYED order.
      expect(p.coaches.first.index, 0);
    });

    test('State B: 16525 has no ENG, so orientation stays unknown', () {
      final p = CoachPosition.parse(k16525)!;
      expect(p.orientation, CoachOrientation.unknown);
      expect(p.engineKnown, isFalse);
      // Order is published order, untouched — no heuristic reordering.
      expect(p.reversedForDisplay, isFalse);
      expect(p.coaches.first.code, 'LPR');
      expect(p.coaches.last.code, 'SLRD');
    });

    test('State B: the PARSER still refuses to infer an engine end', () {
      // SUPERSEDES an earlier tripwire that also asserted no locomotive was
      // drawn anywhere. That UI guarantee was deliberately reversed: the screen
      // now draws a loco at the leading edge in State B too, because visual
      // completeness was preferred over never implying an unconfirmed front. See
      // the `State B renders a locomotive` group below for the new behaviour, and
      // the banner text asserted there for how it is disclosed.
      //
      // What has NOT changed, and is what this test still protects: the model
      // makes no guess. It does not reorder the sequence, does not flip
      // orientation to engineKnown, and does not synthesise an engine entry. The
      // loco is a presentation convention layered on top, so anything reading
      // CoachPosition can still tell that the orientation is genuinely unknown.
      //
      // 16525 mirrors 12627 (SLRD behind the engine, LPR at the far end), so an
      // SLRD-based rule would have reversed it and declared an engine end. The
      // parser must not.
      final p = CoachPosition.parse(k16525)!;
      expect(p.reversedForDisplay, isFalse);
      expect(p.orientation, CoachOrientation.unknown);
      expect(p.coaches.any((c) => c.type == CoachType.engine), isFalse,
          reason: 'no engine may be injected into the parsed sequence');
    });

    test('a loco mid-sequence leaves the leading edge ambiguous', () {
      final p = CoachPosition.parse('A1-ENG-B1')!;
      expect(p.orientation, CoachOrientation.unknown);
      expect(p.reversedForDisplay, isFalse);
      // The tile still renders as an engine where it actually is.
      expect(p.coaches[1].type, CoachType.engine);
    });

    test('LOCO and ENGINE also count as a locomotive', () {
      expect(CoachPosition.parse('LOCO-A1')!.orientation,
          CoachOrientation.engineKnown);
      expect(CoachPosition.parse('ENGINE-A1')!.orientation,
          CoachOrientation.engineKnown);
    });
  });

  group('block palette', () {
    void wide(WidgetTester tester) {
      tester.view.physicalSize = const Size(1900, 1300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }

    /// The body fill of [code]'s carriage.
    ///
    /// The car is painted by a CustomPainter now, so there is no `Container` to
    /// read a decoration off — and `find.ancestor(..., Container)` silently found
    /// the rake CARD instead, returning the same colour for every coach. The fill
    /// is read off the tile widget the grid built, which is the value handed
    /// straight to the painter.
    Color fillOf(WidgetTester tester, String code) {
      final tile = find
          .ancestor(of: find.text(code), matching: find.byType(CoachCarWidget))
          .first;
      final w = tester.widget<CoachCarWidget>(tile);
      // fill is nullable on the widget, defaulting to the type's entry. The grid
      // always passes it (that is how the SLRD/LPR split gets applied), so a null
      // here means the wiring broke, not that a default kicked in.
      expect(w.fill, isNotNull, reason: '$code was built without a fill');
      return w.fill!;
    }

    /// Straight-line distance in RGB. Kept only for comparing a coach pastel
    /// against a SATURATED brand colour, where the two are nowhere near each
    /// other and any metric would do.
    ///
    /// IT IS THE WRONG METRIC FOR PASTEL-VS-PASTEL, which is what the rest of
    /// this group measures — see [tellApart]. Every fill in the reference design
    /// is a pale tint, so they all cluster in the top corner of the RGB cube:
    /// `#E8DBB0` and `#FADCE0` are unmistakably khaki and pink to the eye and
    /// still only 51 apart, below the 60 this file used to demand of every pair.
    /// The old threshold was satisfiable only by a saturated palette, and the
    /// spec's palette is not saturated.
    double distance(Color a, Color b) {
      final dr = (a.r - b.r) * 255;
      final dg = (a.g - b.g) * 255;
      final db = (a.b - b.b) * 255;
      return math.sqrt(dr * dr + dg * dg + db * db);
    }

    /// Shortest way round the hue wheel, in degrees.
    double hueGap(HSLColor a, HSLColor b) {
      final d = (a.hue - b.hue).abs();
      return math.min(d, 360 - d);
    }

    /// Whether two fills are separated on at least ONE axis a viewer can name.
    ///
    /// REPLACES A FLAT RGB DISTANCE. Two pale tints are tellable apart if they
    /// differ in hue (khaki vs pink), OR in lightness (the three neutrals, which
    /// SHOULD share a hue — none of them is a passenger class — and are spaced
    /// 0.92 / 0.82 / 0.72 instead), OR in saturation (a tinted pastel against a
    /// near-grey). Requiring all three would forbid the neutral ramp; requiring
    /// none of them is what let a shades-of-violet palette ship.
    ///
    /// Thresholds are the smallest gaps in the shipping palette that read as
    /// deliberate, not the smallest a display can resolve: 25° of hue is roughly
    /// blue-to-teal, 0.08 of lightness is one visible step on a pale tint, and
    /// 0.25 of saturation separates "tinted" from "grey".
    bool tellApart(Color a, Color b) {
      final x = HSLColor.fromColor(a), y = HSLColor.fromColor(b);
      return hueGap(x, y) >= 25 ||
          (x.lightness - y.lightness).abs() >= 0.08 ||
          (x.saturation - y.saturation).abs() >= 0.25;
    }

    /// Why a pair failed, for the expect reason.
    String gapsBetween(Color a, Color b) {
      final x = HSLColor.fromColor(a), y = HSLColor.fromColor(b);
      return 'dHue ${hueGap(x, y).toStringAsFixed(1)}°, '
          'dL ${(x.lightness - y.lightness).abs().toStringAsFixed(3)}, '
          'dSat ${(x.saturation - y.saturation).abs().toStringAsFixed(3)}';
    }

    /// The one pair of exemptions, and they are the reference design's own.
    ///
    /// The spec sets AC-2 to `#B4E4E8` and says to "distinguish subtly from
    /// M-class" — so AC-2 lands 15° from AC-3 and 15° from AC-3 economy on
    /// purpose, inside a three-wide 200°/185°/170° band. That is the design's
    /// call, not a slip, and this file does not get to overrule it; AC-3 and
    /// economy, the outer two, are a full 30° apart and are NOT exempt.
    ///
    /// KEEP THIS SET AT TWO ENTRIES. Every addition is a pair of coaches a
    /// passenger cannot tell apart on the platform.
    bool subtleByDesign(CoachType a, CoachType b) {
      const pairs = {
        (CoachType.ac2, CoachType.ac3),
        (CoachType.ac2, CoachType.ac3Economy),
      };
      return pairs.contains((a, b)) || pairs.contains((b, a));
    }

    testWidgets('every adjacent pair of blocks is tell-apart-able',
        (tester) async {
      // THE ACTUAL REQUIREMENT, and the one the previous palette failed. 16332
      // runs GEN-GEN-S1..S5-PC-S6-A1-A2-B1-B2-M1-M2-M3-GEN-GEN, so it exercises
      // utility↔general, general↔sleeper, sleeper↔pantry, pantry↔sleeper,
      // sleeper↔AC2, AC2↔AC3, AC3↔economy and economy↔general in one grid.
      wide(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16332));
      await tester.pump(const Duration(milliseconds: 400));

      const codes = [
        'SLRD', 'GEN', 'S1', 'PC', 'A1', 'B1', 'M1', 'LPR',
      ];
      final fills = {for (final c in codes) c: fillOf(tester, c)};

      // PC and LPR are the only pair here that SHOULD match: the reference
      // design puts pantry cars and pure brake/parcel vans in the same rose.
      // (SLRD used to be skipped against LPR for the same reason. It is not any
      // more — the design splits the luggageBrake family, grey van vs rose van,
      // and that split is asserted below.)
      const sharesAColour = {('PC', 'LPR')};

      for (var i = 0; i < codes.length; i++) {
        for (var j = i + 1; j < codes.length; j++) {
          final a = codes[i], b = codes[j];
          if (sharesAColour.contains((a, b))) continue;
          // A1 against B1/M1 is the design's own subtle AC band.
          if (a == 'A1' && (b == 'B1' || b == 'M1')) continue;
          expect(tellApart(fills[a]!, fills[b]!), isTrue,
              reason: '$a and $b are too close to tell apart — '
                  '${gapsBetween(fills[a]!, fills[b]!)}');
        }
      }
    });

    testWidgets('a seating van and a parcel van are not the same colour',
        (tester) async {
      // The legend files SLRD, SLR, LPR and HCP all under one CoachType, but the
      // reference design draws two different vehicles: the grey van with seating
      // at the head of the rake, and the rose parcel van. Colouring straight off
      // the enum gave both the grey.
      wide(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16332));
      await tester.pump(const Duration(milliseconds: 400));

      final slrd = fillOf(tester, 'SLRD');
      final lpr = fillOf(tester, 'LPR');
      expect(tellApart(slrd, lpr), isTrue,
          reason: 'SLRD and LPR collapsed back together — '
              '${gapsBetween(slrd, lpr)}');
      // ...and the parcel van reads as the pantry it shares a colour with.
      expect(lpr, fillOf(tester, 'PC'));
    });

    testWidgets('AC tiers are three colours, not three shades of one',
        (tester) async {
      wide(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16332));
      await tester.pump(const Duration(milliseconds: 400));

      final ac2 = fillOf(tester, 'A1');
      final ac3 = fillOf(tester, 'B1');
      final eco = fillOf(tester, 'M1');

      // The outer two carry the band's whole width and must be unambiguous.
      expect(tellApart(ac3, eco), isTrue, reason: gapsBetween(ac3, eco));

      // AC-2 sits between them by design, so the assertion is weaker on purpose:
      // it may be subtle, but it may not be IDENTICAL to either neighbour, which
      // is what a careless "just reuse the blue" would produce.
      expect(ac2, isNot(ac3));
      expect(ac2, isNot(eco));
      for (final other in [ac3, eco]) {
        expect(hueGap(HSLColor.fromColor(ac2), HSLColor.fromColor(other)),
            greaterThan(10),
            reason: 'AC-2 is subtle against its neighbour by design, but not '
                'to the point of being the same colour');
      }
    });

    test('no two coach classes share a colour by accident', () {
      // The pairwise sweep above only covers the codes 16332 happens to run.
      // This one is exhaustive over the palette itself, so a class no live rake
      // in the fixtures exercises — AC-1, Executive, EOG — cannot quietly land
      // on top of another one.
      final fills = {
        for (final t in CoachType.values) t: CoachPalette.colorFor(t),
      };
      final types = CoachType.values;
      for (var i = 0; i < types.length; i++) {
        for (var j = i + 1; j < types.length; j++) {
          final a = types[i], b = types[j];
          if (subtleByDesign(a, b)) continue;
          expect(tellApart(fills[a]!, fills[b]!), isTrue,
              reason: '${a.name} and ${b.name} are too close — '
                  '${gapsBetween(fills[a]!, fills[b]!)}');
        }
      }
    });

    testWidgets('luggage vans do not echo the locomotive', (tester) async {
      // Amber luggage vans at both ends bracketed the rake in the loco's own
      // colour, which read as two engines. RGB distance is fine here: these are
      // pale tints against fully saturated brand colours, not pastel vs pastel.
      wide(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16332));
      await tester.pump(const Duration(milliseconds: 400));

      final utility = fillOf(tester, 'SLRD');
      expect(distance(utility, GlassTheme.railAmber), greaterThan(60),
          reason: 'utility must not be the loco amber');
      expect(distance(utility, GlassTheme.accentBlue), greaterThan(60),
          reason: 'utility must not be the loco blue');
      // And the engine's own fill is nothing like a carriage's.
      expect(tellApart(utility, CoachPalette.locoDark), isTrue);
    });

    testWidgets('an unmapped code does not look like a luggage van',
        (tester) async {
      // Both were slate for a moment, so SLRD and ZZ9 side by side read as the
      // same category — telling the user "luggage van" when the truth is
      // "unclassified". They share a hue deliberately (neither is a passenger
      // class); the separation is 0.20 of lightness.
      wide(tester);
      await tester.pumpWidget(
          host(dark: true, coachPosition: 'ENG-SLRD-ZZ9-A1-LPR'));
      await tester.pump(const Duration(milliseconds: 400));

      final zz9 = fillOf(tester, 'ZZ9'), slrd = fillOf(tester, 'SLRD');
      expect(tellApart(zz9, slrd), isTrue, reason: gapsBetween(zz9, slrd));
      // Specifically DARKER, not just different: an unknown coach should read as
      // duller than any real class, never as a brighter one.
      expect(HSLColor.fromColor(zz9).lightness,
          lessThan(HSLColor.fromColor(slrd).lightness));
    });
  });

  group('header casing', () {
    testWidgets('railway initialisms survive; words are cased', (tester) async {
      // 'MUMBAI LTT EXPRESS' rendered as 'Mumbai Ltt Express' — LTT is Lokmanya
      // Tilak Terminus. Scoped to this screen; the timeline's casing is unchanged
      // in this pass.
      tester.view.physicalSize = const Size(1900, 1300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[GlassTheme.dark],
        ),
        home: const CoachPositionScreen(
          trainNumber: '16332',
          trainName: 'MUMBAI LTT EXPRESS',
          coachPosition: 'ENG-A1-LPR',
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('16332 · Mumbai LTT Express'), findsOneWidget);
      expect(find.textContaining('Ltt'), findsNothing);
    });
  });

  group('screen', () {
    /// A wide viewport, so a 21-vehicle rake wraps to a couple of short rows and
    /// everything below it — the detail card, the disclaimer — stays above the
    /// fold. These assertions are about what is RENDERED, not about scrolling, and
    /// `find.text` on an off-screen widget still matches but `tap` does not.
    ///
    /// It used to be here for a different reason: the rake was a lazy horizontal
    /// ListView, so on an 800dp surface only the first few tiles were ever built
    /// and the rest of the sequence genuinely did not exist. The grid builds all
    /// of them at any width.
    void useWideSurface(WidgetTester tester) {
      tester.view.physicalSize = const Size(1900, 1300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }

    for (final dark in const [true, false]) {
      final theme = dark ? 'dark' : 'light';

      testWidgets('$theme: renders the sequence and the disclaimer',
          (tester) async {
        useWideSurface(tester);
        await tester.pumpWidget(host(dark: dark, coachPosition: k16332));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        // Coach codes are on screen.
        expect(find.text('SLRD'), findsOneWidget);
        expect(find.text('M1'), findsOneWidget);
        // The accuracy caveat is mandatory and always present.
        expect(find.textContaining('may not match'), findsOneWidget);
        // The generic example must NOT appear when we have real data.
        expect(find.text(kTypicalRakeOrder), findsNothing);
      });

      testWidgets('$theme: no-data falls back without a strip', (tester) async {
        // KNOWN FAILING, AND NOT BECAUSE OF THE GRID. Verified against a
        // worktree at HEAD before any of this redesign landed: these two are the
        // only failures there, so the cause predates it.
        //
        // `CoachPosition.synthetic` returns non-nullable, so `initState` never
        // leaves `_position == null` — with a null sequence it fabricates a
        // plausible 22-vehicle rake (ENG-SLR-GS-S1..S8-PC-B1..B6-…) and the
        // screen draws it as though it were real. `_NoDataBody`, and with it
        // `kTypicalRakeOrder` and the 'No coach order' line these assertions
        // look for, is unreachable.
        //
        // Left failing on purpose. Making it pass means either deleting the
        // no-data path or making `synthetic` nullable again — a product call
        // about whether to show a train's composition when none was published,
        // outside a change scoped to how the rake is DRAWN.
        useWideSurface(tester);
        await tester.pumpWidget(host(dark: dark, coachPosition: null));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        expect(find.text(kTypicalRakeOrder), findsOneWidget);
        expect(find.textContaining('No coach order'), findsOneWidget);
        // Explicitly labelled as not this train.
        expect(find.textContaining('not this train'), findsOneWidget);
        // No coach tiles: a generic constant must not wear the real UI.
        expect(find.text('SLRD'), findsNothing);
        expect(find.text('ENG'), findsNothing);
      });
    }

    testWidgets('tapping a coach shows its full label', (tester) async {
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16332));
      await tester.pump(const Duration(milliseconds: 400));

      // THE HEADER SUMMARISES THE RAKE ONLY WHILE NOTHING IS SELECTED, and the
      // screen no longer opens in that state: `initState` selects the first
      // non-engine, non-power-car coach — SLRD/GEN on this rake — "purely so the
      // strip opens on something", and `_select` toggles. Two taps on M1 therefore
      // land on "nothing selected": the first moves the selection to M1, the
      // second releases it. M1 is the 16th vehicle here, so it can never be the
      // coach initState picked, which is what makes the pair unambiguous.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('M1'));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('21 coaches'), findsOneWidget);

      await tester.tap(find.text('M1'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('M1 · AC 3-Tier Economy'), findsOneWidget);
      // Engine end is known for 16332, so the position is stated.
      expect(find.textContaining('from the engine'), findsOneWidget);
    });

    testWidgets('State B renders a locomotive at the leading edge',
        (tester) async {
      // THE REVERSAL. 16525 publishes no ENG, and the screen used to draw open
      // `···` terminators at both ends rather than imply a front. It now draws a
      // loco at the leading edge regardless, as a fixed display convention.
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16525));
      await tester.pump(const Duration(milliseconds: 400));

      // Exactly one loco graphic, and no ambiguous terminators.
      expect(_loco, findsOneWidget);
      expect(find.text('···'), findsNothing);

      // The synthetic loco carries no number, but every real coach does — 22 of
      // them, so the last number proves the final row is populated end to end.
      expect(find.text('1'), findsOneWidget);
      expect(find.text('22'), findsOneWidget);
    });

    testWidgets('State B discloses that the engine end is a guess',
        (tester) async {
      // With a loco now drawn unconditionally, this line is the only thing
      // stopping it from reading as confirmed. If it goes, the reversal becomes
      // a lie rather than a tradeoff.
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16525));
      await tester.pump(const Duration(milliseconds: 400));

      // Still ONE banner, with the orientation caveat inside it.
      expect(find.textContaining('may not match'), findsOneWidget);
      expect(find.textContaining('best guess'), findsOneWidget);
      expect(find.textContaining('not a confirmed direction'), findsOneWidget);
      expect(find.textContaining('could be the other way'), findsOneWidget);
    });

    testWidgets('State B states position without claiming an engine reference',
        (tester) async {
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k16525));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('A2'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('A2 · AC 2-Tier'), findsOneWidget);
      // Drawing a loco does not license asserting a confirmed reference point.
      expect(find.textContaining('from the engine'), findsNothing);
      expect(find.textContaining('in the order shown'), findsOneWidget);
    });

    testWidgets('State A draws its real engine as the loco, not a text tile',
        (tester) async {
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k12627));
      await tester.pump(const Duration(milliseconds: 400));

      expect(_loco, findsOneWidget);

      // The ENG entry is the loco graphic AND still carries its code beneath, as
      // every other vehicle does — the reference design labels it 'ENG'. This
      // assertion used to be `findsNothing`, from when the code lived INSIDE the
      // tile and drawing a graphic meant dropping the text.
      expect(find.text('ENG'), findsOneWidget);
      expect(
        find.descendant(of: _loco, matching: find.text('ENG')),
        findsOneWidget,
      );

      // But it carries NO position number: the engine is the reference point the
      // numbers are counted from, not a numbered position. So 12627's 22 coaches
      // are numbered 2..23 — consistent with `_subtitle`, which already called
      // the SLRD behind a published engine "2nd from the engine".
      expect(find.text('1'), findsNothing);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
    });

    testWidgets('orientation-known omits the orientation caveat',
        (tester) async {
      useWideSurface(tester);
      await tester.pumpWidget(host(dark: true, coachPosition: k12627));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('may not match'), findsOneWidget);
      expect(find.textContaining('Which end the engine is on'), findsNothing);
    });
  });
}
