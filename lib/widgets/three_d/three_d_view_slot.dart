import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_settings_controller.dart';
import '../../data/three_d_asset_service.dart';
import '../../models/three_d_scene_state.dart';
import '../../models/tracking_state.dart';
import '../../theme/app_theme.dart';
import '../../theme/glass_theme.dart';
import '../../utils/haptics.dart';
import '../glass_container.dart';
import 'live_train_3d_view.dart';

/// Optional 3D Live View card placed on [LiveTrackingScreen] below
/// [JourneyHeroCard].
///
/// Analogous to [RouteMapSlot]: returns [SizedBox.shrink] when
/// `Settings › 3D Live View` is off so fresh installs pay zero GPU, storage, or
/// layout cost. When enabled, renders either a compact download prompt or the
/// collapsible [LiveTrain3DView] diorama.
class ThreeDViewSlot extends ConsumerStatefulWidget {
  const ThreeDViewSlot({super.key, required this.state});

  final TrackingReady state;

  @override
  ConsumerState<ThreeDViewSlot> createState() => _ThreeDViewSlotState();
}

class _ThreeDViewSlotState extends ConsumerState<ThreeDViewSlot> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(
      appSettingsProvider.select((s) => s.enable3dView),
    );
    if (!enabled) return const SizedBox.shrink();

    final packState = ref.watch(threeDAssetProvider);
    final g = context.glass;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: GlassContainer(
        radius: 22,
        blurSigma: 20,
        strong: true,
        padding: EdgeInsets.zero,
        child: switch (packState) {
          ThreeDPackReady() => _buildReadyCard(context, g),
          ThreeDPackDownloading(:final progress, :final currentAsset) =>
            _buildDownloadingCard(context, g, progress, currentAsset),
          ThreeDPackError(:final message) => _buildDownloadPrompt(
            context,
            g,
            error: message,
          ),
          ThreeDPackNotDownloaded(:final estimatedBytes) =>
            _buildDownloadPrompt(
              context,
              g,
              estimatedBytes: estimatedBytes,
            ),
        },
      ),
    );
  }

  Widget _buildReadyCard(BuildContext context, GlassTheme g) {
    final sceneState = ThreeDSceneState.fromTracking(widget.state);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            Haptics.selection();
            setState(() => _expanded = !_expanded);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const Icon(
                  Icons.view_in_ar_rounded,
                  size: 20,
                  color: GlassTheme.accentViolet,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '3D Live View',
                    style: AppText.titleStrong.copyWith(
                      color: g.textPrimary,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                Text(
                  _expanded ? 'Hide' : 'Show',
                  style: AppText.label.copyWith(
                    color: g.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: g.textMuted,
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          Divider(height: 1, color: g.border.withValues(alpha: 0.4)),
          LiveTrain3DView(
            sceneState: sceneState,
            height: 220,
            onToggleFullscreen: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      LiveTrain3DFullscreenPage(sceneState: sceneState),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDownloadingCard(
    BuildContext context,
    GlassTheme g,
    double progress,
    String currentAsset,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.downloading_rounded,
                size: 20,
                color: GlassTheme.accentViolet,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Downloading 3D pack (${(progress * 100).round()}%)',
                  style: AppText.titleStrong.copyWith(
                    color: g.textPrimary,
                    fontSize: 14,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  ref.read(threeDAssetProvider.notifier).cancelDownload();
                },
                child: const Text('Cancel'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              color: GlassTheme.accentViolet,
              backgroundColor: g.fillStrong.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            currentAsset,
            style: AppText.label.copyWith(color: g.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadPrompt(
    BuildContext context,
    GlassTheme g, {
    int? estimatedBytes,
    String? error,
  }) {
    final subtitle = error ??
        'Download the 3D train & station pack (~${formatPackBytes(estimatedBytes ?? 0)}) to render this journey in 3D.';

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            error != null
                ? Icons.error_outline_rounded
                : Icons.view_in_ar_rounded,
            size: 24,
            color: error != null ? g.statusRed : GlassTheme.accentViolet,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '3D Live View',
                  style: AppText.titleStrong.copyWith(
                    color: g.textPrimary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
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
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              Haptics.selection();
              ref.read(threeDAssetProvider.notifier).downloadPack();
            },
            style: FilledButton.styleFrom(
              backgroundColor: GlassTheme.accentViolet,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: Text(error != null ? 'Retry' : 'Download'),
          ),
        ],
      ),
    );
  }
}
