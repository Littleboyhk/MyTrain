// The Join Chat sheet's header and layout, across the widths it has to survive.
//
// WHY THIS EXISTS. Reported from the live tracking screen on 16525 CAPE SBC
// EXPRESS: opening Join Chat drew "RIGHT OVERFLOWED BY 6.0 PIXELS" across the
// header. The header is one Row holding an avatar, a two-line title block, and
// two 48dp IconButtons (fullscreen, close). The title itself was already
// `maxLines: 1` with an ellipsis and so could not be the culprit — the overflow
// came from the SUBTITLE Row nested inside the same Expanded, whose Text had no
// flexible constraint and therefore demanded its full intrinsic width.
//
// SECOND ROUND. The subtitle used to be the literal string
// "18 Co-passengers online · Live Chat" — the 18 was hardcoded, and there was no
// presence mechanism anywhere in the app. It now comes from a Supabase Realtime
// Presence channel scoped to (train number, journey date), so the cases below
// drive each JourneyPresenceStatus explicitly and one of them asserts the thing
// that actually regressed: that no number is invented when presence is not live.
//
// The sizes below are real logical widths, smallest Android phone to largest iOS,
// matching delay_chip_fit_test.dart:
//   320  iPhone SE (1st gen)
//   360  the commodity Android width
//   393  realme X7 5G / Pixel 7
//   430  iPhone 15 Pro Max
//   768  iPad portrait
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/journey_presence_service.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/journey_chat_sheet.dart';

/// Stands in for the Realtime channel so a widget test can pin the presence
/// state instead of waiting on a socket.
///
/// Overriding the SERVICE rather than the provider keeps the real
/// [journeyPresenceProvider] in the tree, so the family key the sheet builds is
/// exercised for real — which is what [recorded] is here to inspect.
class _FakePresenceService extends JourneyPresenceService {
  _FakePresenceService(this._value, {this.recorded});

  final JourneyPresence _value;

  /// Every key the sheet asked for, in order.
  final List<JourneyPresenceKey>? recorded;

  @override
  Stream<JourneyPresence> presenceStream(
    JourneyPresenceKey key, {
    required String presenceKey,
  }) {
    recorded?.add(key);
    return Stream<JourneyPresence>.value(_value);
  }
}

