import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pnr_status.dart';
import '../models/train_summary.dart';
import 'railkit_mappers.dart';
import 'railkit_service.dart';
import 'rapidapi_service.dart';
import 'saved_pnr_store.dart';
import 'train_repository.dart';

/// Real PNR lookup service backed by RapidAPI IRCTC.
class PnrService {
  const PnrService();

  static const String sampleGaribRath = '4240508234';
  static const String sampleConfirmed = '2451087345';
  static const String sampleWaitlisted = '8730561299';
  static const String sampleMixed = '4519023876';

  /// Featured samples surfaced as quick-fill chips on the input screen.
  static const List<({String pnr, String label})> samples = [
    (pnr: sampleGaribRath, label: 'Garib Rath G15'),
    (pnr: sampleConfirmed, label: 'Confirmed'),
    (pnr: sampleWaitlisted, label: 'Waitlisted'),
    (pnr: sampleMixed, label: 'Mixed'),
  ];

  /// Catalog train for a demo PNR.
  ///
  /// NEVER THROWS, AND THAT IS THE POINT. This was `assert(t != null); return t!;`
  /// on the reasoning that a demo referencing an unknown train is a programming
  /// error. It was one — `_garibRath` asked for 12257, which the catalog never
  /// contained — but the consequence was not a caught mistake: an assertion
  /// failure in debug, a null-check exception in release. Reachable from the app's
  /// own advertised Garib Rath demo PNR, on the branch that runs when RailKit and
  /// RapidAPI both decline to resolve it, which is what happens for a PNR that was
  /// never booked.
  ///
  /// 12257 is now in the catalog with RailKit's own details, so the intended path
  /// works.
  ///
  /// THE GUARD MOVED RATHER THAN DISAPPEARED. That `assert` was meant to catch
  /// exactly this in development and never did, because an assertion only fires
  /// when its line runs and nothing ran this branch until someone typed the demo
  /// PNR. It now lives in `test/pnr_demo_train_test.dart`, which checks every
  /// advertised demo's number against the catalog on every suite run whether or
  /// not the sheet is opened. A test that always runs beats an assertion that
  /// fires in front of whoever finds it first.
  ///
  /// WHAT THE FALLBACK CLAIMS. The number, and nothing else — phrased the way
  /// every mapper here phrases an unknown name (`Train 12257`). No route, no
  /// times, no running days: [TrainSummary] treats those as nullable-when-unknown
  /// and the UI renders dashes. Substituting some other train's details is the
  /// mistake [TrainRepository.resolveNumber] documents at length, and a demo is no
  /// reason to repeat it.
  @visibleForTesting
  TrainSummary demoTrain(String number) {
    final t = trainRepository.resolveNumber(number);
    if (t != null) return t;

    debugPrint(
      '[PnrService] demo PNR references unknown train $number — '
      'rendering it by number alone',
    );
    return TrainSummary(
      number: number,
      name: 'Train $number',
      fromCode: '—',
      fromName: '—',
      toCode: '—',
      toName: '—',
      type: 'Express',
    );
  }

  /// Look up a 10-digit PNR.
  ///
  /// With Supabase configured, RailKit is authoritative: provider errors and an
  /// unrecognised payload are surfaced instead of being hidden by a second
  /// provider or canned data. Without Supabase, local development retains the
  /// legacy RapidAPI/sample path.
  Future<PnrResult?> lookup(String pnr) async {
    const railkit = RailKitService();

    if (railkit.isAvailable) {
      try {
        final res = await railkit.checkPnr(pnr);
        final parsed = pnrFromRailkit(res.data, pnr);
        if (parsed != null) return _save(parsed);
        debugPrint('[PnrService] RailKit returned no usable PNR payload');
        return null;
      } on RailKitException catch (e) {
        debugPrint('[PnrService] RailKit lookup failed: $e');
        rethrow;
      } catch (e) {
        debugPrint('[PnrService] RailKit unexpected failure: $e');
        rethrow;
      }
    }

    PnrResult? result;
    try {
      final realResult = await rapidApiService.getPnrStatus(pnr);
      if (realResult != null) result = realResult;
    } catch (e) {
      debugPrint('[PnrService] RapidAPI PNR lookup notice: $e');
    }

    // DATA INTEGRITY: only the explicitly-advertised demo PNRs may return
    // canned data.
    result ??= switch (pnr) {
      sampleGaribRath => _garibRath(pnr),
      sampleConfirmed => _confirmed(pnr),
      sampleWaitlisted => _waitlisted(pnr),
      sampleMixed => _mixed(pnr),
      _ => null,
    };

    return result == null ? null : _save(result);
  }

