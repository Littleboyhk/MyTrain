import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:three_js/three_js.dart' as three;

import '../../data/three_d_asset_service.dart';
import '../../models/three_d_scene_state.dart';
import '../../theme/app_theme.dart';
import '../../theme/glass_theme.dart';
import '../../utils/haptics.dart';
import '../glass_surface.dart';
import '../illustrated_coach.dart';

/// Optional test hook allowing widget tests to substitute a lightweight canvas
/// placeholder instead of creating a native OpenGL/WebGL2 context.
final threeDRendererOverrideProvider =
    Provider<
      Widget Function(
        BuildContext context,
        ThreeDSceneState sceneState,
        ThreeDCameraMode cameraMode,
        bool isDark,
      )?
    >((ref) => null);

/// Interactive 3D viewport showing the running train, its coach composition,
/// moving track/OHE corridor, and approaching or halted station platform.
///
/// The HUD header and camera-mode controls sit cleanly above and below the
/// rendering surface rather than floating over `HtmlElementView`, ensuring
/// reliable touch/click handling and scroll behaviour across Web, Android, and
/// iOS.
class LiveTrain3DView extends ConsumerStatefulWidget {
  const LiveTrain3DView({
    super.key,
    required this.sceneState,
    this.height = 230,
    this.isFullscreen = false,
    this.onToggleFullscreen,
  });

  final ThreeDSceneState sceneState;
  final double height;
  final bool isFullscreen;
  final VoidCallback? onToggleFullscreen;

  @override
  ConsumerState<LiveTrain3DView> createState() => _LiveTrain3DViewState();
}

class _LiveTrain3DViewState extends ConsumerState<LiveTrain3DView> {
  ThreeDCameraMode _cameraMode = ThreeDCameraMode.chase;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final override = ref.watch(threeDRendererOverrideProvider);
    final s = widget.sceneState;

    final String statusText;
    if (s.isHalted && s.activeStationCode != null) {
      final pf =
          (s.activePlatform != null &&
              s.activePlatform!.isNotEmpty &&
              s.activePlatform != '—')
          ? ' · PF ${s.activePlatform}'
          : '';
      statusText = 'At ${s.activeStationCode}$pf';
    } else if (s.stationOffsetZ != null && s.activeStationCode != null) {
      statusText = s.stationOffsetZ! < 0
          ? 'Near ${s.activeStationCode}'
          : 'Departing ${s.activeStationCode}';
    } else {
      statusText = 'Running';
    }

    final Widget viewport = override != null
        ? override(context, s, _cameraMode, isDark)
        : _ThreeJsTrainCanvas(
            sceneState: s,
            cameraMode: _cameraMode,
            isDark: isDark,
          );

