import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Generates spec-compliant glTF 2.0 binary (`.glb`) meshes for the
/// starter 3D train & station pack.
///
/// Keeping this builder in pure Dart allows:
///   1. `tool/generate_3d_pack.dart` to export static `.glb` + `manifest.json`
///      files ready to upload to a Supabase Storage bucket, and
///   2. [ThreeDAssetService] to fall back to generating and caching the exact
///      same `.glb` binary files locally when no remote HD pack has been
///      published yet — exercising the identical `GLTFLoader` pipeline without
///      bloating the app binary with pre-bundled assets.
class ThreeDGlbGenerator {
  const ThreeDGlbGenerator._();

  static const List<String> assetFileNames = <String>[
    'loco_wap7.glb',
    'coach_passenger.glb',
    'station_platform.glb',
    'track_segment.glb',
  ];

  /// Builds all four starter `.glb` files keyed by filename.
  static Map<String, Uint8List> buildStarterPack() => <String, Uint8List>{
    'loco_wap7.glb': buildLocomotiveGlb(),
    'coach_passenger.glb': buildCoachGlb(),
    'station_platform.glb': buildStationPlatformGlb(),
    'track_segment.glb': buildTrackSegmentGlb(),
  };

  /// Indian Railways WAP-7 inspired electric locomotive centered at origin,
  /// facing `-Z` (forward direction of travel).
  static Uint8List buildLocomotiveGlb() {
    final b = _GlbBuilder();

    final hull = b.addMaterial('LocoHull', 0xFF232B3B, metalness: 0.25, roughness: 0.48);
    final stripe = b.addMaterial('LocoStripe', 0xFFF97316, metalness: 0.15, roughness: 0.42);
    final cream = b.addMaterial('LocoTrim', 0xFFE8EAEE, metalness: 0.12, roughness: 0.45);
    final glass = b.addMaterial('CabGlass', 0xFF0F172A, metalness: 0.65, roughness: 0.18);
    final steel = b.addMaterial('BogieSteel', 0xFF3A4150, metalness: 0.72, roughness: 0.35);
    final headlight = b.addMaterial(
      'Headlight',
      0xFFFFF3C4,
      metalness: 0.1,
      roughness: 0.2,
      emissiveHex: 0xFFFFE082,
    );
    final panto = b.addMaterial('Pantograph', 0xFFDC2626, metalness: 0.45, roughness: 0.38);

    // Underframe chassis & cowcatcher
    b.addBox('Chassis', 0, 0.36, 0, 1.24, 0.16, 4.35, steel);
    b.addBox('CowcatcherFront', 0, 0.22, -2.22, 1.16, 0.16, 0.22, stripe);

    // Main loco body & signature orange belt
    b.addBox('BodyMain', 0, 0.94, 0, 1.26, 0.96, 4.10, hull);
    b.addBox('SafetyBelt', 0, 0.72, 0, 1.28, 0.18, 4.14, stripe);
    b.addBox('UpperTrim', 0, 1.38, 0, 1.27, 0.08, 4.12, cream);

    // Sloped nose ends (-Z front, +Z rear)
    b.addBox('FrontNose', 0, 0.80, -2.12, 1.18, 0.68, 0.24, stripe);
    b.addBox('RearNose', 0, 0.80, 2.12, 1.18, 0.68, 0.24, stripe);

    // Cab windshields & side cab windows
    b.addBox('FrontWindshield', 0, 1.14, -2.07, 0.96, 0.28, 0.06, glass);
    b.addBox('RearWindshield', 0, 1.14, 2.07, 0.96, 0.28, 0.06, glass);
    b.addBox('SideCabWindowsL', -0.64, 1.12, -1.55, 0.03, 0.26, 0.56, glass);
    b.addBox('SideCabWindowsR', 0.64, 1.12, -1.55, 0.03, 0.26, 0.56, glass);

    // Twin front headlights + marker lamps
    b.addBox('HeadlightL', -0.34, 0.72, -2.25, 0.18, 0.14, 0.05, headlight);
    b.addBox('HeadlightR', 0.34, 0.72, -2.25, 0.18, 0.14, 0.05, headlight);

    // Roof equipment & raised pantograph
    b.addBox('RoofFairing', 0, 1.48, 0, 1.06, 0.12, 3.70, cream);
    b.addBox('PantoBase', 0, 1.58, -0.95, 0.54, 0.08, 0.62, steel);
    b.addBox('PantoArmLower', 0, 1.72, -0.95, 0.06, 0.28, 0.42, panto);
    b.addBox('PantoCollector', 0, 1.88, -0.95, 0.76, 0.04, 0.10, panto);

    // Two 3-axle bogies + 6 wheelsets
    for (final zBogie in const <double>[-1.25, 1.25]) {
      b.addBox('BogieFrame_$zBogie', 0, 0.22, zBogie, 1.06, 0.18, 1.55, steel);
      for (final dz in const <double>[-0.52, 0.0, 0.52]) {
        _addAxleWithWheels(b, 0.16, zBogie + dz, steel);
      }
    }

    return b.build();
  }

