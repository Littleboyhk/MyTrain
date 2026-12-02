import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/three_d_config.dart';
import 'three_d_glb_generator.dart';
import 'three_d_pack_store.dart';

enum ThreeDPackSource { remote, starterOffline }

sealed class ThreeDPackState {
  const ThreeDPackState();
}

class ThreeDPackNotDownloaded extends ThreeDPackState {
  final int estimatedBytes;
  const ThreeDPackNotDownloaded({
    this.estimatedBytes = ThreeDConfig.estimatedRemotePackBytes,
  });
}

class ThreeDPackDownloading extends ThreeDPackState {
  final double progress;
  final int receivedBytes;
  final int totalBytes;
  final String currentAsset;

  const ThreeDPackDownloading({
    required this.progress,
    required this.receivedBytes,
    required this.totalBytes,
    required this.currentAsset,
  });
}

class ThreeDPackReady extends ThreeDPackState {
  final int totalBytes;
  final ThreeDPackSource source;
  final int version;
  final DateTime cachedAt;

  const ThreeDPackReady({
    required this.totalBytes,
    required this.source,
    required this.version,
    required this.cachedAt,
  });
}

class ThreeDPackError extends ThreeDPackState {
  final String message;
  const ThreeDPackError(this.message);
}

@immutable
class ThreeDManifestEntry {
  final String name;
  final String url;
  final int sizeBytes;
  final String sha256;

  const ThreeDManifestEntry({
    required this.name,
    required this.url,
    required this.sizeBytes,
    required this.sha256,
  });

