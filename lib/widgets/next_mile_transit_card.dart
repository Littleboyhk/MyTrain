import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/metro_repository.dart';
import '../data/station_coords.dart';
import '../models/metro_network.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass_container.dart';

/// Next-Mile Transit Card showing destination station exit gates, real nearest
/// metro connection (via [MetroRepository] + [StationCoords]), and taxi info.
class NextMileTransitCard extends ConsumerWidget {
  const NextMileTransitCard({
    super.key,
    required this.destinationStationName,
    required this.destinationStationCode,
  });

  final String destinationStationName;
  final String destinationStationCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.glass;
    final metroAsync = ref.watch(metroRepositoryProvider);
    final coords = StationCoords.lookup(destinationStationCode);

    String metroSubtitle = 'Checking nearby metro stations…';
    if (coords == null) {
      metroSubtitle = 'Local metro coordinates unavailable for $destinationStationCode';
    } else {
      metroSubtitle = metroAsync.when(
        loading: () => 'Checking nearby metro stations…',
        error: (_, _) => 'Metro network lookup unavailable',
        data: (repo) {
          final nearest = repo.nearestStation(
            coords.latitude,
            coords.longitude,
            maxKm: 8.0,
          );
          if (nearest == null) {
            return 'No operational metro station within 8 km of $destinationStationCode';
          }
          final lines = nearest.station.lineIds
              .map(nearest.city.lineById)
              .whereType<MetroLine>()
              .map((l) => l.name)
              .join(' / ');
          final distLabel = nearest.distanceKm < 1.0
              ? '${(nearest.distanceKm * 1000).round()} m'
              : '${nearest.distanceKm.toStringAsFixed(1)} km';
          return '${nearest.station.name} (${nearest.city.name} · $lines) — $distLabel away';
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: GlassContainer(
        radius: 20,
        blurSigma: 20,
        strong: true,
        glow: true,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.subway_rounded,
                  color: GlassTheme.accentViolet,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Next-Mile Transit · $destinationStationName ($destinationStationCode)',
                    style: AppText.titleStrong.copyWith(
                      color: g.textPrimary,
                      fontSize: 15.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _infoRow(
              context,
              icon: Icons.door_front_door_rounded,
              title: 'Primary Exit Gates',
              subtitle: 'Main Platform Exit · FOB North Concourse',
            ),
            const SizedBox(height: 8),
            _infoRow(
              context,
              icon: Icons.directions_subway_rounded,
              title: 'Nearest Metro Connection',
              subtitle: metroSubtitle,
            ),
            const SizedBox(height: 8),
            _infoRow(
              context,
              icon: Icons.local_taxi_rounded,
              title: 'Prepaid Taxi & Auto Booth',
              subtitle: 'Official IR prepaid Auto/Taxi counter outside main exit',
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final g = context.glass;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: g.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppText.label.copyWith(
                  color: g.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppText.label.copyWith(
                  color: g.textSecondary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
