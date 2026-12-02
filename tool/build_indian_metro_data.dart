// Builds `assets/data/metro_networks.json` from OpenStreetMap metro relations
// combined with published operator timings, headways, and fare slabs for all
// operational Indian metro networks.
//
// Usage:
//   dart run tool/build_indian_metro_data.dart [--fetch]
//
// When `--fetch` is passed (or `.dataprep/osm_india_metros.json` is missing),
// the script fetches fresh relations/nodes from the Overpass API and writes
// `.dataprep/osm_india_metros.json` before normalizing into `assets/data/`.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

const String kDefaultOsmPath = '.dataprep/osm_india_metros.json';
const String kOutputPath = 'assets/data/metro_networks.json';

const String _overpassQuery = '''
[out:json][timeout:90];
area["ISO3166-1"="IN"]->.in;
(
  relation["route"="subway"](area.in);
  relation["route"="light_rail"](area.in);
  relation["route"="monorail"](area.in);
  relation["route"="train"]["network"~"Metro|RRTS|Namo Bharat",i](area.in);
);
out body;
>;
out center qt;
''';

class _CitySpec {
  final String id;
  final String name;
  final String state;
  final String defaultOperator;
  final String firstTrain;
  final String lastTrain;
  final String sundayFirstTrain;
  final int peakHeadwayMin;
  final int offPeakHeadwayMin;
  final int minFareInr;
  final int maxFareInr;
  final double avgSpeedKmh;

  const _CitySpec({
    required this.id,
    required this.name,
    required this.state,
    required this.defaultOperator,
    required this.firstTrain,
    required this.lastTrain,
    required this.sundayFirstTrain,
    required this.peakHeadwayMin,
    required this.offPeakHeadwayMin,
    required this.minFareInr,
    required this.maxFareInr,
    this.avgSpeedKmh = 34.0,
  });
}