  factory ThreeDManifestEntry.fromJson(Map<String, dynamic> json) {
    return ThreeDManifestEntry(
      name: (json['name'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      sha256: (json['sha256'] ?? '').toString().toLowerCase(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'url': url,
    'sizeBytes': sizeBytes,
    'sha256': sha256,
  };
}

@immutable
class ThreeDManifest {
  final int version;
  final ThreeDPackSource source;
  final DateTime createdAt;
  final List<ThreeDManifestEntry> files;

  const ThreeDManifest({
    required this.version,
    required this.source,
    required this.createdAt,
    required this.files,
  });

  int get totalBytes =>
      files.fold<int>(0, (sum, entry) => sum + entry.sizeBytes);

  factory ThreeDManifest.fromJson(Map<String, dynamic> json) {
    final rawFiles = (json['files'] as List<dynamic>?) ?? const <dynamic>[];
    final sourceStr = (json['source'] ?? 'remote').toString();
    return ThreeDManifest(
      version: (json['version'] as num?)?.toInt() ?? ThreeDConfig.packVersion,
      source: sourceStr == ThreeDPackSource.starterOffline.name
          ? ThreeDPackSource.starterOffline
          : ThreeDPackSource.remote,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      files: rawFiles
          .whereType<Map<String, dynamic>>()
          .map(ThreeDManifestEntry.fromJson)
          .where((e) => e.name.isNotEmpty)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': version,
    'source': source.name,
    'createdAt': createdAt.toIso8601String(),
    'files': files.map((f) => f.toJson()).toList(growable: false),
  };
}

/// Optional HTTP client override for tests.
final threeDHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final threeDAssetProvider =
    NotifierProvider<ThreeDAssetController, ThreeDPackState>(
      ThreeDAssetController.new,
    );

/// Manages downloading, SHA-256 verification, caching, and cleanup of the
/// optional `.glb` 3D pack.
class ThreeDAssetController extends Notifier<ThreeDPackState> {
  static const String _manifestFileName = 'manifest.json';

  int _generation = 0;

  ThreeDPackStore get _store => ref.read(threeDPackStoreProvider);
  http.Client get _client => ref.read(threeDHttpClientProvider);

  @override
  ThreeDPackState build() {
    Future<void>.microtask(checkLocalCache);
    return const ThreeDPackNotDownloaded();
  }

  /// Checks whether a complete, checksum-valid 3D pack is already cached.
  Future<void> checkLocalCache() async {
    final gen = _generation;
    try {
      final rawManifest = await _store.readFile(_manifestFileName);
      if (gen != _generation) return;
      if (rawManifest == null || rawManifest.isEmpty) {
        state = const ThreeDPackNotDownloaded();
        return;
      }

      final manifest = ThreeDManifest.fromJson(
        jsonDecode(utf8.decode(rawManifest)) as Map<String, dynamic>,
      );
      if (manifest.version != ThreeDConfig.packVersion ||
          manifest.files.isEmpty) {
        state = const ThreeDPackNotDownloaded();
        return;
      }

      var actualTotal = 0;
      for (final entry in manifest.files) {
        final bytes = await _store.readFile(entry.name);
        if (gen != _generation) return;
        if (bytes == null || bytes.isEmpty) {
          state = const ThreeDPackNotDownloaded();
          return;
        }
        if (entry.sha256.isNotEmpty) {
          final digest = sha256.convert(bytes).toString().toLowerCase();
          if (digest != entry.sha256) {
            state = const ThreeDPackNotDownloaded();
            return;
          }
        }
        actualTotal += bytes.length;
      }

      state = ThreeDPackReady(
        totalBytes: actualTotal > 0 ? actualTotal : manifest.totalBytes,
        source: manifest.source,
        version: manifest.version,
        cachedAt: manifest.createdAt,
      );
    } catch (e) {
      debugPrint('[3DPack] cache check failed: $e');
      if (gen == _generation) {
        state = const ThreeDPackNotDownloaded();
      }
    }
  }

  /// Downloads the remote 3D pack when published, or builds & caches the
  /// starter `.glb` pack locally when no remote bucket is provisioned yet.
  Future<void> downloadPack({bool allowStarterFallback = true}) async {
    if (state is ThreeDPackDownloading) return;
    final gen = ++_generation;

    state = const ThreeDPackDownloading(
      progress: 0.02,
      receivedBytes: 0,
      totalBytes: ThreeDConfig.estimatedRemotePackBytes,
      currentAsset: 'Checking 3D manifest…',
    );

    final manifestUrl = ThreeDConfig.manifestUrl;
    if (manifestUrl.isNotEmpty) {
      try {
        final remoteManifest = await _fetchRemoteManifest(manifestUrl);
        if (gen != _generation) return;
        if (remoteManifest != null && remoteManifest.files.isNotEmpty) {
          await _downloadRemotePack(remoteManifest, gen);
          return;
        }
      } catch (e) {
        if (!allowStarterFallback) {
          if (gen == _generation) {
            state = ThreeDPackError('Could not download 3D pack: $e');
          }
          return;
        }
        debugPrint('[3DPack] remote manifest unavailable, using starter pack: $e');
      }
    }

    if (!allowStarterFallback) {
      if (gen == _generation) {
        state = const ThreeDPackError('3D pack manifest URL is not available.');
      }
      return;
    }

    await _buildAndCacheStarterPack(gen);
  }

  void cancelDownload() {
    if (state is! ThreeDPackDownloading) return;
    _generation++;
    state = const ThreeDPackNotDownloaded();
  }

  Future<void> clearCache() async {
    _generation++;
    await _store.clearAll();
    state = const ThreeDPackNotDownloaded();
  }

  /// Loads all cached `.glb` meshes into memory for `GLTFLoader.fromBytes`.
  Future<Map<String, Uint8List>?> loadCachedGlbBytes() async {
    final result = <String, Uint8List>{};
    for (final name in ThreeDGlbGenerator.assetFileNames) {
      final bytes = await _store.readFile(name);
      if (bytes == null || bytes.isEmpty) return null;
      result[name] = bytes;
    }
    return result;
  }

  Future<ThreeDManifest?> _fetchRemoteManifest(String url) async {
    final res = await _client
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 6));
    if (res.statusCode == 404 || res.statusCode == 400) {
      // Remote storage bucket/manifest has not been published yet.
      return null;
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return ThreeDManifest.fromJson(decoded);
  }

  Future<void> _downloadRemotePack(ThreeDManifest manifest, int gen) async {
    final totalBytes = manifest.totalBytes > 0
        ? manifest.totalBytes
        : ThreeDConfig.estimatedRemotePackBytes;
    var receivedTotal = 0;

    final baseUri = Uri.parse(ThreeDConfig.manifestUrl);
    final entries = <ThreeDManifestEntry>[];

    for (final entry in manifest.files) {
      if (gen != _generation) return;
      state = ThreeDPackDownloading(
        progress: (receivedTotal / totalBytes).clamp(0.05, 0.96),
        receivedBytes: receivedTotal,
        totalBytes: totalBytes,
        currentAsset: entry.name,
      );

      final assetUri = entry.url.startsWith('http')
          ? Uri.parse(entry.url)
          : baseUri.resolve(entry.url);

      final req = http.Request('GET', assetUri);
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 25));
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        if (gen == _generation) {
          state = ThreeDPackError(
            'Failed downloading ${entry.name} (HTTP ${streamed.statusCode})',
          );
        }
        return;
      }

      final builder = BytesBuilder(copy: false);
      await for (final chunk in streamed.stream) {
        if (gen != _generation) return;
        builder.add(chunk);
        receivedTotal += chunk.length;
        state = ThreeDPackDownloading(
          progress: (receivedTotal / totalBytes).clamp(0.05, 0.98),
          receivedBytes: receivedTotal,
          totalBytes: totalBytes,
          currentAsset: entry.name,
        );
      }

      final bytes = builder.toBytes();
      final actualSha = sha256.convert(bytes).toString().toLowerCase();
      if (entry.sha256.isNotEmpty && actualSha != entry.sha256) {
        if (gen == _generation) {
          state = ThreeDPackError(
            'Checksum mismatch for ${entry.name}. Please retry.',
          );
        }
        return;
      }

      await _store.writeFile(entry.name, bytes);
      entries.add(
        ThreeDManifestEntry(
          name: entry.name,
          url: entry.url,
          sizeBytes: bytes.length,
          sha256: actualSha,
        ),
      );
    }

    if (gen != _generation) return;

    final savedManifest = ThreeDManifest(
      version: manifest.version,
      source: ThreeDPackSource.remote,
      createdAt: DateTime.now(),
      files: entries,
    );
    await _store.writeFile(
      _manifestFileName,
      Uint8List.fromList(utf8.encode(jsonEncode(savedManifest.toJson()))),
    );

    if (gen != _generation) return;
    state = ThreeDPackReady(
      totalBytes: savedManifest.totalBytes,
      source: ThreeDPackSource.remote,
      version: savedManifest.version,
      cachedAt: savedManifest.createdAt,
    );
  }

  Future<void> _buildAndCacheStarterPack(int gen) async {
    final pack = ThreeDGlbGenerator.buildStarterPack();
    final entries = <ThreeDManifestEntry>[];
    final totalFiles = pack.length;
    var index = 0;
    var writtenBytes = 0;
    final totalBytes = pack.values.fold<int>(0, (s, b) => s + b.length);

    for (final item in pack.entries) {
      if (gen != _generation) return;
      index++;
      state = ThreeDPackDownloading(
        progress: (index / (totalFiles + 1)).clamp(0.1, 0.95),
        receivedBytes: writtenBytes,
        totalBytes: totalBytes,
        currentAsset: item.key,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (gen != _generation) return;

      final digest = sha256.convert(item.value).toString().toLowerCase();
      await _store.writeFile(item.key, item.value);
      writtenBytes += item.value.length;
      entries.add(
        ThreeDManifestEntry(
          name: item.key,
          url: item.key,
          sizeBytes: item.value.length,
          sha256: digest,
        ),
      );
    }

    if (gen != _generation) return;

    final manifest = ThreeDManifest(
      version: ThreeDConfig.packVersion,
      source: ThreeDPackSource.starterOffline,
      createdAt: DateTime.now(),
      files: entries,
    );
    await _store.writeFile(
      _manifestFileName,
      Uint8List.fromList(utf8.encode(jsonEncode(manifest.toJson()))),
    );

    if (gen != _generation) return;
    state = ThreeDPackReady(
      totalBytes: manifest.totalBytes,
      source: ThreeDPackSource.starterOffline,
      version: manifest.version,
      cachedAt: manifest.createdAt,
    );
  }
}

/// Human-readable file size formatter (e.g. `12.4 MB` or `48 KB`).
String formatPackBytes(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).ceil();
    return '$kb KB';
  }
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}
