import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' as typed_data;

import 'package:flutter/services.dart';

class GitHubUpdateService {
  static const enabled = bool.fromEnvironment(
    'ENABLE_GITHUB_UPDATER',
    defaultValue: true,
  );
  static const version = '2.1.0';
  static const repository = 'tahadeab-ai/yolo11-vision-studio';
  static const _platform = MethodChannel('com.taha.yoloncnn/storage');
  static final _stable = RegExp(r'^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$');
  static final _apkName = RegExp(r'^[A-Za-z0-9_.+-]+\.apk$');
  static const _downloadPrefix =
      'https://github.com/$repository/releases/download/';
  static const _maxTagLength = 64;
  static const _maxAssetNameLength = 128;
  // Count bytes delivered by HttpClientResponse (after its automatic
  // decompression), not the potentially compressed/absent Content-Length.
  // A larger catalog is a failed check, never a truncated no-update result.
  static const maxCatalogResponseBytes = 2 * 1024 * 1024;
  static const _maxCatalogEntries = 100;
  static const _maxCatalogJsonDepth = 64;
  static const _maxPendingSkips = 8;
  static Future<void> _skipTail = Future<void>.value();
  static int _pendingSkips = 0;

  static bool _fullMatch(RegExp pattern, String value) {
    final match = pattern.firstMatch(value);
    return match != null && match.start == 0 && match.end == value.length;
  }

  static bool _stableTag(String tag) =>
      tag.length <= _maxTagLength && _fullMatch(_stable, tag);

  static bool _safeApkName(String name) =>
      name.length <= _maxAssetNameLength && _fullMatch(_apkName, name);

  static bool _advertisesApk(String name) =>
      name.length >= 4 &&
      name.substring(name.length - 4).toLowerCase() == '.apk';

  static bool _newerTag(String tag) =>
      _stableTag(tag) && _compare(tag, 'v$version') > 0;

  static String _assetUrl(String tag, String name) =>
      '$_downloadPrefix$tag/$name';

  static int _compare(String a, String b) {
    final left = a.substring(1).split('.');
    final right = b.substring(1).split('.');
    for (var i = 0; i < 3; i++) {
      final order = BigInt.parse(left[i]).compareTo(BigInt.parse(right[i]));
      if (order != 0) return order;
    }
    return 0;
  }

  static ({String tag, String url})? select(List releases, {String? skipped}) {
    // Automatic checks respect the highest explicitly skipped version even
    // when that release is no longer in the API response.
    final floor = skipped != null && _newerTag(skipped) ? skipped : 'v$version';
    final tagCounts = <String, int>{};
    String? bestTag;
    String? bestUrl;
    var bestAmbiguous = false;
    for (final release in releases) {
      if (release is! Map) continue;
      final tag = release['tag_name'];
      if (tag is! String || !_stableTag(tag) || _compare(tag, floor) <= 0) {
        continue;
      }
      tagCounts.update(tag, (count) => count + 1, ifAbsent: () => 1);
      final assets = release['assets'];
      if (release['draft'] != false ||
          release['prerelease'] != false ||
          assets is! List) {
        continue;
      }
      String? candidate;
      var apkCount = 0;
      for (final asset in assets.whereType<Map>()) {
        final name = asset['name'];
        if (name is! String || !_advertisesApk(name)) continue;
        // Even a malformed second APK makes this release ambiguous.
        apkCount++;
        if (!_safeApkName(name)) continue;
        final url = _assetUrl(tag, name);
        if (asset['browser_download_url'] == url) candidate = url;
      }
      if (candidate == null) continue;
      if (bestTag == null || _compare(tag, bestTag) > 0) {
        bestTag = tag;
        bestUrl = candidate;
        bestAmbiguous = apkCount != 1;
      }
    }
    // Do not choose a first APK or fall back to an older version when the
    // highest eligible release has ambiguous identity or APK selection.
    if (bestTag == null ||
        bestUrl == null ||
        bestAmbiguous ||
        tagCounts[bestTag] != 1) {
      return null;
    }
    return (tag: bestTag, url: bestUrl);
  }