  /// Neutral LHB passenger coach centered at origin.
  ///
  /// The main shell node is named `CoachBody` so [LiveTrain3DView] can clone
  /// and tint it at runtime to match each coach's class from [CoachPalette].
  static Uint8List buildCoachGlb() {
    final b = _GlbBuilder();

    final body = b.addMaterial('CoachShell', 0xFFBFE3F5, metalness: 0.15, roughness: 0.45);
    final roof = b.addMaterial('CoachRoof', 0xFFE2E8F0, metalness: 0.22, roughness: 0.42);
    final stripe = b.addMaterial('CoachStripe', 0xFF1E293B, metalness: 0.18, roughness: 0.50);
    final glass = b.addMaterial('CoachWindows', 0xFF0F172A, metalness: 0.60, roughness: 0.20);
    final steel = b.addMaterial('CoachBogie', 0xFF3A4150, metalness: 0.70, roughness: 0.36);

    // Main coach shell (named CoachBody for dynamic class tinting)
    b.addBox('CoachBody', 0, 0.88, 0, 1.24, 0.92, 4.46, body);

    // Roof + AC pods + vestibules
    b.addBox('CoachRoof', 0, 1.40, 0, 1.14, 0.14, 4.44, roof);
    b.addBox('AcPodFront', 0, 1.49, -1.25, 0.76, 0.08, 0.72, steel);
    b.addBox('AcPodRear', 0, 1.49, 1.25, 0.76, 0.08, 0.72, steel);
    b.addBox('VestibuleFront', 0, 0.86, -2.26, 0.72, 0.82, 0.08, stripe);
    b.addBox('VestibuleRear', 0, 0.86, 2.26, 0.72, 0.82, 0.08, stripe);

    // Continuous recessed window band along both sides + lower belt
    b.addBox('WindowBandL', -0.63, 0.98, 0, 0.02, 0.30, 3.84, glass);
    b.addBox('WindowBandR', 0.63, 0.98, 0, 0.02, 0.30, 3.84, glass);
    b.addBox('LowerStripeL', -0.63, 0.58, 0, 0.02, 0.10, 4.30, stripe);
    b.addBox('LowerStripeR', 0.63, 0.58, 0, 0.02, 0.10, 4.30, stripe);

    // Underframe & two 2-axle bogies
    b.addBox('Underframe', 0, 0.36, 0, 1.12, 0.14, 4.36, steel);
    b.addBox('BatteryBox', 0, 0.24, 0, 0.82, 0.22, 1.25, stripe);
    for (final zBogie in const <double>[-1.48, 1.48]) {
      b.addBox('Bogie_$zBogie', 0, 0.22, zBogie, 1.04, 0.16, 1.05, steel);
      for (final dz in const <double>[-0.34, 0.34]) {
        _addAxleWithWheels(b, 0.15, zBogie + dz, steel);
      }
    }

    return b.build();
  }

