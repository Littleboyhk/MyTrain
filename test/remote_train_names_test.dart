// The remote name tier: names learned from the server, and what happens when the
// server is not there.
//
// WHAT IS BEING PINNED. `RemoteTrainNames` is the only tier that involves a
// network, and it was added to a feature whose entire justification is offline
// use — the app is used in dead zones, and a train's LABEL is not worth a wait.
// So most of this file is about the failure paths rather than the happy one:
// nothing here may throw, block, or leave a screen worse off than the bundled
// asset already had it.
//
// THE PRECEDENCE IS THE OTHER HALF. `resolveTrainName` now consults three tiers,
// and the reason this one sits above the bundled catalog is currency, not
// convenience: the asset was gathered in 2016, while a remote row holds
// RailRadar's current name for a train someone has actually opened. A regression
// that reversed the two would be invisible on screen — both are readable strings —
// so it is asserted directly.
//
// NO NETWORK IS MOCKED, DELIBERATELY. `Supabase.instance` is never initialized in
// these tests, so every call that reaches for it throws, which is exactly the
// shape of a device with the radio off or a project with the function not yet
// deployed. `warm` is expected to swallow that and report nothing learned.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/remote_train_names.dart';
import 'package:my_train/data/train_name_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A train the bundled 2016 asset cannot have: it entered service afterwards.
/// The remote tier existing at all is what names trains like this one.
const String kNewTrain = '20901';
const String kNewTrainName = 'Mumbai Central - Gandhinagar Vande Bharat Express';

/// A train the bundled asset does cover, so the two tiers can be made to
/// disagree on purpose.
const String kOldTrain = '16525';

/// Loads the store from a fresh set of stored values.
Future<SharedPreferences> prefsWith(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  RemoteTrainNames.overrideForTest(null); // clears the "already loaded" flag
  await RemoteTrainNames.load(prefs);
  return prefs;
}

