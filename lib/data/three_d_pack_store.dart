import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'three_d_pack_store_stub.dart'
    if (dart.library.io) 'three_d_pack_store_io.dart'
    if (dart.library.js_interop) 'three_d_pack_store_web.dart';

/// Persistence layer for downloaded 3D `.glb` pack files and `manifest.json`.
///
/// Kept behind an interface so mobile/desktop uses application-support storage
/// (`dart:io`), web uses the browser Cache Storage API, and unit tests can swap
/// in [MemoryThreeDPackStore] without platform channels.
abstract interface class ThreeDPackStore {
  Future<void> writeFile(String name, Uint8List bytes);
  Future<Uint8List?> readFile(String name);
  Future<bool> hasFile(String name);
  Future<void> clearAll();
  Future<int> totalBytes();
}

/// In-memory store used by unit tests and as a safe fallback on constrained
/// web contexts where `window.caches` is unavailable.
class MemoryThreeDPackStore implements ThreeDPackStore {
  final Map<String, Uint8List> _files = <String, Uint8List>{};

  @override
  Future<void> writeFile(String name, Uint8List bytes) async {
    _files[name] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> readFile(String name) async {
    final data = _files[name];
    return data == null ? null : Uint8List.fromList(data);
  }

  @override
  Future<bool> hasFile(String name) async => _files.containsKey(name);

  @override
  Future<void> clearAll() async => _files.clear();

  @override
  Future<int> totalBytes() async {
    var sum = 0;
    for (final bytes in _files.values) {
      sum += bytes.length;
    }
    return sum;
  }
}

final threeDPackStoreProvider = Provider<ThreeDPackStore>((ref) {
  return createPlatformThreeDPackStore();
});
