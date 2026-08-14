import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_settings_controller.dart';
import 'static_route_map_visual.dart';

/// The satellite route map at the top of a train card — or nothing at all.
///
/// Wraps [StaticRouteMapVisual] in the `Settings › Map view` opt-in
/// ([AppSettings.showRouteMap]), which is **off on a fresh install**: a list of
/// ten results otherwise fires ten sets of Esri tile requests on mobile data
/// before the rider has read one departure time.
///
/// Exists as its own widget so both train lists — the home screen's results and
/// the full search-results screen — share one definition of "should there be a
/// map here". With the check inlined at each call site, one of them would
/// eventually be missed and the setting would look broken depending on where the
/// user searched from.
///
/// Returning [SizedBox.shrink] when off is layout-safe: [StaticRouteMapVisual]
/// already does exactly that for a train whose polyline cannot be resolved, and
/// it owns its own bottom padding, so an empty slot leaves no orphaned gap.
class RouteMapSlot extends ConsumerWidget {
  const RouteMapSlot({
    super.key,
    required this.trainNumber,
    this.fromCode,
    this.toCode,
    this.height = 130,
  });

  final String trainNumber;
  final String? fromCode;
  final String? toCode;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Selecting the single field keeps an unrelated settings change — clock
    // format, alarm tone — from rebuilding every card in a long list.
    final bool show =
        ref.watch(appSettingsProvider.select((s) => s.showRouteMap));
    if (!show) return const SizedBox.shrink();

    return StaticRouteMapVisual(
      trainNumber: trainNumber,
      fromCode: fromCode,
      toCode: toCode,
      height: height,
    );
  }
}
