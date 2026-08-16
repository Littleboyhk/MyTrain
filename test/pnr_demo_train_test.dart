// The demo PNR path, which used to crash.
//
// THE BUG. `PnrService._demoTrain` did `assert(t != null); return t!;` against
// `TrainRepository.resolveNumber`, and `_garibRath` asked it for 12257 — a train
// the catalog never contained. So the app's own advertised Garib Rath demo PNR
// asserted in debug and threw a null-check exception in release, on the branch
// that runs when RailKit and RapidAPI both decline to resolve the number (which
// is what happens with a demo PNR: it is not a real booking).
//
// Two halves to the fix, and this file covers both: 12257 is in the catalog with
// RailKit's own details, and the resolver can no longer throw for any number.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/pnr_service.dart';
import 'package:my_train/data/train_repository.dart';

void main() {
  group('12257, the train the demo needs', () {
    test('is in the catalog', () {
      // The direct regression guard: absent here, the demo crashes.
      expect(trainRepository.resolveNumber('12257'), isNotNull);
    });

    test('carries a readable name, not the operator abbreviation', () {
      // The catalog STORES RailKit's `YPR TVCN GR EXP`, captured from
      // `train-info` on 2026-08-15, but resolveNumber returns the DISPLAY name.
      // With no bundled asset in a plain unit test the resolver falls to tier 3,
      // expanding the abbreviation it was given — which is why this reads
      // "Garib Rath Express" rather than "GR EXP" and yet still carries the
      // station codes.
      //
      // This assertion was `'YPR TVCN GR EXP'` before the naming reversal; the
      // catalog no longer decides what a card shows.
      final t = trainRepository.resolveNumber('12257')!;
      expect(t.name, 'YPR TVCN Garib Rath Express');
      expect(t.fromCode, 'YPR');
      expect(t.toCode, 'TVCN');
      expect(t.departure, '20:45');
      expect(t.arrival, '13:20');
      // Monday-first mask: Tue, Thu, Sun.
      expect(t.runningDaysMask, '0101001');
      expect(t.runsOnWeekday(DateTime.tuesday), isTrue);
      expect(t.runsOnWeekday(DateTime.monday), isFalse);
      // 'Express' rather than 'Garib Rath', matching TrainTypeHelper.inferType on
      // this name so the catalog and the live path tier it the same way.
      expect(t.type, 'Express');
    });

    test('arrives the next day, so the timeline does not fold backwards', () {
      expect(trainRepository.resolveNumber('12257')!.arrivalDayOffset, 1);
    });
  });

  group('every demo PNR resolves its train', () {
    test('none of the advertised demos reference an unknown number', () {
      // The catalog is checked BEFORE the network for these, so a miss is not a
      // network problem — it is a missing row. Any future demo that references a
      // train nobody added fails here rather than in front of a user.
      for (final number in ['12257', '12951', '12621', '12259']) {
        expect(trainRepository.resolveNumber(number), isNotNull,
            reason: 'demo PNR train $number is missing from the catalog');
      }
    });
  });

  group('the demo resolver cannot crash', () {
    test('an unknown number yields a number-only train, not an exception', () {
      // Asserts are enabled under `flutter test`, and the fallback has to be
      // reachable in a release build too — so the assertion is checked by
      // expectation here rather than by letting it fire.
      const unknown = '99999';
      expect(trainRepository.resolveNumber(unknown), isNull,
          reason: 'this test needs a number the catalog does not have');

      // The release path, exercised directly: PnrService is constructed the same
      // way the provider builds it.
      final fallback = const PnrService().demoTrain(unknown);
      expect(fallback.number, unknown);
      // Phrased the way every mapper in this project phrases an unknown name.
      expect(fallback.name, 'Train $unknown');
      // AND IT INVENTS NOTHING ELSE. Substituting another train's route is the
      // mistake resolveNumber documents; the fallback must not repeat it.
      expect(fallback.fromCode, '—');
      expect(fallback.toCode, '—');
      expect(fallback.departure, isNull);
      expect(fallback.arrival, isNull);
      expect(fallback.duration, isNull);
      expect(fallback.daysLabel, isNull);
      expect(fallback.runningDaysMask, isNull);
    });
  });
}
