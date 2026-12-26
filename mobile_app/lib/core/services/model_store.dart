import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'nihui_native_controller.dart';

class ModelStore {
  static const channel = MethodChannel('com.taha.yoloncnn/storage');

  static Future<bool> valid(File file, Map artifact) async =>
      await file.exists() &&
      await file.length() == artifact['size_bytes'] &&
      (await sha256.bind(file.openRead()).first).toString() ==
          artifact['sha256'];

  static Future<bool> prepare(
    NihuiTask task, {
    required bool download,
    required void Function(double?) progress,
  }) async {
    final registry = jsonDecode(
      await rootBundle.loadString('assets/registry.json'),
    );
    final base = await channel.invokeMethod<String>('directory');
    final dir = await Directory(
      '$base/${task.id}/assets',
    ).create(recursive: true);
    final prefix = task == NihuiTask.coco ? 'yolo11n' : 'yolo11n_${task.name}';
    final pair = [
      for (final ext in ['bin', 'param'])
        (registry['artifacts'] as List).cast<Map>().singleWhere(
          (a) => a['filename'] == '$prefix.ncnn.$ext',
        ),
    ];
    final total = pair.fold<int>(0, (sum, a) => sum + (a['size_bytes'] as int));
    var done = 0;
    for (final artifact in pair) {
      final file = File('${dir.path}/${artifact["filename"]}');
      final size = artifact['size_bytes'] as int;
      if (!await valid(file, artifact)) {
        if (!download) return false;
        final tmp = File('${file.path}.part');
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 15);
        try {
          var uri = Uri.parse(artifact['download_url']);
          for (var hop = 0; ; hop++) {
            if (hop > 5 ||
                uri.scheme != 'https' ||
                (hop == 0 && uri.host != 'huggingface.co')) {
              throw const FormatException('Unsafe model URL');
            }
            final request = await client.getUrl(uri);
            request.followRedirects = false;
            final response = await request.close().timeout(
              const Duration(seconds: 30),
            );
            if (response.isRedirect) {
              uri = uri.resolve(response.headers.value('location')!);
              await response.drain<void>().timeout(const Duration(seconds: 15));
              continue;
            }
            if (response.statusCode != 200) {
              throw HttpException('HTTP ${response.statusCode}');
            }
            var received = 0;
            await response
                .timeout(const Duration(seconds: 30))
                .map((block) {
                  received += block.length;
                  if (received > size) {
                    throw const FormatException('Unexpected model size');
                  }
                  progress((done + received) / total);
                  return block;
                })
                .pipe(tmp.openWrite());
            break;
          }
          progress(null);
          if (!await valid(tmp, artifact)) {
            throw const FormatException('SHA-256 mismatch');
          }
          await tmp.rename(file.path);
        } finally {
          client.close(force: true);
          if (await tmp.exists()) await tmp.delete();
        }
      }
      done += size;
    }
    await channel.invokeMethod<void>('mount', task.id);
    return true;
  }
}
