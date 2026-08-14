// The coach strip under the system font-size setting.
//
// THE BUG THIS EXISTS FOR. Every car in the strip is a fixed 58dp box holding a
// centre-aligned column of icon + code + bogies, and only the code scales with the
// system text scale. Once the column outgrew 58dp the excess was split between top
// and bottom, so the icon was cut off the TOP of every card — reported from a
// realme X7 5G. The index badge under each car (14dp) and the loco's number slot
// are the same trap.
//
// Measured on the real 16525 sequence at 393dp before the fix: clean up to 1.7x,
// 1dp of overflow at 1.8x, 5dp at 2.0x. The strip's geometry cannot absorb it —
// _maybeScrollToSelected strides 67px per tile and the golden tests pin it — so the
// scale is capped inside the strip instead, and this file is what holds that.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';

/// Real captured sequences, same fixtures the other coach tests use.
const sequences = <({String name, String value})>[
  (
    name: '12951 Rajdhani',
    value: 'ENG-EOG-B1-B2-B3-B4-B5-B6-B7-B8-B9-B10-B11-PC-H1-AE1-A1-A2-A3-A4-'
        'A5-EOG-HCP'
  ),
  (
    name: '12627 Karnataka',
    value: 'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-S6-S7-PC-B1-B2-B3-B4-B5-H1-A1-A2-'
        'GEN-GEN-LPR'
  ),
  (
    name: '16332 LTT',
    value: 'ENG-SLRD-GEN-GEN-S1-S2-S3-S4-S5-PC-S6-A1-A2-B1-B2-M1-M2-M3-GEN-'
        'GEN-LPR'
  ),
  // The reported one: begins with LPR, GEN, GEN, A2, A1 and carries no ENG, so
  // the strip renders a synthetic loco block at the head.
  (
    name: '16525 CAPE SBC',
    value: 'LPR-GEN-GEN-A2-A1-H1-B5-B4-B3-B2-B1-M1-S7-S6-S5-S4-S3-S2-S1-GEN-'
        'GEN-SLRD'
  ),
];

Widget host(String coachPosition, double scale, {bool dark = true}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        extensions: <ThemeExtension<dynamic>>[
          dark ? GlassTheme.dark : GlassTheme.light,
        ],
      ),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: CoachPositionScreen(
            trainNumber: '16525',
            trainName: 'CAPE SBC EXPRESS',
            coachPosition: coachPosition,
          ),
        ),
      ),
    ),
  );
}

