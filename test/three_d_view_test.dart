import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_train/config/three_d_config.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/data/three_d_asset_service.dart';
import 'package:my_train/data/three_d_glb_generator.dart';
import 'package:my_train/data/three_d_pack_store.dart';
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/models/delay_status.dart';
import 'package:my_train/models/journey.dart';
import 'package:my_train/models/live_position.dart';
import 'package:my_train/models/station.dart';
import 'package:my_train/models/three_d_scene_state.dart';
import 'package:my_train/models/tracking_state.dart';
import 'package:my_train/screens/settings_screen.dart';
import 'package:my_train/widgets/three_d/live_train_3d_view.dart';
import 'package:my_train/widgets/three_d/three_d_view_slot.dart';
import 'package:shared_preferences/shared_preferences.dart';

TrackingReady _buildSampleTracking({
  int fromIndex = 0,
  double segmentProgress = 0.5,
  double? measuredSpeedKmh = 92,
  String? coachPosition = 'ENG-SLRD-S1-B1-A1-H1',
}) {
  return TrackingReady(
    journey: Journey(
      trainNumber: '12951',
      trainName: 'Mumbai Rajdhani Express',
      coachPosition: coachPosition,
      stations: const <Station>[
        Station(
          code: 'BCT',
          name: 'Mumbai Central',
          distanceFromOriginKm: 0,
          platform: '3',
        ),
        Station(
          code: 'BRC',
          name: 'Vadodara Jn',
          distanceFromOriginKm: 392,
          platform: '2',
        ),
        Station(
          code: 'NDLS',
          name: 'New Delhi',
          distanceFromOriginKm: 1384,
          platform: '5',
        ),
      ],
    ),
    position: LivePosition(
      fromIndex: fromIndex,
      segmentProgress: segmentProgress,
      status: DelayStatus.onTime,
      delayMinutes: 0,
      updatedAt: DateTime(2026, 12, 2, 10, 0),
    ),
    live: true,
    source: PositionSource.liveApi,
    measuredSpeedKmh: measuredSpeedKmh,
  );
}