  // A lexical resource guard only: the standard Dart decoder still validates
  // JSON syntax. Delimiters inside strings, including escaped quotes and
  // backslashes, do not affect the nesting budget.
  static void _guardCatalogJsonDepth(String text) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (final code in text.codeUnits) {
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (code == 0x5c) {
          escaped = true;
        } else if (code == 0x22) {
          inString = false;
        }
      } else if (code == 0x22) {
        inString = true;
      } else if (code == 0x5b || code == 0x7b) {
        if (++depth > _maxCatalogJsonDepth) {
          throw const FormatException('Update catalog nesting limit exceeded');
        }
      } else if (code == 0x5d || code == 0x7d) {
        if (--depth < 0) {
          throw const FormatException('Invalid update catalog JSON');
        }
      }
    }
  }

  /// Decode one bounded release response before applying release selection.
  /// Invalid response data is an error, not an empty/partial successful list.
  static Future<List<dynamic>> decodeCatalogResponse(
    Stream<List<int>> body,
  ) async {
    final bytes = typed_data.BytesBuilder(copy: true);
    await for (final chunk in body) {
      if (chunk.length > maxCatalogResponseBytes - bytes.length) {
        throw const FormatException('Update catalog size limit exceeded');
      }
      // Real HTTP chunks are bytes. Keep the pure stream boundary strict too.
      if (chunk is! typed_data.Uint8List &&
          chunk.any((byte) => byte < 0 || byte > 255)) {
        throw const FormatException('Invalid update catalog bytes');
      }
      bytes.add(chunk);
    }
    final String text;
    try {
      text = utf8.decode(bytes.takeBytes(), allowMalformed: false);
    } on FormatException {
      throw const FormatException('Invalid update catalog UTF-8');
    }
    _guardCatalogJsonDepth(text);
    final dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Invalid update catalog JSON');
    }
    if (decoded is! List || decoded.length > _maxCatalogEntries) {
      throw const FormatException('Invalid update catalog list');
    }
    // Preserve existing per-entry eligibility/ambiguity rules in select.
    return decoded;
  }

  static Future<({String tag, String url})?> check({
    bool manual = false,
  }) async {
    if (!enabled) return null;
    final skipped = manual
        ? null
        : await _platform.invokeMethod<String>('skipped');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(
        Uri.https('api.github.com', '/repos/$repository/releases', {
          'per_page': '100',
        }),
      );
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final releases = await decodeCatalogResponse(
        res,
      ).timeout(const Duration(seconds: 15));
      return select(releases, skipped: skipped);
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> skip(String tag) async {
    if (!enabled) return;
    if (!_newerTag(tag)) {
      throw const FormatException('Invalid update release tag');
    }
    // Serialize local skip writes in this isolate. A manual check may show
    // an older-than-skipped release, but skipping it must not lower the floor.
    if (_pendingSkips >= _maxPendingSkips) {
      throw StateError('Too many pending update skip requests');
    }
    _pendingSkips++;
    final operation = _skipTail.then<void>((_) async {
      final previous = await _platform.invokeMethod<String>('skipped');
      if (previous != null &&
          _newerTag(previous) &&
          _compare(tag, previous) <= 0) {
        return;
      }
      await _platform.invokeMethod<void>('skip', tag);
    });
    _skipTail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    try {
      await operation;
    } finally {
      _pendingSkips--;
    }
  }

  static Future<void> browse(String url) async {
    if (!enabled) return;
    // This is a browser handoff, not a download, signature or APK verifier.
    // Admit only the raw canonical same-repository release asset URL.
    if (url.length >
            _downloadPrefix.length + _maxTagLength + 1 + _maxAssetNameLength ||
        !url.startsWith(_downloadPrefix)) {
      throw const FormatException('Invalid update asset URL');
    }
    final parts = url.substring(_downloadPrefix.length).split('/');
    if (parts.length != 2 ||
        !_newerTag(parts[0]) ||
        !_safeApkName(parts[1]) ||
        _assetUrl(parts[0], parts[1]) != url) {
      throw const FormatException('Invalid update asset URL');
    }
    await _platform.invokeMethod<void>('browse', url);
  }
}
