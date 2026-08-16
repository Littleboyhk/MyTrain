// The recent-trains snapshot, and what it is allowed to keep claiming.
//
// THE BUG THIS EXISTS FOR. A home-screen card kept whichever name happened to be
// current when the train was opened, for as long as the entry sat in storage. The
// list is a shared_preferences snapshot written on open and never corrected, so
// one provider's string won permanently. Nothing re-resolved it, and re-resolving
// on load is not an option: the route provider's budget is 50 requests per DAY and
// this list holds six trains.
//
// So the correction is a write-back from the one moment the app already holds a
// name whose provenance it knows — the route and status payloads it fetches
// anyway — plus a provenance tag so a later, worse-sourced name cannot undo it.
//
// WHICH NAME COUNTS AS BETTER WAS REVERSED ONCE. `railkit` was the top rank,
// because its string is what a ticket prints; the abbreviations were then reported
// as unreadable and it became the FLOOR, below `catalog` and `railradar`. The
// tests below therefore use `CAPE SBC EXPRESS` as the LOW-ranked name — it used to
// be the high one. The mechanic under test is unchanged: upgrade only, never
// silently replace.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/data/recent_trains_service.dart';
import 'package:my_train/models/train_summary.dart';
import 'package:shared_preferences/shared_preferences.dart';

TrainSummary train(String number, String name) => TrainSummary(
      number: number,
      name: name,
      fromCode: 'KYJ',
      fromName: 'Kayankulam Jn',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '14:46',
      arrival: '07:00',
      duration: '16h 14m',
      type: 'Express',
      runningDaysMask: '1111111',
      arrivalDayOffset: 1,
    );

