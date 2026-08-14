// Tests the two search-results changes that shipped together but are
// deliberately NOT wired together:
//
//   1. Past-departure muting — always on. A train whose scheduled departure for
//      the date you are looking at has already gone renders in muted text.
//   2. Compact density — on by default, opt-out in Settings › Search results.
//
// The single most important assertion in this file is that (2) does not gate
// (1): the rider who never opens Settings is exactly the rider who most needs to
// not be sent running for a train that left twenty minutes ago. See the "the
// density toggle does not gate the dimming" group.
//
// The decision logic is tested exhaustively as a pure function because that is
// where the date arithmetic can be wrong in ways a screenshot will not reveal —
// a future-dated search must never dim, and "All Dates" must never claim a
// departure has passed when the same service runs again tomorrow.
//
// SCOPE NOTE: `TrainResultsScreen` cannot be pumped here. It reads its data from
// `const trainRepository` (train_repository.dart:552), a const library global
// rather than a provider, so there is no seam to inject a fake through. What is
// covered instead is the exact pair the private `_TrainCard` composes —
// `ResultDimState.of(...)` feeding a `ResultCardStyle` into the public card
// widgets — via `styleFor()` below, which mirrors the card's three wiring lines.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/app_settings_controller.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/train_summary.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/utils/departure_status.dart';
import 'package:my_train/widgets/journey_duration_bar.dart';
import 'package:my_train/widgets/result_card_style.dart';
import 'package:my_train/widgets/running_days_row.dart';
import 'package:my_train/widgets/train_number_tag.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixed calendar anchors. Asserted in the first test so a wrong weekday cannot
// silently invalidate every "not running today" case below.
final sunday = DateTime(2026, 8, 9, 12, 0);
final monday = DateTime(2026, 8, 10, 12, 0);
final tuesday = DateTime(2026, 8, 11, 12, 0);

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday-first mask. `runsMonWedFri` excludes Sunday and Tuesday.
const runsMonWedFri = '1010100';
const runsDailyMask = '1111111';

TrainSummary train({
  String? departure = '14:46',
  String? arrival = '07:00',
  String? duration = '16h 14m',
  String? mask = runsDailyMask,
  String? daysLabel,
  String number = '12951',
  String name = 'Mumbai Central - New Delhi Rajdhani Express',
}) {
  return TrainSummary(
    number: number,
    name: name,
    fromCode: 'BCT',
    fromName: 'Mumbai Central',
    toCode: 'NDLS',
    toName: 'New Delhi',
    departure: departure,
    arrival: arrival,
    duration: duration,
    daysLabel: daysLabel,
    type: 'Rajdhani',
    runningDaysMask: mask,
  );
}

/// The same three lines `_TrainCard.build` runs, so a widget assertion here is
/// an assertion about what the card renders.
ResultCardStyle styleFor(
  TrainSummary t, {
  required DateTime? searchedDate,
  required DateTime now,
  bool compact = false,
}) {
  final dim = ResultDimState.of(train: t, searchedDate: searchedDate, now: now);
  return ResultCardStyle(compact: compact, dim: dim.isDim);
}

Widget host(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      theme: AppTheme.themeFor(AppPalette.dark),
      home: Scaffold(body: child),
    ),
  );
}

