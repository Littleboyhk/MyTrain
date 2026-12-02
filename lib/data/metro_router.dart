import 'dart:collection';
import 'dart:math' as math;

import '../models/metro_network.dart';
import 'metro_repository.dart';

/// Computes scheduled metro departures, headways, and operating status from
/// published Indian metro line timetables.
class MetroScheduleService {
  const MetroScheduleService._();

  static ({
    bool isOperatingNow,
    int headwayMin,
    int? nextTrainInMin,
    String firstTrain,
    String lastTrain,
    String note,
  }) evaluateLine(MetroLine line, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final isSunday = t.weekday == DateTime.sunday;
    final firstStr = isSunday ? line.sundayFirstTrain : line.firstTrain;
    final lastStr = line.lastTrain;

    final firstMin = _parseHhmmMinutes(firstStr);
    final lastMin = _parseHhmmMinutes(lastStr);
    final curMin = t.hour * 60 + t.minute;

    final isPeak =
        !isSunday &&
        ((curMin >= 8 * 60 && curMin <= 11 * 60) ||
            (curMin >= 17 * 60 && curMin <= 20 * 60 + 30));
    final headway = isPeak ? line.peakHeadwayMin : line.offPeakHeadwayMin;

    final operating = curMin >= firstMin && curMin <= lastMin;
    if (!operating) {
      return (
        isOperatingNow: false,
        headwayMin: headway,
        nextTrainInMin: null,
        firstTrain: firstStr,
        lastTrain: lastStr,
        note: 'Closed · First train $firstStr',
      );
    }

    final elapsed = curMin - firstMin;
    final rem = elapsed % math.max<int>(1, headway);
    final int nextIn = rem == 0 ? 0 : headway - rem;

    return (
      isOperatingNow: true,
      headwayMin: headway,
      nextTrainInMin: nextIn,
      firstTrain: firstStr,
      lastTrain: lastStr,
      note: 'Scheduled · Every $headway min',
    );
  }

  static int _parseHhmmMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return 360;
    final h = int.tryParse(parts[0].trim()) ?? 6;
    final m = int.tryParse(parts[1].trim()) ?? 0;
    return h * 60 + m;
  }
}

class _GraphEdge {
  final String toStationId;
  final String toLineId;
  final double costMinutes;
  final bool isTransfer;

  const _GraphEdge({
    required this.toStationId,
    required this.toLineId,
    required this.costMinutes,
    required this.isTransfer,
  });
}

/// Graph-based metro route planner supporting multi-line interchanges and
/// nearby-station walking links (e.g. Noida Sector 52 ↔ Sector 51).
class MetroRouter {
  const MetroRouter._();

  /// Returns up to 2 distinct route options (Fastest, and Least Interchanges
  /// if different) between [fromStationId] and [toStationId] in [city].
  static List<MetroRouteOption> findRoutes(
    MetroCity city, {
    required String fromStationId,
    required String toStationId,
    DateTime? now,
  }) {
    if (fromStationId == toStationId) return const <MetroRouteOption>[];
    final fromSt = city.stationById(fromStationId);
    final toSt = city.stationById(toStationId);
    if (fromSt == null || toSt == null) return const <MetroRouteOption>[];

    final fastest = _dijkstra(
      city,
      fromSt,
      toSt,
      transferPenaltyMin: 5.0,
      badgeLabel: 'Fastest',
      now: now,
    );
    if (fastest == null) return const <MetroRouteOption>[];

    final results = <MetroRouteOption>[fastest];

    if (fastest.interchanges > 0) {
      final fewerTransfers = _dijkstra(
        city,
        fromSt,
        toSt,
        transferPenaltyMin: 24.0,
        badgeLabel: 'Least changes',
        now: now,
      );
      if (fewerTransfers != null &&
          !_samePath(fastest, fewerTransfers)) {
        results.add(fewerTransfers);
      }
    }

    return results;
  }

  static bool _samePath(MetroRouteOption a, MetroRouteOption b) {
    if (a.legs.length != b.legs.length) return false;
    for (var i = 0; i < a.legs.length; i++) {
      if (a.legs[i].line.id != b.legs[i].line.id ||
          a.legs[i].from.id != b.legs[i].from.id ||
          a.legs[i].to.id != b.legs[i].to.id) {
        return false;
      }
    }
    return true;
  }

