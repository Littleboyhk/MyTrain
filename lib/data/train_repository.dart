import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/rail_station.dart';
import '../models/train_summary.dart';
import 'railkit_mappers.dart';
import 'railkit_service.dart';
import 'rapidapi_service.dart';
import 'train_name_catalog.dart';

/// Validation helper to enforce authentic 5-digit Indian Railways train numbers.
bool isValidIRTrainNumber(String number) {
  final clean = number.trim();
  if (!RegExp(r'^\d{5}$').hasMatch(clean)) return false;
  final first = int.tryParse(clean[0]);
  return first != null && first >= 0 && first <= 9;
}

/// Provides train lookups against authentic Indian Railways 5-digit train numbers.
class TrainRepository {
  const TrainRepository();

  /// Real Indian Railways train catalog powering route and number searches.
  ///
  /// EVERY `name` HERE IS RAILKIT'S, VERBATIM, AND IS NO LONGER WHAT A CARD
  /// SHOWS. Captured from the deployed `train-info` Edge Function on 2026-08-15,
  /// one call per number, responses kept in `.livecheck/train_info_<number>.json`.
  /// The field is kept because it is the only verified, dated record of what the
  /// operator calls these trains; the string a user reads is now produced by
  /// [resolveTrainName] and comes from `assets/data/train_names.json`.
  ///
  /// WHY THE DISPLAY NAME MOVED OUT. These were hand-written descriptions once
  /// (`Kayankulam–Bangalore Express`), which no provider returned and which made
  /// this catalog a third naming style — the route search showed RailKit's
  /// `CAPE SBC EXPRESS`, the tracking header showed RailRadar's
  /// `KSR Bengaluru Express`, and a by-number search showed neither. Replacing
  /// them with RailKit's verbatim string fixed the divergence and was correct on
  /// its own terms: that string is what a ticket prints.
  ///
  /// It was then reported as unreadable, which it is. RailKit's field is 16
  /// characters and truncates mid-word — `RAJDHANI EXPRES`, `SHATABDI EXPRES`,
  /// `BRINDAVAN SF EX` are all in the list below, verbatim, not typos here. So
  /// the display name moved to one shared resolver instead of being re-typed into
  /// this list a second time. That keeps the single-authority property the last
  /// round bought, without the abbreviation.
  ///
  /// DO NOT "TIDY" THESE INTO READABLE FORM. Two of them are load-bearing
  /// disagreements with the bundled 2016 dataset, and the verbatim field is how
  /// that is detectable:
  ///
  ///  * 12723 is `TELANGANA SF EXP` here and "Andhra Pradesh Express" in the
  ///    2016 data. The train was renamed after the state split; RailKit is
  ///    right and the dataset is stale.
  ///  * 16316 is `TVCN MYS EXP` and terminates at Mysuru — verified against
  ///    `train-info` on 2026-08-15. The 2016 data calls it a Bengaluru train.
  ///
  /// Both are corrected in `tool/generate_train_names.dart`, not here.
  ///
  /// `searchByNumberOrName` matches these strings AND the resolved display names,
  /// so both vocabularies work: "Brindavan" and "Karnataka" hit the provider
  /// string, "Bengaluru" and "Chennai Central" the resolved one.
  ///
  /// The route/time fields are NOT verified to the same standard — see the
  /// discrepancies noted for 12259 and 16316 in FOLLOWUPS.md.
  static const List<TrainSummary> catalog = [
    // -------------------------------------------------------------------------
    // Route: Kayankulam (KYJ) <-> KSR Bengaluru (SBC / BNC)
    // -------------------------------------------------------------------------
    TrainSummary(
      number: '16525',
      name: 'CAPE SBC EXPRESS',
      fromCode: 'KYJ',
      fromName: 'Kayankulam Jn',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '16:55',
      arrival: '06:40',
      duration: '13h 45m',
      daysLabel: 'Daily',
      type: 'Express',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '16526',
      name: 'KANYAKUMARI EXP',
      fromCode: 'SBC',
      fromName: 'KSR Bengaluru',
      toCode: 'KYJ',
      toName: 'Kayankulam Jn',
      departure: '20:10',
      arrival: '09:20',
      duration: '13h 10m',
      daysLabel: 'Daily',
      type: 'Express',
      arrivalDayOffset: 1,
    ),
    // TERMINATES AT MYSURU, DESPITE SITTING IN THIS SECTION. It runs through
    // KSR Bengaluru rather than to it, so the destination said SBC and the arrival
    // was SBC's — a train advertised as ending somewhere it only passes through.
    // Verified against `train-info` on 2026-08-15: the run is TVCN 16:45 -> MYS
    // 11:45 next day, and this row's KYJ->MYS leg is KYJ dep 18:24 (arr 18:22) ->
    // MYS arr 11:45, 17h 21m.
    //
    // ORIGIN LEFT AS KYJ ON PURPOSE. `from`/`to` mean "the leg the user searched"
    // on the search path and "the train's own endpoints" on the resolve path, and
    // that ambiguity is deliberately unresolved — see FOLLOWUPS.md. Consequence
    // worth knowing: with `toCode` no longer SBC, the catalog fallback in
    // `_fetchBetween` stops offering this train for a KYJ->SBC search. RailKit's
    // own search still returns it, because it does carry that leg.
    TrainSummary(
      number: '16316',
      name: 'TVCN MYS EXP',
      fromCode: 'KYJ',
      fromName: 'Kayankulam Jn',
      toCode: 'MYS',
      toName: 'Mysore Jn',
      departure: '18:24',
      arrival: '11:45',
      duration: '17h 21m',
      daysLabel: 'Daily',
      type: 'Express',
      arrivalDayOffset: 1,
      runningDaysMask: '1111111',
    ),
    TrainSummary(
      number: '12678',
      name: 'SBC INTERCITY',
      fromCode: 'KYJ',
      fromName: 'Kayankulam Jn',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '09:10',
      arrival: '19:50',
      duration: '10h 40m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),
    TrainSummary(
      number: '12677',
      name: 'ERNAKULAM EXP',
      fromCode: 'SBC',
      fromName: 'KSR Bengaluru',
      toCode: 'KYJ',
      toName: 'Kayankulam Jn',
      departure: '06:10',
      arrival: '16:55',
      duration: '10h 45m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),

    // -------------------------------------------------------------------------
    // Route: Mumbai Central / CSMT (BCT / MMCT) <-> New Delhi (NDLS / NZM)
    // -------------------------------------------------------------------------
    TrainSummary(
      number: '12951',
      name: 'NDLS TEJAS RAJ',
      fromCode: 'BCT',
      fromName: 'Mumbai Central',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '17:00',
      arrival: '08:32',
      duration: '15h 32m',
      daysLabel: 'Daily',
      type: 'Rajdhani',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12952',
      name: 'MMCT TEJAS RAJ',
      fromCode: 'NDLS',
      fromName: 'New Delhi',
      toCode: 'BCT',
      toName: 'Mumbai Central',
      departure: '16:55',
      arrival: '08:35',
      duration: '15h 40m',
      daysLabel: 'Daily',
      type: 'Rajdhani',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12953',
      name: 'AK TEJAS RAJ EX',
      fromCode: 'BCT',
      fromName: 'Mumbai Central',
      toCode: 'NZM',
      toName: 'H Nizamuddin',
      departure: '17:10',
      arrival: '10:55',
      duration: '17h 45m',
      daysLabel: 'Daily',
      type: 'Rajdhani',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12137',
      name: 'PUNJAB MAIL',
      fromCode: 'CSTM',
      fromName: 'Mumbai CSMT',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '19:35',
      arrival: '21:30',
      duration: '25h 55m',
      daysLabel: 'Daily',
      type: 'Mail',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12925',
      name: 'PASCHIM EXPRESS',
      fromCode: 'BCT',
      fromName: 'Mumbai Central',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '11:25',
      arrival: '10:40',
      duration: '23h 15m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 1,
    ),

    // -------------------------------------------------------------------------
    // Route: Chennai Central (MAS) <-> KSR Bengaluru (SBC)
    // -------------------------------------------------------------------------
    TrainSummary(
      number: '12027',
      name: 'MAS SBC SHATABDI',
      fromCode: 'MAS',
      fromName: 'Chennai Central',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '17:30',
      arrival: '22:25',
      duration: '4h 55m',
      daysLabel: 'Daily except Tue',
      type: 'Shatabdi',
    ),
    TrainSummary(
      number: '12028',
      name: 'SHATABDI EXP',
      fromCode: 'SBC',
      fromName: 'KSR Bengaluru',
      toCode: 'MAS',
      toName: 'Chennai Central',
      departure: '06:00',
      arrival: '11:00',
      duration: '5h 00m',
      daysLabel: 'Daily except Tue',
      type: 'Shatabdi',
    ),
    TrainSummary(
      number: '12639',
      name: 'BRINDAVAN SF EXP',
      fromCode: 'MAS',
      fromName: 'Chennai Central',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '07:40',
      arrival: '13:40',
      duration: '6h 00m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),
    TrainSummary(
      number: '12640',
      name: 'BRINDAVAN SF EX',
      fromCode: 'SBC',
      fromName: 'KSR Bengaluru',
      toCode: 'MAS',
      toName: 'Chennai Central',
      departure: '15:10',
      arrival: '21:10',
      duration: '6h 00m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),
    TrainSummary(
      number: '12607',
      name: 'LALBAGH SF EXP',
      fromCode: 'MAS',
      fromName: 'Chennai Central',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '15:30',
      arrival: '21:35',
      duration: '6h 05m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),
    TrainSummary(
      number: '12657',
      name: 'MAS SBC SF MAIL',
      fromCode: 'MAS',
      fromName: 'Chennai Central',
      toCode: 'SBC',
      toName: 'KSR Bengaluru',
      departure: '22:50',
      arrival: '04:30',
      duration: '5h 40m',
      daysLabel: 'Daily',
      type: 'Superfast',
    ),

    // -------------------------------------------------------------------------
    // Other Major Routes
    // -------------------------------------------------------------------------
    TrainSummary(
      number: '12301',
      name: 'RAJDHANI EXPRES',
      fromCode: 'HWH',
      fromName: 'Howrah Jn',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '16:50',
      arrival: '10:05',
      duration: '17h 15m',
      daysLabel: 'Daily',
      type: 'Rajdhani',
      arrivalDayOffset: 1,
    ),
    // 12259 IS THE BIKANER DURONTO, NOT A NEW DELHI ONE. Every field below except
    // the origin used to describe a Sealdah->New Delhi run that this number does
    // not make; the name correction pass is what exposed it. Verified against
    // `train-info` on 2026-08-15: SDAH 17:00 -> BKN 18:35 next day, 25:35 hrs,
    // running_days "1011001" (Mon, Wed, Thu, Sun).
    TrainSummary(
      number: '12259',
      name: 'BKN DURONTO EXP',
      fromCode: 'SDAH',
      fromName: 'Sealdah',
      toCode: 'BKN',
      toName: 'Bikaner Jn',
      departure: '17:00',
      arrival: '18:35',
      duration: '25h 35m',
      daysLabel: 'Mon, Wed, Thu, Sun',
      type: 'Duronto',
      arrivalDayOffset: 1,
      runningDaysMask: '1011001',
    ),
    TrainSummary(
      number: '12002',
      name: 'SHATABDI EXPRES',
      fromCode: 'NDLS',
      fromName: 'New Delhi',
      toCode: 'BPL',
      toName: 'Bhopal Jn',
      departure: '06:00',
      arrival: '14:05',
      duration: '8h 05m',
      daysLabel: 'Daily',
      type: 'Shatabdi',
    ),
    TrainSummary(
      number: '12615',
      name: 'GRAND TRUNK EXP',
      fromCode: 'NDLS',
      fromName: 'New Delhi',
      toCode: 'MAS',
      toName: 'Chennai Central',
      departure: '18:40',
      arrival: '07:00',
      duration: '36h 20m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 2,
    ),
    TrainSummary(
      number: '12621',
      name: 'TAMILNADU SF EXP',
      fromCode: 'MAS',
      fromName: 'Chennai Central',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '22:00',
      arrival: '07:15',
      duration: '33h 15m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 2,
    ),
    TrainSummary(
      number: '12627',
      name: 'KARNATAKA EXP',
      fromCode: 'SBC',
      fromName: 'KSR Bengaluru',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '19:20',
      arrival: '10:45',
      duration: '39h 25m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 2,
    ),
    TrainSummary(
      number: '12723',
      name: 'TELANGANA SF EXP',
      fromCode: 'HYB',
      fromName: 'Hyderabad Deccan',
      toCode: 'NDLS',
      toName: 'New Delhi',
      departure: '06:25',
      arrival: '11:00',
      duration: '28h 35m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12841',
      name: 'COROMANDAL EXP',
      fromCode: 'SHM',
      fromName: 'Shalimar',
      toCode: 'MAS',
      toName: 'Chennai Central',
      departure: '14:50',
      arrival: '16:50',
      duration: '26h 00m',
      daysLabel: 'Daily',
      type: 'Superfast',
      arrivalDayOffset: 1,
    ),
    TrainSummary(
      number: '12009',
      name: 'ADI SHATABDI EXP',
      fromCode: 'BCT',
      fromName: 'Mumbai Central',
      toCode: 'ADI',
      toName: 'Ahmedabad Jn',
      departure: '06:25',
      arrival: '13:10',
      duration: '6h 45m',
      daysLabel: 'Daily',
      type: 'Shatabdi',
    ),
    TrainSummary(
      number: '20901',
      name: 'VANDE BHARAT EXP',
      fromCode: 'BCT',
      fromName: 'Mumbai Central',
      toCode: 'ADI',
      toName: 'Ahmedabad Jn',
      departure: '06:00',
      arrival: '11:25',
      duration: '5h 25m',
      daysLabel: 'Daily except Sun',
      type: 'Vande Bharat',
    ),
    // -------------------------------------------------------------------------
    // Yesvantpur (YPR) -> Thiruvananthapuram North (TVCN)
    // -------------------------------------------------------------------------
    //
    // VERBATIM FROM RAILKIT, unlike the entries above. Captured from the
    // deployed `train-info` Edge Function on 2026-08-15 for 12257, HTTP 200:
    //
    //   train_name "YPR TVCN GR EXP"   from_stn_name "Yasvantpur Jn" (YPR)
    //   from_time "20:45"              to_stn_name "Thiruvananthapuram North"
    //   to_time "13:20"                travel_time "16:35 hrs"
    //   running_days "0101001"         (Monday-first: Tue, Thu, Sun)
    //
    // WHY IT IS HERE. `PnrService._demoTrain('12257')` has always asked the
    // catalog for this train and the catalog has never had it, so the advertised
    // Garib Rath demo PNR asserted in debug and threw on a null-check in release
    // — see the note on [PnrService._demoTrain].
    //
    // `type` is 'Express', not 'Garib Rath', on purpose: that is what
    // `TrainTypeHelper.inferType` returns for this name (the string is "GR EXP",
    // not "Garib Rath"), so the catalog and the live RailKit path agree and the
    // home screen's category chips tier it identically either way.
    TrainSummary(
      number: '12257',
      name: 'YPR TVCN GR EXP',
      fromCode: 'YPR',
      fromName: 'Yasvantpur Jn',
      toCode: 'TVCN',
      toName: 'Thiruvananthapuram North',
      departure: '20:45',
      arrival: '13:20',
      duration: '16h 35m',
      daysLabel: 'Tue, Thu, Sun',
      type: 'Express',
      arrivalDayOffset: 1,
      runningDaysMask: '0101001',
    ),
  ];

  /// Search the catalog by train number, train name, or station code/name.
  List<TrainSummary> searchByNumberOrName(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <TrainSummary>[];

    for (final t in catalog) {
      if (!isValidIRTrainNumber(t.number)) continue;
      // MATCHED AGAINST BOTH VOCABULARIES. `t.name` is the operator's string
      // ("KARNATAKA EXP", "TELANGANA SF EXP") and the resolved name is the
      // readable one ("Karnataka Express"), and a user may reasonably type
      // either. Searching both is why renaming the display form cost no search
      // hits: "Brindavan" matches the provider string, "Bengaluru" the resolved
      // one.
      final resolved = _named(t);
      if (t.number.contains(q) ||
          t.name.toLowerCase().contains(q) ||
          resolved.name.toLowerCase().contains(q) ||
          t.fromCode.toLowerCase().contains(q) ||
          t.toCode.toLowerCase().contains(q) ||
          t.fromName.toLowerCase().contains(q) ||
          t.toName.toLowerCase().contains(q) ||
          t.type.toLowerCase().contains(q)) {
        results.add(resolved);
      }
    }
    return results;
  }

  /// Resolve a train number against the verified catalog.
  ///
  /// DATA INTEGRITY: returns null when the number isn't known. It used to
  /// fabricate a "Mumbai Central → New Delhi" express (defaulting to 12951) for
  /// ANY unknown number, which showed users a route that wasn't the train they
  /// asked for. Callers must handle null (fetch real data or show an error).
  ///
  /// The NAME on the returned summary is the resolved display name, not the
  /// catalog's stored provider string — see the note on [catalog].
  TrainSummary? resolveNumber(String number) {
    final n = number.trim();
    for (final t in catalog) {
      if (t.number == n && isValidIRTrainNumber(t.number)) {
        return _named(t);
      }
    }
    return null;
  }

  /// Same row with its display name resolved. [TrainSummary] has no `copyWith`.
  static TrainSummary _named(TrainSummary t) {
    final name = resolveTrainName(t.number, t.name);
    if (name == t.name) return t;
    return TrainSummary(
      number: t.number,
      name: name,
      fromCode: t.fromCode,
      fromName: t.fromName,
      toCode: t.toCode,
      toName: t.toName,
      departure: t.departure,
      arrival: t.arrival,
      duration: t.duration,
      daysLabel: t.daysLabel,
      type: t.type,
      arrivalDayOffset: t.arrivalDayOffset,
      runningDaysMask: t.runningDaysMask,
      runsUntilLabel: t.runsUntilLabel,
    );
  }

  /// In-flight searches, keyed `FROM|TO|DATE`. NOT a result cache — entries are
  /// removed the moment the request settles.
  ///
  /// QUOTA FIX: tapping Search fires two identical lookups at once — the home
  /// screen fetches for its inline list while the results screen it just pushed
  /// fetches for the list. Both missed the server cache before either could
  /// write it, so ONE user action cost TWO RailKit requests (confirmed in
  /// railkit_api_log: two `search:KYJ:SBC` rows 119ms apart, back when
  /// `search-trains` still went through `cachedCall` and logged them).
  /// Concurrent callers now share a single Future and therefore a single request.
  ///
  /// The budget is [RAILKIT_MONTHLY_LIMIT] — 10,000 on the current Enterprise
  /// plan, not the 50 this note used to cite.
  ///
  /// The current REST API accepts a journey date, so requests for different dates
  /// must not share an in-flight Future or a date-specific response.
  static final Map<String, Future<List<TrainSummary>>> _inFlight = {};

  /// Returns real verified trains for the station pair.
  Future<List<TrainSummary>> betweenStations(
    RailStation from,
    RailStation to, {
    DateTime? date,
  }) {
    final iso = date == null
        ? 'all'
        : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
              '${date.day.toString().padLeft(2, '0')}';
    final key = '${from.code.toUpperCase()}|${to.code.toUpperCase()}|$iso';
    final existing = _inFlight[key];
    if (existing != null) {
      debugPrint(
        '[TrainRepository] joining in-flight search $key '
        '(saved a RailKit request)',
      );
      return existing;
    }
    final future = _fetchBetween(from, to, date: date);
    _inFlight[key] = future;
    return future.whenComplete(() => _inFlight.remove(key));
  }

  Future<List<TrainSummary>> _fetchBetween(
    RailStation from,
    RailStation to, {
    DateTime? date,
  }) async {
    // NAMES BEFORE ROWS. Every branch below produces rows whose name is resolved
    // through TrainNameCatalog, and a synchronous lookup against an unloaded
    // catalog silently returns null — which would show the operator's
    // abbreviation on exactly the screen this was reported against. Awaiting a
    // cache that is already warm costs nothing after the first call.
    await TrainNameCatalog.tryLoad();

    // 0) RailKit via Supabase (preferred): server-cached + quota-tracked, so
    //    repeat searches for the same route/date cost zero RailKit requests.
    const railkit = RailKitService();
    if (railkit.isAvailable) {
      try {
        final iso = date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        final res = await railkit.searchTrains(
          from: from.code,
          to: to.code,
          date: iso,
        );
        final trains = trainsFromRailkitSearch(res.data, from, to);
        // An empty list is a real answer from the selected provider. Falling
        // through to a static catalog here could show a train that RailKit did
        // not return for this route/date, which is worse than an honest empty
        // result.
        return trains;
      } on RailKitException catch (e) {
        // Once Supabase is configured, RailKit errors are real application states
        // (bad key, missing deployment, quota, or upstream outage). Do not hide
        // them behind stale catalog rows or an unrelated provider.
        debugPrint('[TrainRepository] RailKit search failed: $e');
        rethrow;
      } catch (e) {
        debugPrint('[TrainRepository] RailKit unexpected failure: $e');
        rethrow;
      }
    }

    // Offline/local builds retain the legacy real-provider and verified-catalog
    // paths. They are intentionally unreachable once the RailKit backend is
    // configured, so production search cannot silently downgrade to stale data.
    try {
      final apiResults = await rapidApiService.getTrainsBetweenStations(
        from: from,
        to: to,
        date: date,
      );
      if (apiResults.isNotEmpty) {
        return apiResults;
      }
    } catch (e) {
      debugPrint('[TrainRepository] RapidAPI route lookup note: $e');
      // On network or API error, throw or return verified catalog for selected route
    }

    final fromCode = from.code.trim().toUpperCase();
    final toCode = to.code.trim().toUpperCase();
    final fromCity = _city(from.name).toLowerCase();
    final toCity = _city(to.name).toLowerCase();

    // Direct verified catalog lookup (e.g. KYJ -> SBC: 16525/16526, BCT -> NDLS: 12951, MAS -> SBC: 12027)
    final direct = catalog
        .where((t) {
          if (!isValidIRTrainNumber(t.number)) return false;

          final matchFromCode = t.fromCode.toUpperCase() == fromCode;
          final matchToCode = t.toCode.toUpperCase() == toCode;
          final matchFromCity = t.fromName.toLowerCase().contains(fromCity);
          final matchToCity = t.toName.toLowerCase().contains(toCity);

          return (matchFromCode && matchToCode) ||
              (matchFromCity && matchToCity) ||
              (matchFromCode && matchToCity) ||
              (matchFromCity && matchToCode);
        })
        .map(
          (t) => TrainSummary(
            number: t.number,
            // The catalog stores the operator's verbatim string as provenance; what
            // a card shows is decided in one place for every source. See the note
            // on [catalog].
            name: resolveTrainName(t.number, t.name),
            fromCode: from.code,
            fromName: from.name,
            toCode: to.code,
            toName: to.name,
            departure: t.departure,
            arrival: t.arrival,
            duration: t.duration,
            daysLabel: t.daysLabel,
            type: t.type,
            arrivalDayOffset: t.arrivalDayOffset,
          ),
        )
        .toList();

    return direct;
  }

  String _city(String stationName) {
    final first = stationName.split(RegExp(r'[ \-]')).first;
    return first.isEmpty ? stationName : first;
  }
}

/// Shared repository instance.
const trainRepository = TrainRepository();

/// Riverpod provider for TrainRepository.
final trainRepositoryProvider = Provider<TrainRepository>(
  (ref) => const TrainRepository(),
);
