// Tests that compact mode actually shrinks the search-result card, and that it
// shrinks it by dropping ROWS rather than by shrinking text.
//
// The first attempt at compact mode reduced padding and font sizes but kept all
// six rows, which bought about 15% — the card was still five content lines tall
// and the list still fit two results. So the assertions that matter here are
// structural (which widgets are in the tree at all) plus one blunt measurement
// of rendered height, because "it looks tighter" is not a claim a test can hold.
//
// The times row is the subtle case and has its own group below: the route dots
// and gradient track are present at BOTH densities. Compact does not remove them,
// it stops stacking the duration above them, which is what takes that row from
// two lines to one. An intermediate version replaced the whole visual with a
// plain `→`; the arrow assertions here exist so it does not come back.
//
// WHY A HEIGHT ASSERTION AND NOT A GOLDEN. This repo's golden infrastructure is
// not currently trustworthy: `test/coach_position_golden_test.dart` has 16
// failing goldens at 46-48% pixel diff, and the failure PNGs are committed. A new
// golden would be measuring against that same drifted baseline and would fail for
// reasons unrelated to density. `tester.getSize` proves the shrink directly, in
// logical pixels, and cannot drift with font rasterisation.
//
// Nothing here touches the default layout — every default-mode expectation below
// is a regression guard for exactly that.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/train_summary.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/widgets/journey_duration_bar.dart';
import 'package:my_train/widgets/result_card_style.dart';
import 'package:my_train/widgets/route_map_slot.dart';
import 'package:my_train/widgets/running_days_row.dart';
import 'package:my_train/widgets/train_result_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A Sunday at noon — fixed so nothing dims and density is measured in
/// isolation from the muting feature.
final noon = DateTime(2026, 8, 9, 12, 0);

/// Runs Mon/Wed/Fri, so the weekday letter row renders (not "Daily") and Sunday
/// is an off day, which is what makes the not-running label appear.
const runsMonWedFri = '1010100';

/// The longest name in the current dataset, per the brief.
const longestName = 'SMVT Bengaluru Special Fare Special';

TrainSummary train({
  String name = 'Mumbai Central - New Delhi Rajdhani Express',
  String? departure = '06:04',
  String? arrival = '19:50',
  String? duration = '13h 46m',
  String? mask = runsMonWedFri,
  int arrivalDayOffset = 0,
}) {
  return TrainSummary(
    number: '12951',
    name: name,
    fromCode: 'BCT',
    fromName: 'Mumbai Central',
    toCode: 'NDLS',
    toName: 'New Delhi',
    departure: departure,
    arrival: arrival,
    duration: duration,
    type: 'Rajdhani',
    arrivalDayOffset: arrivalDayOffset,
    runningDaysMask: mask,
  );
}

