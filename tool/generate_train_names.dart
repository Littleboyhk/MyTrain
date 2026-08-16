// Builds `assets/data/train_names.json` — the bundled number -> readable-name
// map that gives every screen a full train name instead of a provider
// abbreviation.
//
// RUN IT:
//   curl -L -o .dataprep/trains.json \
//     https://raw.githubusercontent.com/datameet/railways/master/trains.json
//   dart run tool/generate_train_names.dart
//
// WHAT THE SOURCE IS, AND WHAT IT IS NOT.
//
// Source: DataMeet — Indian Railways (`datameet/railways`, trains.json),
// released under CC0. The same project already supplies `assets/data/
// stations.json` and `assets/data/station_coords.json`, so this adds no new data
// provenance to the app.
//
// It is NOT the railway's current official string, and this file must not be
// described as such. Two limits are structural and neither can be fixed by
// editing this script:
//
//  1. VINTAGE. The dataset was gathered in 2016. It predates the station
//     renamings ("Bangalore" 97 occurrences vs "Bengaluru" 8; "Mysuru" 0), and
//     it has no entry for anything introduced since — 20901 Vande Bharat is
//     simply absent. The renamings below are applied mechanically as factual
//     corrections; the missing trains are left missing.
//  2. COVERAGE. 5,138 five-digit numbers, against roughly 14,000 services. The
//     rest fall through to the provider's own string, so a miss is never worse
//     than the behaviour this replaced.
//
// WHY IT IS STILL WORTH BUNDLING. The alternative for a search results list is
// the operator's 16-character field — `CAPE SBC EXPRESS`, `TVCN MYS EXP`,
// `QLN UBL SPL` — which is what a passenger reported as unreadable. RailRadar has
// the current full name and is preferred wherever it is available (see
// TrainNameSource.railradar), but it costs one request per train against a
// 50/day budget, so it cannot name a fifteen-row result list.
//
// EVERY TRANSFORMATION HERE IS A CLOSED SUBSTITUTION. Nothing is inferred:
// suffix expansion uses a fixed table, station renamings use a fixed table, and
// any name that still looks like a run of station codes is DROPPED rather than
// dressed up — see [_isStillAbbreviated]. A dropped entry means the app shows
// what it showed before, which is the honest failure mode.
import 'dart:convert';
import 'dart:io';

const String kSourceUrl =
    'https://raw.githubusercontent.com/datameet/railways/master/trains.json';
const String kSourceLicence = 'CC0-1.0';
const String kInputPath = '.dataprep/trains.json';
const String kStationsPath = 'assets/data/stations.json';
const String kOutputPath = 'assets/data/train_names.json';

/// Official station renamings, applied as factual corrections to a 2016 source.
///
/// Longest phrase wins at match time, so `Bangalore City` becomes
/// `KSR Bengaluru` rather than `Bengaluru City`.
const Map<String, String> kStationRenames = {
  'bangalore city': 'KSR Bengaluru',
  'bangalore cy': 'KSR Bengaluru',
  'bengaluru city': 'KSR Bengaluru',
  'bangalore': 'Bengaluru',
  'mysore': 'Mysuru',
  'mangalore': 'Mangaluru',
  'trivandrum': 'Thiruvananthapuram',
  'calicut': 'Kozhikode',
  'quilon': 'Kollam',
  'alleppey': 'Alappuzha',
  'cannanore': 'Kannur',
  'tanjore': 'Thanjavur',
  'madras': 'Chennai',
  'bombay': 'Mumbai',
  'calcutta': 'Kolkata',
  'poona': 'Pune',
  'baroda': 'Vadodara',
  'gauhati': 'Guwahati',
  'benares': 'Varanasi',
  'allahabad': 'Prayagraj',
  'kanniyakumari': 'Kanyakumari',
  'yesvantapur': 'Yesvantpur',
  'yeshvantpur': 'Yesvantpur',
};

