import 'dart:convert';
import 'dart:io';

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
    ({String tag, String url})? best;
    for (final release in releases) {
      if (release is! Map ||
          release['draft'] != false ||
          release['prerelease'] != false) {
        continue;
      }
      final tag = release['tag_name'];
      final assets = release['assets'];
      if (tag is! String ||
          !_stable.hasMatch(tag) ||
          assets is! List ||
          _compare(tag, best?.tag ?? 'v$version') <= 0) {
        continue;
      }
      for (final asset in assets.whereType<Map>()) {
        final name = asset['name'];
        if (name is! String || !RegExp(r'^[\w.+-]+\.apk$').hasMatch(name)) {
          continue;
        }
        final url =
            'https://github.com/$repository/releases/download/$tag/$name';
        if (asset['browser_download_url'] == url) {
          best = (tag: tag, url: url);
          break;
        }
      }
    }
    return best?.tag == skipped ? null : best;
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
      final json = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 15));
      return select(jsonDecode(json) as List, skipped: skipped);
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> skip(String tag) =>
      _platform.invokeMethod<void>('skip', tag);
  static Future<void> browse(String url) =>
      _platform.invokeMethod<void>('browse', url);
}