  /// Modular Indian Railways station platform positioned along `-X`
  /// (`x ~ -2.85`) beside the track centerline (`x = 0`).
  static Uint8List buildStationPlatformGlb() {
    final b = _GlbBuilder();

    final concrete = b.addMaterial('PlatformDeck', 0xFFCBD5E1, metalness: 0.05, roughness: 0.85);
    final edgeYellow = b.addMaterial('SafetyEdge', 0xFFFACC15, metalness: 0.10, roughness: 0.55);
    final pillar = b.addMaterial('CanopyPillar', 0xFF475569, metalness: 0.55, roughness: 0.45);
    final roof = b.addMaterial('CanopyRoof', 0xFF334155, metalness: 0.35, roughness: 0.55);
    final signBoard = b.addMaterial(
      'StationSignBoard',
      0xFFFDE047,
      metalness: 0.08,
      roughness: 0.40,
      emissiveHex: 0xFF854D0E,
    );
    final signBorder = b.addMaterial('SignBorder', 0xFF0F172A, metalness: 0.20, roughness: 0.50);
    final bench = b.addMaterial('BenchBlue', 0xFF2563EB, metalness: 0.20, roughness: 0.45);
    final fobSteel = b.addMaterial('FobBridge', 0xFF64748B, metalness: 0.50, roughness: 0.45);

    const double px = -2.85;
    const double platformLen = 28.0;

    // Platform concrete slab & yellow tactile safety edge
    b.addBox('PlatformSlab', px, 0.28, 0, 3.60, 0.56, platformLen, concrete);
    b.addBox('TactileEdge', px + 1.70, 0.565, 0, 0.18, 0.03, platformLen, edgeYellow);

    // Platform shelter roof & columns
    b.addBox('CanopyRoofMain', px - 0.15, 2.75, 0, 3.10, 0.12, 18.0, roof);
    for (final z in const <double>[-8.0, -4.0, 0.0, 4.0, 8.0]) {
      b.addBox('Pillar_$z', px - 0.25, 1.62, z, 0.14, 2.25, 0.14, pillar);
    }

    // Iconic yellow Indian Railways station name boards at both ends + center
    for (final z in const <double>[-11.5, 0.0, 11.5]) {
      b.addBox('SignPostL_$z', px + 0.55, 1.25, z - 0.65, 0.08, 1.45, 0.08, pillar);
      b.addBox('SignPostR_$z', px + 0.55, 1.25, z + 0.65, 0.08, 1.45, 0.08, pillar);
      b.addBox('SignFrame_$z', px + 0.55, 1.72, z, 0.10, 0.62, 1.55, signBorder);
      b.addBox('StationSign_$z', px + 0.55, 1.72, z, 0.12, 0.52, 1.42, signBoard);
    }

    // Platform passenger benches
    for (final z in const <double>[-6.0, -2.0, 2.0, 6.0]) {
      b.addBox('Bench_$z', px - 0.55, 0.72, z, 0.42, 0.24, 1.35, bench);
    }

    // Foot Overbridge (FOB) spanning across the tracks
    b.addBox('FobDeck', 0.2, 3.45, 5.5, 10.6, 0.22, 1.55, fobSteel);
    b.addBox('FobRailingF', 0.2, 3.85, 4.75, 10.6, 0.55, 0.08, pillar);
    b.addBox('FobRailingB', 0.2, 3.85, 6.25, 10.6, 0.55, 0.08, pillar);
    b.addBox('FobSupportL', px - 1.0, 2.0, 5.5, 0.28, 3.0, 1.40, fobSteel);
    b.addBox('FobSupportR', 4.6, 1.75, 5.5, 0.28, 3.5, 1.40, fobSteel);

    return b.build();
  }

  /// Repeatable 6m broad-gauge railway track tile with ballast, sleepers,
  /// steel rails, and OHE overhead electrification mast.
  static Uint8List buildTrackSegmentGlb() {
    final b = _GlbBuilder();

    final ballast = b.addMaterial('Ballast', 0xFF475569, metalness: 0.05, roughness: 0.92);
    final sleeper = b.addMaterial('ConcreteSleeper', 0xFF94A3B8, metalness: 0.05, roughness: 0.85);
    final rail = b.addMaterial('SteelRail', 0xFFE2E8F0, metalness: 0.85, roughness: 0.25);
    final mast = b.addMaterial('OheMast', 0xFF64748B, metalness: 0.65, roughness: 0.40);
    final wire = b.addMaterial('ContactWire', 0xFF94A3B8, metalness: 0.80, roughness: 0.30);

    // Ballast bed
    b.addBox('BallastBed', 0, -0.05, 0, 2.15, 0.10, 6.0, ballast);

    // 10 concrete sleepers across the 6m tile
    for (var i = 0; i < 10; i++) {
      final z = -2.7 + i * 0.6;
      b.addBox('Sleeper_$i', 0, 0.02, z, 1.42, 0.06, 0.16, sleeper);
    }

    // Broad-gauge steel rails (x = ±0.38)
    b.addBox('RailLeft', -0.38, 0.07, 0, 0.07, 0.06, 6.0, rail);
    b.addBox('RailRight', 0.38, 0.07, 0, 0.07, 0.06, 6.0, rail);

    // OHE mast + cantilever + contact wire on the right (+X) side
    b.addBox('OheMast', 1.55, 1.45, 0, 0.11, 2.90, 0.11, mast);
    b.addBox('OheArm', 0.78, 2.52, 0, 1.60, 0.06, 0.06, mast);
    b.addBox('OheContactWire', 0.0, 2.28, 0, 0.025, 0.025, 6.0, wire);

    return b.build();
  }

