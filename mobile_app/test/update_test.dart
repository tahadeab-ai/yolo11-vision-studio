import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' as typed_data;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

const _storage = MethodChannel('com.taha.yoloncnn/storage');

String _url(String tag, [String name = 'app-arm64.apk']) =>
    'https://github.com/${GitHubUpdateService.repository}/releases/download/$tag/$name';

Map<String, dynamic> _asset(String tag, String name, {String? url}) => {
  'name': name,
  'browser_download_url': url ?? _url(tag, name),
};

class _ReleaseResponse extends StreamView<List<int>>
    implements HttpClientResponse {
  _ReleaseResponse(List releases)
    : this.raw(Stream<List<int>>.value(utf8.encode(jsonEncode(releases))));
  _ReleaseResponse.raw(super.stream);

  @override
  int get statusCode => 200;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReleaseRequest implements HttpClientRequest {
  _ReleaseRequest(List releases) : response = _ReleaseResponse(releases);
  _ReleaseRequest.raw(Stream<List<int>> body)
    : response = _ReleaseResponse.raw(body);
  final HttpClientResponse response;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReleaseClient implements HttpClient {
  _ReleaseClient(List releases) : request = _ReleaseRequest(releases);
  _ReleaseClient.raw(Stream<List<int>> body)
    : request = _ReleaseRequest.raw(body);
  final _ReleaseRequest request;
  Uri? requested;
  bool forceClosed = false;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    expect(requested, isNull);
    requested = url;
    return request;
  }

  @override
  void close({bool force = false}) {
    forceClosed = force;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(_storage, null));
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
  test('skip floor survives missing release and uses numeric ordering', () {
    final older = [release('v2.1.1'), release('v2.9.0')];
    expect(GitHubUpdateService.select(older, skipped: 'v2.10.0'), isNull);
    expect(
      GitHubUpdateService.select([
        ...older,
        release('v2.10.1'),
      ], skipped: 'v2.10.0')?.tag,
      'v2.10.1',
    );
    expect(
      GitHubUpdateService.select(older, skipped: 'v02.10.0')?.tag,
      'v2.9.0',
    );
    expect(GitHubUpdateService.select(older, skipped: 'v2.0.0')?.tag, 'v2.9.0');
    expect(GitHubUpdateService.select(older)?.tag, 'v2.9.0');
  });

  test(
    'ambiguous highest eligible release cannot choose an APK or fall back',
    () {
      final lower = release('v2.2.0');
      final multi = release('v2.3.0')
        ..['assets'] = [
          _asset('v2.3.0', 'app-arm64.apk'),
          _asset('v2.3.0', 'app-x86.apk'),
        ];
      final duplicate = release('v2.3.0')
        ..['assets'] = [
          _asset('v2.3.0', 'app-arm64.apk'),
          _asset('v2.3.0', 'app-arm64.apk'),
        ];
      final mixedUrl = release('v2.3.0')
        ..['assets'] = [
          _asset('v2.3.0', 'app-arm64.apk'),
          _asset('v2.3.0', 'app-x86.apk', url: 'https://example.org/app.apk'),
        ];
      final mixedName = release('v2.3.0')
        ..['assets'] = [
          _asset('v2.3.0', 'app-arm64.apk'),
          _asset('v2.3.0', '../other.APK'),
        ];
      for (final ambiguous in [multi, duplicate, mixedUrl, mixedName]) {
        expect(GitHubUpdateService.select([lower, ambiguous]), isNull);
        expect(GitHubUpdateService.select([ambiguous, lower]), isNull);
      }
      expect(
        GitHubUpdateService.select([multi, release('v2.4.0')])?.tag,
        'v2.4.0',
      );
    },
  );

  test('duplicate highest eligible tag fails closed regardless of order', () {
    final lower = release('v2.2.0');
    final highest = release('v2.3.0');
    final duplicates = [
      release('v2.3.0'),
      release('v2.3.0', name: 'second.apk'),
      release('v2.3.0')..['draft'] = true,
    ];
    for (final duplicate in duplicates) {
      expect(GitHubUpdateService.select([lower, highest, duplicate]), isNull);
      expect(GitHubUpdateService.select([duplicate, highest, lower]), isNull);
    }
    expect(
      GitHubUpdateService.select([lower, release('v2.2.0'), highest])?.tag,
      'v2.3.0',
    );
  });

  test('tag and APK asset spelling must be exact bounded ASCII', () {
    final valid = release('v2.2.0', name: 'app+_1.apk');
    final invalid = [
      release('v2.1.0'),
      release('v1.99.99'),
      release('v9.0.0-beta'),
      release('v09.0.0'),
      release('v9.0.0\n'),
      release('v${List.filled(65, '9').join()}.0.0'),
      release('v9.0.0', name: 'app.apk\n'),
      release('v9.0.0', name: 'app.APK'),
      release('v9.0.0', name: 'app%2Fother.apk'),
      release('v9.0.0', name: '../other.apk'),
      release('v9.0.0', name: '${List.filled(129, 'a').join()}.apk'),
      release('v9.0.0', name: 'app.apk.sha256'),
    ];
    for (final entry in invalid) {
      expect(GitHubUpdateService.select([entry]), isNull);
    }
    expect(
      GitHubUpdateService.select([...invalid, valid])?.url,
      _url('v2.2.0', 'app+_1.apk'),
    );
  });

  test(
    'actual manual check ignores persisted skip without a storage read',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(_storage, (call) async {
        calls.add(call);
        expect(call.method, 'skipped');
        return 'v2.10.0';
      });
      final clients = <_ReleaseClient>[];
      await HttpOverrides.runZoned(
        () async {
          expect(await GitHubUpdateService.check(), isNull);
          final manual = await GitHubUpdateService.check(manual: true);
          expect(manual?.tag, GitHubUpdateService.enabled ? 'v2.9.0' : null);
        },
        createHttpClient: (_) {
          final client = _ReleaseClient([release('v2.9.0')]);
          clients.add(client);
          return client;
        },
      );
      if (GitHubUpdateService.enabled) {
        expect(calls.map((call) => call.method), ['skipped']);
        expect(clients, hasLength(2));
        for (final client in clients) {
          expect(
            client.requested,
            Uri.https(
              'api.github.com',
              '/repos/${GitHubUpdateService.repository}/releases',
              {'per_page': '100'},
            ),
          );
          expect(client.request.followRedirects, isFalse);
          expect(client.forceClosed, isTrue);
        }
      } else {
        expect(calls, isEmpty);
        expect(clients, isEmpty);
      }
    },
  );

  test('skip writes preserve floor even with concurrent calls', () async {
    var stored = 'v2.10.0';
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(_storage, (call) async {
      calls.add(call);
      if (call.method == 'skipped') return stored;
      if (call.method == 'skip') {
        await Future<void>.delayed(Duration.zero);
        stored = call.arguments as String;
        return null;
      }
      fail('Unexpected platform method');
    });
    await GitHubUpdateService.skip('v2.9.0');
    await GitHubUpdateService.skip('v2.10.0');
    await Future.wait([
      GitHubUpdateService.skip('v2.11.0'),
      GitHubUpdateService.skip('v2.10.1'),
    ]);
    if (GitHubUpdateService.enabled) {
      expect(stored, 'v2.11.0');
      expect(calls.map((call) => call.method), [
        'skipped',
        'skipped',
        'skipped',
        'skip',
        'skipped',
      ]);
      expect(
        calls
            .where((call) => call.method == 'skip')
            .map((call) => call.arguments),
        ['v2.11.0'],
      );
    } else {
      expect(stored, 'v2.10.0');
      expect(calls, isEmpty);
    }
  });

  test('pending skip queue is bounded before platform dispatch', () async {
    final gate = Completer<void>();
    final entered = Completer<void>();
    final calls = <String>[];
    var stored = 'v2.1.1';
    messenger.setMockMethodCallHandler(_storage, (call) async {
      calls.add(call.method);
      if (call.method == 'skipped') {
        if (!entered.isCompleted) {
          entered.complete();
          await gate.future;
        }
        return stored;
      }
      if (call.method == 'skip') {
        stored = call.arguments as String;
        return null;
      }
      fail('Unexpected platform method');
    });
    final pending = List.generate(8, (_) => GitHubUpdateService.skip('v2.2.0'));
    try {
      if (GitHubUpdateService.enabled) {
        await expectLater(
          GitHubUpdateService.skip(
            'v2.3.0',
          ).timeout(const Duration(seconds: 2)),
          throwsStateError,
        );
        await entered.future.timeout(const Duration(seconds: 2));
        expect(calls, ['skipped']);
      } else {
        await GitHubUpdateService.skip('v2.3.0');
        expect(calls, isEmpty);
      }
    } finally {
      gate.complete();
      await Future.wait(pending).timeout(const Duration(seconds: 5));
    }
    if (GitHubUpdateService.enabled) {
      expect(stored, 'v2.2.0');
      expect(calls.where((method) => method == 'skipped'), hasLength(8));
      expect(calls.where((method) => method == 'skip'), hasLength(1));
    } else {
      expect(stored, 'v2.1.1');
      expect(calls, isEmpty);
    }
  });

  test(
    'failed skip does not poison a later explicitly requested skip',
    () async {
      var failNextRead = true;
      var stored = 'v2.1.1';
      final calls = <String>[];
      messenger.setMockMethodCallHandler(_storage, (call) async {
        calls.add(call.method);
        if (call.method == 'skipped') {
          if (failNextRead) {
            failNextRead = false;
            throw PlatformException(code: 'fixture');
          }
          return stored;
        }
        if (call.method == 'skip') {
          stored = call.arguments as String;
          return null;
        }
        fail('Unexpected platform method');
      });
      if (GitHubUpdateService.enabled) {
        await expectLater(
          GitHubUpdateService.skip('v2.2.0'),
          throwsA(isA<PlatformException>()),
        );
        await GitHubUpdateService.skip('v2.3.0');
        expect(stored, 'v2.3.0');
        expect(calls, ['skipped', 'skipped', 'skip']);
      } else {
        await GitHubUpdateService.skip('v2.2.0');
        await GitHubUpdateService.skip('v2.3.0');
        expect(calls, isEmpty);
        expect(stored, 'v2.1.1');
      }
    },
  );

  test(
    'browser and skip gate exact canonical newer assets before platform',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(_storage, (call) async {
        calls.add(call);
        return null;
      });
      final good = _url('v2.2.0', 'YOLO-NCNN-Detector-arm64-v8a.apk');
      final invalidUrls = [
        good.replaceFirst('https:', 'http:'),
        good.replaceFirst('github.com', 'github.com:443'),
        good.replaceFirst('github.com', 'user@github.com'),
        good.replaceFirst(GitHubUpdateService.repository, 'someone/other'),
        '$good?download=1',
        '$good#part',
        '$good\n',
        _url('v2.1.0'),
        _url('v1.9.9'),
        _url('v02.2.0'),
        _url('v2.2.0-beta'),
        _url('v2.2.0', 'app.apk.sha256'),
        _url('v2.2.0', '../app.apk'),
        _url('v2.2.0', 'app%2Eapk'),
        _url('v2.2.0', 'app.APK'),
      ];
      final invalidTags = [
        'v2.1.0',
        'v1.9.9',
        'v2.2.0\n',
        'v02.2.0',
        'v2.2.0-beta',
      ];
      for (final url in invalidUrls) {
        if (GitHubUpdateService.enabled) {
          await expectLater(
            GitHubUpdateService.browse(url),
            throwsFormatException,
          );
        } else {
          await GitHubUpdateService.browse(url);
        }
      }
      for (final tag in invalidTags) {
        if (GitHubUpdateService.enabled) {
          await expectLater(
            GitHubUpdateService.skip(tag),
            throwsFormatException,
          );
        } else {
          await GitHubUpdateService.skip(tag);
        }
      }
      expect(calls, isEmpty);
      await GitHubUpdateService.browse(good);
      if (GitHubUpdateService.enabled) {
        expect(calls, hasLength(1));
        expect(calls.single.method, 'browse');
        expect(calls.single.arguments, good);
      } else {
        expect(calls, isEmpty);
      }
    },
  );
  test(
    'bounded catalog accepts 100 realistic releases and split UTF-8',
    () async {
      final entries = List.generate(
        100,
        (i) => release('v3.0.$i')
          ..['body'] = '${List.filled(4000, 'م').join()} ["escaped \\" quote"]',
      );
      final encoded = utf8.encode(jsonEncode(entries));
      expect(encoded.length, greaterThan(800000));
      expect(
        encoded.length,
        lessThan(GitHubUpdateService.maxCatalogResponseBytes),
      );
      // Deliberately split the first Arabic UTF-8 code point between chunks.
      final split = encoded.indexOf(0xd9) + 1;
      expect(split, greaterThan(0));
      final result = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.fromIterable([
          encoded.sublist(0, split),
          encoded.sublist(split),
        ]),
      );
      expect(result.length, 100);
      expect(result, entries);
      expect(GitHubUpdateService.select(result)?.tag, 'v3.0.99');
      final tolerated = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.value(
          utf8.encode(jsonEncode([null, {}, release('v2.2.0')])),
        ),
      );
      expect(GitHubUpdateService.select(tolerated)?.tag, 'v2.2.0');
    },
  );

  test(
    'decoded catalog byte boundary accepts exact limit and rejects one byte over',
    () async {
      const cap = GitHubUpdateService.maxCatalogResponseBytes;
      final padding = typed_data.Uint8List(cap - 2)
        ..fillRange(0, cap - 2, 0x20);
      final exact = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.fromIterable([
          const [0x5b, 0x5d],
          padding,
        ]),
      );
      expect(exact, isEmpty);

      var cancelled = false;
      final stream = StreamController<List<int>>(
        onCancel: () => cancelled = true,
      );
      final pending = GitHubUpdateService.decodeCatalogResponse(stream.stream);
      try {
        final rejected = expectLater(pending, throwsFormatException);
        stream.add(const [0x5b, 0x5d]);
        stream.add(padding);
        stream.add(const [0x20]);
        await rejected;
        expect(cancelled, isTrue);
      } finally {
        await stream.close();
      }
      await expectLater(
        GitHubUpdateService.decodeCatalogResponse(
          Stream<List<int>>.value(typed_data.Uint8List(cap + 1)),
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'invalid catalog UTF-8 JSON roots and excessive entries fail closed',
    () async {
      final invalid = <List<int>>[
        const [],
        const [0x5b, 0x22, 0xc3, 0x22, 0x5d],
        const [0x5b, 0x5d, 256],
        const [-1],
        utf8.encode('[1,]'),
        utf8.encode('[] extra'),
        utf8.encode('{}'),
        utf8.encode('null'),
        utf8.encode('true'),
        utf8.encode('"catalog"'),
        utf8.encode(jsonEncode(List.filled(101, null))),
      ];
      for (final body in invalid) {
        await expectLater(
          GitHubUpdateService.decodeCatalogResponse(
            Stream<List<int>>.value(body),
          ),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'bounded JSON nesting ignores delimiters and escaped quotes in strings',
    () async {
      String nested(int depth) =>
          '${List.filled(depth, '[').join()}null${List.filled(depth, ']').join()}';
      final exact = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.value(utf8.encode(nested(64))),
      );
      expect(exact, hasLength(1));
      await expectLater(
        GitHubUpdateService.decodeCatalogResponse(
          Stream<List<int>>.value(utf8.encode(nested(65))),
        ),
        throwsFormatException,
      );
      String objectNested(int depth) =>
          '[${List.filled(depth - 1, '{"x":').join()}null${List.filled(depth - 1, '}').join()}]';
      expect(
        await GitHubUpdateService.decodeCatalogResponse(
          Stream<List<int>>.value(utf8.encode(objectNested(64))),
        ),
        hasLength(1),
      );
      await expectLater(
        GitHubUpdateService.decodeCatalogResponse(
          Stream<List<int>>.value(utf8.encode(objectNested(65))),
        ),
        throwsFormatException,
      );
      final escaped = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.value(utf8.encode(r'["\u0022","\u005c","[\u005d"]')),
      );
      expect(escaped, ['"', '\\', '[]']);
      final text =
          '${List.filled(100, '[').join()} " \\\\ \\" } ] { ${List.filled(100, '}').join()}';
      final valid = [release('v2.2.0')..['body'] = text];
      final parsed = await GitHubUpdateService.decodeCatalogResponse(
        Stream<List<int>>.value(utf8.encode(jsonEncode(valid))),
      );
      expect(parsed, valid);
      expect(GitHubUpdateService.select(parsed)?.tag, 'v2.2.0');
    },
  );

  test(
    'actual check rejects malformed or oversized catalog and force closes client',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(_storage, (call) async {
        calls.add(call);
        return null;
      });
      final clients = <_ReleaseClient>[];
      final bodies = <List<int>>[
        utf8.encode('{}'),
        typed_data.Uint8List(GitHubUpdateService.maxCatalogResponseBytes + 1),
      ];
      for (final body in bodies) {
        await HttpOverrides.runZoned(
          () async {
            if (GitHubUpdateService.enabled) {
              await expectLater(
                GitHubUpdateService.check(manual: true),
                throwsFormatException,
              );
            } else {
              expect(await GitHubUpdateService.check(manual: true), isNull);
            }
          },
          createHttpClient: (_) {
            final client = _ReleaseClient.raw(Stream<List<int>>.value(body));
            clients.add(client);
            return client;
          },
        );
      }
      expect(calls, isEmpty);
      expect(clients.length, GitHubUpdateService.enabled ? 2 : 0);
      for (final client in clients) {
        expect(client.forceClosed, isTrue);
        expect(client.request.followRedirects, isFalse);
      }
    },
  );
}