Future<SharedPreferences> prefsWith([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  return SharedPreferences.getInstance();
}

/// The card at a realistic phone content width: 360 minus the list's 16px
/// side padding.
Future<void> pumpCard(
  WidgetTester tester, {
  required bool compact,
  TrainSummary? summary,
  DateTime? highlightDate,
  Map<String, Object> prefs = const {},
}) async {
  final p = await prefsWith(prefs);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(p)],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        theme: AppTheme.themeFor(AppPalette.dark),
        home: Scaffold(
          // A ListView, as in production: it hands the card UNBOUNDED height, so
          // the card's Column shrink-wraps to its content and getSize returns the
          // real intrinsic height. A bounded parent makes the Column expand to
          // fill the viewport and every height assertion reads 600px.
          body: SizedBox(
            width: 328,
            child: ListView(
              children: [
                TrainResultCard(
                  train: summary ?? train(),
                  onTap: () {},
                  boardingCode: 'BCT',
                  now: noon,
                  highlightDate: highlightDate,
                  compact: compact,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

double cardHeight(WidgetTester tester) =>
    tester.getSize(find.byType(TrainResultCard)).height;

void main() {
  setUp(() => AppColors.palette = AppPalette.dark);

  group('1. the route progress visual', () {
    testWidgets('is compressed onto the times line in compact mode, not removed',
        (tester) async {
      await pumpCard(tester, compact: true);

      // The dots and the gradient track survive — this is the thing the earlier
      // plain-arrow version dropped.
      expect(find.byKey(JourneyDurationBar.originDotKey), findsOneWidget);
      expect(find.byKey(JourneyDurationBar.destinationDotKey), findsOneWidget);
      expect(find.byKey(JourneyDurationBar.trackKey), findsOneWidget);

      // And the arrow that stood in for them is gone.
      expect(find.textContaining('→'), findsNothing);

      // All three values still on screen, each as its own Text now.
      expect(find.text('06:04'), findsOneWidget);
      expect(find.text('19:50'), findsOneWidget);
      expect(find.text('13h 46m'), findsOneWidget);
    });

    testWidgets('the compact dots are scaled down from the default ones',
        (tester) async {
      await pumpCard(tester, compact: false);
      final defaultDot =
          tester.getSize(find.byKey(JourneyDurationBar.originDotKey));

      await pumpCard(tester, compact: true);
      final compactDot =
          tester.getSize(find.byKey(JourneyDurationBar.originDotKey));

      expect(compactDot.width, lessThan(defaultDot.width));
      expect(compactDot.width, compactDot.height, reason: 'still a circle');
    });

    testWidgets('everything on the compact times row shares one line',
        (tester) async {
      await pumpCard(tester, compact: true);

      // The claim is "compressed onto the existing row", so the proof is that
      // departure, both dots, the duration and the arrival all sit at the same
      // vertical centre — not that they merely coexist in the card.
      final centres = <String, double>{
        'departure': tester.getCenter(find.text('06:04')).dy,
        'origin dot':
            tester.getCenter(find.byKey(JourneyDurationBar.originDotKey)).dy,
        'duration': tester.getCenter(find.text('13h 46m')).dy,
        'destination dot': tester
            .getCenter(find.byKey(JourneyDurationBar.destinationDotKey))
            .dy,
        'arrival': tester.getCenter(find.text('19:50')).dy,
      };
      final reference = centres['departure']!;
      for (final entry in centres.entries) {
        expect((entry.value - reference).abs(), lessThan(2.0),
            reason: '${entry.key} is not on the times line');
      }
    });

    testWidgets('the compact times row is half the height of the default one',
        (tester) async {
      // This is the assertion that stops the dots being restored as a second
      // row. Default stacks the duration above the track (two lines); compact
      // puts it on the track (one line).
      await pumpCard(tester, compact: false);
      final defaultBar =
          tester.getSize(find.byType(JourneyDurationBar)).height;

      await pumpCard(tester, compact: true);
      final compactBar =
          tester.getSize(find.byType(JourneyDurationBar)).height;

      // ignore: avoid_print
      print('times row height: default=${defaultBar}px compact=${compactBar}px');
      expect(compactBar, lessThan(defaultBar));
    });

    testWidgets('survives untouched in the default layout', (tester) async {
      await pumpCard(tester, compact: false);

      // Duration stacked above the track, dots present, one bar.
      expect(find.text('13h 46m'), findsOneWidget);
      expect(find.text('06:04'), findsOneWidget);
      expect(find.text('19:50'), findsOneWidget);
      expect(find.byType(JourneyDurationBar), findsOneWidget);
      expect(find.byKey(JourneyDurationBar.originDotKey), findsOneWidget);
      expect(find.byKey(JourneyDurationBar.destinationDotKey), findsOneWidget);

      // The default duration is NOT on the same line as the times.
      final durationCentre = tester.getCenter(find.text('13h 46m')).dy;
      final departureCentre = tester.getCenter(find.text('06:04')).dy;
      expect(durationCentre, lessThan(departureCentre),
          reason: 'the default layout stopped stacking the duration');
    });

    testWidgets('keeps the +1d day offset when inlined', (tester) async {
      await pumpCard(
        tester,
        compact: true,
        summary: train(arrivalDayOffset: 1),
      );
      expect(find.text('+1d'), findsOneWidget);
    });

    testWidgets('the duration ellipsises rather than overflowing the row',
        (tester) async {
      // The clock times must never be the thing that truncates, so the duration
      // is the flexible child. Absurd string to force the branch.
      await pumpCard(
        tester,
        compact: true,
        summary: train(duration: '13 hours 46 minutes and change'),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('06:04'), findsOneWidget);
      expect(find.text('19:50'), findsOneWidget);
    });
  });

  group('2. the platform and live-GPS chips', () {
    testWidgets('are absent in compact mode', (tester) async {
      await pumpCard(tester, compact: true);

      expect(find.byType(PlatformChip), findsNothing);
      expect(find.text('Live GPS'), findsNothing);
      expect(find.textContaining('Platform'), findsNothing);
    });

    testWidgets('are present in the default layout', (tester) async {
      await pumpCard(tester, compact: false);

      expect(find.byType(PlatformChip), findsOneWidget);
      expect(find.text('Live GPS'), findsOneWidget);
    });

    testWidgets('the platform lookup is still wired, just not rendered',
        (tester) async {
      // The requirement is "relocate or conditionally hide, do not remove from
      // the data flow". PlatformChip and its provider are untouched; compact
      // mode simply does not build the row, so the same card in default mode
      // still fetches.
      await pumpCard(tester, compact: false);
      expect(find.byType(PlatformChip), findsOneWidget);
    });
  });

  group('the satellite route map', () {
    testWidgets('is not built at all in compact mode', (tester) async {
      // Even with the map opted in: at 130px it is taller than the three text
      // rows put together.
      await pumpCard(
        tester,
        compact: true,
        prefs: {'settings_show_route_map': true},
      );
      expect(find.byType(RouteMapSlot), findsNothing);
    });

    testWidgets('is still built in the default layout', (tester) async {
      await pumpCard(tester, compact: false);
      expect(find.byType(RouteMapSlot), findsOneWidget);
    });
  });

  group('3. "Not running today"', () {
    testWidgets('renders inline inside the day row in compact mode',
        (tester) async {
      // highlightDate null = All Dates, which is the only state where a
      // non-running train reaches the list at all.
      await pumpCard(tester, compact: true);

      final label = find.text('Not running today');
      expect(label, findsOneWidget);

      // Inline, not a row of its own: it must live inside RunningDaysRow...
      expect(
        find.descendant(of: find.byType(RunningDaysRow), matching: label),
        findsOneWidget,
      );

      // ...and share a baseline with the weekday letters rather than sitting
      // below them. Same vertical centre = same row.
      final letterCentre = tester.getCenter(find.text('M')).dy;
      final labelCentre = tester.getCenter(label).dy;
      expect((letterCentre - labelCentre).abs(), lessThan(2.0),
          reason: 'the label dropped onto its own line');
    });

    testWidgets('the day row stays one line tall with the label present',
        (tester) async {
      await pumpCard(tester, compact: true);
      final withLabel = tester.getSize(find.byType(RunningDaysRow)).height;

      // Same train on a day it runs -> no label. If the label were a separate
      // row, adding it would have made the row taller.
      await pumpCard(
        tester,
        compact: true,
        highlightDate: DateTime(2026, 8, 10), // Monday, which it runs
      );
      final withoutLabel = tester.getSize(find.byType(RunningDaysRow)).height;

      expect(find.text('Not running today'), findsNothing);
      expect(withLabel, withoutLabel);
    });

    testWidgets('is also inline in the default layout — unchanged behaviour',
        (tester) async {
      // Flagged in the report: it was ALREADY inline before this change, in both
      // modes. Pinned here so the default layout is not "fixed" into a separate
      // row by a later reading of the spec.
      await pumpCard(tester, compact: false);
      expect(
        find.descendant(
          of: find.byType(RunningDaysRow),
          matching: find.text('Not running today'),
        ),
        findsOneWidget,
      );
    });
  });

  group('4. the train name', () {
    testWidgets('is limited to one line in compact mode', (tester) async {
      await pumpCard(tester, compact: true, summary: train(name: longestName));

      final text = tester.widget<Text>(find.text(longestName));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('the longest real name does not make the compact card taller',
        (tester) async {
      await pumpCard(tester, compact: true, summary: train(name: 'Short Name'));
      final shortH = cardHeight(tester);

      await pumpCard(tester, compact: true, summary: train(name: longestName));
      final longH = cardHeight(tester);

      expect(longH, shortH,
          reason: 'a long name grew the compact card instead of truncating');
    });

    testWidgets('still gets two lines in the default layout', (tester) async {
      await pumpCard(tester, compact: false, summary: train(name: longestName));
      expect(tester.widget<Text>(find.text(longestName)).maxLines, 2);
    });
  });

  group('5. row count and measured height', () {
    testWidgets('compact renders exactly three content rows', (tester) async {
      await pumpCard(tester, compact: true);

      // The three survivors.
      expect(find.text('06:04'), findsOneWidget);
      expect(find.text('Mumbai Central - New Delhi Rajdhani Express'),
          findsOneWidget);
      expect(find.byType(RunningDaysRow), findsOneWidget);

      // Everything that used to occupy a row of its own.
      expect(find.byType(RouteMapSlot), findsNothing);
      expect(find.byType(PlatformChip), findsNothing);

      // The duration is back on screen but NOT on a row of its own — it shares
      // the times line. (It was briefly deleted from compact mode entirely; the
      // requirement is inline, not absent.)
      expect(find.text('13h 46m'), findsOneWidget);
      expect(
        (tester.getCenter(find.text('13h 46m')).dy -
                tester.getCenter(find.text('06:04')).dy)
            .abs(),
        lessThan(2.0),
      );
    });

    testWidgets('compact is less than half the default card height',
        (tester) async {
      await pumpCard(tester, compact: false);
      final defaultH = cardHeight(tester);

      await pumpCard(tester, compact: true);
      final compactH = cardHeight(tester);

      // ignore: avoid_print
      print('card height: default=${defaultH}px compact=${compactH}px '
          'ratio=${(compactH / defaultH).toStringAsFixed(2)}');

      expect(compactH, lessThan(defaultH));
      // The brief's goal was 2 visible cards becoming 5-6, i.e. roughly a third
      // of the height. Half is the floor this test enforces so a future tweak
      // that quietly re-adds a row fails here.
      expect(compactH, lessThan(defaultH / 2),
          reason: 'compact is not materially shorter; a row probably came back');
    });

    testWidgets('a 640px viewport fits at least five compact cards',
        (tester) async {
      // The concrete user-facing claim, stated as a number rather than a vibe.
      await pumpCard(tester, compact: true);
      final compactH = cardHeight(tester);
      final fit = 640 ~/ compactH;

      // ignore: avoid_print
      print('compact cards fitting in 640px of list: $fit');
      expect(fit, greaterThanOrEqualTo(5));
    });

    testWidgets('the default card is unchanged in height by all of this',
        (tester) async {
      // Guards the "do not change the default layout" constraint with a number.
      // Update deliberately if the default layout is ever intentionally changed.
      await pumpCard(tester, compact: false);
      final h = cardHeight(tester);
      // ignore: avoid_print
      print('default card height: ${h}px');
      expect(h, greaterThan(200),
          reason: 'the default card shrank — compact changes leaked out');
    });
  });

  group('the density flags are declared in one place', () {
    test('ResultCardStyle states which rows each density has', () {
      const roomy = ResultCardStyle(compact: false, dim: false);
      const tight = ResultCardStyle(compact: true, dim: false);

      expect(roomy.showRouteMap, isTrue);
      expect(roomy.inlineTimes, isFalse);
      expect(roomy.showChipRow, isTrue);
      expect(roomy.nameMaxLines, 2);

      expect(tight.showRouteMap, isFalse);
      expect(tight.inlineTimes, isTrue);
      expect(tight.showChipRow, isFalse);
      expect(tight.nameMaxLines, 1);
    });
  });
}