  static void _addAxleWithWheels(
    _GlbBuilder b,
    double y,
    double z,
    int steelMat,
  ) {
    b.addBox('Axle_${z}_$y', 0, y, z, 0.88, 0.06, 0.06, steelMat);
    b.addCylinder('WheelL_$z', -0.38, y, z, 0.16, 0.08, steelMat, axisX: true);
    b.addCylinder('WheelR_$z', 0.38, y, z, 0.16, 0.08, steelMat, axisX: true);
  }
}

/// Minimal, spec-compliant glTF 2.0 `.glb` binary packer supporting boxes,
/// cylinders, and PBR metallic-roughness materials.
class _GlbBuilder {
  final List<Map<String, dynamic>> _materials = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _meshes = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _nodes = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _accessors = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _bufferViews = <Map<String, dynamic>>[];
  final BytesBuilder _bin = BytesBuilder(copy: false);

  int addMaterial(
    String name,
    int argbHex, {
    double metalness = 0.2,
    double roughness = 0.5,
    int? emissiveHex,
  }) {
    final r = ((argbHex >> 16) & 0xFF) / 255.0;
    final g = ((argbHex >> 8) & 0xFF) / 255.0;
    final b = (argbHex & 0xFF) / 255.0;
    final a = ((argbHex >> 24) & 0xFF) / 255.0;

    final mat = <String, dynamic>{
      'name': name,
      'pbrMetallicRoughness': <String, dynamic>{
        'baseColorFactor': <double>[r, g, b, a],
        'metallicFactor': metalness,
        'roughnessFactor': roughness,
      },
    };
    if (emissiveHex != null) {
      mat['emissiveFactor'] = <double>[
        ((emissiveHex >> 16) & 0xFF) / 255.0,
        ((emissiveHex >> 8) & 0xFF) / 255.0,
        (emissiveHex & 0xFF) / 255.0,
      ];
    }
    _materials.add(mat);
    return _materials.length - 1;
  }

  void addBox(
    String name,
    double cx,
    double cy,
    double cz,
    double sx,
    double sy,
    double sz,
    int materialIndex,
  ) {
    final hx = sx * 0.5;
    final hy = sy * 0.5;
    final hz = sz * 0.5;

    final positions = <double>[
      // +X
      cx + hx, cy - hy, cz + hz, cx + hx, cy - hy, cz - hz,
      cx + hx, cy + hy, cz - hz, cx + hx, cy + hy, cz + hz,
      // -X
      cx - hx, cy - hy, cz - hz, cx - hx, cy - hy, cz + hz,
      cx - hx, cy + hy, cz + hz, cx - hx, cy + hy, cz - hz,
      // +Y
      cx - hx, cy + hy, cz + hz, cx + hx, cy + hy, cz + hz,
      cx + hx, cy + hy, cz - hz, cx - hx, cy + hy, cz - hz,
      // -Y
      cx - hx, cy - hy, cz - hz, cx + hx, cy - hy, cz - hz,
      cx + hx, cy - hy, cz + hz, cx - hx, cy - hy, cz + hz,
      // +Z
      cx - hx, cy - hy, cz + hz, cx + hx, cy - hy, cz + hz,
      cx + hx, cy + hy, cz + hz, cx - hx, cy + hy, cz + hz,
      // -Z
      cx + hx, cy - hy, cz - hz, cx - hx, cy - hy, cz - hz,
      cx - hx, cy + hy, cz - hz, cx + hx, cy + hy, cz - hz,
    ];

    final normals = <double>[
      1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0,
      -1, 0, 0, -1, 0, 0, -1, 0, 0, -1, 0, 0,
      0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0,
      0, -1, 0, 0, -1, 0, 0, -1, 0, 0, -1, 0,
      0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1,
      0, 0, -1, 0, 0, -1, 0, 0, -1, 0, 0, -1,
    ];

    final indices = <int>[];
    for (var f = 0; f < 6; f++) {
      final base = f * 4;
      indices.addAll(<int>[base, base + 1, base + 2, base, base + 2, base + 3]);
    }

    _addMeshNode(name, positions, normals, indices, materialIndex);
  }

