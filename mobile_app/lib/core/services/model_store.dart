import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'nihui_native_controller.dart';

/// Admission policy for the bundled, revision-pinned public model catalog.
class ModelDownloadPolicy {
  static const repository = 'tahadhiab/yolo11-ncnn-mobile-suite';
  static const maxRedirects = 5;
  static const maxFileBytes = 32 * 1024 * 1024;
  static const _downloadHosts = {
    'cdn-lfs.hf.co',
    'cas-bridge.xethub.hf.co',
    'cdn-lfs-us-1.hf.co',
    'cdn-lfs-eu-1.hf.co',
    'transfer.xethub.hf.co',
    'transfer.xethub-eu.hf.co',
    'cas-server.xethub.hf.co',
    'cas-server.xethub-eu.hf.co',
    'us.aws.cdn.hf.co',
    'us.gcp.cdn.hf.co',
  };
  static final _filename = RegExp(
    r'^yolo11n(?:_seg|_pose|_cls|_obb)?\.ncnn\.(?:bin|param)$',
  );
  static final _revision = RegExp(r'^[a-f0-9]{40}$');
  static final _digest = RegExp(r'^[a-f0-9]{64}$');

  static bool _matches(RegExp rule, String value) =>
      rule.matchAsPrefix(value)?.end == value.length;

  static Uri initial(Map registry, Map artifact, String filename) {
    final revision = registry['hf_revision'];
    final size = artifact['size_bytes'];
    final sha = artifact['sha256'];
    if (registry['hf_repo'] != repository ||
        revision is! String ||
        !_matches(_revision, revision) ||
        !_matches(_filename, filename) ||
        artifact['filename'] != filename ||
        size is! int ||
        size <= 0 ||
        size > maxFileBytes ||
        (filename.endsWith('.param') && size > 1024 * 1024) ||
        sha is! String ||
        !_matches(_digest, sha)) {
      throw const FormatException('Invalid pinned model entry');
    }
    final url =
        'https://huggingface.co/$repository/resolve/$revision/$filename';
    if (artifact['download_url'] != url) {
      throw const FormatException('Invalid pinned model URL');
    }
    return Uri.parse(url);
  }

  static Uri redirect(Uri initial, Uri current, String? location) {
    if (location == null ||
        location.isEmpty ||
        location.length > 8192 ||
        location.codeUnits.any((c) => c < 33 || c > 126) ||
        location.contains(r'\')) {
      throw const FormatException('Unsafe model redirect');
    }
    final target = current.resolve(location);
    if (target.scheme != 'https' ||
        !target.hasAuthority ||
        target.authority.contains('@') ||
        target.port != 443 ||
        target.hasFragment ||
        target.path.isEmpty) {
      throw const FormatException('Unsafe model redirect');
    }
    if (target.host == 'huggingface.co') {
      final parts = initial.pathSegments;
      if (parts.length != 5 ||
          '${parts[0]}/${parts[1]}' != repository ||
          parts[2] != 'resolve' ||
          !_matches(_revision, parts[3]) ||
          !_matches(_filename, parts[4])) {
        throw const FormatException('Invalid pinned model URL');
      }
      final cachePath =
          '/api/resolve-cache/models/$repository/${parts[3]}/${parts[4]}';
      if (target.path != cachePath &&
          (target.path != initial.path || target.hasQuery)) {
        throw const FormatException('Unsafe model redirect path');
      }
    } else if (!_downloadHosts.contains(target.host)) {
      throw const FormatException('Unapproved model download host');
    }
    return target;
  }
}

/// A missing artifact cannot safely receive another scratch directory.
class ModelScratchAdmissionException implements Exception {
  const ModelScratchAdmissionException();
}

class ModelStore {
  static const maxRetainedScratchEntries = 4;
  static const maxScannedTaskEntries = 128;
  static const channel = MethodChannel('com.taha.yoloncnn/storage');
  static bool _preparing = false;

  static Future<bool> valid(File file, Map artifact) async =>
      await FileSystemEntity.type(file.path, followLinks: false) ==
          FileSystemEntityType.file &&
      await file.length() == artifact['size_bytes'] &&
      (await sha256.bind(file.openRead()).first).toString() ==
          artifact['sha256'];