  static MetroRouteOption? _dijkstra(
    MetroCity city,
    MetroStation fromSt,
    MetroStation toSt, {
    required double transferPenaltyMin,
    required String badgeLabel,
    DateTime? now,
  }) {
    final adj = _buildGraph(city, transferPenaltyMin);

    // State key: "<stationId>|<lineId>"
    final dist = <String, double>{};
    final prev = <String, ({String prevKey, bool isTransfer})>{};
    final queue = SplayTreeSet<({double cost, String key})>((a, b) {
      final cmp = a.cost.compareTo(b.cost);
      return cmp != 0 ? cmp : a.key.compareTo(b.key);
    });

    for (final lid in fromSt.lineIds) {
      final k = '${fromSt.id}|$lid';
      dist[k] = 0.0;
      queue.add((cost: 0.0, key: k));
    }

    String? bestEndKey;
    var bestEndCost = double.infinity;

    while (queue.isNotEmpty) {
      final current = queue.first;
      queue.remove(current);
      if (current.cost > (dist[current.key] ?? double.infinity)) continue;

      final sep = current.key.indexOf('|');
      final curStationId = current.key.substring(0, sep);

      if (curStationId == toSt.id) {
        bestEndKey = current.key;
        bestEndCost = current.cost;
        break;
      }

      for (final edge in adj[current.key] ?? const <_GraphEdge>[]) {
        final nextKey = '${edge.toStationId}|${edge.toLineId}';
        final nextCost = current.cost + edge.costMinutes;
        if (nextCost < (dist[nextKey] ?? double.infinity)) {
          dist[nextKey] = nextCost;
          prev[nextKey] = (prevKey: current.key, isTransfer: edge.isTransfer);
          queue.add((cost: nextCost, key: nextKey));
        }
      }
    }

    if (bestEndKey == null || bestEndCost.isInfinite) return null;

    // Reconstruct path of (stationId, lineId).
    final steps = <({String stationId, String lineId})>[];
    var cursor = bestEndKey;
    while (true) {
      final sep = cursor.indexOf('|');
      steps.add((
        stationId: cursor.substring(0, sep),
        lineId: cursor.substring(sep + 1),
      ));
      final p = prev[cursor];
      if (p == null) break;
      cursor = p.prevKey;
    }
    final ordered = steps.reversed.toList(growable: false);

    // Group consecutive steps on the same lineId into MetroLeg objects.
    final legs = <MetroLeg>[];
    var i = 0;
    var totalDistanceKm = 0.0;

    while (i < ordered.length) {
      final lineId = ordered[i].lineId;
      final line = city.lineById(lineId);
      if (line == null) break;

      final legStations = <MetroStation>[];
      while (i < ordered.length && ordered[i].lineId == lineId) {
        final st = city.stationById(ordered[i].stationId);
        if (st != null &&
            (legStations.isEmpty || legStations.last.id != st.id)) {
          legStations.add(st);
        }
        i++;
      }

      if (legStations.length < 2) {
        // Pure walking transfer node without riding on that line: skip empty leg.
        continue;
      }

      var legDistKm = 0.0;
      for (var k = 0; k < legStations.length - 1; k++) {
        legDistKm += MetroRepository.haversineKm(
          legStations[k].lat,
          legStations[k].lng,
          legStations[k + 1].lat,
          legStations[k + 1].lng,
        );
      }
      totalDistanceKm += legDistKm;

      final legMinutes = math.max(
        (legStations.length - 1) * 2,
        (legDistKm / city.avgSpeedKmh * 60.0).round(),
      );

      final terminalName = _resolveTerminal(city, line, legStations);
      final sched = MetroScheduleService.evaluateLine(line, now: now);

      legs.add(
        MetroLeg(
          line: line,
          stations: legStations,
          directionTerminal: terminalName,
          durationMin: legMinutes,
          firstTrain: sched.firstTrain,
          lastTrain: sched.lastTrain,
          headwayMin: sched.headwayMin,
          nextTrainInMin: sched.nextTrainInMin,
          isOperatingNow: sched.isOperatingNow,
        ),
      );
    }

    if (legs.isEmpty) return null;

    final totalStops = legs.fold<int>(0, (sum, l) => sum + l.stopsCount);
    final interchanges = math.max(0, legs.length - 1);
    final totalMinutes =
        legs.fold<int>(0, (sum, l) => sum + l.durationMin) + interchanges * 5;
    final fare = _estimateFare(city, totalStops, totalDistanceKm);
    final firstLeg = legs.first;

    return MetroRouteOption(
      city: city,
      legs: legs,
      totalStops: totalStops,
      interchanges: interchanges,
      estimatedMinutes: totalMinutes,
      estimatedFareInr: fare,
      nextTrainInMin: firstLeg.nextTrainInMin,
      isOperatingNow: legs.every((l) => l.isOperatingNow),
      badgeLabel: badgeLabel,
      scheduleNote: firstLeg.isOperatingNow
          ? 'Scheduled · Every ${firstLeg.headwayMin} min'
          : 'Closed · First train ${firstLeg.firstTrain}',
    );
  }