  void addCylinder(
    String name,
    double cx,
    double cy,
    double cz,
    double radius,
    double width,
    int materialIndex, {
    bool axisX = false,
    int segments = 12,
  }) {
    final positions = <double>[];
    final normals = <double>[];
    final indices = <int>[];
    final hw = width * 0.5;

    for (var i = 0; i < segments; i++) {
      final a0 = (i / segments) * math.pi * 2;
      final a1 = ((i + 1) / segments) * math.pi * 2;
      final c0 = math.cos(a0) * radius;
      final s0 = math.sin(a0) * radius;
      final c1 = math.cos(a1) * radius;
      final s1 = math.sin(a1) * radius;

      final nx = math.cos((a0 + a1) * 0.5);
      final ny = math.sin((a0 + a1) * 0.5);

      final base = positions.length ~/ 3;
      if (axisX) {
        positions.addAll(<double>[
          cx - hw, cy + s0, cz + c0,
          cx + hw, cy + s0, cz + c0,
          cx + hw, cy + s1, cz + c1,
          cx - hw, cy + s1, cz + c1,
        ]);
        normals.addAll(<double>[
          0, ny, nx, 0, ny, nx, 0, ny, nx, 0, ny, nx,
        ]);
      } else {
        positions.addAll(<double>[
          cx + c0, cy - hw, cz + s0,
          cx + c0, cy + hw, cz + s0,
          cx + c1, cy + hw, cz + s1,
          cx + c1, cy - hw, cz + s1,
        ]);
        normals.addAll(<double>[
          nx, 0, ny, nx, 0, ny, nx, 0, ny, nx, 0, ny,
        ]);
      }
      indices.addAll(<int>[base, base + 1, base + 2, base, base + 2, base + 3]);
    }

    // End caps
    for (final side in const <double>[-1, 1]) {
      final capNormalX = axisX ? side : 0.0;
      final capNormalY = axisX ? 0.0 : side;
      final centerIdx = positions.length ~/ 3;
      if (axisX) {
        positions.addAll(<double>[cx + side * hw, cy, cz]);
      } else {
        positions.addAll(<double>[cx, cy + side * hw, cz]);
      }
      normals.addAll(<double>[capNormalX, capNormalY, 0]);

      for (var i = 0; i < segments; i++) {
        final a = (i / segments) * math.pi * 2;
        final c = math.cos(a) * radius;
        final s = math.sin(a) * radius;
        if (axisX) {
          positions.addAll(<double>[cx + side * hw, cy + s, cz + c]);
        } else {
          positions.addAll(<double>[cx + c, cy + side * hw, cz + s]);
        }
        normals.addAll(<double>[capNormalX, capNormalY, 0]);
      }

      for (var i = 0; i < segments; i++) {
        final next = (i + 1) % segments;
        if (side > 0) {
          indices.addAll(<int>[centerIdx, centerIdx + 1 + i, centerIdx + 1 + next]);
        } else {
          indices.addAll(<int>[centerIdx, centerIdx + 1 + next, centerIdx + 1 + i]);
        }
      }
    }

    _addMeshNode(name, positions, normals, indices, materialIndex);
  }