/// Pumps a host and opens the real sheet through its public entry point, so the
/// test exercises the same modal route the app does.
Future<void> _openSheet(
  WidgetTester tester, {
  required String trainNumber,
  required String trainName,
  required bool dark,
  double textScale = 1.0,
  String? journeyDate = '2026-08-14',
  JourneyPresence presence = const JourneyPresence.live(
    total: 19,
    coPassengers: 18,
  ),
  List<JourneyPresenceKey>? recorded,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        journeyPresenceServiceProvider.overrideWithValue(
          _FakePresenceService(presence, recorded: recorded),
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
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showJourneyChatSheet(
                    context,
                    trainNumber: trainNumber,
                    trainName: trainName,
                    journeyDate: journeyDate,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('open'));
  // The sheet animates in; settle would spin on the header's shimmer, so pump a
  // fixed slice past the route transition instead. The extra pump lets the
  // presence stream's first value land.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  const devices = <({double w, String name})>[
    (w: 320, name: 'iPhone SE'),
    (w: 360, name: 'commodity Android'),
    (w: 393, name: 'realme X7 5G / Pixel 7'),
    (w: 430, name: 'iPhone 15 Pro Max'),
    (w: 768, name: 'iPad portrait'),
  ];

  // Long real names, because the header's width pressure comes from the title.
  const trains = <({String number, String name})>[
    (number: '16525', name: 'CAPE SBC EXPRESS'),
    (number: '12601', name: 'MANGALURU CENTRAL MAIL'),
    (number: '16528', name: 'YESVANTPUR EXP'),
  ];

  group('the Join Chat header fits', () {
    for (final d in devices) {
      for (final t in trains) {
        // ONE SHEET PER CASE, DELIBERATELY. Opening the sheet twice in a single
        // case taps the first sheet's modal barrier instead of the button, so the
        // second assertion would silently re-measure the first sheet.
        testWidgets('${d.name} (${d.w} dp) — ${t.number} ${t.name}',
            (tester) async {
          tester.view.physicalSize = Size(d.w, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await _openSheet(
            tester,
            trainNumber: t.number,
            trainName: t.name,
            dark: true,
          );

          // A RenderFlex overflow is recorded as an exception, so this is the
          // assertion that speaks directly to the reported bug.
          expect(
            tester.takeException(),
            isNull,
            reason: 'the header overflowed for ${t.number} ${t.name} '
                'at ${d.w} dp',
          );

          // And the subtitle must actually be inside the sheet, not merely
          // silent: an unclipped overflow paints outside its parent.
          final subtitle = find.textContaining('co-passengers online');
          expect(subtitle, findsOneWidget);
          final sub = tester.getRect(subtitle);
          expect(sub.right, lessThanOrEqualTo(d.w + 0.5),
              reason: 'the subtitle escapes the screen for ${t.number} '
                  'at ${d.w} dp');
        });
      }
    }
  });

  testWidgets('the header survives a large text scale', (tester) async {
    // The reported device at the scale a low-vision user runs. The title and
    // subtitle both have to give way rather than push the Row wider.
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openSheet(
      tester,
      trainNumber: '12601',
      trainName: 'MANGALURU CENTRAL MAIL',
      dark: true,
      textScale: 1.5,
    );

    expect(tester.takeException(), isNull,
        reason: 'the header overflowed at 1.5x text');
  });

  testWidgets('both close and fullscreen stay reachable', (tester) async {
    // The overflow pushed the trailing controls toward the edge. If a fix ever
    // shrinks the Row by dropping a control instead of ellipsizing the text,
    // this fails.
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openSheet(
      tester,
      trainNumber: '16525',
      trainName: 'CAPE SBC EXPRESS',
      dark: true,
    );

    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);

    final close = tester.getRect(find.byIcon(Icons.close_rounded));
    expect(close.right, lessThanOrEqualTo(320 + 0.5),
        reason: 'the close button is off-screen at 320 dp');
  });

  // ---------------------------------------------------------------------------
  // The co-passenger count
  // ---------------------------------------------------------------------------

  group('the co-passenger count is never invented', () {
    testWidgets('a live presence set is reported as a number', (tester) async {
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _openSheet(
        tester,
        trainNumber: '12951',
        trainName: 'MUMBAI RAJDHANI',
        dark: true,
        presence: const JourneyPresence.live(total: 5, coPassengers: 4),
      );

      expect(find.textContaining('4 co-passengers online'), findsOneWidget);
    });

    testWidgets('an unavailable channel shows no count at all', (tester) async {
      // THE REGRESSION GUARD FOR THE ORIGINAL BUG. The header used to read
      // "18 Co-passengers online" unconditionally, with the 18 written into the
      // source. When presence cannot be established there is no honest number to
      // show, so there must be no digit in the subtitle whatsoever.
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _openSheet(
        tester,
        trainNumber: '12951',
        trainName: 'MUMBAI RAJDHANI',
        dark: true,
        presence: const JourneyPresence.unavailable(),
      );

      expect(find.textContaining('co-passengers online'), findsNothing);
      expect(find.textContaining('co-passenger online'), findsNothing);
      expect(find.text('Live Chat'), findsOneWidget);
    });

    testWidgets('a journey with no date never opens a channel', (tester) async {
      // A room is a train RUN. Without a date there is nothing to scope a channel
      // to, so the sheet must not ask for one — pooling every rider of this train
      // number across every day would be exactly the inflated count that was
      // reported.
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recorded = <JourneyPresenceKey>[];
      await _openSheet(
        tester,
        trainNumber: '12951',
        trainName: 'MUMBAI RAJDHANI',
        dark: true,
        journeyDate: null,
        recorded: recorded,
      );

      expect(recorded, isEmpty);
      expect(find.textContaining('co-passengers online'), findsNothing);
    });

    testWidgets('a solo rider is told so rather than counted', (tester) async {
      // Counting yourself would render "1 co-passenger online" for someone
      // sitting alone, which is a worse lie than saying nothing.
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _openSheet(
        tester,
        trainNumber: '12951',
        trainName: 'MUMBAI RAJDHANI',
        dark: true,
        presence: const JourneyPresence.live(total: 1, coPassengers: 0),
      );

      expect(find.textContaining('first one here'), findsOneWidget);
      expect(find.textContaining('co-passengers online'), findsNothing);
    });

    testWidgets('the channel is keyed by train number AND date',
        (tester) async {
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recorded = <JourneyPresenceKey>[];
      await _openSheet(
        tester,
        trainNumber: '12951',
        trainName: 'MUMBAI RAJDHANI',
        dark: true,
        journeyDate: '2026-08-14',
        recorded: recorded,
      );

      expect(recorded, isNotEmpty);
      expect(recorded.first.trainNumber, '12951');
      expect(recorded.first.journeyDate, '2026-08-14');
    });
  });

  group('the presence topic', () {
    test('separates two dates of the same train', () {
      final today = JourneyPresenceService.topicFor(
        (trainNumber: '12951', journeyDate: '2026-08-14'),
      );
      final tomorrow = JourneyPresenceService.topicFor(
        (trainNumber: '12951', journeyDate: '2026-08-15'),
      );

      // Different channels, so today's riders can never be counted into
      // tomorrow's room. This is the scoping the brief asked to be verified.
      expect(today, isNot(tomorrow));
      expect(today, contains('12951'));
      expect(today, contains('2026-08-14'));
    });

    test('separates two trains on the same date', () {
      expect(
        JourneyPresenceService.topicFor(
          (trainNumber: '12951', journeyDate: '2026-08-14'),
        ),
        isNot(JourneyPresenceService.topicFor(
          (trainNumber: '12952', journeyDate: '2026-08-14'),
        )),
      );
    });
  });

  group('JourneyPresence', () {
    test('only the live state may be rendered as a count', () {
      expect(const JourneyPresence.live(total: 2, coPassengers: 1).isLive,
          isTrue);
      expect(const JourneyPresence.connecting().isLive, isFalse);
      expect(const JourneyPresence.unavailable().isLive, isFalse);
    });

    test('carries no count in the non-live states', () {
      expect(const JourneyPresence.connecting().coPassengers, 0);
      expect(const JourneyPresence.unavailable().coPassengers, 0);
    });
  });
}
