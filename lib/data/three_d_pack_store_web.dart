import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'three_d_pack_store.dart';

ThreeDPackStore createPlatformThreeDPackStore() => WebThreeDPackStore();

/// Browser Cache Storage backed 3D asset store.
///
/// Uses `window.caches` rather than `SharedPreferences` (`localStorage`) so
/// multi-megabyte `.glb` models never trip the ~5 MB localStorage quota. Falls
/// back transparently to [MemoryThreeDPackStore] in insecure HTTP contexts where
/// `window.caches` is restricted.
class WebThreeDPackStore implements ThreeDPackStore {
  static const String _cacheName = 'my_train_3d_pack_v1';
  static const String _manifestIndexKey = '__3d_pack_manifest__.json';
  final MemoryThreeDPackStore _fallback = MemoryThreeDPackStore();

  String _urlFor(String name) => '/_three_d_pack/${Uri.encodeComponent(name)}';

  Future<web.Cache?> _openCache() async {
    try {
      return await web.window.caches.open(_cacheName).toDart;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeFile(String name, Uint8List bytes) async {
    final cache = await _openCache();
    if (cache == null) {
      await _fallback.writeFile(name, bytes);
      return;
    }
    final response = web.Response(
      bytes.toJS,
      web.ResponseInit(
        status: 200,
        headers: {'Content-Type': 'application/octet-stream'}.jsify()!
            as web.HeadersInit,
      ),
    );
    await cache.put(_urlFor(name).toJS, response).toDart;
    await _fallback.writeFile(name, bytes);
  }

  @override
  Future<Uint8List?> readFile(String name) async {
    final mem = await _fallback.readFile(name);
    if (mem != null) return mem;

    final cache = await _openCache();
    if (cache == null) return null;
    final res = await cache.match(_urlFor(name).toJS).toDart;
    if (res == null) return null;
    final buf = await res.arrayBuffer().toDart;
    final bytes = buf.toDart.asUint8List();
    await _fallback.writeFile(name, bytes);
    return bytes;
  }

  @override
  Future<bool> hasFile(String name) async {
    if (await _fallback.hasFile(name)) return true;
    final cache = await _openCache();
    if (cache == null) return false;
    final res = await cache.match(_urlFor(name).toJS).toDart;
    return res != null;
  }

  @override
  Future<void> clearAll() async {
    await _fallback.clearAll();
    try {
      await web.window.caches.delete(_cacheName).toDart;
    } catch (_) {
      // Ignore if Cache Storage is unavailable.
    }
  }

  @override
  Future<int> totalBytes() async {
    final cache = await _openCache();
    if (cache == null) return _fallback.totalBytes();
    final keys = await cache.keys().toDart;
    var sum = 0;
    for (final req in keys.toDart) {
      if (req.url.endsWith(_manifestIndexKey)) continue;
      final res = await cache.match(req).toDart;
      if (res != null) {
        final buf = await res.arrayBuffer().toDart;
        sum += buf.toDart.lengthInBytes;
      }
    }
    return sum;
  }
}