Future<ProviderContainer> container([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('the storage key', () {
    test('is v2, and v1 is deleted rather than read', () async {
      // A v1 payload holds an untagged name of unknown provenance — the state
      // this whole change exists to get out of. It must not be migrated.
      final c = await container({
        'recent_trains_v1': '[{"number":"16525","name":"KSR Bengaluru Express"}]',
      });
      final prefs = c.read(sharedPreferencesProvider)!;

      expect(c.read(recentTrainsProvider), isEmpty,
          reason: 'v1 entries must not be adopted');
      expect(prefs.containsKey('recent_trains_v1'), isFalse,
          reason: 'the superseded key should not be left behind in storage');
    });

    test('round-trips an entry with its provenance', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);

      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      final prefs = c.read(sharedPreferencesProvider)!;
      final raw = prefs.getString('recent_trains_v2')!;
      expect(raw, contains('"nameSource":"railkit"'));
      expect(raw, contains('CAPE SBC EXPRESS'));

      // A fresh container over the same storage reads the tag back.
      final again = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(again.dispose);
      expect(again.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
      expect(again.read(recentTrainsProvider.notifier).sourceFor('16525'),
          TrainNameSource.railkit);
    });

    test('an entry with no tag is unverified, not assumed good', () async {
      final c = await container({
        'recent_trains_v2': '[{"number":"16525","name":"Some Name",'
            '"fromCode":"KYJ","toCode":"SBC","type":"Express"}]',
      });
      expect(c.read(recentTrainsProvider.notifier).sourceFor('16525'),
          TrainNameSource.unverified);
    });
  });

  group('the write-back', () {
    test('replaces the stored name and records where it came from', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'KSR Bengaluru Express'));

      notifier.updateName('16525', 'CAPE SBC EXPRESS',
          source: TrainNameSource.railkit);

      expect(c.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
      expect(notifier.sourceFor('16525'), TrainNameSource.railkit);
    });

    test('keeps everything else about the entry', () async {
      // The leg is what the user searched and the times belong to it; a rename
      // must not quietly become a re-resolve.
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'KSR Bengaluru Express'));

      notifier.updateName('16525', 'CAPE SBC EXPRESS',
          source: TrainNameSource.railkit);

      final t = c.read(recentTrainsProvider).single;
      expect(t.fromCode, 'KYJ');
      expect(t.toCode, 'SBC');
      expect(t.departure, '14:46');
      expect(t.runningDaysMask, '1111111');
      expect(t.arrivalDayOffset, 1);
    });

    test('does not create an entry for a train that was never opened', () async {
      // Tracking a train is not the same as having it in recents, and the poll
      // that triggers this runs for every tracked train.
      final c = await container();
      c.read(recentTrainsProvider.notifier).updateName(
            '12951',
            'MUMBAI RAJDHANI',
            source: TrainNameSource.railkit,
          );
      expect(c.read(recentTrainsProvider), isEmpty);
    });

    test('ignores an empty name rather than blanking the card', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      notifier.updateName('16525', '   ', source: TrainNameSource.railkit);

      expect(c.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
    });
  });

  group('provenance ranking', () {
    test('a later unverified add cannot undo a RailKit name', () async {
      // THE REGRESSION GUARD. Tracking learns the real name; the user then taps
      // the same train from a search row whose name came from who-knows-where.
      // Re-viewing must reorder the list, not relabel the train.
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      notifier.add(train('16525', 'KSR Bengaluru Express'));

      expect(c.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
      expect(notifier.sourceFor('16525'), TrainNameSource.railkit);
    });

    test('a RailKit add does upgrade an unverified name', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'KSR Bengaluru Express'));

      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      expect(c.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
    });

    test('an unverified add still updates a name it has no rival for', () async {
      // Ranking must not freeze the first name ever stored: with nothing better
      // known, the newest observation is the best available.
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'Kayankulam-Bangalore Express'));

      notifier.add(train('16525', 'CAPE SBC EXPRESS'));

      expect(c.read(recentTrainsProvider).single.name, 'CAPE SBC EXPRESS');
    });

    test('re-viewing moves a train to the front without duplicating it',
        () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);
      notifier.add(train('12951', 'MUMBAI RAJDHANI'));
      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      final list = c.read(recentTrainsProvider);
      expect(list.map((t) => t.number), ['16525', '12951']);
    });
  });

  group('the reversed ranking', () {
    // The order is railradar > remote > catalog > railkit > unverified. These
    // pin it directly, because the whole point of the reversal is which way this
    // goes.
    test('the order is readable-first', () {
      expect(
        TrainNameSource.railradar.outranks(TrainNameSource.catalog),
        isTrue,
      );
      expect(TrainNameSource.catalog.outranks(TrainNameSource.railkit), isTrue);
      expect(
        TrainNameSource.railkit.outranks(TrainNameSource.unverified),
        isTrue,
      );
      // And not the other way round — this is the assertion a re-reversal trips.
      expect(TrainNameSource.railkit.outranks(TrainNameSource.catalog), isFalse);
      expect(
        TrainNameSource.railkit.outranks(TrainNameSource.railradar),
        isFalse,
      );
    });

    test('a name learned from the shared table sits between the two', () {
      // `remote` is RailRadar's name arriving from the `train_names` table rather
      // than from a payload fetched this minute: current, so above the 2016
      // asset; a cache of unknown age, so below a live RailRadar fetch. Both
      // halves matter — collapsing it into `catalog` would let the 2016 name
      // overwrite a current one, and into `railradar` would let a 90-day-old
      // name refuse a fresh correction.
      expect(TrainNameSource.remote.outranks(TrainNameSource.catalog), isTrue);
      expect(TrainNameSource.remote.outranks(TrainNameSource.railkit), isTrue);
      expect(TrainNameSource.remote.outranks(TrainNameSource.railradar), isFalse);
      expect(TrainNameSource.railradar.outranks(TrainNameSource.remote), isTrue);
      expect(TrainNameSource.catalog.outranks(TrainNameSource.remote), isFalse);
    });

    test('inserting remote did not renumber what storage holds', () async {
      // Provenance is persisted by NAME, not by index (see `_sourceFromMap`),
      // which is what made adding a value in the middle of the enum a code change
      // rather than a storage migration. A stored `catalog` tag must still read
      // back as `catalog` now that `remote` sits above it.
      final c = await container({
        'recent_trains_v2':
            '[{"number":"16525","name":"Island Express","nameSource":"catalog"}]',
      });

      expect(c.read(recentTrainsProvider.notifier).sourceFor('16525'),
          TrainNameSource.catalog);
    });

    test('a learned name upgrades a stored catalog name, and RailRadar upgrades '
        'that', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'Island Express'),
          nameSource: TrainNameSource.catalog);

      notifier.updateName('16525', 'Kanniyakumari - KSR Bengaluru Island Express',
          source: TrainNameSource.remote);
      expect(c.read(recentTrainsProvider).single.name,
          'Kanniyakumari - KSR Bengaluru Island Express');
      expect(notifier.sourceFor('16525'), TrainNameSource.remote);

      // ...and the tier above it still gets through.
      notifier.updateName('16525', 'KSR Bengaluru Express',
          source: TrainNameSource.railradar);
      expect(c.read(recentTrainsProvider).single.name, 'KSR Bengaluru Express');

      // ...while the tiers below it do not.
      notifier.updateName('16525', 'Island Express',
          source: TrainNameSource.catalog);
      expect(c.read(recentTrainsProvider).single.name, 'KSR Bengaluru Express');
    });

    test('the catalog upgrades a stored RailKit abbreviation', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'CAPE SBC EXPRESS'),
          nameSource: TrainNameSource.railkit);

      notifier.updateName('16525', 'Kanyakumari - Bengaluru Island Express',
          source: TrainNameSource.catalog);

      expect(c.read(recentTrainsProvider).single.name,
          'Kanyakumari - Bengaluru Island Express');
      expect(notifier.sourceFor('16525'), TrainNameSource.catalog);
    });

    test('RailKit cannot undo a name the catalog supplied', () async {
      // THE REGRESSION GUARD FOR THE REVERSAL. This is the exact write the old
      // code performed on every poll, and it must now be refused.
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'Kanyakumari - Bengaluru Island Express'),
          nameSource: TrainNameSource.catalog);

      notifier.updateName('16525', 'CAPE SBC EXPRESS',
          source: TrainNameSource.railkit);

      expect(c.read(recentTrainsProvider).single.name,
          'Kanyakumari - Bengaluru Island Express');
      expect(notifier.sourceFor('16525'), TrainNameSource.catalog);
    });

    test('RailRadar outranks the bundled catalog, being current', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'Kanyakumari - Bengaluru Island Express'),
          nameSource: TrainNameSource.catalog);

      notifier.updateName('16525', 'KSR Bengaluru Express',
          source: TrainNameSource.railradar);

      expect(c.read(recentTrainsProvider).single.name, 'KSR Bengaluru Express');
      expect(notifier.sourceFor('16525'), TrainNameSource.railradar);
    });

    test('a stored railradar name survives a later catalog resolve', () async {
      final c = await container();
      final notifier = c.read(recentTrainsProvider.notifier);
      notifier.add(train('16525', 'KSR Bengaluru Express'),
          nameSource: TrainNameSource.railradar);

      notifier.updateName('16525', 'Kanyakumari - Bengaluru Island Express',
          source: TrainNameSource.catalog);

      expect(c.read(recentTrainsProvider).single.name, 'KSR Bengaluru Express');
    });

    test('a v2 entry tagged with a source this build knows reads back', () async {
      // `catalog` and `railradar` did not exist when v2 was written. An entry
      // carrying one must round-trip rather than degrade to unverified.
      final c = await container({
        'recent_trains_v2': '[{"number":"16525","name":"KSR Bengaluru Express",'
            '"nameSource":"railradar","fromCode":"KYJ","toCode":"SBC",'
            '"type":"Express"}]',
      });
      expect(c.read(recentTrainsProvider.notifier).sourceFor('16525'),
          TrainNameSource.railradar);
    });
  });
}