  static Future<Directory> _directory(String path) async {
    final dir = Directory(path);
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await dir.create();
    } else if (type != FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid model cache directory');
    }
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid model cache directory');
    }
    return dir;
  }

  static Future<void> _checkDestination(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw const FileSystemException('Invalid model cache destination');
    }
  }

  /// Limit repeated interrupted staging allocations without claiming that an
  /// existing directory is retired. This is an isolate-local admission
  /// check, not an atomic process-wide quota or a cleanup routine.
  static Future<void> _requireScratchCapacity(Directory taskDir) async {
    try {
      if (await FileSystemEntity.type(taskDir.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const ModelScratchAdmissionException();
      }
      var scanned = 0;
      var retained = 0;
      await for (final entry in taskDir.list(followLinks: false)) {
        if (++scanned > maxScannedTaskEntries) {
          throw const ModelScratchAdmissionException();
        }
        final name = entry.path.split(Platform.pathSeparator).last;
        // Count every direct prefix entry, regardless of type or ownership.
        // Never open, traverse, acquire, or delete anything found here.
        if (name.startsWith('.download-') &&
            ++retained >= maxRetainedScratchEntries) {
          throw const ModelScratchAdmissionException();
        }
      }
      if (await FileSystemEntity.type(taskDir.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const ModelScratchAdmissionException();
      }
    } on FileSystemException {
      throw const ModelScratchAdmissionException();
    }
  }

  /// Single per-artifact monotonic network budget. Every hop owns its client;
  /// redirect bodies are aborted rather than drained.
  static Future<void> _download(
    Uri initial,
    File part,
    int size,
    void Function(int) onProgress,
  ) async {
    const budget = Duration(minutes: 5);
    final elapsed = Stopwatch()..start();
    Duration remaining([Duration cap = const Duration(seconds: 30)]) {
      final left = budget - elapsed.elapsed;
      if (left <= Duration.zero) {
        throw TimeoutException('Model download deadline');
      }
      return left < cap ? left : cap;
    }

    var uri = initial;
    final visited = <Uri>{};
    for (var hop = 0; hop <= ModelDownloadPolicy.maxRedirects; hop++) {
      if (!visited.add(uri)) {
        throw const FormatException('Model redirect loop');
      }
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15)
        ..autoUncompress = false
        // Null disables environment-based proxy discovery for this hop.
        ..findProxy = null;
      // Closing only this client also aborts a continually dripping body.
      Timer? deadline;
      try {
        deadline = Timer(remaining(budget), () => client.close(force: true));
        final request = await client.getUrl(uri).timeout(remaining());
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        final response = await request.close().timeout(remaining());
        if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
          if (hop == ModelDownloadPolicy.maxRedirects) {
            throw const FormatException('Too many model redirects');
          }
          uri = ModelDownloadPolicy.redirect(
            initial,
            uri,
            response.headers.value(HttpHeaders.locationHeader),
          );
          continue;
        }
        if (response.statusCode != 200) {
          throw HttpException('Model HTTP ${response.statusCode}');
        }
        final encoding = response.headers.value(
          HttpHeaders.contentEncodingHeader,
        );
        if ((encoding != null && encoding.toLowerCase() != 'identity') ||
            (response.contentLength >= 0 && response.contentLength != size)) {
          throw const FormatException('Unexpected model response');
        }
        final output = await part.open(mode: FileMode.writeOnly);
        var received = 0;
        try {
          await for (final block in response.timeout(remaining())) {
            remaining();
            received += block.length;
            if (received > size) {
              throw const FormatException('Unexpected model size');
            }
            await output.writeFrom(block);
            onProgress(received);
          }
          remaining();
          if (received != size) {
            throw const FormatException('Unexpected model size');
          }
          await output.flush();
        } finally {
          await output.close();
        }
        return;
      } finally {
        deadline?.cancel();
        client.close(force: true);
      }
    }
    throw const FormatException('Too many model redirects');
  }

  static Future<bool> prepare(
    NihuiTask task, {
    required bool download,
    required void Function(double?) progress,
  }) async {
    if (_preparing) throw StateError('Another model operation is active');
    _preparing = true;
    try {
      final registry =
          jsonDecode(await rootBundle.loadString('assets/registry.json'))
              as Map;
      final prefix = task == NihuiTask.coco
          ? 'yolo11n'
          : 'yolo11n_${task.name}';
      const extensions = ['bin', 'param'];
      final pair = [
        for (final ext in extensions)
          (registry['artifacts'] as List).cast<Map>().singleWhere(
            (a) => a['filename'] == '$prefix.ncnn.$ext',
          ),
      ];
      final urls = [
        for (var index = 0; index < pair.length; index++)
          ModelDownloadPolicy.initial(
            registry,
            pair[index],
            '$prefix.ncnn.${extensions[index]}',
          ),
      ];
      final base = await channel.invokeMethod<String>('directory');
      // The directory comes from Android's own filesDir channel. Never create
      // a relative 'null' path or follow a cache-root symlink.
      if (base == null ||
          !base.startsWith('/') ||
          base == '/' ||
          base.endsWith('/') ||
          base.codeUnits.any((c) => c < 32 || c == 127) ||
          base
              .split('/')
              .skip(1)
              .any((p) => p.isEmpty || p == '.' || p == '..')) {
        throw const FileSystemException('Invalid private model directory');
      }
      final root = await _directory(base);
      final taskDir = await _directory('${root.path}/${task.id}');
      final dir = await _directory('${taskDir.path}/assets');
      final total = pair.fold<int>(
        0,
        (sum, a) => sum + (a['size_bytes'] as int),
      );
      var done = 0;
      for (var index = 0; index < pair.length; index++) {
        final artifact = pair[index];
        final file = File('${dir.path}/${artifact["filename"]}');
        final size = artifact['size_bytes'] as int;
        await _checkDestination(file);
        if (!await valid(file, artifact)) {
          if (!download) return false;
          await _requireScratchCapacity(taskDir);
          // Unique scratch directory beside the task's private asset dir.
          // Never adopt, truncate or delete a pre-existing .part path.
          final scratch = await taskDir.createTemp('.download-');
          final part = File('${scratch.path}/artifact.part');
          var created = false;
          try {
            await part.create(exclusive: true);
            created = true;
            await _download(
              urls[index],
              part,
              size,
              (received) => progress((done + received) / total),
            );
            progress(null);
            if (!await valid(part, artifact)) {
              throw const FormatException('SHA-256 mismatch');
            }
            await _checkDestination(file);
            await part.rename(file.path);
            created = false;
          } finally {
            if (created &&
                await FileSystemEntity.type(part.path, followLinks: false) ==
                    FileSystemEntityType.file) {
              await part.delete();
            }
            // Nonrecursive cleanup: unexpected contents are never removed.
            await scratch.delete();
          }
        }
        done += size;
      }
      // Mount only a fully verified pair, including reused or newly written
      // files. Never mark a mixed/partial pair ready.
      for (final artifact in pair) {
        if (!await valid(
          File('${dir.path}/${artifact["filename"]}'),
          artifact,
        )) {
          throw const FormatException('SHA-256 mismatch');
        }
      }
      await channel.invokeMethod<void>('mount', task.id);
      return true;
    } finally {
      _preparing = false;
    }
  }
}
