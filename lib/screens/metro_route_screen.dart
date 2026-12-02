import 'package:flutter/material.dart';

import '../models/metro_network.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/haptics.dart';
import '../widgets/glass_container.dart';
import '../widgets/icon_action_button.dart';
import '../widgets/mesh_background.dart';

/// Detailed leg-by-leg Metro Route & Timings timeline screen.
class MetroRouteScreen extends StatefulWidget {
  const MetroRouteScreen({super.key, required this.route});

  final MetroRouteOption route;

  @override
  State<MetroRouteScreen> createState() => _MetroRouteScreenState();
}

class _MetroRouteScreenState extends State<MetroRouteScreen> {
  final Set<int> _expandedLegs = <int>{0};

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final r = widget.route;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                  sliver: SliverList.list(
                    children: [
                      _header(context, g, r),
                      const SizedBox(height: 14),
                      _summaryCard(g, r),
                      const SizedBox(height: 18),
                      Text(
                        'ROUTE & TIMINGS',
                        style: AppText.overline.copyWith(color: g.textMuted),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < r.legs.length; i++) ...[
                        _buildLegCard(g, r.legs[i], i),
                        if (i < r.legs.length - 1) ...[
                          const SizedBox(height: 10),
                          _interchangeBanner(
                            g,
                            atStation: r.legs[i].to,
                            nextLine: r.legs[i + 1].line,
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, GlassTheme g, MetroRouteOption r) {
    return Row(
      children: [
        IconActionButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r.origin.name} → ${r.destination.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.titleStrong.copyWith(
                  color: g.textPrimary,
                  fontSize: 17,
                ),
              ),
              Text(
                '${r.city.name} · ${r.city.operatorName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(color: g.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(GlassTheme g, MetroRouteOption r) {
    return GlassContainer(
      radius: 22,
      blurSigma: 20,
      strong: true,
      glow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (r.isOperatingNow ? g.statusGreen : GlassTheme.railAmber)
                      .withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  r.isOperatingNow && r.nextTrainInMin != null
                      ? (r.nextTrainInMin == 0
                          ? 'Scheduled · Train arriving now'
                          : 'Scheduled · Next in ~${r.nextTrainInMin} min')
                      : r.scheduleNote,
                  style: AppText.label.copyWith(
                    color: r.isOperatingNow ? g.statusGreen : GlassTheme.railAmber,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                r.badgeLabel,
                style: AppText.label.copyWith(
                  color: GlassTheme.accentViolet,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _metric(g, '${r.estimatedMinutes} min', 'Travel time'),
              _metric(g, '${r.totalStops}', 'Stops'),
              _metric(
                g,
                r.interchanges == 0 ? 'Direct' : '${r.interchanges}',
                r.interchanges == 1 ? 'Interchange' : 'Interchanges',
              ),
              _metric(g, '₹${r.estimatedFareInr}', 'Est. fare'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(GlassTheme g, String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppText.titleStrong.copyWith(
              color: g.textPrimary,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.label.copyWith(color: g.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildLegCard(GlassTheme g, MetroLeg leg, int index) {
    final expanded = _expandedLegs.contains(index);
    final lineColor = leg.line.color;

    return GlassContainer(
      radius: 20,
      blurSigma: 20,
      strong: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 36,
                decoration: BoxDecoration(
                  color: lineColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leg.line.name,
                      style: AppText.titleStrong.copyWith(
                        color: g.textPrimary,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Towards ${leg.directionTerminal} · ${leg.stopsCount} stops (~${leg.durationMin} min)',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        color: g.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: g.fillStrong.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 14, color: g.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'First ${leg.firstTrain} · Last ${leg.lastTrain} · Every ${leg.headwayMin} min',
                    style: AppText.label.copyWith(
                      color: g.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              Haptics.selection();
              setState(() {
                if (expanded) {
                  _expandedLegs.remove(index);
                } else {
                  _expandedLegs.add(index);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(
                    expanded
                        ? 'Hide ${leg.stations.length} stations'
                        : 'Show ${leg.stations.length} stations',
                    style: AppText.label.copyWith(
                      color: GlassTheme.accentViolet,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: GlassTheme.accentViolet,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            for (var s = 0; s < leg.stations.length; s++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: (s == 0 || s == leg.stations.length - 1)
                            ? lineColor
                            : g.fillStrong,
                        shape: BoxShape.circle,
                        border: Border.all(color: lineColor, width: 2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        leg.stations[s].name,
                        style: AppText.label.copyWith(
                          color: (s == 0 || s == leg.stations.length - 1)
                              ? g.textPrimary
                              : g.textSecondary,
                          fontSize: 13,
                          fontWeight: (s == 0 || s == leg.stations.length - 1)
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _interchangeBanner(
    GlassTheme g, {
    required MetroStation atStation,
    required MetroLine nextLine,
  }) {
    return GlassContainer(
      radius: 16,
      blurSigma: 0,
      strong: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(
            Icons.transfer_within_a_station_rounded,
            size: 18,
            color: GlassTheme.railAmber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Change at ${atStation.name} to ${nextLine.name} (~5 min walk)',
              style: AppText.label.copyWith(
                color: g.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