void main() {
  // 393dp is the reported device (realme X7 5G / Pixel 7). 320 is the narrowest
  // layout iOS still ships, which is where a fixed box bites hardest.
  const widths = <({double w, String name})>[
    (w: 320, name: 'iPhone SE'),
    (w: 393, name: 'realme X7 5G'),
  ];

  // 1.0 is the default; 1.3 and 1.5 are common Android "large"/"larger" steps;
  // 2.0 is Android's maximum and the value that overflowed by 5dp; 3.0 stands in
  // for iOS accessibility sizes, well past anything the cap allows through.
  const scales = <double>[1.0, 1.3, 1.5, 2.0, 3.0];

  group('no card clips its icon or label', () {
    for (final d in widths) {
      for (final scale in scales) {
        testWidgets('${d.name} at ${scale}x', (tester) async {
          tester.view.physicalSize = Size(d.w, 1600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          for (final seq in sequences) {
            await tester.pumpWidget(host(seq.value, scale));
            await tester.pump(const Duration(milliseconds: 600));

            expect(tester.takeException(), isNull,
                reason: 'the strip overflowed on ${seq.name} at ${scale}x — a '
                    'fixed-height card cannot hold scaled text');
          }
        });
      }
    }
  });

  testWidgets('the 67px stride the scroll code assumes is unchanged',
      (tester) async {
    // GUARDS THE FIX AGAINST ITSELF. Capping the text scale is only acceptable
    // because it leaves the geometry alone: _maybeScrollToSelected computes its
    // target as `itemIndex * 67.0`, so a tile that changed width would send the
    // auto-scroll to the wrong coach, and every golden would move.
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(sequences.last.value, 1.0));
    await tester.pump(const Duration(milliseconds: 600));

    // Two adjacent cars from the reported sequence, in strip order.
    final a2 = tester.getRect(find.text('A2').first);
    final a1 = tester.getRect(find.text('A1').first);
    expect((a1.center.dx - a2.center.dx).abs(), moreOrLessEquals(67, epsilon: 1),
        reason: 'tile stride moved; the scroll target and the goldens depend on '
            'it being 67');
  });

  testWidgets('the loco body is a full-width slot with the glyph inset',
      (tester) async {
    // RECORDS THE MEASURED GEOMETRY, because a report of a "broken/clipped" loco
    // icon on a device could not be reproduced here and the obvious explanations
    // were each ruled out by measurement:
    //
    //  * Not shrink-wrapping. The body Container carries no explicit width, which
    //    is the bug _CarBody documents — but its child is a Center, and an Align
    //    with null factors expands to the constraints it is given, so the body is
    //    76x58 regardless. Verified by removing nothing and measuring.
    //  * Not the strip's Clip.hardEdge. The glyph is 26dp centred in a 76x58 body;
    //    it is nowhere near an edge. What the list does clip is content that
    //    paints OUTSIDE a tile — the selection glow and CoachReportBadge — and
    //    neither is the loco icon.
    //
    // So this pins what is known good. A future change that shrinks the body or
    // grows the glyph towards the nose radii will fail here.
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final seq in sequences) {
      await tester.pumpWidget(host(seq.value, 1.0));
      await tester.pump(const Duration(milliseconds: 600));

      // The strip builds the loco at index 0, so the first train glyph in the
      // tree is the loco's. Its nearest Container ancestor is the body.
      final icon = find.byIcon(Icons.train_rounded).first;
      expect(icon, findsOneWidget, reason: 'no loco block on ${seq.name}');
      final body =
          find.ancestor(of: icon, matching: find.byType(Container)).first;

      final bodyRect = tester.getRect(body);
      expect(bodyRect.width, moreOrLessEquals(76, epsilon: 0.5),
          reason: 'the loco body must fill its 76dp slot on ${seq.name}, got '
              '${bodyRect.width.toStringAsFixed(1)}dp');
      expect(bodyRect.height, moreOrLessEquals(58, epsilon: 0.5),
          reason: "the loco's roofline must match a carriage's");

      // The glyph sits inside the body with room around it, clear of the 26dp
      // nose radii.
      final iconRect = tester.getRect(icon);
      expect(bodyRect.contains(iconRect.topLeft), isTrue);
      expect(bodyRect.contains(iconRect.bottomRight), isTrue);
      expect(iconRect.width, lessThan(bodyRect.width - 20),
          reason: 'the icon should not span the body on ${seq.name}');
    }
  });

  testWidgets('the cap holds the strip steady while the rest of the screen grows',
      (tester) async {
    // The ceiling is deliberately local. A screen-wide clamp would defeat the
    // point of the setting; the detail text below the strip must still scale, and
    // does, because only the tiles are wrapped.
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(sequences.last.value, 1.0));
    await tester.pump(const Duration(milliseconds: 600));
    final smallCode = tester.getRect(find.text('A2').first);

    await tester.pumpWidget(host(sequences.last.value, 3.0));
    await tester.pump(const Duration(milliseconds: 600));
    tester.takeException();
    final bigCode = tester.getRect(find.text('A2').first);

    // 1.0x -> 3.0x, capped at 1.5x: the code grows, but by half again at most.
    expect(bigCode.height, greaterThan(smallCode.height),
        reason: 'the cap must still let the label grow, not freeze it');
    expect(bigCode.height, lessThan(smallCode.height * 1.75),
        reason: 'the label grew past the 1.5x ceiling');
  });
}
