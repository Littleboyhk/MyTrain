import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/offline/cached_route.dart';
import '../data/offline/route_cache_store.dart';
import '../data/saved_pnr_store.dart';
import '../data/emergency_contact_store.dart';
import '../models/pnr_status.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/haptics.dart';
import '../widgets/glass_container.dart';
import '../widgets/mesh_background.dart';
import 'coach_position_screen.dart';

/// Saved journey data that remains useful when the network is unavailable.
class OfflineJourneyPacksScreen extends ConsumerWidget {
  const OfflineJourneyPacksScreen({super.key, this.initialRoute});

  final CachedRoute? initialRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.read(offlineRouteStoreProvider).readRoutes();
    final routes = [
      if (initialRoute != null &&
          !stored.any((r) => _sameJourney(r, initialRoute!)))
        initialRoute!,
      ...stored,
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _header(context),
                const SizedBox(height: 20),
                if (routes.isEmpty)
                  _empty(context)
                else ...[
                  Text(
                    'AVAILABLE OFFLINE',
                    style: AppText.overline.copyWith(
                      color: context.glass.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final route in routes) ...[
                    _PackListTile(
                      route: route,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _OfflinePackDetail(route: route),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: context.glass.textPrimary,
        ),
        const SizedBox(width: 4),
        Text(
          'Offline Journey Packs',
          style: AppText.titleStrong.copyWith(
            color: context.glass.textPrimary,
            fontSize: 20,
          ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    final g = context.glass;
    return GlassContainer(
      radius: 22,
      blurSigma: 20,
      strong: true,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.download_for_offline_rounded,
            size: 42,
            color: g.textMuted,
          ),
          const SizedBox(height: 14),
          Text(
            'No saved journeys yet',
            style: AppText.titleStrong.copyWith(color: g.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'Open a train and tap Save offline to keep its route and timetable on this device.',
            textAlign: TextAlign.center,
            style: AppText.label.copyWith(color: g.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _PackListTile extends StatelessWidget {
  const _PackListTile({required this.route, required this.onTap});

  final CachedRoute route;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return GlassContainer(
      radius: 20,
      blurSigma: 20,
      strong: true,
      padding: const EdgeInsets.all(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Row(
          children: [
            Icon(Icons.train_rounded, color: GlassTheme.accentViolet, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    route.trainName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.titleStrong.copyWith(
                      color: g.textPrimary,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${route.trainNumber} · ${route.journeyDate}',
                    style: AppText.label.copyWith(color: g.textSecondary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${route.stations.length} stations · saved ${_age(route.cachedAt)}',
                    style: AppText.label.copyWith(
                      color: g.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: g.textMuted),
          ],
        ),
      ),
    );
  }
}

class _OfflinePackDetail extends ConsumerWidget {
  const _OfflinePackDetail({required this.route});

  final CachedRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.glass;
    final contacts = ref.watch(emergencyContactsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                      ),
                      color: g.textPrimary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Offline pack',
                        style: AppText.titleStrong.copyWith(
                          color: g.textPrimary,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete pack',
                      onPressed: () => _delete(context, ref),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: g.statusRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _identityCard(context),
                const SizedBox(height: 16),
                _section(context, 'TIMETABLE', _timetable(context)),
                const SizedBox(height: 12),
                _section(context, 'COACH POSITION', _coachSection(context)),
                const SizedBox(height: 12),
                _section(context, 'SAVED PNR', _pnrSection(context)),
                const SizedBox(height: 12),
                _section(
                  context,
                  'EMERGENCY CONTACTS',
                  _contactsSection(context, contacts),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _identityCard(BuildContext context) {
    final g = context.glass;
    return GlassContainer(
      radius: 22,
      blurSigma: 20,
      strong: true,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            Icons.offline_bolt_rounded,
            color: GlassTheme.accentViolet,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.trainName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.titleStrong.copyWith(
                    color: g.textPrimary,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${route.trainNumber} · ${route.journeyDate}',
                  style: AppText.label.copyWith(color: g.textSecondary),
                ),
                const SizedBox(height: 5),
                Text(
                  'Works without mobile data or Wi‑Fi',
                  style: AppText.label.copyWith(
                    color: g.statusGreen,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppText.overline.copyWith(color: context.glass.textMuted),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  Widget _timetable(BuildContext context) {
    final g = context.glass;
    return GlassContainer(
      radius: 18,
      blurSigma: 18,
      strong: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (int i = 0; i < route.stations.length; i++) ...[
            if (i > 0)
              Divider(height: 1, color: g.border.withValues(alpha: 0.2)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  SizedBox(
                    width: 42,
                    child: Text(
                      route.stations[i].code,
                      style: AppText.label.copyWith(
                        color: GlassTheme.accentViolet,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      route.stations[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(color: g.textPrimary),
                    ),
                  ),
                  Text(
                    _time(
                      route.stations[i].scheduledDeparture ??
                          route.stations[i].scheduledArrival,
                    ),
                    style: AppText.label.copyWith(color: g.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _coachSection(BuildContext context) {
    final g = context.glass;
    final composition = route.coachPosition;
    return GlassContainer(
      radius: 18,
      blurSigma: 18,
      strong: true,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.event_seat_rounded, color: GlassTheme.accentViolet),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              composition == null || composition.isEmpty
                  ? 'Coach composition was not published for this train.'
                  : 'Published coach composition is ready offline.',
              style: AppText.label.copyWith(
                color: g.textSecondary,
                height: 1.35,
              ),
            ),
          ),
          if (composition != null && composition.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CoachPositionScreen(
                    trainNumber: route.trainNumber,
                    trainName: route.trainName,
                    coachPosition: composition,
                    journeyDate: route.journeyDate,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
        ],
      ),
    );
  }

  Widget _pnrSection(BuildContext context) {
    return FutureBuilder<List<PnrResult>>(
      future: SavedPnrStore.instance.getSavedPnrs(),
      builder: (context, snapshot) {
        final matches = (snapshot.data ?? const <PnrResult>[])
            .where(
              (p) =>
                  p.train.number == route.trainNumber &&
                  _dateOnly(p.journeyDate) == route.journeyDate,
            )
            .toList();
        if (matches.isEmpty) {
          return _plainCard(
            context,
            'No saved PNR was found for this train day.',
          );
        }
        return _plainCard(
          context,
          matches
              .map(
                (p) =>
                    '${p.pnr} · ${p.confirmedCount}/${p.passengers.length} confirmed',
              )
              .join('\n'),
        );
      },
    );
  }

  Widget _contactsSection(
    BuildContext context,
    List<EmergencyContact> contacts,
  ) {
    if (contacts.isEmpty) {
      return _plainCard(context, 'No emergency contacts saved.');
    }
    return _plainCard(
      context,
      contacts.map((c) => '${c.displayLabel} · ${c.maskedNumber}').join('\n'),
    );
  }

  Widget _plainCard(BuildContext context, String text) {
    return GlassContainer(
      radius: 18,
      blurSigma: 18,
      strong: true,
      padding: const EdgeInsets.all(14),
      child: Text(
        text,
        style: AppText.label.copyWith(
          color: context.glass.textSecondary,
          height: 1.45,
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete offline pack?'),
        content: const Text(
          'The saved route will be removed from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    Haptics.tap();
    await ref.read(offlineRouteStoreProvider).deleteRoute(route);
    if (context.mounted) Navigator.of(context).pop();
  }
}

bool _sameJourney(CachedRoute a, CachedRoute b) =>
    a.trainNumber == b.trainNumber && a.journeyDate == b.journeyDate;

String _age(DateTime value) {
  final diff = DateTime.now().difference(value);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

String _time(DateTime? value) {
  if (value == null) return '—';
  return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

String? _dateOnly(DateTime? value) {
  if (value == null) return null;
  return '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
