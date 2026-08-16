// The bundled train-name catalog, and the tier order it sits in.
//
// THE BUG THIS EXISTS FOR. Search results read `TVCN SMVB SPL`, `CAPE SBC
// EXPRESS`, `TVC LTT EXP`, `QLN UBL SPL` — Indian Railways' own 16-character name
// field, which is what every provider the app talks to returns and which a
// passenger scanning a list cannot read. RailKit has no longer form to ask for
// (the field truncates mid-word), and the one source that does have current full
// names, RailRadar, costs a request per train against a 50/day budget and so
// cannot name a fifteen-row list. Hence a bundled asset.
//
// TWO THINGS THIS FILE IS CAREFUL ABOUT.
//
//  1. A MISS MUST NOT BE A REGRESSION. Coverage is 4,861 numbers of roughly
//     14,000, so most of these tests are about what happens when the catalog does
//     NOT know a train.
//  2. THE ASSET IS REAL. The last group loads the file that actually ships, so a
//     regenerate that breaks the shape or drops the reported trains fails here
//     rather than on a device.
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/railkit_mappers.dart';
import 'package:my_train/data/remote_train_names.dart';
import 'package:my_train/data/train_name_catalog.dart';
import 'package:my_train/models/rail_station.dart';

const RailStation kFrom = RailStation(code: 'KYJ', name: 'Kayankulam Jn');
const RailStation kTo = RailStation(code: 'SBC', name: 'KSR Bengaluru');

/// A `searchTrainBetweenStations` row, shaped as the Edge Function returns it.
Map<String, dynamic> searchRow({
  String number = '16525',
  String name = 'CAPE SBC EXPRESS',
}) =>
    {
      'train_no': number,
      'train_name': name,
      'from_stn_code': 'KYJ',
      'from_stn_name': 'Kayankulam Jn',
      'to_stn_code': 'SBC',
      'to_stn_name': 'Ksr Bengaluru',
      'from_time': '16:55',
      'to_time': '06:40',
      'travel_time': '13:45 hrs',
      'running_days': '1111111',
    };