void main() {
  group('ThreeDGlbGenerator', () {
    test('produces valid spec-compliant GLB headers and chunks', () {
      final pack = ThreeDGlbGenerator.buildStarterPack();
      expect(pack.keys, containsAll(ThreeDGlbGenerator.assetFileNames));

      for (final entry in pack.entries) {
        final bytes = entry.value;
        expect(bytes.length, greaterThan(32), reason: entry.key);
        expect(bytes.length % 4, 0, reason: '${entry.key} must be 4-byte aligned');

        final bd = ByteData.sublistView(bytes);
        expect(bd.getUint32(0, Endian.little), 0x46546C67); // 'glTF'
        expect(bd.getUint32(4, Endian.little), 2); // version 2
        expect(bd.getUint32(8, Endian.little), bytes.length);

        final jsonChunkLen = bd.getUint32(12, Endian.little);
        expect(bd.getUint32(16, Endian.little), 0x4E4F534A); // 'JSON'
        final jsonText = utf8.decode(
          bytes.sublist(20, 20 + jsonChunkLen),
        );
        final gltf = jsonDecode(jsonText) as Map<String, dynamic>;
        expect(gltf['asset']['version'], '2.0');
        expect((gltf['meshes'] as List).isNotEmpty, isTrue);
      }

      // Coach GLB exposes CoachBody so runtime clones can tint by coach class.
      final coachBytes = pack['coach_passenger.glb']!;
      final coachBd = ByteData.sublistView(coachBytes);
      final jsonLen = coachBd.getUint32(12, Endian.little);
      final coachJson = utf8.decode(coachBytes.sublist(20, 20 + jsonLen));
      expect(coachJson, contains('CoachBody'));
    });
  });

  group('ThreeDAssetController', () {
    test('starts notDownloaded on fresh store and caches starter pack on 404',
        () async {
      final store = MemoryThreeDPackStore();
      final mockClient = MockClient((req) async => http.Response('Not Found', 404));

      final container = ProviderContainer(
        overrides: [
          threeDPackStoreProvider.overrideWithValue(store),
          threeDHttpClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(threeDAssetProvider), isA<ThreeDPackNotDownloaded>());
      expect(await store.totalBytes(), 0);

      await container.read(threeDAssetProvider.notifier).downloadPack();

      final ready = container.read(threeDAssetProvider);
      expect(ready, isA<ThreeDPackReady>());
      final r = ready as ThreeDPackReady;
      expect(r.source, ThreeDPackSource.starterOffline);
      expect(r.totalBytes, greaterThan(0));
      expect(await store.totalBytes(), greaterThan(0));

      final loaded =
          await container.read(threeDAssetProvider.notifier).loadCachedGlbBytes();
      expect(loaded, isNotNull);
      expect(loaded!.keys, containsAll(ThreeDGlbGenerator.assetFileNames));

      // Clear cache resets everything cleanly.
      await container.read(threeDAssetProvider.notifier).clearCache();
      expect(container.read(threeDAssetProvider), isA<ThreeDPackNotDownloaded>());
      expect(await store.totalBytes(), 0);
    });

    test('downloads remote manifest, verifies sha256, and detects mismatch',
        () async {
      final starter = ThreeDGlbGenerator.buildStarterPack();
      final manifestJson = jsonEncode(<String, dynamic>{
        'version': ThreeDConfig.packVersion,
        'files': starter.entries
            .map(
              (e) => <String, dynamic>{
                'name': e.key,
                'url': 'https://cdn.example.test/${e.key}',
                'sizeBytes': e.value.length,
                'sha256': sha256.convert(e.value).toString(),
              },
            )
            .toList(),
      });

      final store = MemoryThreeDPackStore();
      final client = MockClient((req) async {
        if (req.url.path.endsWith('manifest.json')) {
          return http.Response(manifestJson, 200);
        }
        final fileName = req.url.pathSegments.last;
        final bytes = starter[fileName];
        if (bytes == null) return http.Response('Missing', 404);
        return http.Response.bytes(bytes, 200);
      });

      final container = ProviderContainer(
        overrides: [
          threeDPackStoreProvider.overrideWithValue(store),
          threeDHttpClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(threeDAssetProvider.notifier)
          .downloadPack(allowStarterFallback: false);

      final ready = container.read(threeDAssetProvider) as ThreeDPackReady;
      expect(ready.source, ThreeDPackSource.remote);

      // Re-checking cache in a fresh container restores Ready without network.
      final container2 = ProviderContainer(
        overrides: [threeDPackStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container2.dispose);
      await container2.read(threeDAssetProvider.notifier).checkLocalCache();
      expect(container2.read(threeDAssetProvider), isA<ThreeDPackReady>());

      // Corrupting a sha256 surfaces ThreeDPackError.
      final badManifest = jsonEncode(<String, dynamic>{
        'version': ThreeDConfig.packVersion,
        'files': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'loco_wap7.glb',
            'url': 'https://cdn.example.test/loco_wap7.glb',
            'sizeBytes': starter['loco_wap7.glb']!.length,
            'sha256': '0' * 64,
          },
        ],
      });
      final badClient = MockClient((req) async {
        if (req.url.path.endsWith('manifest.json')) {
          return http.Response(badManifest, 200);
        }
        return http.Response.bytes(starter['loco_wap7.glb']!, 200);
      });
      final badContainer = ProviderContainer(
        overrides: [
          threeDPackStoreProvider.overrideWithValue(MemoryThreeDPackStore()),
          threeDHttpClientProvider.overrideWithValue(badClient),
        ],
      );
      addTearDown(badContainer.dispose);
      await badContainer
          .read(threeDAssetProvider.notifier)
          .downloadPack(allowStarterFallback: false);
      expect(badContainer.read(threeDAssetProvider), isA<ThreeDPackError>());
    });
  });

  group('ThreeDSceneState', () {
    test('maps halted, cruising, approaching station, and coach composition', () {
      // Halted at origin
      final halted = ThreeDSceneState.fromTracking(
        _buildSampleTracking(fromIndex: 0, segmentProgress: 0.0, measuredSpeedKmh: 0),
      );
      expect(halted.isHalted, isTrue);
      expect(halted.speedKmh, 0);
      expect(halted.stationOffsetZ, 0.0);
      expect(halted.activeStationCode, 'BCT');
      expect(halted.hasCoachComposition, isTrue);
      // Leading ENG dropped so loco isn't duplicated.
      expect(halted.coaches.map((c) => c.code), ['SLRD', 'S1', 'B1', 'A1', 'H1']);

      // Mid-run cruising
      final cruising = ThreeDSceneState.fromTracking(
        _buildSampleTracking(fromIndex: 0, segmentProgress: 0.5, measuredSpeedKmh: 110),
      );
      expect(cruising.isHalted, isFalse);
      expect(cruising.speedKmh, 110);
      expect(cruising.stationOffsetZ, isNull);

      // Approaching BRC (0.997 * 392 km => ~1.17 km away, <= 1.5 km threshold)
      final approaching = ThreeDSceneState.fromTracking(
        _buildSampleTracking(
          fromIndex: 0,
          segmentProgress: 0.997,
          measuredSpeedKmh: 60,
          coachPosition: null,
        ),
      );
      expect(approaching.isHalted, isFalse);
      expect(approaching.stationOffsetZ, isNotNull);
      expect(approaching.stationOffsetZ!, lessThan(0));
      expect(approaching.activeStationCode, 'BRC');
      expect(approaching.hasCoachComposition, isFalse);
    });
  });

  group('ThreeDViewSlot & Settings integration', () {
    testWidgets('fresh install renders zero-size ThreeDViewSlot', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemoryThreeDPackStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            threeDPackStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ThreeDViewSlot(state: _buildSampleTracking()),
            ),
          ),
        ),
      );

      expect(find.byType(LiveTrain3DView), findsNothing);
      expect(tester.getSize(find.byType(ThreeDViewSlot)), Size.zero);
    });

    testWidgets('download prompt downloads pack and switches camera modes',
        (tester) async {
      SharedPreferences.setMockInitialValues({'settings_enable_3d_view': true});
      final prefs = await SharedPreferences.getInstance();
      final store = MemoryThreeDPackStore();
      final mockClient = MockClient((req) async => http.Response('404', 404));
      ThreeDCameraMode? observedMode;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            threeDPackStoreProvider.overrideWithValue(store),
            threeDHttpClientProvider.overrideWithValue(mockClient),
            threeDRendererOverrideProvider.overrideWithValue(
              (ctx, scene, mode, isDark) {
                observedMode = mode;
                return Container(
                  key: const ValueKey('fake-3d-canvas'),
                  color: Colors.black,
                );
              },
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ThreeDViewSlot(state: _buildSampleTracking()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Download'), findsOneWidget);
      await tester.tap(find.text('Download'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('fake-3d-canvas')), findsOneWidget);
      expect(observedMode, ThreeDCameraMode.chase);

      await tester.tap(find.text('Aerial'));
      await tester.pump();
      expect(observedMode, ThreeDCameraMode.aerial);

      await tester.tap(find.text('Platform'));
      await tester.pump();
      expect(observedMode, ThreeDCameraMode.platform);
    });

    testWidgets(
        '3D HUD shows only current running/station status and hides delay',
        (tester) async {
      final delayedRunning = TrackingReady(
        journey: _buildSampleTracking().journey,
        position: LivePosition(
          fromIndex: 0,
          segmentProgress: 0.5,
          status: DelayStatus.delayed,
          delayMinutes: 45,
          updatedAt: DateTime(2026, 12, 2, 10, 0),
        ),
        live: true,
        source: PositionSource.liveApi,
        measuredSpeedKmh: 96,
      );

      final nearStation = _buildSampleTracking(
        fromIndex: 0,
        segmentProgress: 0.995,
        measuredSpeedKmh: 58,
      );

      Widget wrap(TrackingReady tracking) => ProviderScope(
        overrides: [
          threeDRendererOverrideProvider.overrideWithValue(
            (ctx, scene, mode, isDark) => const SizedBox.expand(),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: LiveTrain3DView(
              sceneState: ThreeDSceneState.fromTracking(tracking),
            ),
          ),
        ),
      );

      await tester.pumpWidget(wrap(delayedRunning));
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('96 km/h'), findsOneWidget);
      expect(find.textContaining('Delayed'), findsNothing);
      expect(find.textContaining('45'), findsNothing);

      await tester.pumpWidget(wrap(nearStation));
      expect(find.text('Near BRC'), findsOneWidget);
      expect(find.text('58 km/h'), findsOneWidget);
    });

    testWidgets('SettingsScreen exposes 3D Live View download & delete flow',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemoryThreeDPackStore();
      final mockClient = MockClient((req) async => http.Response('404', 404));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            threeDPackStoreProvider.overrideWithValue(store),
            threeDHttpClientProvider.overrideWithValue(mockClient),
          ],
          child: const MaterialApp(
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('3D LIVE VIEW'),
        300,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      expect(find.text('3D train & station view'), findsOneWidget);
      final downloadBtn = find.textContaining('Download 3D pack');
      await tester.scrollUntilVisible(
        downloadBtn,
        200,
        scrollable: scrollable,
      );
      await tester.tap(downloadBtn);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('Delete 3D pack'), findsOneWidget);
      await tester.tap(find.text('Delete 3D pack'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Download 3D pack'), findsOneWidget);
    });
  });
}
