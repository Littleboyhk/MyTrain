import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/offline/route_cache_store.dart';
import '../models/journey.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import 'glass_container.dart';

class OfflineJourneyPackCard extends ConsumerWidget {
  const OfflineJourneyPackCard({
    super.key,
    required this.journey,
    required this.journeyDate,
    required this.onTap,
  });

  final Journey journey;
  final String journeyDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cached = ref
        .read(offlineRouteStoreProvider)
        .readRoute(trainNumber: journey.trainNumber, journeyDate: journeyDate);
    final saved = cached != null;
    final g = context.glass;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: GlassContainer(
        radius: 18,
        blurSigma: 18,
        strong: true,
        padding: const EdgeInsets.all(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(
            children: [
              Icon(
                saved
                    ? Icons.offline_bolt_rounded
                    : Icons.download_for_offline_rounded,
                color: GlassTheme.accentViolet,
                size: 25,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      saved ? 'Saved for offline' : 'Save this journey offline',
                      style: AppText.titleStrong.copyWith(
                        color: g.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      saved
                          ? 'Route, timetable and coach details are ready without data.'
                          : 'Keep the route, timetable and coach details on this device.',
                      style: AppText.label.copyWith(
                        color: g.textSecondary,
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: g.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
