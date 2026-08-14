// The coach strip's TOP EDGE, measured rather than eyeballed.
//
// THE BUG THIS EXISTS FOR. Reported as "the coach cards' top edges are flush
// against or cut off by the container boundary". A horizontal sliver hands each
// child a TIGHT cross-axis height, so every tile was exactly the strip's 96dp
// tall with its 66dp block slot pinned to the top and 10dp of dead space stranded
// at the bottom. A 58dp car body centred in that slot leaves 4dp of headroom, and
// a SELECTED tile spends more than that — it scales 1.07 and slides up 0.055 of
// its height — so its painted top landed at about -1.4dp. A scrollable clips by
// default, so the nudge, the `Positioned(top: -5)` report badge and the whole
// 26-blur selection glow were cut off square along the top edge.
//
// WHY A TEST AND NOT A SCREENSHOT. Three of the six things that had to be checked
// — the glow, the badge, and the tile mid-transition — are only wrong for the
// ~160ms the scale/slide is running, and only by a couple of dp. A screenshot
// cannot catch that reliably and an animation cannot be paused by eye. Everything
// below is a measurement of the rendered geometry at named frames, so a regression
// fails with a number instead of an opinion.
//
// WHAT IS DELIBERATELY NOT ASSERTED. The glow itself. A BoxShadow paints outside
// its box without affecting layout, so no rect can describe it; what is asserted
// instead is the property that lets it escape — `clipBehavior: Clip.none` on the
// list — plus the headroom that keeps every HARD element inside the strip.
//
// The fixture is 16525 CAPE SBC EXPRESS, the reported train.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/coach_report_service.dart';
import 'package:my_train/models/coach_condition_report.dart';
import 'package:my_train/screens/coach_position_screen.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/coach_report_chips.dart';

/// The reported rake. It carries no ENG entry, so the strip draws a synthetic loco
/// block at the head — the same sequence coach_strip_scaling_test.dart uses.
const String _sequence = 'LPR-GEN-GEN-A2-A1-H1-B5-B4-B3-B2-B1-M1-S7-S6-S5-S4-'
    'S3-S2-S1-GEN-GEN-SLRD';

/// Every carriage code in [_sequence], for the sweep over resting tiles. GEN
/// appears four times and is measured at each occurrence.
const List<String> _codes = [
  'LPR', 'GEN', 'A2', 'A1', 'H1', 'B5', 'B4', 'B3', 'B2', 'B1', 'M1', //
  'S7', 'S6', 'S5', 'S4', 'S3', 'S2', 'S1', 'SLRD',
];

const String _journeyDate = '2026-08-14';

/// The strip's geometry, restated here so a failure reads as a broken invariant
/// rather than a mystery number. Mirrors the constants in
/// coach_position_screen.dart, which are private.
const double _stripHeight = 96;
const double _headroom = 10;
const double _blockSlot = 66;
const double _bodyHeight = 58;

/// Where a RESTING car body's top sits, measured down from the strip's top edge:
/// the list's top padding, plus the centring of a 58dp body in a 66dp slot.
const double _restingBodyTop = _headroom + (_blockSlot - _bodyHeight) / 2; // 14

/// What a SELECTED tile spends out of the headroom: the 1.07 scale lifts its top
/// by ~2dp and the 0.055 slide by a further ~3.4dp.
const double _selectionLift = 5.5;

/// The report badge hangs 5dp above the body's top edge (`Positioned(top: -5)`).
const double _badgeOverhang = 5;

/// Feeds fixed reports to the screen so a badge actually renders. Without this the
/// service tries Supabase, returns nothing, and the badge — one of the things that
/// was being clipped — would never be built.
class _FakeCoachReportService extends CoachReportService {
  _FakeCoachReportService(super.ref, this._reports);

  final List<CoachConditionReport> _reports;

  @override
  Future<List<CoachConditionReport>> fetch({
    required String trainNumber,
    required String journeyDate,
    Duration window = kCoachReportWindow,
    DateTime? now,
  }) async =>
      _reports;
}