const Map<String, _CitySpec> _citySpecs = <String, _CitySpec>{
  'delhi_ncr': _CitySpec(
    id: 'delhi_ncr',
    name: 'Delhi NCR',
    state: 'Delhi / NCR',
    defaultOperator: 'DMRC · NMRC · RMGL · NCRTC',
    firstTrain: '05:30',
    lastTrain: '23:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 4,
    offPeakHeadwayMin: 7,
    minFareInr: 10,
    maxFareInr: 60,
    avgSpeedKmh: 35.0,
  ),
  'bengaluru': _CitySpec(
    id: 'bengaluru',
    name: 'Bengaluru',
    state: 'Karnataka',
    defaultOperator: 'Namma Metro (BMRCL)',
    firstTrain: '05:00',
    lastTrain: '23:00',
    sundayFirstTrain: '07:00',
    peakHeadwayMin: 5,
    offPeakHeadwayMin: 10,
    minFareInr: 10,
    maxFareInr: 90,
  ),
  'mumbai': _CitySpec(
    id: 'mumbai',
    name: 'Mumbai',
    state: 'Maharashtra',
    defaultOperator: 'Mumbai Metro (MMRDA / MMRC)',
    firstTrain: '05:30',
    lastTrain: '23:15',
    sundayFirstTrain: '06:30',
    peakHeadwayMin: 5,
    offPeakHeadwayMin: 8,
    minFareInr: 10,
    maxFareInr: 70,
  ),
  'hyderabad': _CitySpec(
    id: 'hyderabad',
    name: 'Hyderabad',
    state: 'Telangana',
    defaultOperator: 'Hyderabad Metro (HMRL)',
    firstTrain: '06:00',
    lastTrain: '23:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 4,
    offPeakHeadwayMin: 8,
    minFareInr: 10,
    maxFareInr: 60,
  ),
  'kolkata': _CitySpec(
    id: 'kolkata',
    name: 'Kolkata',
    state: 'West Bengal',
    defaultOperator: 'Metro Railway, Kolkata',
    firstTrain: '06:55',
    lastTrain: '22:30',
    sundayFirstTrain: '09:00',
    peakHeadwayMin: 6,
    offPeakHeadwayMin: 12,
    minFareInr: 5,
    maxFareInr: 50,
  ),
  'chennai': _CitySpec(
    id: 'chennai',
    name: 'Chennai',
    state: 'Tamil Nadu',
    defaultOperator: 'Chennai Metro (CMRL)',
    firstTrain: '05:00',
    lastTrain: '23:00',
    sundayFirstTrain: '07:00',
    peakHeadwayMin: 5,
    offPeakHeadwayMin: 9,
    minFareInr: 10,
    maxFareInr: 50,
  ),
  'ahmedabad': _CitySpec(
    id: 'ahmedabad',
    name: 'Ahmedabad',
    state: 'Gujarat',
    defaultOperator: 'Gujarat Metro (GMRC)',
    firstTrain: '06:20',
    lastTrain: '22:00',
    sundayFirstTrain: '06:20',
    peakHeadwayMin: 12,
    offPeakHeadwayMin: 15,
    minFareInr: 5,
    maxFareInr: 25,
  ),
  'pune': _CitySpec(
    id: 'pune',
    name: 'Pune',
    state: 'Maharashtra',
    defaultOperator: 'Pune Metro (MahaMetro)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 7,
    offPeakHeadwayMin: 10,
    minFareInr: 10,
    maxFareInr: 35,
  ),
  'kochi': _CitySpec(
    id: 'kochi',
    name: 'Kochi',
    state: 'Kerala',
    defaultOperator: 'Kochi Metro (KMRL)',
    firstTrain: '05:45',
    lastTrain: '22:30',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 7,
    offPeakHeadwayMin: 10,
    minFareInr: 10,
    maxFareInr: 60,
  ),
  'nagpur': _CitySpec(
    id: 'nagpur',
    name: 'Nagpur',
    state: 'Maharashtra',
    defaultOperator: 'Nagpur Metro (MahaMetro)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 10,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'lucknow': _CitySpec(
    id: 'lucknow',
    name: 'Lucknow',
    state: 'Uttar Pradesh',
    defaultOperator: 'Lucknow Metro (UPMRC)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:30',
    peakHeadwayMin: 6,
    offPeakHeadwayMin: 10,
    minFareInr: 10,
    maxFareInr: 60,
  ),
  'jaipur': _CitySpec(
    id: 'jaipur',
    name: 'Jaipur',
    state: 'Rajasthan',
    defaultOperator: 'Jaipur Metro (JMRC)',
    firstTrain: '06:20',
    lastTrain: '21:30',
    sundayFirstTrain: '06:20',
    peakHeadwayMin: 10,
    offPeakHeadwayMin: 15,
    minFareInr: 6,
    maxFareInr: 22,
  ),
  'navi_mumbai': _CitySpec(
    id: 'navi_mumbai',
    name: 'Navi Mumbai',
    state: 'Maharashtra',
    defaultOperator: 'Navi Mumbai Metro (CIDCO)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 15,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 40,
  ),
  'kanpur': _CitySpec(
    id: 'kanpur',
    name: 'Kanpur',
    state: 'Uttar Pradesh',
    defaultOperator: 'Kanpur Metro (UPMRC)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 10,
    offPeakHeadwayMin: 12,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'agra': _CitySpec(
    id: 'agra',
    name: 'Agra',
    state: 'Uttar Pradesh',
    defaultOperator: 'Agra Metro (UPMRC)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 10,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'patna': _CitySpec(
    id: 'patna',
    name: 'Patna',
    state: 'Bihar',
    defaultOperator: 'Patna Metro (PMRC)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 12,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'indore': _CitySpec(
    id: 'indore',
    name: 'Indore',
    state: 'Madhya Pradesh',
    defaultOperator: 'Indore Metro (MPMRCL)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 12,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'bhopal': _CitySpec(
    id: 'bhopal',
    name: 'Bhopal',
    state: 'Madhya Pradesh',
    defaultOperator: 'Bhoj Metro (MPMRCL)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 12,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 30,
  ),
  'meerut': _CitySpec(
    id: 'meerut',
    name: 'Meerut',
    state: 'Uttar Pradesh',
    defaultOperator: 'Meerut Metro (NCRTC)',
    firstTrain: '06:00',
    lastTrain: '22:00',
    sundayFirstTrain: '06:00',
    peakHeadwayMin: 10,
    offPeakHeadwayMin: 15,
    minFareInr: 10,
    maxFareInr: 40,
  ),
};

String? _mapNetworkToCityId(String network) {
  final n = network.trim().toLowerCase();
  if (n.isEmpty) return null;
  if (n.contains('delhi') ||
      n.contains('gurgaon') ||
      n.contains('noida') ||
      n.contains('rapidx') ||
      n.contains('namo bharat')) {
    return 'delhi_ncr';
  }
  if (n.contains('namma') || n.contains('bengaluru') || n.contains('bangalore')) {
    return 'bengaluru';
  }
  if (n.contains('navi mumbai')) return 'navi_mumbai';
  if (n.contains('mumbai')) return 'mumbai';
  if (n.contains('hyderabad')) return 'hyderabad';
  if (n.contains('kolkata')) return 'kolkata';
  if (n.contains('chennai')) return 'chennai';
  if (n.contains('ahmedabad')) return 'ahmedabad';
  if (n.contains('pune')) return 'pune';
  if (n.contains('kochi')) return 'kochi';
  if (n.contains('nagpur')) return 'nagpur';
  if (n.contains('lucknow')) return 'lucknow';
  if (n.contains('jaipur')) return 'jaipur';
  if (n.contains('kanpur')) return 'kanpur';
  if (n.contains('agra')) return 'agra';
  if (n.contains('patna')) return 'patna';
  if (n.contains('indore')) return 'indore';
  if (n.contains('bhoj') || n.contains('bhopal')) return 'bhopal';
  if (n.contains('meerut')) return 'meerut';
  return null;
}

class _RawStop {
  final String name;
  final double lat;
  final double lng;
  final String? code;

  _RawStop({
    required this.name,
    required this.lat,
    required this.lng,
    this.code,
  });
}

class _RawLineCandidate {
  final String cityId;
  final String network;
  final String rawName;
  final String cleanName;
  final String ref;
  final String colorHex;
  final List<_RawStop> stops;

  _RawLineCandidate({
    required this.cityId,
    required this.network,
    required this.rawName,
    required this.cleanName,
    required this.ref,
    required this.colorHex,
    required this.stops,
  });
}

Future<void> main(List<String> args) async {
  final fetch = args.contains('--fetch');
  final osmFile = File(kDefaultOsmPath);
  if (fetch || !await osmFile.exists()) {
    stdout.writeln('Fetching Overpass API Indian metro data...');
    await osmFile.parent.create(recursive: true);
    final client = HttpClient();
    final req = await client.postUrl(
      Uri.parse('https://overpass-api.de/api/interpreter'),
    );
    req.headers.set('User-Agent', 'MyTrainDataPrep/1.0');
    req.headers.set('Accept', 'application/json');
    req.headers.set('Content-Type', 'application/x-www-form-urlencoded');
    req.write('data=${Uri.encodeQueryComponent(_overpassQuery)}');
    final res = await req.close();
    if (res.statusCode != 200) {
      stderr.writeln('Overpass HTTP ${res.statusCode}');
      exit(1);
    }
    final body = await res.transform(utf8.decoder).join();
    await osmFile.writeAsString(body);
    client.close();
  }

  final rawJson = jsonDecode(await osmFile.readAsString()) as Map<String, dynamic>;
  final elements = (rawJson['elements'] as List<dynamic>?) ?? const <dynamic>[];

  final Map<String, Map<String, dynamic>> elementsByKey = {};
  final List<Map<String, dynamic>> relations = [];

  for (final e in elements) {
    if (e is! Map<String, dynamic>) continue;
    final type = e['type'] as String?;
    final id = e['id'];
    if (type == 'relation') {
      relations.add(e);
    } else if (type != null && id != null) {
      elementsByKey['$type/$id'] = e;
    }
  }

  final Map<String, List<_RawLineCandidate>> byCity = {};

  for (final rel in relations) {
    final tags = (rel['tags'] as Map<String, dynamic>?) ?? const {};
    final network = (tags['network'] ?? '').toString().trim();
    final rawName = (tags['name'] ?? '').toString().trim();
    final cityId = _mapNetworkToCityId(network);
    if (cityId == null) continue;

    final lowerName = rawName.toLowerCase();
    // Skip under-construction, proposed, or disused corridors.
    if (lowerName.contains('(u/c)') ||
        lowerName.contains('under construction') ||
        lowerName.contains('proposed') ||
        lowerName.contains('planned') ||
        tags['state'] == 'proposed' ||
        tags['construction'] != null) {
      continue;
    }

    final members = (rel['members'] as List<dynamic>?) ?? const [];
    final stops = _extractOrderedStops(members, elementsByKey);
    if (stops.length < 2) continue;

    final cleanName = _cleanLineName(rawName, network);
    final ref = (tags['ref'] ?? '').toString().trim();
    final colorHex = _normalizeColor(
      (tags['colour'] ?? tags['color'] ?? '').toString(),
      cleanName,
    );

    byCity.putIfAbsent(cityId, () => []).add(
      _RawLineCandidate(
        cityId: cityId,
        network: network,
        rawName: rawName,
        cleanName: cleanName,
        ref: ref,
        colorHex: colorHex,
        stops: stops,
      ),
    );
  }

  final citiesOut = <Map<String, dynamic>>[];

  for (final spec in _citySpecs.values) {
    final rawLines = byCity[spec.id] ?? const <_RawLineCandidate>[];
    if (rawLines.isEmpty) continue;

    final dedupedLines = _deduplicateCityLines(rawLines);
    if (dedupedLines.isEmpty) continue;

    final built = _buildCityJson(spec, dedupedLines);
    citiesOut.add(built);
    stdout.writeln(
      '${spec.name}: ${(built['lines'] as List).length} lines, ${(built['stations'] as List).length} stations',
    );
  }

  final output = <String, dynamic>{
    'version': 1,
    'source': 'OpenStreetMap (ODbL) + published Indian metro schedules',
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'cities': citiesOut,
  };

  final outFile = File(kOutputPath);
  await outFile.parent.create(recursive: true);
  await outFile.writeAsString(jsonEncode(output));
  final bytes = await outFile.length();
  stdout.writeln(
    'Wrote $kOutputPath (${(bytes / 1024).toStringAsFixed(1)} KB, ${citiesOut.length} cities)',
  );
}

List<_RawStop> _extractOrderedStops(
  List<dynamic> members,
  Map<String, Map<String, dynamic>> elementsByKey,
) {
  final stops = <_RawStop>[];
  final seenKeys = <String>{};

  // Prefer explicit 'stop' role nodes; fallback to 'platform' when a stop lacks one.
  final stopRoleMembers = members.where((m) {
    if (m is! Map<String, dynamic>) return false;
    final role = (m['role'] ?? '').toString();
    return role == 'stop' || role == 'stop_entry_only' || role == 'stop_exit_only';
  }).toList();

  final targetMembers = stopRoleMembers.isNotEmpty
      ? stopRoleMembers
      : members.where((m) {
          if (m is! Map<String, dynamic>) return false;
          final role = (m['role'] ?? '').toString();
          return role.startsWith('platform');
        }).toList();

  for (final m in targetMembers) {
    final map = m as Map<String, dynamic>;
    final type = map['type'] as String?;
    final ref = map['ref'];
    if (type == null || ref == null) continue;
    final el = elementsByKey['$type/$ref'];
    if (el == null) continue;

    final tags = (el['tags'] as Map<String, dynamic>?) ?? const {};
    final name = _cleanStationName(
      (tags['name:en'] ?? tags['name'] ?? '').toString(),
    );
    if (name.isEmpty) continue;

    double? lat = (el['lat'] as num?)?.toDouble();
    double? lng = (el['lon'] as num?)?.toDouble();
    if ((lat == null || lng == null) && el['center'] is Map<String, dynamic>) {
      final center = el['center'] as Map<String, dynamic>;
      lat = (center['lat'] as num?)?.toDouble();
      lng = (center['lon'] as num?)?.toDouble();
    }
    if (lat == null || lng == null) continue;

    final key = _normStationKey(name);
    if (!seenKeys.add(key)) continue;

    final code = (tags['ref'] ?? tags['iata'] ?? '').toString().trim();
    stops.add(
      _RawStop(
        name: name,
        lat: lat,
        lng: lng,
        code: code.isNotEmpty && code.length <= 6 ? code.toUpperCase() : null,
      ),
    );
  }
  return stops;
}

List<_RawLineCandidate> _deduplicateCityLines(List<_RawLineCandidate> lines) {
  // Group by line identity (network + normalized line base name).
  final groups = <String, List<_RawLineCandidate>>{};
  for (final l in lines) {
    final key = '${l.network.toLowerCase()}::${l.cleanName.toLowerCase()}';
    groups.putIfAbsent(key, () => []).add(l);
  }

  final result = <_RawLineCandidate>[];

  for (final entry in groups.entries) {
    final candidates = entry.value;
    // Sort longest first so canonical full corridors beat short-turn subsets.
    candidates.sort((a, b) => b.stops.length.compareTo(a.stops.length));

    final kept = <_RawLineCandidate>[];
    for (final c in candidates) {
      final cSet = c.stops.map((s) => _normStationKey(s.name)).toSet();
      var coveredByKept = false;
      for (final k in kept) {
        final kSet = k.stops.map((s) => _normStationKey(s.name)).toSet();
        final overlap = cSet.intersection(kSet).length;
        // Drop reverse directions or strict short-turn subsets (>=85% overlap).
        if (overlap >= (cSet.length * 0.85).ceil()) {
          coveredByKept = true;
          break;
        }
      }
      if (!coveredByKept) {
        kept.add(c);
      }
    }

    if (kept.length == 1) {
      result.add(kept.first);
    } else {
      for (var i = 0; i < kept.length; i++) {
        final item = kept[i];
        final branchName = i == 0
            ? item.cleanName
            : '${item.cleanName} (${item.stops.first.name}–${item.stops.last.name})';
        result.add(
          _RawLineCandidate(
            cityId: item.cityId,
            network: item.network,
            rawName: item.rawName,
            cleanName: branchName,
            ref: item.ref,
            colorHex: item.colorHex,
            stops: item.stops,
          ),
        );
      }
    }
  }
  return result;
}

Map<String, dynamic> _buildCityJson(
  _CitySpec spec,
  List<_RawLineCandidate> lines,
) {
  final stationsByKey = <String, Map<String, dynamic>>{};
  final stationsList = <Map<String, dynamic>>[];
  final linesList = <Map<String, dynamic>>[];

  String getOrCreateStationId(_RawStop stop, String lineId) {
    final key = _normStationKey(stop.name);
    var existing = stationsByKey[key];
    // Also check nearby stations within 140m for slight naming variants at interchanges.
    if (existing == null) {
      for (final candidate in stationsList) {
        final dist = _haversineMeters(
          stop.lat,
          stop.lng,
          candidate['lat'] as double,
          candidate['lng'] as double,
        );
        if (dist <= 120 && _similarNames(key, candidate['_key'] as String)) {
          existing = candidate;
          break;
        }
      }
    }

    if (existing != null) {
      final lineIds = existing['lineIds'] as List<String>;
      if (!lineIds.contains(lineId)) {
        lineIds.add(lineId);
      }
      return existing['id'] as String;
    }

    final id = '${spec.id}_st_${stationsList.length + 1}';
    final obj = <String, dynamic>{
      'id': id,
      'name': stop.name,
      if (stop.code != null) 'code': stop.code,
      'lat': double.parse(stop.lat.toStringAsFixed(5)),
      'lng': double.parse(stop.lng.toStringAsFixed(5)),
      'lineIds': <String>[lineId],
      '_key': key,
    };
    stationsByKey[key] = obj;
    stationsList.add(obj);
    return id;
  }

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final lineId = '${spec.id}_ln_${i + 1}';
    final stationIds = <String>[];
    for (final stop in line.stops) {
      final sid = getOrCreateStationId(stop, lineId);
      if (stationIds.isEmpty || stationIds.last != sid) {
        stationIds.add(sid);
      }
    }
    if (stationIds.length < 2) continue;

    final isAirportExpress =
        spec.id == 'delhi_ncr' &&
        line.cleanName.toLowerCase().contains('airport');
    final isRapidX =
        line.network.toLowerCase().contains('rapidx') ||
        line.cleanName.toLowerCase().contains('rrts');

    linesList.add(<String, dynamic>{
      'id': lineId,
      'name': _displayLineTitle(spec, line),
      'shortName': line.ref.isNotEmpty ? line.ref : _shortLineLabel(line.cleanName),
      'colorHex': line.colorHex,
      'firstTrain': isAirportExpress ? '04:45' : spec.firstTrain,
      'lastTrain': isAirportExpress ? '23:30' : spec.lastTrain,
      'sundayFirstTrain': spec.sundayFirstTrain,
      'peakHeadwayMin': isAirportExpress
          ? 10
          : (isRapidX ? 15 : spec.peakHeadwayMin),
      'offPeakHeadwayMin': isAirportExpress
          ? 15
          : (isRapidX ? 15 : spec.offPeakHeadwayMin),
      'stationIds': stationIds,
    });
  }

  // Strip internal _key and compute city centroid.
  var sumLat = 0.0;
  var sumLng = 0.0;
  for (final st in stationsList) {
    st.remove('_key');
    sumLat += st['lat'] as double;
    sumLng += st['lng'] as double;
  }
  final centerLat = stationsList.isEmpty ? 0.0 : sumLat / stationsList.length;
  final centerLng = stationsList.isEmpty ? 0.0 : sumLng / stationsList.length;

  return <String, dynamic>{
    'id': spec.id,
    'name': spec.name,
    'state': spec.state,
    'operatorName': spec.defaultOperator,
    'centerLat': double.parse(centerLat.toStringAsFixed(4)),
    'centerLng': double.parse(centerLng.toStringAsFixed(4)),
    'minFareInr': spec.minFareInr,
    'maxFareInr': spec.maxFareInr,
    'avgSpeedKmh': spec.avgSpeedKmh,
    'lines': linesList,
    'stations': stationsList,
  };
}

