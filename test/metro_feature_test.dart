import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/data/metro_repository.dart';
import 'package:my_train/data/metro_router.dart';
import 'package:my_train/data/station_coords.dart';
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/geo_point.dart';
import 'package:my_train/screens/home_screen.dart';
import 'package:my_train/screens/metro_route_screen.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/widgets/metro/metro_search_section.dart';
import 'package:my_train/widgets/next_mile_transit_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

MetroRepository _loadRealRepoSync() {
  final raw = File('assets/data/metro_networks.json').readAsStringSync();
  return MetroRepository.fromJsonString(raw);
}

void main() {
  late MetroRepository realRepo;

  setUpAll(() {
    realRepo = _loadRealRepoSync();
  });

  group('Indian Metro real dataset', () {
    test('contains all 19 operational metro networks with valid stations & lines',
        () {
      expect(realRepo.cities.length, 19);

      const expectedCityIds = <String>[
        'delhi_ncr',
        'bengaluru',
        'mumbai',
        'hyderabad',
        'kolkata',
        'chennai',
        'ahmedabad',
        'pune',
        'kochi',
        'nagpur',
        'lucknow',
        'jaipur',
        'navi_mumbai',
        'kanpur',
        'agra',
        'patna',
        'indore',
        'bhopal',
        'meerut',
      ];
      for (final id in expectedCityIds) {
        final city = realRepo.cityById(id);
        expect(city, isNotNull, reason: 'Missing city $id');
        expect(city!.lines, isNotEmpty);
        expect(city.stations.length, greaterThanOrEqualTo(5));
        for (final st in city.stations) {
          expect(st.lat, inInclusiveRange(6.0, 38.0));
          expect(st.lng, inInclusiveRange(68.0, 98.0));
          expect(st.lineIds, isNotEmpty);
        }
      }

      // Verify key multi-line interchanges merged properly.
      final pune = realRepo.cityById('pune')!;
      expect(
        pune.stations.any(
          (s) => s.name.toLowerCase().contains('district court') && s.isInterchange,
        ),
        isTrue,
      );
      final nagpur = realRepo.cityById('nagpur')!;
      expect(
        nagpur.stations.any(
          (s) => s.name.toLowerCase().contains('sitabuldi') && s.isInterchange,
        ),
        isTrue,
      );
    });

    test('nearestStation finds metro stations near major railway stations', () {
      // New Delhi Railway Station (NDLS)
      final nearNdls = realRepo.nearestStation(28.6428, 77.2191, maxKm: 5.0);
      expect(nearNdls, isNotNull);
      expect(nearNdls!.city.id, 'delhi_ncr');
      expect(nearNdls.distanceKm, lessThan(2.0));
    });
  });

  group('MetroRouter & MetroScheduleService', () {
    test('routes across Delhi NCR interchanges and computes realistic metrics',
        () {
      final delhi = realRepo.cityById('delhi_ncr')!;
      final rajiv = realRepo
          .searchStations(delhi, 'Rajiv Chowk')
          .firstWhere((s) => s.name.toLowerCase() == 'rajiv chowk');
      final kashmere = realRepo
          .searchStations(delhi, 'Kashmere Gate')
          .firstWhere((s) => s.name.toLowerCase() == 'kashmere gate');
      final hauzKhas = realRepo
          .searchStations(delhi, 'Hauz Khas')
          .firstWhere((s) => s.name.toLowerCase() == 'hauz khas');

      final direct = MetroRouter.findRoutes(
        delhi,
        fromStationId: kashmere.id,
        toStationId: rajiv.id,
        now: DateTime(2026, 12, 2, 9, 15), // Peak weekday
      );
      expect(direct, isNotEmpty);
      expect(direct.first.interchanges, 0);
      expect(direct.first.isOperatingNow, isTrue);
      expect(direct.first.scheduleNote, contains('Scheduled'));

      // Multi-hop or direct on Yellow Line to Hauz Khas
      final toHauz = MetroRouter.findRoutes(
        delhi,
        fromStationId: kashmere.id,
        toStationId: hauzKhas.id,
        now: DateTime(2026, 12, 2, 9, 15),
      );
      expect(toHauz, isNotEmpty);
      expect(toHauz.first.totalStops, greaterThan(5));
      expect(toHauz.first.estimatedFareInr, greaterThanOrEqualTo(10));
    });

    test('routes across Hyderabad Red <-> Blue interchange at Ameerpet', () {
      final hyd = realRepo.cityById('hyderabad')!;
      final miyapur = realRepo.searchStations(hyd, 'Miyapur').first;
      final raidurg = realRepo.searchStations(hyd, 'Raidurg').first;

      final routes = MetroRouter.findRoutes(
        hyd,
        fromStationId: miyapur.id,
        toStationId: raidurg.id,
        now: DateTime(2026, 12, 2, 18, 0),
      );
      expect(routes, isNotEmpty);
      expect(routes.first.interchanges, 1);
      expect(
        routes.first.legs.first.to.name.toLowerCase(),
        contains('ameerpet'),
      );
    });

    test('reports Closed honestly outside operating hours and on Sunday early morning',
        () {
      final blr = realRepo.cityById('bengaluru')!;
      final purple = blr.lines.first;

      // Late night 23:45 -> closed
      final late = MetroScheduleService.evaluateLine(
        purple,
        now: DateTime(2026, 12, 2, 23, 45),
      );
      expect(late.isOperatingNow, isFalse);
      expect(late.nextTrainInMin, isNull);
      expect(late.note, contains('Closed'));

      // Sunday 06:15 AM (Bengaluru Sunday first train is 07:00) -> closed
      final sunEarly = MetroScheduleService.evaluateLine(
        purple,
        now: DateTime(2026, 12, 6, 6, 15), // Dec 6, 2026 is Sunday
      );
      expect(sunEarly.isOperatingNow, isFalse);
      expect(sunEarly.firstTrain, '07:00');
    });
  });

  group('HomeScreen Metro UI & NextMileTransitCard', () {
    testWidgets('switching to Metro on HomeScreen searches & opens MetroRouteScreen',
        (tester) async {
      SharedPreferences.setMockInitialValues({'app_language_chosen': true});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            metroRepositoryProvider.overrideWith((ref) async => realRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.themeFor(AppPalette.light),
            darkTheme: AppTheme.themeFor(AppPalette.dark),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap the Metro segment in the home search toggle.
      await tester.tap(find.text('Metro'));
      await tester.pumpAndSettle();

      expect(find.text('Delhi NCR'), findsOneWidget);
      expect(find.text('Find Metro'), findsOneWidget);
      expect(find.text('Lines & Timings'), findsOneWidget);

      // Scroll down past the floating dock and tap the quick-pick route chip.
      final quickChip = find.textContaining('→').first;
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.tap(quickChip);
      await tester.pumpAndSettle();

      expect(find.textContaining('METRO ROUTES'), findsOneWidget);

      // Tap the first route card to open MetroRouteScreen.
      final firstCard = find.text('Fastest').first;
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.tap(firstCard);
      await tester.pumpAndSettle();

      expect(find.byType(MetroRouteScreen), findsOneWidget);
      expect(find.text('ROUTE & TIMINGS'), findsOneWidget);
    });

    testWidgets('MetroSearchSection fits cleanly on a narrow 320dp phone',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            metroRepositoryProvider.overrideWith((ref) async => realRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.themeFor(AppPalette.dark),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(18),
                child: MetroSearchSection(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Delhi NCR'), findsOneWidget);
      expect(find.text('Find Metro'), findsOneWidget);
    });

    testWidgets('NextMileTransitCard shows real nearest metro station',
        (tester) async {
      StationCoords.overrideForTest(const <String, GeoPoint>{
        'NDLS': GeoPoint(28.6428, 77.2191),
      });
      addTearDown(() => StationCoords.overrideForTest(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            metroRepositoryProvider.overrideWith((ref) async => realRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.themeFor(AppPalette.dark),
            home: const Scaffold(
              body: NextMileTransitCard(
                destinationStationName: 'New Delhi',
                destinationStationCode: 'NDLS',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nearest Metro Connection'), findsOneWidget);
      expect(find.textContaining('Delhi NCR'), findsOneWidget);
    });
  });
}