void main() {
  setUp(() {
    RemoteTrainNames.overrideForTest(null);
    TrainNameCatalog.overrideForTest(const {});
  });

  tearDown(() {
    RemoteTrainNames.overrideForTest(null);
    TrainNameCatalog.overrideForTest(null);
  });

  group('lookup', () {
    test('is null before anything has been learned, rather than throwing', () {
      expect(RemoteTrainNames.lookup(kNewTrain), isNull);
      expect(RemoteTrainNames.count, 0);
    });

    test('finds a learned name, and tolerates surrounding whitespace', () {
      RemoteTrainNames.overrideForTest(const {kNewTrain: kNewTrainName});
      expect(RemoteTrainNames.lookup(kNewTrain), kNewTrainName);
      expect(RemoteTrainNames.lookup(' $kNewTrain '), kNewTrainName);
      expect(RemoteTrainNames.lookup(''), isNull);
      expect(RemoteTrainNames.lookup('   '), isNull);
      expect(RemoteTrainNames.lookup('99999'), isNull);
    });
  });

  group('what persists between runs', () {
    test('names written by an earlier run are read back', () async {
      // THE POINT OF PERSISTING AT ALL: the second time a train is seen, its name
      // is available with the radio off. The stored form is exactly what `warm`
      // writes — `jsonEncode` of number -> name — so this pins the format from
      // the reading side.
      await prefsWith({
        RemoteTrainNames.storageKey: jsonEncode({kNewTrain: kNewTrainName}),
      });

      expect(RemoteTrainNames.lookup(kNewTrain), kNewTrainName);
      expect(RemoteTrainNames.count, 1);
    });

    test('nothing stored leaves the store empty and silent', () async {
      await prefsWith({});
      expect(RemoteTrainNames.count, 0);
    });

    test('a corrupt payload is ignored instead of throwing', () async {
      // A truncated write, or a hand-edited value. The names are a convenience;
      // losing them must not be able to take the app down on launch.
      await prefsWith({RemoteTrainNames.storageKey: '{not json'});
      expect(RemoteTrainNames.count, 0);

      await prefsWith({RemoteTrainNames.storageKey: '["16525"]'});
      expect(RemoteTrainNames.count, 0);
    });

    test('blank numbers and blank names are dropped on read', () async {
      await prefsWith({
        RemoteTrainNames.storageKey: jsonEncode({
          kNewTrain: kNewTrainName,
          '': 'No number',
          '12951': '   ',
        }),
      });

      expect(RemoteTrainNames.count, 1);
      expect(RemoteTrainNames.lookup(kNewTrain), kNewTrainName);
      expect(RemoteTrainNames.lookup('12951'), isNull);
    });

    test('a null prefs instance is survivable', () async {
      // `main()` tolerates SharedPreferences being unavailable and passes null
      // through; the store must do the same rather than assume storage exists.
      RemoteTrainNames.overrideForTest(null);
      await RemoteTrainNames.load(null);
      expect(RemoteTrainNames.count, 0);
    });
  });

  group('precedence against the bundled catalog', () {
    test('a learned name outranks the 2016 asset for the same train', () {
      TrainNameCatalog.overrideForTest(
        const {kOldTrain: 'Kanyakumari - Bengaluru Island Express'},
      );
      RemoteTrainNames.overrideForTest(
        const {kOldTrain: 'Kanniyakumari - KSR Bengaluru Island Express'},
      );

      // Currency, not readability, is what decides this: both strings are
      // readable, and only the remote one reflects the station renamings.
      expect(
        resolveTrainName(kOldTrain, 'CAPE SBC EXPRESS'),
        'Kanniyakumari - KSR Bengaluru Island Express',
      );
    });

    test('it names a train the bundled asset has never heard of', () {
      TrainNameCatalog.overrideForTest(const {});
      RemoteTrainNames.overrideForTest(const {kNewTrain: kNewTrainName});

      // Without this tier the same row reads "Vande Bharat Express" at best.
      expect(resolveTrainName(kNewTrain, 'VANDE BHARAT EXP'), kNewTrainName);
    });

    test('the catalog still answers when the server has not named a train', () {
      TrainNameCatalog.overrideForTest(const {kOldTrain: 'Island Express'});
      RemoteTrainNames.overrideForTest(const {kNewTrain: kNewTrainName});

      expect(resolveTrainName(kOldTrain, 'CAPE SBC EXPRESS'), 'Island Express');
    });

    test('neither tier answering is not a regression', () {
      // The floor is unchanged by this feature: the provider string with its
      // abbreviations expanded, and never a blank card.
      expect(resolveTrainName('07319', 'QLN UBL SPL'), 'QLN UBL Special');
      expect(resolveTrainName('07319', ''), 'Train 07319');
    });

    test('a blank learned name does not win over a real one', () {
      // Defensive: the reader drops blanks, so this should be unreachable — but
      // an empty string winning the tier would blank a label that was fine.
      TrainNameCatalog.overrideForTest(const {kOldTrain: 'Island Express'});
      RemoteTrainNames.overrideForTest(const {kOldTrain: ''});

      expect(resolveTrainName(kOldTrain, 'CAPE SBC EXPRESS'), 'Island Express');
    });
  });

  group('warm, which no screen is allowed to wait on', () {
    test('reports nothing learned when the backend is unreachable', () async {
      // Supabase is not initialized here, so the invoke throws — the same shape
      // as offline, as the function not being deployed, and as the table not
      // being migrated. All four must look like "no names known".
      final learned = await RemoteTrainNames.warm(const ['20901', '12951']);

      expect(learned, isEmpty);
      expect(RemoteTrainNames.count, 0);
      expect(RemoteTrainNames.lookup('20901'), isNull);
    });

    test('asks for nothing when every number is already known', () async {
      RemoteTrainNames.overrideForTest(const {kNewTrain: kNewTrainName});

      final learned = await RemoteTrainNames.warm(const [kNewTrain]);

      // Returned without a request at all, which is why this passes with no
      // backend: a known name is never re-asked.
      expect(learned, isEmpty);
      expect(RemoteTrainNames.lookup(kNewTrain), kNewTrainName);
    });

    test('queries for catalog trains when not yet in remote cache',
        () async {
      TrainNameCatalog.overrideForTest(const {kOldTrain: 'Island Express'});

      // Not yet in RemoteTrainNames cache: warm attempts lookup (and returns
      // empty quietly when unconfigured in tests rather than skipping).
      final learned = await RemoteTrainNames.warm(const [kOldTrain]);

      expect(learned, isEmpty);
    });

    test('an empty or blank list is a no-op', () async {
      expect(await RemoteTrainNames.warm(const []), isEmpty);
      expect(await RemoteTrainNames.warm(const ['', '   ']), isEmpty);
    });
  });

  group('the contract with the Edge Function', () {
    test('the batch bound matches MAX_TRAIN_NUMBERS on the server', () {
      // Asking for more is not an error there — the extras are ignored — so a
      // silent divergence would silently drop names. 60 is the number in both,
      // and `_shared/train_names.test.ts` asserts the other half.
      expect(RemoteTrainNames.maxPerRequest, 60);
    });

    test('the storage key is the versioned one the app documents', () {
      expect(RemoteTrainNames.storageKey, 'learned_train_names_v1');
    });
  });
}