  PnrResult _save(PnrResult result) {
    // Auto-save to My Tickets list & check for WL -> CNF status upgrades
    SavedPnrStore.instance.savePnr(result).then((upgrade) {
      if (upgrade != null) {
        debugPrint('[PnrService] ticket status upgrade detected');
      }
    });
    return result;
  }

  DateTime _daysFromNow(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: days));
  }

  // ---------------------------------------------------------------------------
  // Sample states
  // ---------------------------------------------------------------------------

  /// Garib Rath Express — confirmed G15 / 5 berth.
  PnrResult _garibRath(String pnr) {
    return PnrResult(
      pnr: pnr,
      train: demoTrain('12257'),
      journeyDate: _daysFromNow(18),
      travelClass: '3A',
      chartStatus: ChartStatus.notPrepared,
      passengers: const [
        PnrPassenger(
          index: 1,
          booking: SeatAllocation.confirmed('G15', '5', 'Middle berth'),
          current: SeatAllocation.confirmed('G15', '5', 'Middle berth'),
        ),
      ],
    );
  }

  /// Fully confirmed — chart prepared, every passenger has a berth. Two of the
  /// three moved up from RAC / waitlist, showcasing the booking→current diff.
  PnrResult _confirmed(String pnr) {
    return PnrResult(
      pnr: pnr,
      train: demoTrain('12951'),
      journeyDate: _daysFromNow(1),
      travelClass: '3A',

      chartStatus: ChartStatus.prepared,
      passengers: const [
        PnrPassenger(
          index: 1,
          booking: SeatAllocation.confirmed('B1', '34', 'LB'),
          current: SeatAllocation.confirmed('B1', '34', 'LB'),
        ),
        PnrPassenger(
          index: 2,
          booking: SeatAllocation.rac(5),
          current: SeatAllocation.confirmed('B2', '12', 'UB'),
        ),
        PnrPassenger(
          index: 3,
          booking: SeatAllocation.waitlist(3),
          current: SeatAllocation.confirmed('B4', '7', 'MB'),
        ),
      ],
    );
  }

  /// All still waitlisted — chart not yet prepared, positions have moved up.
  PnrResult _waitlisted(String pnr) {
    return PnrResult(
      pnr: pnr,
      train: demoTrain('12621'),
      journeyDate: _daysFromNow(6),
      travelClass: 'SL',

      chartStatus: ChartStatus.notPrepared,
      passengers: const [
        PnrPassenger(
          index: 1,
          booking: SeatAllocation.waitlist(21),
          current: SeatAllocation.waitlist(8),
        ),
        PnrPassenger(
          index: 2,
          booking: SeatAllocation.waitlist(22),
          current: SeatAllocation.waitlist(9),
        ),
      ],
    );
  }

  /// A mix — one confirmed, one RAC, one still waitlisted. Chart prepared.
  PnrResult _mixed(String pnr) {
    return PnrResult(
      pnr: pnr,
      train: demoTrain('12259'),
      journeyDate: _daysFromNow(2),
      travelClass: '2A',

      chartStatus: ChartStatus.prepared,
      passengers: const [
        PnrPassenger(
          index: 1,
          booking: SeatAllocation.waitlist(9),
          current: SeatAllocation.confirmed('A1', '23', 'LB'),
        ),
        PnrPassenger(
          index: 2,
          booking: SeatAllocation.waitlist(10),
          current: SeatAllocation.rac(3),
        ),
        PnrPassenger(
          index: 3,
          booking: SeatAllocation.waitlist(11),
          current: SeatAllocation.waitlist(4),
        ),
      ],
    );
  }
}

/// Stateless singleton service.
final pnrServiceProvider = Provider<PnrService>((ref) => const PnrService());