CoachConditionReport _report(String coach, CoachReportCategory category) =>
    CoachConditionReport(
      coachCode: coach,
      category: category,
      createdAt: DateTime.now().subtract(const Duration(minutes: 8)),
    );

/// Reports on one tile near the head of the strip (A2, the coach the reported
/// screenshot had selected) and one further along (S3), so badge containment is
/// exercised both selected and at rest.
final List<CoachConditionReport> _reports = [
  _report('A2', CoachReportCategory.washroom),
  _report('A2', CoachReportCategory.smell),
  _report('S3', CoachReportCategory.washroom),
];

Widget _host({
  double textScale = 1.0,
  bool dark = true,
  String? journeyDate = _journeyDate,
}) {
  return ProviderScope(
    overrides: [
      coachReportServiceProvider.overrideWith(
        (ref) => _FakeCoachReportService(ref, _reports),
      ),
    ],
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
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: CoachPositionScreen(
            trainNumber: '16525',
            trainName: 'CAPE SBC EXPRESS',
            coachPosition: _sequence,
            // Without a date the report feature stays inert and no badge is built.
            journeyDate: journeyDate,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  double width = 393,
  double textScale = 1.0,
  String? journeyDate = _journeyDate,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_host(textScale: textScale, journeyDate: journeyDate));
  // Long enough for the report fetch to land and the entry animations to finish.
  // pumpAndSettle is avoided for the same reason the other strip tests avoid it.
  await tester.pump(const Duration(milliseconds: 600));
}

/// The strip's scrollable. Its rect IS the box that was doing the clipping, so
/// every clearance below is measured against it.
final Finder _strip = find.byWidgetPredicate(
  (w) => w is ListView && w.scrollDirection == Axis.horizontal,
  description: "the coach strip's horizontal list",
);

/// The car body of one tile: the nearest [Container] ancestor of its code label.
/// Same idiom as coach_strip_scaling_test.dart.
Finder _body(Finder codeText) =>
    find.ancestor(of: codeText, matching: find.byType(Container)).first;

/// The union of one car's two bogies — the 12x3 blocks at the bottom of the body.
/// This is what "the wheels" means when the rail is checked against them.
Rect _wheels(WidgetTester tester, Finder body) {
  final candidates = find.descendant(of: body, matching: find.byType(Container));
  Rect? union;
  for (var i = 0; i < candidates.evaluate().length; i++) {
    final r = tester.getRect(candidates.at(i));
    if ((r.height - 3).abs() < 0.5 && (r.width - 12).abs() < 0.5) {
      union = union == null ? r : union.expandToInclude(r);
    }
  }
  expect(union, isNotNull, reason: 'no bogies found under the car body');
  return union!;
}

/// The rail line and its ties: the one [IgnorePointer] inside the strip's stack.
Finder _rail() {
  final stack = find.ancestor(of: _strip, matching: find.byType(Stack)).first;
  return find.descendant(of: stack, matching: find.byType(IgnorePointer)).first;
}

/// Clears the strip's selection.
///
/// `initState` picks the first non-engine, non-power-car coach "purely so the
/// strip opens on something" — on this rake LPR is a parcel van, so the opening
/// pick is the GEN behind it — and a selected tile sits 5.4dp higher than a
/// resting one. Measuring every tile in ONE state means clearing that.
///
/// TWO TAPS ON THE SAME TILE, so this does not depend on which coach the screen
/// happened to pick: `_select` toggles, so the first tap selects LPR (whatever was
/// selected before is released) and the second releases LPR.
Future<void> _deselectAll(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.tap(find.text('LPR'));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  // ---------------------------------------------------------------------------
  // 1. Resting tiles
  // ---------------------------------------------------------------------------
  group('a resting car body clears the top of the strip', () {
    testWidgets('at the head of the list', (tester) async {
      await _pump(tester);
      await _deselectAll(tester);

      final strip = tester.getRect(_strip);
      expect(strip.height, moreOrLessEquals(_stripHeight, epsilon: 0.5),
          reason: 'the headroom was supposed to come out of the 10dp already '
              'wasted at the bottom, not grow the strip');

      var measured = 0;
      for (final code in _codes) {
        final finder = find.text(code);
        for (var i = 0; i < finder.evaluate().length; i++) {
          final body = tester.getRect(_body(finder.at(i)));
          final clearance = body.top - strip.top;
          measured++;

          expect(clearance, greaterThan(0),
              reason: '$code is clipped by the top of the strip');
          // The resting clearance has to be large enough to absorb what
          // SELECTING the tile spends, plus the badge that hangs above it —
          // otherwise the bug returns the moment someone taps.
          expect(clearance,
              greaterThanOrEqualTo(_selectionLift + _badgeOverhang - 0.1),
              reason: '$code rests ${clearance.toStringAsFixed(1)}dp below the '
                  'top edge, which selection alone would spend');
          expect(clearance, moreOrLessEquals(_restingBodyTop, epsilon: 0.5),
              reason: '$code sits at ${clearance.toStringAsFixed(1)}dp, not the '
                  '${_restingBodyTop}dp the geometry specifies');
        }
      }
      expect(measured, greaterThan(3),
          reason: 'the sweep measured almost nothing — the finders are wrong, '
              'not the layout');
    });

    testWidgets('and at the tail, after scrolling to the last coach',
        (tester) async {
      // The clearance comes from the list's padding, which applies to every child
      // — but a lazily built tile is the case where a geometry assumption usually
      // breaks, so the end of the list is measured rather than assumed.
      await _pump(tester);
      await _deselectAll(tester);
      await tester.drag(_strip, const Offset(-2000, 0));
      await tester.pump(const Duration(milliseconds: 600));

      final strip = tester.getRect(_strip);
      final last = find.text('SLRD');
      expect(last, findsOneWidget,
          reason: 'the drag did not reach the end of the rake');

      final body = tester.getRect(_body(last));
      expect(body.top - strip.top, moreOrLessEquals(_restingBodyTop, epsilon: 0.5),
          reason: 'the last tile does not get the same headroom as the first');

      // And nothing at the tail spills out of the bottom either: the tile is
      // 66 + 6 + 14 = 86dp and the strip is 96 with 10 now spent above it, so it
      // fits exactly.
      final tile = tester.getRect(
        find.ancestor(of: last, matching: find.byType(GestureDetector)).first,
      );
      expect(tile.bottom, lessThanOrEqualTo(strip.bottom + 0.5),
          reason: 'the tile now overhangs the bottom of the strip');
    });
  });

  // ---------------------------------------------------------------------------
  // 2. The selected tile, DURING the transition
  // ---------------------------------------------------------------------------
  group('the selected tile', () {
    testWidgets('stays inside the strip on every frame of its scale and slide',
        (tester) async {
      await _pump(tester);
      final restingTop = tester.getRect(_body(find.text('A2'))).top -
          tester.getRect(_strip).top;

      await tester.tap(find.text('A2'));
      await tester.pump(); // the frame the animation starts on

      var tightest = double.infinity;
      // The scale and slide run 160ms; sampling to 240ms covers the settle too.
      for (var elapsed = 0; elapsed <= 240; elapsed += 20) {
        // RE-MEASURED EVERY FRAME, ON PURPOSE. Selecting a coach rewrites the
        // header above the strip, which moves the strip itself by ~12dp on this
        // rake. A clearance is a same-frame relationship; comparing this frame's
        // tile against the pre-tap strip measures the page scrolling, not clipping.
        final strip = tester.getRect(_strip);
        final clearance = tester.getRect(_body(find.text('A2'))).top - strip.top;
        tightest = clearance < tightest ? clearance : tightest;

        expect(clearance, greaterThan(0),
            reason: 'A2 crossed the top of the strip ${elapsed}ms into the '
                'transition — ${clearance.toStringAsFixed(1)}dp',);
        // The badge hangs 5dp above the body, so the body alone clearing the edge
        // is not enough.
        expect(clearance, greaterThan(_badgeOverhang),
            reason: 'A2 left no room for its badge ${elapsed}ms in — '
                '${clearance.toStringAsFixed(1)}dp',);
        await tester.pump(const Duration(milliseconds: 20));
      }

      // GUARDS THE TEST AGAINST ITSELF. If selection ever stops moving the tile,
      // every assertion above would pass while measuring nothing.
      expect(tightest, lessThan(restingTop - 3),
          reason: 'the tile never rose during the transition, so the frames '
              'above proved nothing');
      // And the lift is what the geometry says it is, not more.
      expect(restingTop - tightest, lessThan(_selectionLift + 1.5),
          reason: 'selection lifted the tile further than the headroom was '
              'sized for');
    });

    testWidgets('its report badge is never clipped, resting or selected',
        (tester) async {
      await _pump(tester);

      // A2 carries two reports. S3's report is further down the rake and its tile
      // is not built yet, which is why this is `findsWidgets` rather than a count.
      expect(find.byType(CoachReportBadge), findsWidgets,
          reason: 'no badge was built, so nothing here is being tested');
      final restingClearance = tester.getRect(find.byType(CoachReportBadge)).top -
          tester.getRect(_strip).top;
      expect(restingClearance, greaterThan(0),
          reason: 'the badge is clipped before anything is even selected');

      await tester.tap(find.text('A2'));
      await tester.pump();

      for (var elapsed = 0; elapsed <= 240; elapsed += 20) {
        // Same-frame measurement; see the note in the test above.
        final strip = tester.getRect(_strip);
        final badge = tester.getRect(find.byType(CoachReportBadge).first);
        expect(badge.top, greaterThan(strip.top),
            reason: 'the badge was cut off ${elapsed}ms into the transition — '
                '${(badge.top - strip.top).toStringAsFixed(1)}dp',);
        expect(badge.bottom, lessThan(strip.bottom),
            reason: 'the badge escaped the bottom of the strip');
        await tester.pump(const Duration(milliseconds: 20));
      }
    });

    testWidgets('four coaches in sequence, none of them clipped mid-transition',
        (tester) async {
      // Tapping through is the reported gesture: the previous tile is animating
      // back down while the new one animates up, and both are measured on the
      // same frames. 768dp so all four are on screen without scrolling; the
      // vertical geometry under test does not depend on the width.
      await _pump(tester, width: 768);

      for (final code in ['A2', 'H1', 'B4', 'A1']) {
        final target = find.text(code);
        expect(target, findsOneWidget, reason: '$code is not on screen to tap');
        await tester.tap(target);
        await tester.pump();

        for (var elapsed = 0; elapsed <= 200; elapsed += 25) {
          // Same-frame strip rect: selecting rewrites the header above the strip,
          // so the strip moves between taps.
          final strip = tester.getRect(_strip);
          // Every tile in the strip, not just the one tapped — the outgoing one
          // is animating too.
          for (final other in ['A2', 'H1', 'B4', 'A1']) {
            final body = tester.getRect(_body(find.text(other)));
            expect(body.top, greaterThan(strip.top),
                reason: '$other was clipped ${elapsed}ms after $code was '
                    'selected',);
          }
          await tester.pump(const Duration(milliseconds: 25));
        }
      }

      expect(tester.takeException(), isNull,
          reason: 'tapping through the strip threw');
    });
  });

  // ---------------------------------------------------------------------------
  // 3. The rail
  // ---------------------------------------------------------------------------
  group('the rail line', () {
    testWidgets('still runs under the wheels, not across the car body',
        (tester) async {
      // THE COST OF THE FIX, PINNED. The rail is a sibling of the list inside the
      // strip's Stack, positioned by hand — so padding the list down by the
      // headroom moves the tiles and leaves the rail where it was. Before the
      // rail was offset to match, it sat 9dp ABOVE the bogies, drawn across the
      // lower third of every car.
      await _pump(tester);

      final body = tester.getRect(_body(find.text('A2')));
      final wheels = _wheels(tester, _body(find.text('A2')));
      final rail = tester.getRect(_rail());

      expect(rail.top, greaterThan(wheels.bottom),
          reason: 'the rail is drawn across the car body: rail at '
              '${rail.top.toStringAsFixed(1)}, wheels end at '
              '${wheels.bottom.toStringAsFixed(1)}');
      // Hugs the underside of the body, which is where it sat before the
      // headroom existed (body bottom 62, rail 63).
      expect(rail.top - body.bottom, inInclusiveRange(0, 2),
          reason: 'the rail detached from the car: '
              '${(rail.top - body.bottom).toStringAsFixed(1)}dp below the body');
    });
  });

  // ---------------------------------------------------------------------------
  // 4. The strip's own box
  // ---------------------------------------------------------------------------
  group('the strip', () {
    testWidgets('reserves exactly the headroom the tiles need, and no more',
        (tester) async {
      await _pump(tester);
      final strip = tester.getRect(_strip);
      final tile = tester.getRect(
        find
            .ancestor(of: find.text('A2'), matching: find.byType(GestureDetector))
            .first,
      );

      // 96 - 86 = 10, all of it above the tile. This is the assertion that the
      // fix came out of the dead space at the bottom rather than being added to
      // the strip, which is what keeps the header above and the card below where
      // they were.
      expect(tile.top - strip.top, moreOrLessEquals(_headroom, epsilon: 0.5),
          reason: 'the headroom above the tiles is not ${_headroom}dp');
      expect(strip.bottom - tile.bottom, lessThanOrEqualTo(0.5),
          reason: 'there is still dead space at the bottom of the strip, so the '
              'headroom was added to its height instead of moved');
    });

    testWidgets('does not clip, so the selection glow can read as light',
        (tester) async {
      // A shadow paints outside its box without affecting layout, so there is no
      // rect to measure. The property is the assertion.
      await _pump(tester);
      final list = tester.widget<ListView>(_strip);
      expect(list.clipBehavior, Clip.none,
          reason: 'the list clips again, which is what cut the 26-blur selection '
              'glow off square along the top edge');
    });

    testWidgets('holds its headroom at 1.0x and at the strip ceiling of 1.5x',
        (tester) async {
      // The tile's outer height is fixed slots — 66 + 6 + 14 — so text scale
      // cannot change it. This is here because the tile now gets a TIGHT 86dp
      // instead of 96dp, which removed the slack that was hiding any drift.
      //
      // REPORTS OFF FOR THIS ONE, DELIBERATELY. At 1.5x with a journey date the
      // screen throws "A RenderFlex overflowed by 81 pixels on the right" from the
      // crowdsourced-report card BELOW the strip, and a widget test fails on any
      // recorded exception. That card is untouched by this fix and is horizontal
      // overflow, not top clipping; it is flagged separately rather than silently
      // swallowed here. With the feature inert the strip is the only thing left to
      // account for — and it records nothing, which is the assertion.
      for (final scale in <double>[1.0, 1.5]) {
        await _pump(tester, textScale: scale, journeyDate: null);
        expect(tester.takeException(), isNull,
            reason: 'the strip itself overflowed at ${scale}x');

        final strip = tester.getRect(_strip);
        final body = tester.getRect(_body(find.text('A2')));
        expect(body.top - strip.top,
            moreOrLessEquals(_restingBodyTop, epsilon: 0.5),
            reason: 'the headroom moved at ${scale}x text');
      }
    });

    testWidgets('the report card below it is what overflows at 1.5x, not the strip',
        (tester) async {
      // RECORDS THE OUT-OF-SCOPE BUG rather than leaving it as a silent
      // `takeException()` in the test above. If someone fixes the report card,
      // this fails and the note above can go.
      await _pump(tester, textScale: 1.5);
      final thrown = tester.takeException();
      expect(thrown, isA<FlutterError>(),
          reason: 'the 1.5x overflow from the report card is gone — remove the '
              'workaround in the test above');
      expect(thrown.toString(), contains('overflowed'));

      // And it does not disturb the strip: same headroom as at 1.0x.
      final strip = tester.getRect(_strip);
      final body = tester.getRect(_body(find.text('A2')));
      expect(body.top - strip.top,
          moreOrLessEquals(_restingBodyTop, epsilon: 0.5));
    });
  });
}
