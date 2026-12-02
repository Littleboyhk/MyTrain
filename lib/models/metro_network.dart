import 'dart:ui';

import 'package:flutter/foundation.dart';

/// A city or metropolitan rapid transit network (e.g. Delhi NCR, Bengaluru).
@immutable
class MetroCity {
  MetroCity({
    required this.id,
    required this.name,
    required this.state,
    required this.operatorName,
    required this.centerLat,
    required this.centerLng,
    required this.minFareInr,
    required this.maxFareInr,
    required this.avgSpeedKmh,
    required this.lines,
    required this.stations,
  }) : _stationById = {for (final s in stations) s.id: s},
       _lineById = {for (final l in lines) l.id: l};

  final String id;
  final String name;
  final String state;
  final String operatorName;
  final double centerLat;
  final double centerLng;
  final int minFareInr;
  final int maxFareInr;
  final double avgSpeedKmh;
  final List<MetroLine> lines;
  final List<MetroStation> stations;

  final Map<String, MetroStation> _stationById;
  final Map<String, MetroLine> _lineById;

  MetroStation? stationById(String id) => _stationById[id];
  MetroLine? lineById(String id) => _lineById[id];

  factory MetroCity.fromJson(Map<String, dynamic> json) {
    final lines = ((json['lines'] as List<dynamic>?) ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(MetroLine.fromJson)
        .toList(growable: false);
    final stations =
        ((json['stations'] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(MetroStation.fromJson)
            .toList(growable: false);
    return MetroCity(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      operatorName: (json['operatorName'] ?? '').toString(),
      centerLat: (json['centerLat'] as num?)?.toDouble() ?? 0.0,
      centerLng: (json['centerLng'] as num?)?.toDouble() ?? 0.0,
      minFareInr: (json['minFareInr'] as num?)?.toInt() ?? 10,
      maxFareInr: (json['maxFareInr'] as num?)?.toInt() ?? 60,
      avgSpeedKmh: (json['avgSpeedKmh'] as num?)?.toDouble() ?? 34.0,
      lines: lines,
      stations: stations,
    );
  }
}

/// A single directional-agnostic metro corridor with ordered [stationIds].
@immutable
class MetroLine {
  const MetroLine({
    required this.id,
    required this.name,
    required this.shortName,
    required this.colorHex,
    required this.firstTrain,
    required this.lastTrain,
    required this.sundayFirstTrain,
    required this.peakHeadwayMin,
    required this.offPeakHeadwayMin,
    required this.stationIds,
  });

  final String id;
  final String name;
  final String shortName;
  final String colorHex;

  /// Weekday/Saturday first departure (`HH:mm` 24-hour local IST).
  final String firstTrain;

  /// Daily last departure (`HH:mm` 24-hour local IST).
  final String lastTrain;

  /// Sunday first departure (`HH:mm` 24-hour local IST).
  final String sundayFirstTrain;

  final int peakHeadwayMin;
  final int offPeakHeadwayMin;
  final List<String> stationIds;

  Color get color {
    final clean = colorHex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return const Color(0xFF6366F1);
  }

  factory MetroLine.fromJson(Map<String, dynamic> json) {
    return MetroLine(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      shortName: (json['shortName'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#6366F1').toString(),
      firstTrain: (json['firstTrain'] ?? '06:00').toString(),
      lastTrain: (json['lastTrain'] ?? '22:30').toString(),
      sundayFirstTrain: (json['sundayFirstTrain'] ?? '07:00').toString(),
      peakHeadwayMin: (json['peakHeadwayMin'] as num?)?.toInt() ?? 6,
      offPeakHeadwayMin: (json['offPeakHeadwayMin'] as num?)?.toInt() ?? 10,
      stationIds:
          ((json['stationIds'] as List<dynamic>?) ?? const <dynamic>[])
              .map((e) => e.toString())
              .toList(growable: false),
    );
  }
}

/// A station node belonging to one or more [MetroLine]s in a [MetroCity].
@immutable
class MetroStation {
  const MetroStation({
    required this.id,
    required this.name,
    this.code,
    required this.lat,
    required this.lng,
    required this.lineIds,
  });

  final String id;
  final String name;
  final String? code;
  final double lat;
  final double lng;
  final List<String> lineIds;

  bool get isInterchange => lineIds.length > 1;

  factory MetroStation.fromJson(Map<String, dynamic> json) {
    return MetroStation(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: json['code']?.toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      lineIds: ((json['lineIds'] as List<dynamic>?) ?? const <dynamic>[])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MetroStation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One continuous ride on a single [MetroLine] without changing trains.
@immutable
class MetroLeg {
  const MetroLeg({
    required this.line,
    required this.stations,
    required this.directionTerminal,
    required this.durationMin,
    required this.firstTrain,
    required this.lastTrain,
    required this.headwayMin,
    required this.nextTrainInMin,
    required this.isOperatingNow,
  });

  final MetroLine line;

  /// Ordered stops from boarding station (first) to alighting station (last).
  final List<MetroStation> stations;

  /// Final terminus station in the direction of travel (e.g. `Towards Noida Electronic City`).
  final String directionTerminal;

  final int durationMin;
  final String firstTrain;
  final String lastTrain;
  final int headwayMin;
  final int? nextTrainInMin;
  final bool isOperatingNow;

  MetroStation get from => stations.first;
  MetroStation get to => stations.last;
  int get stopsCount => stations.isNotEmpty ? stations.length - 1 : 0;
}

/// A complete end-to-end metro itinerary between two stations in [city].
@immutable
class MetroRouteOption {
  const MetroRouteOption({
    required this.city,
    required this.legs,
    required this.totalStops,
    required this.interchanges,
    required this.estimatedMinutes,
    required this.estimatedFareInr,
    required this.nextTrainInMin,
    required this.isOperatingNow,
    required this.badgeLabel,
    required this.scheduleNote,
  });

  final MetroCity city;
  final List<MetroLeg> legs;
  final int totalStops;
  final int interchanges;
  final int estimatedMinutes;
  final int estimatedFareInr;
  final int? nextTrainInMin;
  final bool isOperatingNow;
  final String badgeLabel;
  final String scheduleNote;

  MetroStation get origin => legs.first.from;
  MetroStation get destination => legs.last.to;
}