  void _addMeshNode(
    String name,
    List<double> positions,
    List<double> normals,
    List<int> indices,
    int materialIndex,
  ) {
    final posBytes = Float32List.fromList(positions).buffer.asUint8List();
    final normBytes = Float32List.fromList(normals).buffer.asUint8List();
    final idxBytes = Uint16List.fromList(indices).buffer.asUint8List();

    var minX = double.infinity;
    var minY = double.infinity;
    var minZ = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var maxZ = double.negativeInfinity;
    for (var i = 0; i < positions.length; i += 3) {
      final x = positions[i];
      final y = positions[i + 1];
      final z = positions[i + 2];
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (z < minZ) minZ = z;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
      if (z > maxZ) maxZ = z;
    }

    final posBv = _appendBufferView(posBytes, target: 34962);
    final normBv = _appendBufferView(normBytes, target: 34962);
    final idxBv = _appendBufferView(idxBytes, target: 34963);

    final posAcc = _addAccessor(
      bufferView: posBv,
      componentType: 5126, // FLOAT
      count: positions.length ~/ 3,
      type: 'VEC3',
      min: <double>[minX, minY, minZ],
      max: <double>[maxX, maxY, maxZ],
    );
    final normAcc = _addAccessor(
      bufferView: normBv,
      componentType: 5126, // FLOAT
      count: normals.length ~/ 3,
      type: 'VEC3',
    );
    final idxAcc = _addAccessor(
      bufferView: idxBv,
      componentType: 5123, // UNSIGNED_SHORT
      count: indices.length,
      type: 'SCALAR',
    );

    final meshIdx = _meshes.length;
    _meshes.add(<String, dynamic>{
      'name': name,
      'primitives': <Map<String, dynamic>>[
        <String, dynamic>{
          'attributes': <String, int>{'POSITION': posAcc, 'NORMAL': normAcc},
          'indices': idxAcc,
          'material': materialIndex,
        },
      ],
    });
    _nodes.add(<String, dynamic>{'name': name, 'mesh': meshIdx});
  }

  int _appendBufferView(Uint8List bytes, {required int target}) {
    _pad4(_bin, 0);
    final offset = _bin.length;
    _bin.add(bytes);
    final index = _bufferViews.length;
    _bufferViews.add(<String, dynamic>{
      'buffer': 0,
      'byteOffset': offset,
      'byteLength': bytes.length,
      'target': target,
    });
    return index;
  }

  int _addAccessor({
    required int bufferView,
    required int componentType,
    required int count,
    required String type,
    List<double>? min,
    List<double>? max,
  }) {
    final index = _accessors.length;
    final map = <String, dynamic>{
      'bufferView': bufferView,
      'byteOffset': 0,
      'componentType': componentType,
      'count': count,
      'type': type,
    };
    if (min != null) map['min'] = min;
    if (max != null) map['max'] = max;
    _accessors.add(map);
    return index;
  }

  Uint8List build() {
    _pad4(_bin, 0);
    final binBytes = _bin.toBytes();

    final gltf = <String, dynamic>{
      'asset': <String, String>{'version': '2.0', 'generator': 'MyTrain-3D'},
      'scene': 0,
      'scenes': <Map<String, dynamic>>[
        <String, dynamic>{
          'nodes': List<int>.generate(_nodes.length, (i) => i),
        },
      ],
      'nodes': _nodes,
      'meshes': _meshes,
      'materials': _materials,
      'accessors': _accessors,
      'bufferViews': _bufferViews,
      'buffers': <Map<String, dynamic>>[
        <String, dynamic>{'byteLength': binBytes.length},
      ],
    };

    final jsonRaw = utf8.encode(jsonEncode(gltf));
    final jsonPad = (4 - (jsonRaw.length % 4)) % 4;
    final jsonLength = jsonRaw.length + jsonPad;
    final totalLength = 12 + 8 + jsonLength + 8 + binBytes.length;

    final out = ByteData(totalLength);
    // GLB header
    out.setUint32(0, 0x46546C67, Endian.little); // 'glTF'
    out.setUint32(4, 2, Endian.little); // version 2
    out.setUint32(8, totalLength, Endian.little);

    // JSON chunk header
    out.setUint32(12, jsonLength, Endian.little);
    out.setUint32(16, 0x4E4F534A, Endian.little); // 'JSON'

    final bytes = out.buffer.asUint8List();
    bytes.setRange(20, 20 + jsonRaw.length, jsonRaw);
    for (var i = 0; i < jsonPad; i++) {
      bytes[20 + jsonRaw.length + i] = 0x20; // ASCII space
    }

    // BIN chunk header
    final binChunkOffset = 20 + jsonLength;
    out.setUint32(binChunkOffset, binBytes.length, Endian.little);
    out.setUint32(binChunkOffset + 4, 0x004E4942, Endian.little); // 'BIN\0'
    bytes.setRange(binChunkOffset + 8, totalLength, binBytes);

    return bytes;
  }

  static void _pad4(BytesBuilder builder, int padByte) {
    final rem = builder.length % 4;
    if (rem == 0) return;
    for (var i = 0; i < 4 - rem; i++) {
      builder.addByte(padByte);
    }
  }
}
