// Tests the Settings › Map view opt-in.
//
// WHY THIS SETTING EXISTS. Every train card in the search results used to render
// a satellite route map unconditionally, so a screen of ten results fired ten
// sets of Esri tile requests before the rider had read a single departure time.
// The map is now opt-in and OFF on a fresh install.
//
// The assertions that matter are therefore: a brand-new user sees no map, and
// the switch actually changes what the card renders. A stored preference that
// nothing reads would be the real failure.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/app_settings_controller.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/widgets/route_map_slot.dart';
import 'package:my_train/widgets/static_route_map_visual.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> prefsWith([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  return SharedPreferences.getInstance();
}

/// A [RouteMapSlot] exactly as the train cards build it.
Widget host(SharedPreferences prefs) {
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const MaterialApp(
      home: Scaffold(
        body: RouteMapSlot(
          trainNumber: '12951',
          fromCode: 'BCT',
          toCode: 'NDLS',
          height: 130,
        ),
      ),
    ),
  );
}

void main() {
  group('a fresh install', () {
    testWidgets('renders no map at all', (tester) async {
      await tester.pumpWidget(host(await prefsWith()));

      expect(find.byType(StaticRouteMapVisual), findsNothing);
      // Not merely invisible — the widget is never built, so no tile request
      // and no polyline lookup happens either.
      expect(tester.getSize(find.byType(RouteMapSlot)), Size.zero);
    });
  });

  group('once enabled', () {
    testWidgets('the map is built', (tester) async {
      final prefs = await prefsWith({'settings_show_route_map': true});
      await tester.pumpWidget(host(prefs));

      expect(find.byType(StaticRouteMapVisual), findsOneWidget);
    });

    testWidgets('flipping the switch swaps the card contents live',
        (tester) async {
      final prefs = await prefsWith();
      late WidgetRef ref;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, r, _) {
                  ref = r;
                  return const RouteMapSlot(trainNumber: '12951');
                },
              ),
            ),
          ),
        ),
      );

      expect(find.byType(StaticRouteMapVisual), findsNothing);

      ref.read(appSettingsProvider.notifier).setShowRouteMap(true);
      await tester.pump();
      expect(find.byType(StaticRouteMapVisual), findsOneWidget,
          reason: 'the setting did not reach the card');

      ref.read(appSettingsProvider.notifier).setShowRouteMap(false);
      await tester.pump();
      expect(find.byType(StaticRouteMapVisual), findsNothing,
          reason: 'turning the map back off left it on screen');
    });
  });

  group('the setting is presentable', () {
    // The switch is useless if the screen cannot label it, and the arb wiring is
    // easy to get wrong: a key added to app_en.arb but never regenerated fails
    // at build time, not here, so pin the strings that Settings reads.
    testWidgets('English strings exist and explain the default',
        (tester) async {
      final en = await L10n.delegate.load(const Locale('en'));

      expect(en.sectionMapView, 'MAP VIEW');
      expect(en.mapViewSetting, isNotEmpty);
      expect(en.mapViewSettingHint, isNotEmpty);
      // The off-state note has to say why it is off, or the default looks like a
      // missing feature rather than a deliberate data saving.
      expect(en.mapViewOffNote.toLowerCase(), contains('data'));
      expect(en.mapViewOnNote, isNotEmpty);
    });

    testWidgets('every shipped locale resolves the strings', (tester) async {
      // Untranslated keys fall back to English (see l10n.yaml); the failure this
      // guards is a locale that throws or yields a blank label.
      for (final locale in L10n.supportedLocales) {
        final l = await L10n.delegate.load(locale);
        expect(l.sectionMapView, isNotEmpty, reason: '$locale section label');
        expect(l.mapViewSetting, isNotEmpty, reason: '$locale title');
        expect(l.mapViewSettingHint, isNotEmpty, reason: '$locale hint');
      }
    });
  });
}