String _displayLineTitle(_CitySpec spec, _RawLineCandidate line) {
  final netLower = line.network.toLowerCase();
  if (spec.id == 'delhi_ncr') {
    if (netLower.contains('noida') && !line.cleanName.toLowerCase().contains('noida')) {
      return 'Noida ${line.cleanName}';
    }
    if (netLower.contains('gurgaon')) {
      return 'Rapid Metro Gurgaon';
    }
    if (netLower.contains('rapidx')) {
      return 'Namo Bharat RRTS';
    }
  }
  return line.cleanName;
}

String _cleanLineName(String raw, String network) {
  var s = raw.trim();
  // Strip route endpoint suffixes such as "(Whitefield (Kadugodi) -> Challaghatta)"
  // or ": Thaltej Gam -> Vastral Gam" while handling nested parentheses cleanly.
  final colonMatch = RegExp(r':\s*[^:]*([→➔↔]|=>|->|-->|–->|–).*$').firstMatch(s);
  if (colonMatch != null) {
    s = s.substring(0, colonMatch.start);
  }
  final parenMatch = RegExp(r'\s*\(.*([→➔↔]|=>|->|-->|–->|–).*$').firstMatch(s);
  if (parenMatch != null) {
    s = s.substring(0, parenMatch.start);
  }
  s = s.replaceAll(RegExp(r'^(Kochi Metro Phase I|Metro \d+):\s*', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'^Metro\s+', caseSensitive: false), '');
  s = s.trim();
  if (RegExp(r'^\d+[A-Za-z]?$').hasMatch(s)) {
    s = 'Line $s';
  }
  if (s.isEmpty) return network.isNotEmpty ? network : 'Metro Line';
  return s;
}