  static Map<String, List<_GraphEdge>> _buildGraph(
    MetroCity city,
    double transferPenaltyMin,
  ) {
    final adj = <String, List<_GraphEdge>>{};

    void addEdge(String fromKey, _GraphEdge edge) {
      adj.putIfAbsent(fromKey, () => <_GraphEdge>[]).add(edge);
    }

    // In-line ride edges.
    for (final line in city.lines) {
      final ids = line.stationIds;
      for (var i = 0; i < ids.length - 1; i++) {
        final a = city.stationById(ids[i]);
        final b = city.stationById(ids[i + 1]);
        if (a == null || b == null) continue;
        final km = MetroRepository.haversineKm(a.lat, a.lng, b.lat, b.lng);
        final rideMin = math.max(2.0, km / city.avgSpeedKmh * 60.0);
        addEdge(
          '${a.id}|${line.id}',
          _GraphEdge(
            toStationId: b.id,
            toLineId: line.id,
            costMinutes: rideMin,
            isTransfer: false,
          ),
        );
        addEdge(
          '${b.id}|${line.id}',
          _GraphEdge(
            toStationId: a.id,
            toLineId: line.id,
            costMinutes: rideMin,
            isTransfer: false,
          ),
        );
      }
    }

    // Same-station interchange edges.
    for (final st in city.stations) {
      if (st.lineIds.length < 2) continue;
      for (final l1 in st.lineIds) {
        for (final l2 in st.lineIds) {
          if (l1 == l2) continue;
          addEdge(
            '${st.id}|$l1',
            _GraphEdge(
              toStationId: st.id,
              toLineId: l2,
              costMinutes: transferPenaltyMin,
              isTransfer: true,
            ),
          );
        }
      }
    }

    // Nearby-station skywalk interchange links (within 350m, e.g. Noida Sec 52 <-> Sec 51).
    for (var i = 0; i < city.stations.length; i++) {
      final a = city.stations[i];
      for (var j = i + 1; j < city.stations.length; j++) {
        final b = city.stations[j];
        final distKm = MetroRepository.haversineKm(a.lat, a.lng, b.lat, b.lng);
        if (distKm > 0.35) continue;
        final sharesLine = a.lineIds.any((l) => b.lineIds.contains(l));
        if (sharesLine) continue;
        for (final l1 in a.lineIds) {
          for (final l2 in b.lineIds) {
            addEdge(
              '${a.id}|$l1',
              _GraphEdge(
                toStationId: b.id,
                toLineId: l2,
                costMinutes: transferPenaltyMin + 3.0,
                isTransfer: true,
              ),
            );
            addEdge(
              '${b.id}|$l2',
              _GraphEdge(
                toStationId: a.id,
                toLineId: l1,
                costMinutes: transferPenaltyMin + 3.0,
                isTransfer: true,
              ),
            );
          }
        }
      }
    }

    return adj;
  }

  static String _resolveTerminal(
    MetroCity city,
    MetroLine line,
    List<MetroStation> legStations,
  ) {
    if (line.stationIds.isEmpty || legStations.length < 2) {
      return line.name;
    }
    final firstIdx = line.stationIds.indexOf(legStations.first.id);
    final secondIdx = line.stationIds.indexOf(legStations[1].id);
    if (firstIdx >= 0 && secondIdx >= 0) {
      final terminalId = secondIdx > firstIdx
          ? line.stationIds.last
          : line.stationIds.first;
      return city.stationById(terminalId)?.name ?? legStations.last.name;
    }
    return legStations.last.name;
  }

  static int _estimateFare(MetroCity city, int totalStops, double km) {
    // Distance/stop-based slab interpolation matching Indian metro tariffs.
    final raw = city.minFareInr +
        ((km * 2.2) + (totalStops * 1.0)).round().clamp(
          0,
          city.maxFareInr - city.minFareInr,
        );
    // Round to nearest ₹5 or ₹10 slab cleanly.
    final rounded = ((raw + 2) ~/ 5) * 5;
    return rounded.clamp(city.minFareInr, city.maxFareInr);
  }
}
