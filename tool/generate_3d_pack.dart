// Generates static `.glb` files and `manifest.json` ready for upload to
// Supabase Storage (`3d-assets` bucket).
//
// Usage:
//   dart run tool/generate_3d_pack.dart [output_dir]
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:my_train/config/three_d_config.dart';
import 'package:my_train/data/three_d_glb_generator.dart';

Future<void> main(List<String> args) async {
  final outPath = args.isNotEmpty ? args.first : 'build/3d_pack';
  final outDir = Directory(outPath);
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  final pack = ThreeDGlbGenerator.buildStarterPack();
  final entries = <Map<String, dynamic>>[];

  for (final item in pack.entries) {
    final file = File('${outDir.path}${Platform.pathSeparator}${item.key}');
    await file.writeAsBytes(item.value, flush: true);
    final hash = sha256.convert(item.value).toString().toLowerCase();
    entries.add(<String, dynamic>{
      'name': item.key,
      'url': item.key,
      'sizeBytes': item.value.length,
      'sha256': hash,
    });
    stdout.writeln('Wrote ${item.key} (${item.value.length} bytes)');
  }

  final manifest = <String, dynamic>{
    'version': ThreeDConfig.packVersion,
    'source': 'remote',
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'files': entries,
  };
  final manifestFile = File('${outDir.path}${Platform.pathSeparator}manifest.json');
  await manifestFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );
  stdout.writeln('Wrote manifest.json -> ${manifestFile.path}');
}