void main() {
  // The last group reads the real asset through rootBundle, which needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TrainNameCatalog.overrideForTest(null);
    // The tier ABOVE this one shares `resolveTrainName`. Reset it too, so a
    // learned name can never be what makes a test in this file pass.
    RemoteTrainNames.overrideForTest(null);
  });

  group('lookup', () {
    test('returns null before the asset has loaded, rather than throwing', () {
      TrainNameCatalog.overrideForTest(null);
      expect(TrainNameCatalog.lookup('16525'), isNull);
    });

    test('finds a number it holds and misses one it does not', () {
      TrainNameCatalog.overrideForTest(const {'16525': 'Island Express'});
      expect(TrainNameCatalog.lookup('16525'), 'Island Express');
      expect(TrainNameCatalog.lookup('99999'), isNull);
    });

    test('tolerates surrounding whitespace and an empty number', () {
      TrainNameCatalog.overrideForTest(const {'16525': 'Island Express'});
      expect(TrainNameCatalog.lookup(' 16525 '), 'Island Express');
      expect(TrainNameCatalog.lookup(''), isNull);
      expect(TrainNameCatalog.lookup('   '), isNull);
    });
  });

  group('resolveTrainName tiers', () {
    // NUMBERED FROM THE BUNDLED ASSET DOWN. The tier above these is a name
    // learned from the server, covered in `remote_train_names_test.dart`; it is
    // held empty here so this file only exercises what ships in the bundle.
    test('tier 2: the catalog beats the provider string', () {
      TrainNameCatalog.overrideForTest(
        const {'16525': 'Kanyakumari - Bengaluru Island Express'},
      );
      expect(
        resolveTrainName('16525', 'CAPE SBC EXPRESS'),
        'Kanyakumari - Bengaluru Island Express',
      );
    });

    test('tier 3: a miss expands the provider abbreviation instead', () {
      TrainNameCatalog.overrideForTest(const {});
      // The reported strings. Station codes are left alone — expandTrainName is
      // all-or-nothing about those — but the service word is expanded.
      expect(resolveTrainName('06075', 'TVCN SMVB SPL'), 'TVCN SMVB Special');
      expect(resolveTrainName('07319', 'QLN UBL SPL'), 'QLN UBL Special');
      expect(resolveTrainName('16345', 'TVC LTT EXP'), 'TVC LTT Express');
    });

    test('tier 4: a name with nothing to expand is passed through verbatim', () {
      TrainNameCatalog.overrideForTest(const {});
      expect(resolveTrainName('16525', 'CAPE SBC EXPRESS'), 'CAPE SBC EXPRESS');
      expect(resolveTrainName('12626', 'Kerala Express'), 'Kerala Express');
    });

    test('an empty provider name falls back to the number, never to blank', () {
      TrainNameCatalog.overrideForTest(const {});
      expect(resolveTrainName('16525', ''), 'Train 16525');
      expect(resolveTrainName('16525', '   '), 'Train 16525');
      expect(resolveTrainName('', ''), 'Train');
    });

    test('the catalog wins even when the provider sent nothing', () {
      TrainNameCatalog.overrideForTest(const {'16525': 'Island Express'});
      expect(resolveTrainName('16525', ''), 'Island Express');
    });
  });

  group('the search results list, which is where this was reported', () {
    test('rows carry the catalog name, not the operator abbreviation', () {
      TrainNameCatalog.overrideForTest(
        const {'16525': 'Kanyakumari - Bengaluru Island Express'},
      );
      final rows = trainsFromRailkitSearch([searchRow()], kFrom, kTo);
      expect(rows.single.name, 'Kanyakumari - Bengaluru Island Express');
    });

    test('a train the catalog lacks keeps a usable name', () {
      // 20901 is a real miss: it entered service after the bundled dataset was
      // gathered. It must still read as words.
      TrainNameCatalog.overrideForTest(const {});
      final rows = trainsFromRailkitSearch(
        [searchRow(number: '20901', name: 'VANDE BHARAT EXP')],
        kFrom,
        kTo,
      );
      expect(rows.single.name, 'Vande Bharat Express');
    });

    test('the type is still inferred from the PROVIDER string', () {
      // The service words RailKit uses (`SF`, `GR`, `SPL`) are what
      // TrainTypeHelper reads, and the catalog name may not contain them. Getting
      // this wrong silently retypes every train in the list.
      TrainNameCatalog.overrideForTest(
        const {'12677': 'KSR Bengaluru - Ernakulam Intercity Superfast Express'},
      );
      final rows = trainsFromRailkitSearch(
        [searchRow(number: '12677', name: 'ERNAKULAM SF EXP')],
        kFrom,
        kTo,
      );
      expect(rows.single.type, 'Superfast');
    });

    test('the rest of the row is untouched by the rename', () {
      TrainNameCatalog.overrideForTest(const {'16525': 'Island Express'});
      final row = trainsFromRailkitSearch([searchRow()], kFrom, kTo).single;
      expect(row.number, '16525');
      expect(row.fromCode, 'KYJ');
      expect(row.toCode, 'SBC');
      expect(row.departure, '16:55');
      expect(row.arrival, '06:40');
      expect(row.duration, '13h 45m');
      expect(row.runningDaysMask, '1111111');
    });
  });

  group('the asset that actually ships', () {
    setUp(() => TrainNameCatalog.overrideForTest(null));

    test('loads, and holds the documented number of names', () async {
      final names = await TrainNameCatalog.load();
      expect(names.length, greaterThan(4000),
          reason: 'the generator reported 4,861; a large drop means the quality '
              'gate or the source changed');
      expect(TrainNameCatalog.isLoaded, isTrue);
    });

    test('names the trains from the report readably', () async {
      await TrainNameCatalog.load();
      // Spot-checks, not an exhaustive list. Each is a train whose operator
      // string appears in this repo's captured payloads.
      expect(TrainNameCatalog.lookup('16525'),
          'Kanyakumari - Bengaluru Island Express');
      expect(TrainNameCatalog.lookup('12626'), 'Kerala Express');
      expect(TrainNameCatalog.lookup('12627'), 'Karnataka Express');
      expect(TrainNameCatalog.lookup('16649'), 'Parasuram Express');
    });

    test('every name is free of the abbreviations this replaced', () async {
      final names = await TrainNameCatalog.load();
      // The generator drops code-run names rather than dressing them up, so no
      // shipped value should end in a bare service abbreviation.
      final offenders = names.entries
          .where((e) => RegExp(r'\b(EXP|SPL|SF|GR)\b').hasMatch(e.value))
          .take(5)
          .map((e) => '${e.key}=${e.value}')
          .toList();
      expect(offenders, isEmpty);
    });

    test('carries the corrections that outrank the 2016 source', () async {
      await TrainNameCatalog.load();
      // Both are documented overrides in tool/generate_train_names.dart, each
      // because a verified 2026 capture contradicts the dataset. If a regenerate
      // loses them the asset would reintroduce facts the app had corrected.
      expect(TrainNameCatalog.lookup('12723'), 'Telangana Superfast Express');
      expect(TrainNameCatalog.lookup('16316'), 'Kochuveli - Mysuru Express');
    });

    test('records its own provenance, so the licence is not folklore', () async {
      final raw = await rootBundle.loadString(TrainNameCatalog.assetPath);
      expect(raw, contains('CC0'));
      expect(raw, contains('datameet'));
    });
  });
}