    return Column(
      mainAxisSize: widget.isFullscreen ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top HUD bar (outside HtmlElementView bounds for clean clicks).
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            children: [
              Flexible(
                child: _HudPill(
                  icon: s.isHalted
                      ? Icons.pause_circle_filled_rounded
                      : Icons.directions_transit_rounded,
                  iconColor: s.isHalted ? GlassTheme.railAmber : g.statusGreen,
                  label: statusText,
                ),
              ),
              const SizedBox(width: 8),
              _HudPill(
                icon: Icons.speed_rounded,
                iconColor: GlassTheme.accentViolet,
                label: s.isHalted ? 'Stopped' : '${s.speedKmh.round()} km/h',
              ),
              const Spacer(),
              if (widget.onToggleFullscreen != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: widget.isFullscreen
                      ? 'Exit 3D fullscreen'
                      : 'Expand 3D view',
                  onPressed: () {
                    Haptics.selection();
                    widget.onToggleFullscreen!();
                  },
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    backgroundColor: g.fillStrong.withValues(alpha: 0.6),
                  ),
                  icon: Icon(
                    widget.isFullscreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    size: 18,
                    color: g.textPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),

        // 3D Viewport
        if (widget.isFullscreen)
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: viewport,
            ),
          )
        else
          SizedBox(
            height: widget.height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: viewport,
            ),
          ),

        // Bottom Camera Presets + Rake Info
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final mode in ThreeDCameraMode.values)
                      _CameraModeChip(
                        label: mode.label,
                        selected: _cameraMode == mode,
                        onTap: () {
                          Haptics.selection();
                          setState(() => _cameraMode = mode);
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                s.hasCoachComposition
                    ? '${s.coaches.length} coaches'
                    : 'Demo rake',
                style: AppText.label.copyWith(
                  color: g.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HudPill extends StatelessWidget {
  const _HudPill({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: g.fillStrong.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: g.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(
                color: g.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraModeChip extends StatelessWidget {
  const _CameraModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? GlassTheme.accentViolet.withValues(alpha: 0.22)
              : g.fill.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? GlassTheme.accentViolet
                : g.border.withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          label,
          style: AppText.label.copyWith(
            color: selected ? g.textPrimary : g.textSecondary,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Dedicated full-screen 3D route opened from the expand button.
class LiveTrain3DFullscreenPage extends StatelessWidget {
  const LiveTrain3DFullscreenPage({super.key, required this.sceneState});

  final ThreeDSceneState sceneState;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF090E1A)
          : const Color(0xFFE6EEF8),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: GlassSurface(
            radius: 24,
            blur: 18,
            strong: true,
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${sceneState.trainNumber} · ${sceneState.trainName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.titleStrong.copyWith(
                            color: g.textPrimary,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.close_rounded, color: g.textPrimary),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LiveTrain3DView(
                    sceneState: sceneState,
                    isFullscreen: true,
                    onToggleFullscreen: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThreeJsTrainCanvas extends ConsumerStatefulWidget {
  const _ThreeJsTrainCanvas({
    required this.sceneState,
    required this.cameraMode,
    required this.isDark,
  });

  final ThreeDSceneState sceneState;
  final ThreeDCameraMode cameraMode;
  final bool isDark;

  @override
  ConsumerState<_ThreeJsTrainCanvas> createState() =>
      _ThreeJsTrainCanvasState();
}

class _ThreeJsTrainCanvasState extends ConsumerState<_ThreeJsTrainCanvas> {
  three.ThreeJS? _threeJs;
  three.OrbitControls? _controls;
  Size? _viewportSize;

  final three.Group _trainGroup = three.Group();
  final three.Group _tracksGroup = three.Group();
  final three.Group _stationGroup = three.Group();

  three.Object3D? _locoTemplate;
  three.Object3D? _coachTemplate;
  three.Mesh? _groundMesh;
  three.MeshStandardMaterial? _groundMaterial;

  final List<three.Object3D> _trackTiles = <three.Object3D>[];
  static const double _tileLength = 6.0;
  static const int _tileCount = 16;

  double _trackScrollZ = 0.0;
  double _elapsedSec = 0.0;
  double _stationCurrentZ = 0.0;
  String _lastRakeSignature = '';
  ThreeDCameraMode? _lastCameraMode;
  bool? _lastIsDark;

  String? _loadError;
  bool _sceneReady = false;

  @override
  void didUpdateWidget(covariant _ThreeJsTrainCanvas old) {
    super.didUpdateWidget(old);
    if (_sceneReady) {
      if (old.isDark != widget.isDark) {
        _applyAtmosphere(widget.isDark);
      }
      if (old.cameraMode != widget.cameraMode) {
        _applyCameraPreset(widget.cameraMode);
      }
      _syncTrainComposition();
    }
  }

  @override
  void dispose() {
    _controls?.dispose();
    _threeJs?.dispose();
    super.dispose();
  }

  void _ensureThreeJs(Size size) {
    if (_threeJs != null) return;
    _viewportSize = size;

    final instance = three.ThreeJS(
      size: size,
      settings: three.Settings(
        antialias: true,
        clearColor: widget.isDark ? 0xFF0B1120 : 0xFFDCE8F7,
        enableShadowMap: false,
      ),
      onSetupComplete: () {
        if (mounted) {
          setState(() => _sceneReady = true);
        }
      },
      setup: () => _setupScene(size),
    );

    // Pre-initialize scene and camera synchronously so an early widget dispose
    // before async setup completes never triggers a LateInitializationError in
    // ThreeJS.dispose().
    instance.scene = three.Scene();
    instance.camera = three.PerspectiveCamera(
      45,
      size.width / math.max(1.0, size.height),
      0.1,
      240,
    );
    _threeJs = instance;
  }

  Future<void> _setupScene(Size size) async {
    final threeJs = _threeJs;
    if (threeJs == null) return;

    try {
      final packBytes = await ref
          .read(threeDAssetProvider.notifier)
          .loadCachedGlbBytes();
      if (!mounted) return;
      if (packBytes == null) {
        setState(() {
          _loadError = '3D pack files missing. Please re-download in Settings.';
        });
        return;
      }

      final loader = three.GLTFLoader();
      final locoData = await _loadGlb(loader, packBytes['loco_wap7.glb']!);
      final coachData = await _loadGlb(loader, packBytes['coach_passenger.glb']!);
      final stationData = await _loadGlb(
        loader,
        packBytes['station_platform.glb']!,
      );
      final trackData = await _loadGlb(loader, packBytes['track_segment.glb']!);

      if (!mounted) return;

      _locoTemplate = locoData.scene;
      _coachTemplate = coachData.scene;

      _applyAtmosphere(widget.isDark);

      // Lighting
      threeJs.scene.add(three.AmbientLight(0xFFFFFF, 0.55));
      threeJs.scene.add(three.HemisphereLight(0xFFF8F0, 0x334155, 0.95));
      final sun = three.DirectionalLight(0xFFFFFF, 1.35);
      sun.position.setValues(16, 28, -14);
      threeJs.scene.add(sun);

      // Ground terrain plane
      _groundMaterial = three.MeshStandardMaterial.fromMap(<String, dynamic>{
        'color': widget.isDark ? 0x182234 : 0x8BA37C,
        'roughness': 0.94,
        'metalness': 0.02,
      });
      _groundMesh = three.Mesh(
        three.PlaneGeometry(220, 220),
        _groundMaterial,
      );
      _groundMesh!.rotation.x = -math.pi / 2;
      _groundMesh!.position.y = -0.10;
      threeJs.scene.add(_groundMesh);

      // Repeating track segments
      _trackTiles.clear();
      for (var i = 0; i < _tileCount; i++) {
        final tile = trackData.scene.clone(true);
        tile.position.z = -54.0 + i * _tileLength;
        _trackTiles.add(tile);
        _tracksGroup.add(tile);
      }
      threeJs.scene.add(_tracksGroup);

      // Station diorama
      _stationGroup.add(stationData.scene);
      _stationGroup.visible = false;
      threeJs.scene.add(_stationGroup);

      // Train group
      threeJs.scene.add(_trainGroup);
      _syncTrainComposition();

      // Controls + initial camera
      _controls = three.OrbitControls(threeJs.camera, threeJs.globalKey)
        ..enableDamping = true
        ..dampingFactor = 0.08
        ..minDistance = 6.0
        ..maxDistance = 48.0
        ..maxPolarAngle = math.pi * 0.47;

      _applyCameraPreset(widget.cameraMode);

      threeJs.addAnimationEvent(_onTick);
    } catch (e) {
      debugPrint('[3DScene] setup failed: $e');
      if (mounted) {
        setState(() {
          _loadError = '3D graphics could not initialize on this browser/device.';
        });
      }
    }
  }

  Future<three.GLTFData> _loadGlb(
    three.GLTFLoader loader,
    Uint8List bytes,
  ) async {
    final data = await loader.fromBytes(bytes);
    if (data == null) {
      throw Exception('Failed to parse .glb mesh');
    }
    return data;
  }

  void _applyAtmosphere(bool isDark) {
    final threeJs = _threeJs;
    if (threeJs == null || _lastIsDark == isDark) return;
    _lastIsDark = isDark;

    final skyHex = isDark ? 0x0B1120 : 0xDCE8F7;
    threeJs.scene.background = three.Color.fromHex32(skyHex);
    threeJs.scene.fog = three.FogExp2(skyHex, 0.015);
    _groundMaterial?.color.setFromHex32(isDark ? 0x182234 : 0x8BA37C);
  }

  void _applyCameraPreset(ThreeDCameraMode mode) {
    final threeJs = _threeJs;
    final controls = _controls;
    if (threeJs == null || controls == null || _lastCameraMode == mode) return;
    _lastCameraMode = mode;

    switch (mode) {
      case ThreeDCameraMode.chase:
        threeJs.camera.position.setValues(6.2, 4.0, -13.2);
        controls.target.setValues(0, 1.0, 2.5);
      case ThreeDCameraMode.aerial:
        threeJs.camera.position.setValues(17.5, 13.5, 8.5);
        controls.target.setValues(0, 0.8, 7.0);
      case ThreeDCameraMode.platform:
        threeJs.camera.position.setValues(-4.6, 1.9, -10.8);
        controls.target.setValues(0, 1.0, -1.5);
    }
    controls.update();
  }

  void _syncTrainComposition() {
    final loco = _locoTemplate;
    final coachTemplate = _coachTemplate;
    if (loco == null || coachTemplate == null) return;

    final s = widget.sceneState;
    final signature = s.coaches.map((c) => '${c.code}:${c.type.name}').join('|');
    if (signature == _lastRakeSignature) return;
    _lastRakeSignature = signature;

    _trainGroup.clear();

    // Locomotive at the head (-Z)
    final locoInstance = loco.clone(true);
    locoInstance.position.setValues(0, 0, -6.5);
    _trainGroup.add(locoInstance);

    const double pitch = 4.75;
    for (var i = 0; i < s.coaches.length; i++) {
      final info = s.coaches[i];
      final car = coachTemplate.clone(true);
      car.position.setValues(0, 0, -6.5 + pitch * (i + 1));

      final bodyColor = CoachPalette.colorForCoach(info);
      final rgbHex = bodyColor.toARGB32() & 0x00FFFFFF;
      car.traverse((node) {
        if (node is three.Mesh && node.name == 'CoachBody') {
          final mat = node.material;
          if (mat is three.MeshStandardMaterial) {
            mat.color.setFromHex32(rgbHex);
          }
        }
      });

      _trainGroup.add(car);
    }
  }

  void _onTick(double dt) {
    final clampedDt = dt.clamp(0.0, 0.08);
    _elapsedSec += clampedDt;

    final s = widget.sceneState;
    // Scale real speed (m/s) down slightly for pleasant tabletop diorama motion.
    final visualMps = s.isHalted ? 0.0 : (s.speedMps * 0.42).clamp(2.0, 22.0);

    // Scroll track tiles backwards (+Z) while the train moves forward (-Z).
    _trackScrollZ = (_trackScrollZ + visualMps * clampedDt) % _tileLength;
    for (var i = 0; i < _trackTiles.length; i++) {
      _trackTiles[i].position.z = -54.0 + i * _tileLength + _trackScrollZ;
    }

    // Subtle rail-joint suspension sway when in motion.
    if (s.isHalted) {
      _trainGroup.position.y = 0.0;
      _trainGroup.rotation.z = 0.0;
    } else {
      _trainGroup.position.y = math.sin(_elapsedSec * 11.0).abs() * 0.015;
      _trainGroup.rotation.z = math.sin(_elapsedSec * 3.2) * 0.008;
    }

    // Position and glide the station diorama when approaching/halted/departing.
    final targetStationZ = s.stationOffsetZ;
    if (targetStationZ == null) {
      _stationGroup.visible = false;
    } else {
      if (!_stationGroup.visible) {
        _stationGroup.visible = true;
        _stationCurrentZ = targetStationZ;
      } else {
        _stationCurrentZ +=
            (targetStationZ - _stationCurrentZ) * math.min(1.0, clampedDt * 3.0);
      }
      _stationGroup.position.z = _stationCurrentZ;
    }

    _controls?.update();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    if (_loadError != null) {
      return Container(
        color: g.fill.withValues(alpha: 0.4),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.view_in_ar_rounded, color: g.textMuted, size: 32),
            const SizedBox(height: 8),
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: AppText.label.copyWith(color: g.textSecondary),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 320.0;
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : 230.0;
        final size = Size(w, h);
        _ensureThreeJs(size);

        // If layout resized (e.g. orientation change), update projection gently.
        if (_viewportSize != null &&
            (_viewportSize!.width - w).abs() > 2 &&
            _sceneReady &&
            _threeJs != null) {
          _viewportSize = size;
          _threeJs!.camera.aspect = w / math.max(1.0, h);
          _threeJs!.camera.updateProjectionMatrix();
        }

        return _threeJs!.build();
      },
    );
  }
}