/// Station-word truncations the 2016 source carries verbatim.
///
/// Separate from [kStationRenames] because these are not renamings — the place
/// never changed name, the source field simply ran out of room. `CHENNAI CENT`
/// is Chennai Central.
const Map<String, String> kStationWordFixes = {
  'cent': 'Central',
  'terminus': 'Terminus',
  'term': 'Terminus',
  'jn': 'Jn',
};

/// Names the 2016 source gets WRONG against a verified current capture.
///
/// Each entry is here because `.livecheck/train_info_<number>.json` — captured
/// from the deployed `train-info` function on 2026-08-15 — contradicts the
/// dataset, not because the dataset's wording was disliked. Without these the
/// asset would actively regress facts the app had already established.
///
/// Keep this list short and evidenced. It is not a place to hand-write nicer
/// names; that is the habit `TrainRepository.catalog` documents as a past
/// mistake.
const Map<String, String> kCurrentNameOverrides = {
  // Renamed after the Andhra Pradesh / Telangana split. RailKit 2026 says
  // `TELANGANA SF EXP`; the 2016 dataset still says "Andhra Pradesh Express".
  '12723': 'Telangana Superfast Express',
  // Terminates at MYSURU, verified against train-info on 2026-08-15 (TVCN 16:45
  // -> MYS 11:45+1). RailKit says `TVCN MYS EXP`; the 2016 dataset calls it a
  // Bengaluru train, which is the very error TrainRepository.catalog corrects.
  '16316': 'Kochuveli - Mysuru Express',
};

/// Service-word expansions. Same vocabulary as `kTrainNameAbbreviations` in
/// `lib/utils/train_name.dart`, kept separate because this runs on the desktop
/// and must not import Flutter.
const Map<String, String> kServiceWords = {
  'exp': 'Express',
  'expres': 'Express',
  'express': 'Express',
  'sf': 'Superfast',
  'gr': 'Garib Rath',
  'spl': 'Special',
  'special': 'Special',
  'pass': 'Passenger',
  'janshtbdi': 'Jan Shatabdi',
  'shtbdi': 'Shatabdi',
  'dmu': 'DMU',
  'memu': 'MEMU',
  'mmts': 'MMTS',
  'ac': 'AC',
  'gt': 'GT',
  'dd': 'Double Decker',
};

/// Acronyms that must keep their capitals through title-casing.
const Set<String> kKeepCaps = {
  'AC',
  'GT',
  'MG',
  'DMU',
  'MEMU',
  'MMTS',
  'KSR',
  'SF',
};

void main(List<String> args) {
  final input = File(args.isNotEmpty ? args.first : kInputPath);
  if (!input.existsSync()) {
    stderr.writeln('Missing ${input.path}. Download it first:\n  $kSourceUrl');
    exitCode = 2;
    return;
  }

  final codes = _stationCodes();
  stdout.writeln('station codes loaded: ${codes.length}');

  final features = (jsonDecode(input.readAsStringSync())
      as Map<String, dynamic>)['features'] as List<dynamic>;

  final names = <String, String>{};
  var skippedNotFiveDigit = 0;
  var skippedAbbreviated = 0;
  var skippedBlank = 0;

  for (final feature in features) {
    final props =
        (feature as Map<String, dynamic>)['properties'] as Map<String, dynamic>;
    final number = (props['number'] ?? '').toString().trim();
    final raw = (props['name'] ?? '').toString().trim();

    if (raw.isEmpty) {
      skippedBlank++;
      continue;
    }
    // Matches `isValidIRTrainNumber` in lib/data/train_repository.dart.
    if (!RegExp(r'^\d{5}$').hasMatch(number)) {
      skippedNotFiveDigit++;
      continue;
    }
    if (_isStillAbbreviated(raw, codes)) {
      skippedAbbreviated++;
      continue;
    }
    names[number] = kCurrentNameOverrides[number] ?? _normalise(raw);
  }

  // Overrides for numbers the 2016 dataset never had.
  for (final e in kCurrentNameOverrides.entries) {
    names.putIfAbsent(e.key, () => e.value);
  }

  final sorted = Map.fromEntries(
    names.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );

  final payload = <String, dynamic>{
    'meta': {
      'source': 'DataMeet — Indian Railways (datameet/railways trains.json)',
      'sourceUrl': kSourceUrl,
      'licence': kSourceLicence,
      'generatedBy': 'tool/generate_train_names.dart',
      'generatedOn': DateTime.now().toUtc().toIso8601String().split('T').first,
      'count': sorted.length,
      'caveat': 'Dataset gathered 2016. Station renamings applied mechanically; '
          'names that are still station-code runs are omitted so the provider '
          'string stands. NOT the railway current official string — RailRadar '
          'outranks this where available.',
    },
    'names': sorted,
  };

  final out = File(kOutputPath);
  out.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(payload)}\n');

  stdout.writeln('wrote ${out.path}');
  stdout.writeln('  kept                : ${sorted.length}');
  stdout.writeln('  skipped (abbrev)    : $skippedAbbreviated');
  stdout.writeln('  skipped (not 5-dig) : $skippedNotFiveDigit');
  stdout.writeln('  skipped (blank)     : $skippedBlank');
  stdout.writeln('  bytes               : ${out.lengthSync()}');
}

