import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/metro_network.dart';

/// Loads and indexes the bundled Indian Metro networks dataset
/// (`assets/data/metro_networks.json`) lazily on first use.
class MetroRepository {
  MetroRepository(this.cities)
    : _byId = {for (final c in cities) c.id: c};

  final List<MetroCity> cities;
  final Map<String, MetroCity> _byId;

  static Future<MetroRepository>? _cachedFuture;

  /// Loads from `rootBundle` once and caches across screens.
  static Future<MetroRepository> load({String? overrideJson}) {
    if (overrideJson != null) {
      return Future<MetroRepository>.value(fromJsonString(overrideJson));
    }
    return _cachedFuture ??= rootBundle
        .loadString('assets/data/metro_networks.json')
        .then(fromJsonString);
  }

  static MetroRepository fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final cities = ((decoded['cities'] as List<dynamic>?) ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(MetroCity.fromJson)
        .where((c) => c.lines.isNotEmpty && c.stations.isNotEmpty)
        .toList(growable: false);
    return MetroRepository(cities);
  }

  MetroCity? cityById(String id) => _byId[id];

  /// Ranked station search inside [city]: exact > prefix > word prefix >
  /// substring > line name match. Empty query prioritizes interchange hubs.
  List<MetroStation> searchStations(
    MetroCity city,
    String query, {
    int limit = 60,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      final sorted = List<MetroStation>.from(city.stations)
        ..sort((a, b) {
          final byInter = (b.lineIds.length).compareTo(a.lineIds.length);
          return byInter != 0 ? byInter : a.name.compareTo(b.name);
        });
      return sorted.take(limit).toList(growable: false);
    }

    final scored = <({MetroStation station, int score})>[];
    for (final st in city.stations) {
      final score = _scoreStation(city, st, q);
      if (score > 0) scored.add((station: st, score: score));
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byInter = b.station.lineIds.length.compareTo(a.station.lineIds.length);
      return byInter != 0 ? byInter : a.station.name.compareTo(b.station.name);
    });
    return scored.take(limit).map((e) => e.station).toList(growable: false);
  }

  int _scoreStation(MetroCity city, MetroStation st, String q) {
    final lower = st.name.toLowerCase();
    final codeLower = st.code?.toLowerCase();
    var score = 0;
    if (codeLower != null && codeLower == q) {
      score = 1000;
    } else if (lower == q) {
      score = 950;
    } else if (lower.startsWith(q)) {
      score = 780;
    } else if (lower.split(RegExp(r'\s+')).any((w) => w.startsWith(q))) {
      score = 640;
    } else if (lower.contains(q)) {
      score = 440;
    } else {
      for (final lid in st.lineIds) {
        final line = city.lineById(lid);
        if (line != null && line.name.toLowerCase().contains(q)) {
          score = 260;
          break;
        }
      }
    }
    if (score == 0) return 0;
    if (st.isInterchange) score += 20;
    return score - (lower.length ~/ 12);
  }

  /// Finds the nearest metro city within [maxKm] (defaults to 60 km).
  MetroCity? nearestCity(double lat, double lng, {double maxKm = 60.0}) {
    MetroCity? best;
    var bestKm = maxKm;
    for (final city in cities) {
      final km = haversineKm(lat, lng, city.centerLat, city.centerLng);
      if (km <= bestKm) {
        bestKm = km;
        best = city;
      }
    }
    return best;
  }

  /// Finds the nearest metro station across all Indian networks within [maxKm].
  ({MetroCity city, MetroStation station, double distanceKm})?
  nearestStation(double lat, double lng, {double maxKm = 15.0}) {
    MetroCity? bestCity;
    MetroStation? bestStation;
    var bestKm = maxKm;

    for (final city in cities) {
      // Quick bounding skip for cities > 80 km from centroid.
      if (haversineKm(lat, lng, city.centerLat, city.centerLng) > 85.0) {
        continue;
      }
      for (final st in city.stations) {
        final km = haversineKm(lat, lng, st.lat, st.lng);
        if (km <= bestKm) {
          bestKm = km;
          bestCity = city;
          bestStation = st;
        }
      }
    }

    if (bestCity == null || bestStation == null) return null;
    return (city: bestCity, station: bestStation, distanceKm: bestKm);
  }

  static double haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371.0;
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
}

final metroRepositoryProvider = FutureProvider<MetroRepository>((ref) {
  return MetroRepository.load();
});