Future<SharedPreferences> prefsWith([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  return SharedPreferences.getInstance();
}

Future<ProviderContainer> containerWithPrefs([
  Map<String, Object> initial = const {},
]) async {
  final prefs = await prefsWith(initial);
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

Color? colorOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

double? fontSizeOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.fontSize;

void main() {
  setUp(() => AppColors.palette = AppPalette.dark);

  group('the calendar fixtures', () {
    test('are the weekdays the rest of this file assumes', () {
      expect(sunday.weekday, DateTime.sunday);
      expect(monday.weekday, DateTime.monday);
      expect(tuesday.weekday, DateTime.tuesday);
      // The mask is Monday-first, so index 0 is Monday. Sunday and Tuesday must
      // be the "off" days for the not-running cases to mean anything.
      final t = train(mask: runsMonWedFri);
      expect(t.runsOnWeekday(DateTime.monday), isTrue);
      expect(t.runsOnWeekday(DateTime.tuesday), isFalse);
      expect(t.runsOnWeekday(DateTime.sunday), isFalse);
    });
  });

  group('clockMinutes', () {
    test('parses a 24-hour clock string', () {
      expect(clockMinutes('00:00'), 0);
      expect(clockMinutes('14:46'), 14 * 60 + 46);
      expect(clockMinutes('9:05'), 9 * 60 + 5);
      expect(clockMinutes('23:59'), 23 * 60 + 59);
    });

    test('returns null rather than 0 for absent and sentinel times', () {
      // The distinction matters: 0 would read as midnight, which is "already
      // departed" for every search made after 00:00.
      expect(clockMinutes(null), isNull);
      expect(clockMinutes('--:--'), isNull);
      expect(clockMinutes(''), isNull);
      expect(clockMinutes('Departs soon'), isNull);
    });

    test('rejects out-of-range values instead of folding them over', () {
      expect(clockMinutes('25:00'), isNull);
      expect(clockMinutes('12:70'), isNull);
    });
  });

  group('a result dated today', () {
    test('is departed once its scheduled departure has passed', () {
      final state = ResultDimState.of(
        train: train(departure: '09:30'),
        searchedDate: dayOf(sunday),
        now: sunday, // 12:00
      );
      expect(state.departed, isTrue);
      expect(state.isDim, isTrue);
    });

    test('is not departed while its departure is still ahead', () {
      final state = ResultDimState.of(
        train: train(departure: '18:40'),
        searchedDate: dayOf(sunday),
        now: sunday, // 12:00
      );
      expect(state.departed, isFalse);
      expect(state.isDim, isFalse);
    });

    test('is not departed in the minute it departs', () {
      // Strictly earlier than now. At exactly 12:00 the train has not left yet,
      // and telling someone standing on the platform that it has would be worse
      // than saying nothing.
      expect(
        ResultDimState.of(
          train: train(departure: '12:00'),
          searchedDate: dayOf(sunday),
          now: sunday,
        ).departed,
        isFalse,
      );
      expect(
        ResultDimState.of(
          train: train(departure: '11:59'),
          searchedDate: dayOf(sunday),
          now: sunday,
        ).departed,
        isTrue,
      );
    });

    test('makes no claim when the departure time is unknown', () {
      for (final unknown in [null, '--:--']) {
        final state = ResultDimState.of(
          train: train(departure: unknown),
          searchedDate: dayOf(sunday),
          now: sunday,
        );
        expect(state.departed, isFalse, reason: 'departure: $unknown');
      }
    });
  });

  group('a future-dated search', () {
    test('never dims, whatever the clock says', () {
      // 09:30 is in the past today, and must stay bright for tomorrow.
      final state = ResultDimState.of(
        train: train(departure: '09:30'),
        searchedDate: dayOf(monday),
        now: sunday,
      );
      expect(state.departed, isFalse);
      expect(state.isDim, isFalse);
    });

    test('makes no "not running today" claim about a day it is not showing',
        () {
      // The train does not run on Sunday, but the user is looking at Monday,
      // which it does run. Saying "not running today" here would be answering a
      // question nobody asked.
      final state = ResultDimState.of(
        train: train(mask: runsMonWedFri),
        searchedDate: dayOf(monday),
        now: sunday,
      );
      expect(state.notRunningToday, isFalse);
      expect(state.isDim, isFalse);
    });
  });

  group('a past-dated search', () {
    test('dims regardless of the time of day', () {
      // Departure 23:59 on a date that is already over is still behind us.
      final state = ResultDimState.of(
        train: train(departure: '23:59'),
        searchedDate: dayOf(sunday),
        now: monday,
      );
      expect(state.departed, isTrue);
    });
  });

  group('the All Dates state', () {
    test('never marks a departure as passed', () {
      // There is no single date on the row, and the same service runs again
      // tomorrow, so "you missed it" is not a fact about what is on screen.
      final state = ResultDimState.of(
        train: train(departure: '09:30'),
        searchedDate: null,
        now: sunday,
      );
      expect(state.departed, isFalse);
    });

    test('still reports a train that does not run today', () {
      final state = ResultDimState.of(
        train: train(mask: runsMonWedFri),
        searchedDate: null,
        now: sunday,
      );
      expect(state.notRunningToday, isTrue);
      expect(state.isDim, isTrue);
    });
  });

  group('not-running and departed are independent conditions', () {
    test('not-running does not depend on the time of day', () {
      // Same train, same day, 06:00 and 23:00. A schedule fact cannot move with
      // the clock; if this ever starts differing, the two states have been
      // collapsed into one.
      for (final hour in [0, 6, 12, 23]) {
        final state = ResultDimState.of(
          train: train(mask: runsMonWedFri, departure: '09:30'),
          searchedDate: null,
          now: DateTime(2026, 8, 9, hour, 0),
        );
        expect(state.notRunningToday, isTrue, reason: 'at $hour:00');
      }
    });

    test('both can be true at once without merging', () {
      final state = ResultDimState.of(
        train: train(mask: runsMonWedFri, departure: '09:30'),
        searchedDate: dayOf(sunday),
        now: sunday,
      );
      expect(state.departed, isTrue);
      expect(state.notRunningToday, isTrue);
    });

    test('departed alone carries no not-running claim', () {
      final state = ResultDimState.of(
        train: train(mask: runsDailyMask, departure: '09:30'),
        searchedDate: dayOf(sunday),
        now: sunday,
      );
      expect(state.departed, isTrue);
      expect(state.notRunningToday, isFalse);
    });

    test('an unknown schedule claims neither', () {
      final state = ResultDimState.of(
        train: train(mask: null, departure: null),
        searchedDate: null,
        now: sunday,
      );
      expect(state.departed, isFalse);
      expect(state.notRunningToday, isFalse);
      expect(state.isDim, isFalse);
    });
  });

  group('ResultCardStyle', () {
    test('compact tightens every spacing and type value', () {
      const roomy = ResultCardStyle(compact: false, dim: false);
      const tight = ResultCardStyle(compact: true, dim: false);

      expect(tight.cardPadding, lessThan(roomy.cardPadding));
      expect(tight.cardSpacing, lessThan(roomy.cardSpacing));
      expect(tight.gapAfterHeader, lessThan(roomy.gapAfterHeader));
      expect(tight.gapAfterTimes, lessThan(roomy.gapAfterTimes));
      expect(tight.gapAfterName, lessThan(roomy.gapAfterName));
      expect(tight.gapAfterDays, lessThan(roomy.gapAfterDays));
      expect(tight.numberTagFontSize, lessThan(roomy.numberTagFontSize));
      expect(tight.typeFontSize, lessThan(roomy.typeFontSize));
      expect(tight.nameFontSize, lessThan(roomy.nameFontSize));
      expect(tight.nameHeight, lessThan(roomy.nameHeight));
    });

    test('leaves colours untouched when not dim', () {
      const style = ResultCardStyle(compact: true, dim: false);
      expect(style.text(GlassTheme.dark.textPrimary),
          GlassTheme.dark.textPrimary);
    });

    test('mutes colours when dim, preserving the tier ordering', () {
      const style = ResultCardStyle(compact: false, dim: true);
      final primary = style.text(GlassTheme.dark.textPrimary);
      final muted = style.text(GlassTheme.dark.textMuted);

      expect(primary.a, closeTo(ResultCardStyle.dimAlpha, 0.001));
      // textMuted already carries ~54% alpha, so multiplying keeps it below
      // primary rather than flattening the two together.
      expect(muted.a, lessThan(primary.a));
    });
  });

  group('the times row', () {
    testWidgets('renders muted for a departure that has passed today',
        (tester) async {
      final t = train(departure: '09:30');
      await tester.pumpWidget(host(JourneyDurationBar(
        departure: t.departure,
        arrival: t.arrival,
        duration: t.duration,
        style: styleFor(t, searchedDate: dayOf(sunday), now: sunday),
      )));

      expect(colorOf(tester, '09:30')!.a,
          closeTo(ResultCardStyle.dimAlpha, 0.001));
      // The duration and the arrival mute with it — the whole row is one claim.
      expect(colorOf(tester, '07:00')!.a, lessThan(1.0));
      expect(colorOf(tester, '16h 14m')!.a, lessThan(GlassTheme.dark.textSecondary.a));
    });

    testWidgets('renders at full strength for a departure still ahead',
        (tester) async {
      final t = train(departure: '18:40');
      await tester.pumpWidget(host(JourneyDurationBar(
        departure: t.departure,
        arrival: t.arrival,
        duration: t.duration,
        style: styleFor(t, searchedDate: dayOf(sunday), now: sunday),
      )));

      expect(colorOf(tester, '18:40'), GlassTheme.dark.textPrimary);
    });

    testWidgets('renders at full strength for a future-dated search',
        (tester) async {
      // 09:30 has passed today but the list is showing tomorrow.
      final t = train(departure: '09:30');
      await tester.pumpWidget(host(JourneyDurationBar(
        departure: t.departure,
        arrival: t.arrival,
        duration: t.duration,
        style: styleFor(t, searchedDate: dayOf(monday), now: sunday),
      )));

      expect(colorOf(tester, '09:30'), GlassTheme.dark.textPrimary);
    });

    testWidgets('shrinks the clock times in compact mode', (tester) async {
      final t = train(departure: '18:40');
      const roomy = ResultCardStyle(compact: false, dim: false);
      const tight = ResultCardStyle(compact: true, dim: false);

      await tester.pumpWidget(host(JourneyDurationBar(
        departure: t.departure,
        duration: t.duration,
        style: roomy,
      )));
      final roomySize = fontSizeOf(tester, '18:40')!;

      await tester.pumpWidget(host(SizedBox(
        width: 300,
        child: JourneyDurationBar(
          departure: t.departure,
          duration: t.duration,
          style: tight,
        ),
      )));
      expect(fontSizeOf(tester, '18:40'), lessThan(roomySize));
    });
  });

  group('the train number badge', () {
    testWidgets('mutes its glyphs but keeps its fill', (tester) async {
      await tester.pumpWidget(host(
        const TrainNumberTag('12951', dimmed: true),
      ));

      expect(colorOf(tester, '12951')!.a,
          closeTo(ResultCardStyle.dimAlpha, 0.001));
      // The gradient is untouched: a departed train is still tappable and must
      // not read as a disabled row.
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(TrainNumberTag),
          matching: find.byType(Container),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.gradient, isNotNull);
    });

    testWidgets('is white by default', (tester) async {
      await tester.pumpWidget(host(const TrainNumberTag('12951')));
      expect(colorOf(tester, '12951'), Colors.white);
    });
  });

  group('the weekday row', () {
    testWidgets('uses two-character labels at the default density',
        (tester) async {
      await tester.pumpWidget(host(RunningDaysRow(
        train: train(mask: runsMonWedFri),
        highlightDate: dayOf(sunday),
      )));

      expect(find.text('Th'), findsOneWidget);
      expect(find.text('Sa'), findsOneWidget);
    });

    testWidgets('collapses to single letters in compact mode', (tester) async {
      await tester.pumpWidget(host(RunningDaysRow(
        train: train(mask: runsMonWedFri),
        highlightDate: dayOf(sunday),
        style: const ResultCardStyle(compact: true, dim: false),
      )));

      expect(find.text('Th'), findsNothing);
      expect(find.text('Sa'), findsNothing);
      // S M T W T F S — the repeats are disambiguated by position, which is the
      // standard shorthand every rail app uses.
      expect(find.text('T'), findsNWidgets(2));
      expect(find.text('S'), findsNWidgets(2));
    });

    testWidgets('keeps the runs/does-not-run colour coding when compact',
        (tester) async {
      await tester.pumpWidget(host(RunningDaysRow(
        train: train(mask: runsMonWedFri),
        highlightDate: dayOf(monday),
        style: const ResultCardStyle(compact: true, dim: false),
      )));

      // Monday runs, Sunday does not. Compact mode buys space by shrinking the
      // row, never by deleting the only thing it says.
      expect(colorOf(tester, 'M'), GlassTheme.dark.statusGreen);
      expect(find.text('W'), findsOneWidget);
      expect(colorOf(tester, 'W'), GlassTheme.dark.statusGreen);
      expect(colorOf(tester, 'F'), GlassTheme.dark.statusGreen);
    });

    testWidgets('labels a train that does not run today', (tester) async {
      await tester.pumpWidget(host(RunningDaysRow(
        train: train(mask: runsMonWedFri),
        showNotRunningToday: true,
      )));

      expect(find.text('Not running today'), findsOneWidget);
    });

    testWidgets('says nothing when the train does run today', (tester) async {
      await tester.pumpWidget(host(RunningDaysRow(
        train: train(mask: runsMonWedFri),
        highlightDate: dayOf(monday),
      )));

      expect(find.text('Not running today'), findsNothing);
    });

    testWidgets('a departed train gets no not-running label', (tester) async {
      // The two states share a muted treatment but not a label: this train ran
      // today and has simply gone.
      final t = train(mask: runsDailyMask, departure: '09:30');
      final dim = ResultDimState.of(
        train: t,
        searchedDate: dayOf(sunday),
        now: sunday,
      );
      await tester.pumpWidget(host(RunningDaysRow(
        train: t,
        highlightDate: dayOf(sunday),
        style: ResultCardStyle(compact: false, dim: dim.isDim),
        showNotRunningToday: dim.notRunningToday,
      )));

      expect(dim.departed, isTrue);
      expect(find.text('Not running today'), findsNothing);
    });
  });

  group('the compactResults setting', () {
    test('is on on a fresh install', () async {
      final c = await containerWithPrefs();
      expect(c.read(appSettingsProvider).compactResults, isTrue);
    });

    test('an explicit opt-out is read back from storage', () async {
      final c = await containerWithPrefs({'settings_compact_results': false});
      expect(c.read(appSettingsProvider).compactResults, isFalse);
    });

    test('persists under the documented key', () async {
      final prefs = await prefsWith();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);

      c.read(appSettingsProvider.notifier).setCompactResults(false);

      expect(c.read(appSettingsProvider).compactResults, isFalse);
      expect(prefs.getBool('settings_compact_results'), isFalse);
    });

    test('leaves the other display prefs alone', () async {
      final c = await containerWithPrefs();
      final before = c.read(appSettingsProvider);

      c.read(appSettingsProvider.notifier).setCompactResults(false);
      final after = c.read(appSettingsProvider);

      expect(after.showRouteMap, before.showRouteMap);
      expect(after.use12HourClock, before.use12HourClock);
      expect(after.speedometerEnabled, before.speedometerEnabled);
      expect(after.alarmTone, before.alarmTone);
    });
  });

  group('the density toggle does not gate the dimming', () {
    // This is the split the feature was specified around: density is a taste,
    // "this train has left" is a fact. If someone later routes the dimming
    // through the setting, these fail.
    test('ResultDimState takes no settings input at all', () {
      final t = train(departure: '09:30');
      final a = ResultDimState.of(
        train: t,
        searchedDate: dayOf(sunday),
        now: sunday,
      );
      // Same inputs, same answer — there is no third parameter to vary.
      expect(
        a,
        ResultDimState.of(
          train: t,
          searchedDate: dayOf(sunday),
          now: sunday,
        ),
      );
      expect(a.departed, isTrue);
    });

    test('dim survives both densities identically', () {
      const roomyDim = ResultCardStyle(compact: false, dim: true);
      const tightDim = ResultCardStyle(compact: true, dim: true);

      expect(roomyDim.dim, isTrue);
      expect(tightDim.dim, isTrue);
      expect(
        roomyDim.text(GlassTheme.dark.textPrimary),
        tightDim.text(GlassTheme.dark.textPrimary),
      );
    });

    testWidgets('a departed train is muted at the default density too',
        (tester) async {
      // The default density is what a rider who never opens Settings sees.
      final t = train(departure: '09:30');
      final style = styleFor(t, searchedDate: dayOf(sunday), now: sunday);

      expect(style.compact, isFalse);

      await tester.pumpWidget(host(JourneyDurationBar(
        departure: t.departure,
        duration: t.duration,
        style: style,
      )));

      expect(colorOf(tester, '09:30')!.a,
          closeTo(ResultCardStyle.dimAlpha, 0.001));
    });
  });

  group('the setting is presentable', () {
    testWidgets('English strings exist and name the split', (tester) async {
      final en = await L10n.delegate.load(const Locale('en'));

      expect(en.sectionSearchResults, 'SEARCH RESULTS');
      expect(en.compactResultsSetting, isNotEmpty);
      expect(en.compactResultsSettingHint, isNotEmpty);
      expect(en.compactResultsOnNote, isNotEmpty);
      // The off-state note must say the dimming is not this switch, or riders
      // will toggle density hunting for it.
      expect(en.compactResultsOffNote.toLowerCase(), contains('dimmed'));
      expect(en.notRunningToday, 'Not running today');
    });

    testWidgets('every shipped locale resolves the strings', (tester) async {
      for (final locale in L10n.supportedLocales) {
        final l = await L10n.delegate.load(locale);
        expect(l.sectionSearchResults, isNotEmpty, reason: '$locale section');
        expect(l.compactResultsSetting, isNotEmpty, reason: '$locale title');
        expect(l.compactResultsSettingHint, isNotEmpty, reason: '$locale hint');
        expect(l.notRunningToday, isNotEmpty, reason: '$locale label');
      }
    });

    testWidgets('every locale supplies 7 compact weekday letters',
        (tester) async {
      // A malformed translation silently falls back to English; a wrong count is
      // the bug worth catching, since the row indexes into this list.
      for (final locale in L10n.supportedLocales) {
        final l = await L10n.delegate.load(locale);
        final parts =
            l.weekdayLettersCompact.split(',').map((e) => e.trim()).toList();
        expect(parts, hasLength(7), reason: '$locale compact letters');
        expect(parts.every((p) => p.isNotEmpty), isTrue, reason: '$locale');
      }
    });

    testWidgets('the compact letters are no wider than the default ones',
        (tester) async {
      final en = await L10n.delegate.load(const Locale('en'));
      final compact = en.weekdayLettersCompact.split(',');
      final full = en.weekdayLetters.split(',');

      for (var i = 0; i < 7; i++) {
        expect(compact[i].trim().length, lessThanOrEqualTo(full[i].trim().length),
            reason: 'compact letter $i is not shorter');
      }
      // And the point of the variant: English is strictly single characters.
      expect(compact.every((c) => c.trim().length == 1), isTrue);
    });
  });
}