/// Uppercase station codes from the app's own station asset.
Set<String> _stationCodes() {
  final f = File(kStationsPath);
  if (!f.existsSync()) return <String>{};
  final list = jsonDecode(f.readAsStringSync()) as List<dynamic>;
  return {
    for (final e in list)
      (((e as Map<String, dynamic>)['code'] ?? '').toString().trim())
          .toUpperCase(),
  }..remove('');
}

/// True when [raw] is the operator's code-run style rather than a descriptive
/// name — `VLNK THIVIM  EXP`, `MAO PANVEL SPL`, `JAT UDAHMPUR DMU`.
///
/// Detected BEFORE title-casing, because that is what destroys the signal: once
/// `JAT` becomes `Jat` it reads like a place rather than a code. Any 2–5 letter
/// ALL-CAPS token that resolves in the station catalog and is not a service word
/// condemns the whole string — expanding half of it is the same half-resolved
/// mess `expandTrainName` refuses to produce.
bool _isStillAbbreviated(String raw, Set<String> codes) {
  for (final token in raw.split(RegExp(r'[\s\-]+'))) {
    final t = token.trim();
    if (t.isEmpty) continue;
    if (!RegExp(r'^[A-Z]{2,5}$').hasMatch(t)) continue;
    if (kServiceWords.containsKey(t.toLowerCase())) continue;
    if (codes.contains(t)) return true;
  }
  return false;
}

/// `BangaloreCity` -> `Bangalore City`. The source has run-together words.
String _splitCamel(String s) =>
    s.replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (_) => ' ');

String _titleWord(String w) {
  if (w.isEmpty) return w;
  // The alphabetic core, so `(GT)` is recognised as the acronym GT and keeps
  // both its capitals and its brackets.
  final core = w.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (core.length >= 2 && core.length <= 4 && kKeepCaps.contains(core.toUpperCase())) {
    return w.replaceAll(core, core.toUpperCase());
  }
  final fix = kStationWordFixes[core.toLowerCase()];
  if (fix != null) return w.replaceAll(core, fix);
  final head = w[0].toUpperCase();
  return head + w.substring(1).toLowerCase();
}

String _normalise(String raw) {
  var s = raw.trim();
  s = s.replaceAll(RegExp(r'\s*-\s*'), ' - ');
  s = _splitCamel(s);
  s = s.replaceAll(RegExp(r'\s{2,}'), ' ');

  final out = <String>[];
  for (final token in s.split(' ')) {
    if (token == '-') {
      out.add('-');
      continue;
    }
    final bare = token.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    final expanded = kServiceWords[bare];
    out.add(expanded ?? _titleWord(token));
  }
  var joined = out.join(' ');

  final keys = kStationRenames.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final key in keys) {
    joined = joined.replaceAllMapped(
      RegExp(r'\b' + RegExp.escape(key) + r'\b', caseSensitive: false),
      (_) => kStationRenames[key]!,
    );
  }

  return joined
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .replaceAll(RegExp(r'\s+-\s+-\s+'), ' - ')
      .trim();
}
