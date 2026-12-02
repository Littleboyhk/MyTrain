import 'package:flutter/foundation.dart';

import 'coach_position.dart';
import 'station.dart';
import 'tracking_state.dart';

/// Camera presets available in the 3D Live View viewport.
enum ThreeDCameraMode {
  chase('Chase'),
  aerial('Aerial'),
  platform('Platform');

  const ThreeDCameraMode(this.label);
  final String label;
}

/// Pure scene parameters derived from [TrackingReady] for [LiveTrain3DView].
///
/// Decoupling this translation from the WebGL/ANGLE renderer keeps all speed,
/// halt, station-proximity, and coach-rake logic deterministically unit-testable
/// without requiring a GPU context.
@immutable
class ThreeDSceneState {
  const ThreeDSceneState({
    required this.trainNumber,
    required this.trainName,
    required this.speedKmh,
    required this.isHalted,
    required this.stationOffsetZ,
    required this.activeStationCode,
    required this.activeStationName,
    required this.activePlatform,
    required this.nextStopCode,
    required this.nextStopName,
    required this.distanceToNextStopKm,
    required this.coaches,
    required this.hasCoachComposition,
  });

  final String trainNumber;
  final String trainName;

  /// Current display speed in km/h (0 when halted).
  final double speedKmh;

  /// True when the train is stationary at a halt or at terminus.
  final bool isHalted;

  /// Position of the visible 3D station diorama along the Z track axis relative
  /// to the train center (`-Z` = ahead of loco, `0` = aligned at platform,
  /// `+Z` = receding behind train), or null when cruising on open track.
  final double? stationOffsetZ;

  final String? activeStationCode;
  final String? activeStationName;
  final String? activePlatform;

  final String nextStopCode;
  final String nextStopName;
  final double distanceToNextStopKm;

  /// Ordered passenger/utility coaches behind the locomotive.
  final List<CoachInfo> coaches;

  /// True when [coaches] came from the real parsed [Journey.coachPosition]
  /// string rather than generic visual stand-in cars.
  final bool hasCoachComposition;

  /// Visual speed in metres/second for scrolling tracks, sleepers, and OHE poles.
  double get speedMps => speedKmh / 3.6;

  /// Builds scene parameters from a live [TrackingReady] snapshot.
  factory ThreeDSceneState.fromTracking(TrackingReady state) {
    final progress = state.position.segmentProgress.clamp(0.0, 1.0);
    final Station from = state.fromStation;
    final Station current = state.currentStation;
    final Station nextStop = state.nextStop;

    final bool atFromHalt =
        (progress <= 0.002 ||
            (state.distanceCoveredKm - from.distanceFromOriginKm).abs() < 0.15) &&
        !from.isPassThrough;
    final bool atCurrentHalt =
        (progress >= 0.999 || state.distanceToNextKm < 0.15) &&
        !current.isPassThrough;
    final bool gpsStationary =
        state.measuredSpeedKmh != null && state.measuredSpeedKmh! < 2.0;

    final bool halted = state.isArrived || atFromHalt || atCurrentHalt || gpsStationary;

    double speed = 0.0;
    if (!halted) {
      speed = (state.measuredSpeedKmh ?? state.effectiveSpeedKmh)
          .clamp(0.0, 200.0);
    }

    double? stationZ;
    Station? activeStation;

    if (state.isArrived || atCurrentHalt) {
      stationZ = 0.0;
      activeStation = current;
    } else if (atFromHalt) {
      stationZ = 0.0;
      activeStation = from;
    } else if (progress <= 0.08 && !from.isPassThrough) {
      // Departed station smoothly recedes behind the train.
      stationZ = progress * 480.0;
      activeStation = from;
    } else if (state.distanceToNextStopKm <= 3.0) {
      // Approaching next scheduled stop from ahead (-Z).
      stationZ = -(state.distanceToNextStopKm * 14.0).clamp(0.0, 42.0);
      activeStation = nextStop;
    }

    final parsed = CoachPosition.parse(state.journey.coachPosition);
    final List<CoachInfo> rake;
    final bool hasRealRake;

    if (parsed != null && parsed.coaches.isNotEmpty) {
      // Drop leading engine tokens so the 3D locomotive isn't duplicated.
      rake = parsed.coaches
          .where((c) => c.type != CoachType.engine)
          .take(10)
          .toList(growable: false);
      hasRealRake = true;
    } else {
      rake = _genericStandInRake;
      hasRealRake = false;
    }

    return ThreeDSceneState(
      trainNumber: state.journey.trainNumber,
      trainName: state.journey.trainName,
      speedKmh: speed,
      isHalted: halted,
      stationOffsetZ: stationZ,
      activeStationCode: activeStation?.code,
      activeStationName: activeStation?.name,
      activePlatform: activeStation?.platform,
      nextStopCode: nextStop.code,
      nextStopName: nextStop.name,
      distanceToNextStopKm: state.distanceToNextStopKm,
      coaches: rake,
      hasCoachComposition: hasRealRake,
    );
  }

  static const List<CoachInfo> _genericStandInRake = <CoachInfo>[
    CoachInfo(
      code: 'SLR',
      label: 'Luggage & Brake',
      type: CoachType.luggageBrake,
      index: 0,
      confidence: CoachConfidence.likely,
    ),
    CoachInfo(
      code: 'GEN',
      label: 'General',
      type: CoachType.general,
      index: 1,
      confidence: CoachConfidence.likely,
    ),
    CoachInfo(
      code: 'S1',
      label: 'Sleeper',
      type: CoachType.sleeper,
      index: 2,
      confidence: CoachConfidence.likely,
    ),
    CoachInfo(
      code: 'B1',
      label: 'AC 3-Tier',
      type: CoachType.ac3,
      index: 3,
      confidence: CoachConfidence.likely,
    ),
    CoachInfo(
      code: 'A1',
      label: 'AC 2-Tier',
      type: CoachType.ac2,
      index: 4,
      confidence: CoachConfidence.likely,
    ),
    CoachInfo(
      code: 'H1',
      label: 'AC First Class',
      type: CoachType.ac1,
      index: 5,
      confidence: CoachConfidence.likely,
    ),
  ];
}
