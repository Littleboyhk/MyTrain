import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'three_d_pack_store.dart';

ThreeDPackStore createPlatformThreeDPackStore() => IoThreeDPackStore();

/// File-backed 3D asset store under `<app_support>/three_d_pack/`.
class IoThreeDPackStore implements ThreeDPackStore {
  Directory? _cachedDir;

  Future<Directory> _dir() async {
    if (_cachedDir != null) return _cachedDir!;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}three_d_pack');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  String _safeName(String name) => name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  Future<File> _fileFor(String name) async {
    final d = await _dir();
    return File('${d.path}${Platform.pathSeparator}${_safeName(name)}');
  }

  @override
  Future<void> writeFile(String name, Uint8List bytes) async {
    final target = await _fileFor(name);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    if (await target.exists()) {
      await target.delete();
    }
    await tmp.rename(target.path);
  }

  @override
  Future<Uint8List?> readFile(String name) async {
    final f = await _fileFor(name);
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  @override
  Future<bool> hasFile(String name) async {
    final f = await _fileFor(name);
    return f.exists();
  }

  @override
  Future<void> clearAll() async {
    final d = await _dir();
    if (await d.exists()) {
      await d.delete(recursive: true);
    }
    _cachedDir = null;
  }

  @override
  Future<int> totalBytes() async {
    final d = await _dir();
    if (!await d.exists()) return 0;
    var sum = 0;
    await for (final entity in d.list()) {
      if (entity is File && !entity.path.endsWith('.tmp')) {
        sum += await entity.length();
      }
    }
    return sum;
  }
}
