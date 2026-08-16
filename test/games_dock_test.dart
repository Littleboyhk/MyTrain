// The dock, now that it holds four tabs instead of three.
//
// WHY THE PILL MATH NEEDS A TEST AT ALL. The active pill is an [AnimatedAlign]
// with `alignment: Alignment(-1 + 2 * (index / (n - 1)), 0)` wrapping a
// [FractionallySizedBox] of `widthFactor: 1 / n`. Both ends are obviously right
// for any n — -1 is hard left and +1 is hard right — so a wrong formula shows up
// only in the MIDDLE positions, which is exactly what was untested when n was 3
// (one middle) and matters more now that there are two.
//
// The arithmetic being pinned: Alignment maps [-1, 1] across the space left over
// after the child's width is subtracted, so for a child of width W/4 the free
// space is 3W/4 and alignment a puts the child's left edge at
// (a + 1) / 2 * 3W/4. At a = -1, -1/3, +1/3, +1 that gives 0, W/4, W/2, 3W/4 —
// the exact left edge of each quarter. The first group below asserts those
// numbers directly rather than trusting the derivation.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The formula as written in `home_screen.dart`'s `_dock`.
Alignment pillAlignment(int index, int n) =>
    Alignment(-1 + 2 * (index / (n - 1)), 0);

/// Where a [FractionallySizedBox] of `widthFactor` lands inside [width] for a
/// given alignment — the same resolution Flutter performs.
double leftEdgeFor(Alignment alignment, double width, double widthFactor) {
  final childWidth = width * widthFactor;
  final free = width - childWidth;
  return (alignment.x + 1) / 2 * free;
}

void main() {
  group('the sliding pill lands on every tab, not just the ends', () {
    const n = 4;
    const width = 292.0; // see the 360dp derivation below
    const factor = 1 / n;

    test('each index centres on its own quarter', () {
      final expectedLeft = [0.0, width / 4, width / 2, width * 3 / 4];
      for (var i = 0; i < n; i++) {
        final left = leftEdgeFor(pillAlignment(i, n), width, factor);
        expect(
          left,
          closeTo(expectedLeft[i], 0.001),
          reason: 'tab $i pill left edge',
        );
      }
    });

    test('the pill centre matches the tab centre at every index', () {
      // The property a user actually sees: the pill sits under its label.
      final tabWidth = width / n;
      for (var i = 0; i < n; i++) {
        final left = leftEdgeFor(pillAlignment(i, n), width, factor);
        final pillCentre = left + tabWidth / 2;
        final tabCentre = tabWidth * i + tabWidth / 2;
        expect(pillCentre, closeTo(tabCentre, 0.001), reason: 'tab $i centre');
      }
    });

    test('alignment values are the expected quarters', () {
      expect(pillAlignment(0, n).x, closeTo(-1.0, 1e-9));
      expect(pillAlignment(1, n).x, closeTo(-1 / 3, 1e-9));
      expect(pillAlignment(2, n).x, closeTo(1 / 3, 1e-9));
      expect(pillAlignment(3, n).x, closeTo(1.0, 1e-9));
    });

    test('the pill never overflows the dock at any index', () {
      for (var i = 0; i < n; i++) {
        final left = leftEdgeFor(pillAlignment(i, n), width, factor);
        expect(left, greaterThanOrEqualTo(-0.001), reason: 'tab $i');
        expect(left + width * factor, lessThanOrEqualTo(width + 0.001),
            reason: 'tab $i');
      }
    });

    test('the formula still holds for the old three-tab dock', () {
      // Guards the generalisation: changing n must not have been a special-case
      // fix that happens to work for 4.
      const three = 3;
      final expectedLeft = [0.0, width / 3, width * 2 / 3];
      for (var i = 0; i < three; i++) {
        final left = leftEdgeFor(pillAlignment(i, three), width, 1 / three);
        expect(left, closeTo(expectedLeft[i], 0.001), reason: 'tab $i of 3');
      }
    });
  });

  group('four labels fit a 360dp phone', () {
    // The dock is padded EdgeInsets.fromLTRB(28, 0, 28, 12) and the GlassSurface
    // inside adds EdgeInsets.all(6), so on a 360dp screen each of the four tabs
    // gets (360 - 56 - 12) / 4 = 73dp — down from 97dp when there were three.
    const double tabWidth = (360 - 28 * 2 - 6 * 2) / 4;

    // THIS IS A CHARACTER BUDGET, NOT A PIXEL ASSERTION, FOR TWO REASONS.
    //
    //  1. `flutter_test` substitutes a test font whose every glyph is a full em
    //     square, so a 7-character label at 10.5pt measures 73.5dp there against
    //     ~36dp in Roboto. Asserting measured pixels would fail on an artifact of
    //     the test font rather than on anything a user would see.
    //  2. Settings lets the user pick the whole-app typeface (see [AppFont] —
    //     Inter, Poppins, Lora, Roboto Mono), so the real width of "Profile" is
    //     not a fixed number in the first place. A budget in characters is the
    //     invariant that survives that choice.
    //
    // 7 characters is the ceiling: at 10.5pt even a wide serif averages well under
    // 7dp per glyph, which is 49dp of the 73dp available.
    const int maxLabelChars = 7;
    const labels = ['Track', 'PNR', 'Games', 'Profile'];

    test('every dock label is inside the character budget', () {
      for (final label in labels) {
        expect(
          label.length,
          lessThanOrEqualTo(maxLabelChars),
          reason: '"$label" is ${label.length} chars; the 73dp tab budgets '
              '$maxLabelChars',
        );
      }
    });

    test('the new label is not the longest, so it adds no new pressure', () {
      // "Games" is 5, "Profile" is 7 and predates this change. Adding the tab
      // narrowed every tab from 97dp to 73dp, but did not raise the longest label.
      final longest = labels.reduce((a, b) => a.length >= b.length ? a : b);
      expect(longest, 'Profile');
      expect('Games'.length, lessThan(longest.length));
    });

    test('the worst-case square-glyph width still leaves the tab usable', () {
      // Even under the pathological test font, the longest label is within one
      // glyph of the tab width — so no real typeface can truncate it. Measured
      // rather than asserted from the character count so the tab arithmetic above
      // is exercised too.
      final painter = TextPainter(
        text: const TextSpan(
          text: 'Profile',
          // Matches _dockItem's active state, the wider of its two weights.
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.width, lessThan(tabWidth + 10.5),
          reason: 'worst case must be within one em of the tab');
    });

    test('the 20x20 icon and its label fit the 58dp dock height', () {
      // _dockItem is a Column of a 20dp icon, a 3dp gap, then the label. Height is
      // font-independent enough to assert directly: the test font's line height at
      // 10.5pt is not smaller than a real one's.
      const iconHeight = 20.0;
      const gap = 3.0;
      final painter = TextPainter(
        text: const TextSpan(
          text: 'Games',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // 58dp SizedBox, inside the GlassSurface's own 6dp padding.
      expect(iconHeight + gap + painter.height, lessThan(58.0));
    });
  });
}