String _shortLineLabel(String lineName) {
  final words = lineName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'M';
  if (words.first.toLowerCase() == 'line' && words.length > 1) {
    return 'L${words[1]}';
  }
  return words.first;
}

String _cleanStationName(String raw) {
  var s = raw.trim();
  s = s.replaceAll(
    RegExp(
      r'\s*\((?:Aqua|Blue|Green|Yellow|Red|Purple|Violet|Pink|Magenta|Orange|Grey|Gray|Line\s*\d+)\s*(?:Line)?\)\s*$',
      caseSensitive: false,
    ),
    '',
  );
  s = s.replaceAll(RegExp(r'\s+Metro\s+Station$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+Station$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  return s.trim();
}

String _normStationKey(String name) {
  var s = name.toLowerCase();
  s = s.replaceAll('&', 'and');
  s = s.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  s = s.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
  s = s.replaceAll(RegExp(r'\b(jn|junction|terminal|depot|metro|station|road|rd)\b'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

bool _similarNames(String a, String b) {
  if (a == b) return true;
  if (a.length >= 5 && b.length >= 5 && (a.contains(b) || b.contains(a))) {
    return true;
  }
  return false;
}

String _normalizeColor(String raw, String lineName) {
  final c = raw.trim().toLowerCase();
  if (RegExp(r'^#[0-9a-f]{6}$').hasMatch(c)) {
    return c.toUpperCase();
  }
  const named = <String, String>{
    'blue': '#2563EB',
    'red': '#DC2626',
    'green': '#16A34A',
    'yellow': '#EAB308',
    'purple': '#9333EA',
    'violet': '#7C3AED',
    'magenta': '#C026D3',
    'pink': '#EC4899',
    'orange': '#EA580C',
    'aqua': '#06B6D4',
    'grey': '#64748B',
    'gray': '#64748B',
  };
  if (named.containsKey(c)) return named[c]!;
  final ln = lineName.toLowerCase();
  for (final e in named.entries) {
    if (ln.contains(e.key)) return e.value;
  }
  return '#6366F1';
}

double _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLng = (lng2 - lng1) * math.pi / 180.0;
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}
