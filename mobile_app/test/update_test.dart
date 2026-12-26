import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/github_update_service.dart';
import 'package:object_detector/features/settings/settings_screen.dart';

Map<String, dynamic> release(String tag, {String name = 'app-arm64.apk'}) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': false,
  'assets': [
    {
      'name': name,
      'browser_download_url':
          'https://github.com/${GitHubUpdateService.repository}/releases/download/$tag/$name',
    },
  ],
};

void main() {
  test(
    'select newest stable APK numerically across unordered model releases',
    () {
      final result = GitHubUpdateService.select([
        release('v2.10.0'),
        release('v2.9.0'),
        release('weights-v4.0.0'),
        release('model-v5.0.0'),
        release('v4.0.0')..['draft'] = true,
        release('v3.0.0')..['prerelease'] = true,
        release('v3.0.0-beta'),
        release('v03.0.0'),
        release('v9.0.0', name: 'app.apk.sha256'),
        release('v7.0.0')
          ..['assets'] = [
            {
              'name': 'app.apk',
              'browser_download_url': 'http://example.org/app.apk',
            },
          ],
        null,
        {},
      ]);
      expect(result?.tag, 'v2.10.0');
    },
  );
  test('skip hides older prompts but allows the next version', () {
    final entries = [release('v2.1.1'), release('v2.1.2')];
    expect(GitHubUpdateService.select(entries, skipped: 'v2.1.2'), isNull);
    expect(
      GitHubUpdateService.select(entries, skipped: 'v2.1.1')?.tag,
      'v2.1.2',
    );
    expect(
      GitHubUpdateService.select([release('v2.1.0'), release('v1.9.9')]),
      isNull,
    );
  });
  testWidgets(
    'F-Droid hides updater and returns before platform or network calls',
    (tester) async {
      const enabled = bool.fromEnvironment(
        'ENABLE_GITHUB_UPDATER',
        defaultValue: true,
      );
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen(false)));
      expect(
        find.text('Check for Updates'),
        enabled ? findsOneWidget : findsNothing,
      );
      if (!enabled) expect(await GitHubUpdateService.check(), isNull);
    },
  );
}
