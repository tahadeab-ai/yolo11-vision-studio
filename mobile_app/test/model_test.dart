import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/model_store.dart';
import 'package:object_detector/core/services/nihui_native_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reject missing, truncated and same-length corrupted model data',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/weights');
      const artifact = {
        'size_bytes': 3,
        'sha256':
            'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      };
      expect(await ModelStore.valid(file, artifact), isFalse);
      for (final data in ['ab', 'abd', 'abc']) {
        await file.writeAsString(data);
        expect(await ModelStore.valid(file, artifact), data == 'abc');
      }
    },
  );
  test('every selectable task maps to one pinned HTTPS pair', () {
    final model = jsonDecode(File('assets/registry.json').readAsStringSync());
    final files = (model['artifacts'] as List).cast<Map>();
    expect(files.length, 10);
    for (final task in NihuiTask.values) {
      final suffix = task == NihuiTask.coco ? '' : '_${task.name}';
      for (final ext in ['bin', 'param']) {
        final name = 'yolo11n$suffix.ncnn.$ext';
        final item = files.singleWhere((a) => a['filename'] == name);
        expect(
          item['download_url'],
          'https://huggingface.co/${model["hf_repo"]}/resolve/${model["hf_revision"]}/$name',
        );
        expect(item['sha256'], matches(RegExp(r'^[a-f0-9]{64}$')));
        expect(item['size_bytes'], greaterThan(0));
      }
    }
    expect(NihuiModel.values.map((m) => m.id), [0, 3, 6]);
  });

  test(
    'initial policy rejects changed repo, revision, filename, size and digest',
    () {
      final registry =
          jsonDecode(File('assets/registry.json').readAsStringSync()) as Map;
      final artifact = Map.of((registry['artifacts'] as List).first as Map);
      final file = artifact['filename'] as String;
      final initial = ModelDownloadPolicy.initial(registry, artifact, file);
      expect(initial.toString(), artifact['download_url']);
      for (final entry in [
        {...registry, 'hf_repo': 'other/repo'},
        {...registry, 'hf_revision': 'main'},
        {...registry, 'hf_revision': '${registry["hf_revision"]}\n'},
      ]) {
        expect(
          () => ModelDownloadPolicy.initial(entry, artifact, file),
          throwsFormatException,
        );
      }
      for (final entry in [
        {...artifact, 'filename': '../$file'},
        {...artifact, 'size_bytes': 0},
        {...artifact, 'size_bytes': ModelDownloadPolicy.maxFileBytes + 1},
        {...artifact, 'sha256': '${artifact["sha256"]}\n'},
        {...artifact, 'download_url': '${artifact["download_url"]}?changed=1'},
      ]) {
        expect(
          () => ModelDownloadPolicy.initial(registry, entry, file),
          throwsFormatException,
        );
      }
    },
  );

  test('redirect policy allows exact Hub cache and named official CDN only', () {
    final registry =
        jsonDecode(File('assets/registry.json').readAsStringSync()) as Map;
    final artifact = (registry['artifacts'] as List).first as Map;
    final initial = ModelDownloadPolicy.initial(
      registry,
      artifact,
      artifact['filename'] as String,
    );
    final cache =
        '/api/resolve-cache/models/${registry["hf_repo"]}/${registry["hf_revision"]}/${artifact["filename"]}?download=true';
    expect(
      ModelDownloadPolicy.redirect(initial, initial, cache).host,
      'huggingface.co',
    );
    for (final host in [
      'cas-bridge.xethub.hf.co',
      'us.aws.cdn.hf.co',
      'cdn-lfs-us-1.hf.co',
    ]) {
      expect(
        ModelDownloadPolicy.redirect(
          initial,
          initial,
          'https://$host/object?signature=synthetic',
        ).host,
        host,
      );
    }
    for (final location in [
      null,
      '',
      'http://huggingface.co/object',
      'https://127.0.0.1/object',
      'https://evil.example/object',
      'https://huggingface.co.evil.example/object',
      'https://cdn-lfs-us-1.hf.co.evil.example/object',
      'https://evil.example@huggingface.co/object',
      'https://@huggingface.co/object',
      'https://us.aws.cdn.hf.co:444/object',
      'https://us.aws.cdn.hf.co/object#fragment',
      '/api/resolve-cache/models/other/repo/main/file',
      '/other/repo/resolve/main/file',
      'https://huggingface.co/object',
      'https://us.aws.cdn.hf.co/object\n',
    ]) {
      expect(
        () => ModelDownloadPolicy.redirect(initial, initial, location),
        throwsFormatException,
      );
    }
  });

  test('private cache rejects symlinks without reading the target', () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final target = File('${root.path}/actual');
    await target.writeAsString('abc');
    final link = Link('${root.path}/alias');
    await link.create(target.path);
    expect(
      await ModelStore.valid(File(link.path), {
        'size_bytes': 3,
        'sha256':
            'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      }),
      isFalse,
    );
    expect(await target.readAsString(), 'abc');
  });

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // Synthetic catalog keeps the exact canonical URLs and task names, but
  // test-only bytes are small and never fetched from the real network.
  void syntheticRegistry() {
    const asset = 'assets/registry.json';
    final registry = jsonDecode(File(asset).readAsStringSync()) as Map;
    for (final entry in (registry['artifacts'] as List).cast<Map>()) {
      entry['size_bytes'] = 3;
      entry['sha256'] =
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
    }
    rootBundle.evict(asset);
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      expect(message, isNotNull);
      final request = message!;
      expect(
        utf8.decode(
          request.buffer.asUint8List(
            request.offsetInBytes,
            request.lengthInBytes,
          ),
        ),
        asset,
      );
      final payload = utf8.encode(jsonEncode(registry));
      final reply = ByteData(payload.length);
      reply.buffer.asUint8List().setAll(0, payload);
      return reply;
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      rootBundle.evict(asset);
    });
  }

  test(
    'invalid storage response and concurrent preparation never mount or fetch',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final pending = Completer<String?>();
      final reached = Completer<void>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        if (call.method == 'directory') {
          reached.complete();
          return pending.future;
        }
        throw StateError('unexpected native call');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      final result = ModelStore.prepare(
        NihuiTask.coco,
        download: false,
        progress: (_) {},
      );
      await reached.future;
      await expectLater(
        ModelStore.prepare(NihuiTask.seg, download: false, progress: (_) {}),
        throwsStateError,
      );
      final failed = expectLater(result, throwsA(isA<FileSystemException>()));
      pending.complete(null);
      await failed;
      expect(calls, ['directory']);
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return root.path;
      });
      expect(
        await ModelStore.prepare(
          NihuiTask.coco,
          download: false,
          progress: (_) {},
        ),
        isFalse,
      );
      expect(calls, ['directory', 'directory']);
    },
  );

  test(
    'rejected redirect never reads body or opens unknown host; preserves old scratch',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final folder = await Directory(
        '${root.path}/0/assets',
      ).create(recursive: true);
      final old = File('${folder.path}/yolo11n.ncnn.bin.part');
      await old.writeAsString('old');
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return root.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      final response = _Response(302, location: 'https://evil.example/model');
      final client = _Client(response);
      await expectLater(
        HttpOverrides.runZoned(
          () => ModelStore.prepare(
            NihuiTask.coco,
            download: true,
            progress: (_) {},
          ),
          createHttpClient: (_) => client,
        ),
        throwsFormatException,
      );
      expect(client.requests.length, 1);
      expect(client.requests.single.host, 'huggingface.co');
      expect(client.closed, isTrue);
      expect(response.listened, isFalse);
      expect(calls, ['directory']);
      expect(await old.readAsString(), 'old');
      expect(await File('${folder.path}/yolo11n.ncnn.bin').exists(), isFalse);
      expect(
        (await Directory('${root.path}/0').list().toList()).map((x) => x.path),
        [folder.path],
      );
    },
  );

  test(
    'allowed CDN redirect uses a new client and rejects wrong declared size',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return root.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      final first = _Response(
        302,
        location:
            'https://cas-bridge.xethub.hf.co/xet-bridge-us/synthetic?signature=test',
      );
      final second = _Response(200, declaredLength: 3, body: [1, 2, 3]);
      final clients = [_Client(first), _Client(second)];
      var count = 0;
      await expectLater(
        HttpOverrides.runZoned(
          () => ModelStore.prepare(
            NihuiTask.coco,
            download: true,
            progress: (_) {},
          ),
          createHttpClient: (_) => clients[count++],
        ),
        throwsFormatException,
      );
      expect(count, 2);
      expect(clients[0].requests.single.host, 'huggingface.co');
      expect(clients[1].requests.single.host, 'cas-bridge.xethub.hf.co');
      expect(clients.every((c) => c.closed), isTrue);
      expect(
        clients.every((c) => c.proxyAssignments == 1 && c._proxy == null),
        isTrue,
      );
      expect(first.listened, isFalse);
      expect(second.listened, isFalse);
      expect(calls, ['directory']);
      expect(
        await File('${root.path}/0/assets/yolo11n.ncnn.bin').exists(),
        isFalse,
      );
    },
  );

  test('truncated response cannot mount or install a model', () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final calls = <String>[];
    messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
      calls.add(call.method);
      return root.path;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
    );
    final response = _Response(200, body: [1, 2, 3]);
    final client = _Client(response);
    await expectLater(
      HttpOverrides.runZoned(
        () => ModelStore.prepare(
          NihuiTask.coco,
          download: true,
          progress: (_) {},
        ),
        createHttpClient: (_) => client,
      ),
      throwsFormatException,
    );
    expect(response.listened, isTrue);
    expect(client.closed, isTrue);
    expect(calls, ['directory']);
    expect(
      await File('${root.path}/0/assets/yolo11n.ncnn.bin').exists(),
      isFalse,
    );
    expect(
      (await Directory('${root.path}/0').list().toList()).map((x) => x.path),
      ['${root.path}/0/assets'],
    );
  });

  test(
    'retained scratch cap counts types without touching prior stages',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final task = await Directory('${root.path}/0').create();
      final old = await Directory('${task.path}/.download-old').create();
      final part = await File('${old.path}/artifact.part').writeAsString('old');
      final active = await Directory('${task.path}/.download-active').create();
      final activePart = await File(
        '${active.path}/artifact.part',
      ).writeAsString('active');
      final wrongType = await File(
        '${task.path}/.download-file',
      ).writeAsString('foreign');
      final target = await Directory('${root.path}/target').create();
      final targetPart = await File(
        '${target.path}/artifact.part',
      ).writeAsString('target');
      final link = await Link(
        '${task.path}/.download-link',
      ).create(target.path);
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return root.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      var http = 0;
      Future<bool> prepare(bool download) => HttpOverrides.runZoned(
        () => ModelStore.prepare(
          NihuiTask.coco,
          download: download,
          progress: (_) {},
        ),
        createHttpClient: (_) {
          http++;
          throw StateError('Unexpected HTTP');
        },
      );
      expect(await prepare(false), isFalse);
      await expectLater(
        prepare(true),
        throwsA(isA<ModelScratchAdmissionException>()),
      );
      expect(http, 0);
      expect(calls, ['directory', 'directory']);
      expect(await part.readAsString(), 'old');
      expect(await activePart.readAsString(), 'active');
      expect(await wrongType.readAsString(), 'foreign');
      expect(await link.target(), target.path);
      expect(await targetPart.readAsString(), 'target');
      expect(
        (await task.list(followLinks: false).toList())
            .map((entry) => entry.path)
            .toSet(),
        {
          old.path,
          active.path,
          wrongType.path,
          link.path,
          '${task.path}/assets',
        },
      );
    },
  );

  test(
    'below scratch cap retries retire only own stage and install verified pair',
    () async {
      syntheticRegistry();
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final task = await Directory('${root.path}/0').create();
      final oldEntries = <String>{};
      final oldParts = <File>[];
      for (var i = 0; i < ModelStore.maxRetainedScratchEntries - 1; i++) {
        final old = await Directory('${task.path}/.download-old-$i').create();
        oldEntries.add(old.path);
        oldParts.add(
          await File('${old.path}/artifact.part').writeAsString('old-$i'),
        );
      }
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        if (call.method == 'directory') return root.path;
        if (call.method == 'mount') {
          expect(call.arguments, NihuiTask.coco.id);
          return null;
        }
        throw StateError('Unexpected native call');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      final assets = '${task.path}/assets';
      Future<void> unchangedOld() async {
        for (var i = 0; i < oldParts.length; i++) {
          expect(await oldParts[i].readAsString(), 'old-$i');
        }
        expect(
          (await task.list(followLinks: false).toList())
              .map((entry) => entry.path)
              .toSet(),
          {...oldEntries, assets},
        );
      }

      for (var i = 0; i < 2; i++) {
        final client = _Client(_Response(200, body: [1, 2]));
        await expectLater(
          HttpOverrides.runZoned(
            () => ModelStore.prepare(
              NihuiTask.coco,
              download: true,
              progress: (_) {},
            ),
            createHttpClient: (_) => client,
          ),
          throwsFormatException,
        );
        expect(client.closed, isTrue);
        expect(client.requests.length, 1);
        expect(await File('$assets/yolo11n.ncnn.bin').exists(), isFalse);
        await unchangedOld();
      }
      final clients = [
        _Client(_Response(200, body: utf8.encode('abc'))),
        _Client(_Response(200, body: utf8.encode('abc'))),
      ];
      var next = 0;
      expect(
        await HttpOverrides.runZoned(
          () => ModelStore.prepare(
            NihuiTask.coco,
            download: true,
            progress: (_) {},
          ),
          createHttpClient: (_) => clients[next++],
        ),
        isTrue,
      );
      expect(next, 2);
      expect(
        clients.every((client) => client.closed && client.requests.length == 1),
        isTrue,
      );
      expect(await File('$assets/yolo11n.ncnn.bin').readAsString(), 'abc');
      expect(await File('$assets/yolo11n.ncnn.param').readAsString(), 'abc');
      expect(calls, ['directory', 'directory', 'directory', 'mount']);
      await unchangedOld();
    },
  );

  test('verified cached pair mounts despite retained scratch cap', () async {
    syntheticRegistry();
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final task = await Directory('${root.path}/0').create();
    final assets = await Directory('${task.path}/assets').create();
    await File('${assets.path}/yolo11n.ncnn.bin').writeAsString('abc');
    await File('${assets.path}/yolo11n.ncnn.param').writeAsString('abc');
    final retained = <File>[];
    for (var i = 0; i < ModelStore.maxRetainedScratchEntries; i++) {
      final old = await Directory('${task.path}/.download-old-$i').create();
      retained.add(
        await File('${old.path}/artifact.part').writeAsString('old-$i'),
      );
    }
    final calls = <String>[];
    messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
      calls.add(call.method);
      if (call.method == 'directory') return root.path;
      if (call.method == 'mount') {
        expect(call.arguments, NihuiTask.coco.id);
        return null;
      }
      throw StateError('Unexpected native call');
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
    );
    for (final download in [false, true]) {
      expect(
        await HttpOverrides.runZoned(
          () => ModelStore.prepare(
            NihuiTask.coco,
            download: download,
            progress: (_) {},
          ),
          createHttpClient: (_) => throw StateError('Unexpected HTTP'),
        ),
        isTrue,
      );
    }
    expect(calls, ['directory', 'mount', 'directory', 'mount']);
    for (var i = 0; i < retained.length; i++) {
      expect(await retained[i].readAsString(), 'old-$i');
    }
  });

  test(
    'bounded direct scan refuses missing download without deleting entries',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final task = await Directory('${root.path}/0').create();
      for (var i = 0; i <= ModelStore.maxScannedTaskEntries; i++) {
        await File('${task.path}/foreign-$i').writeAsString('foreign');
      }
      final calls = <String>[];
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return root.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      await expectLater(
        HttpOverrides.runZoned(
          () => ModelStore.prepare(
            NihuiTask.coco,
            download: true,
            progress: (_) {},
          ),
          createHttpClient: (_) => throw StateError('Unexpected HTTP'),
        ),
        throwsA(isA<ModelScratchAdmissionException>()),
      );
      expect(calls, ['directory']);
      final entries = await task.list(followLinks: false).toList();
      expect(entries.length, ModelStore.maxScannedTaskEntries + 2);
      expect(await File('${task.path}/foreign-0').readAsString(), 'foreign');
      expect(
        entries.any(
          (entry) => entry.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('.download-'),
        ),
        isFalse,
      );
    },
  );
}

// Test-only in-memory HTTP responses: never creates a real socket.
class _Headers implements HttpHeaders {
  _Headers([this.location]);
  final String? location;
  @override
  String? value(String name) =>
      name == HttpHeaders.locationHeader ? location : null;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(
    this.statusCode, {
    String? location,
    this.body = const [],
    this.declaredLength = -1,
  }) : headers = _Headers(location);
  final List<int> body;
  final int declaredLength;
  bool listened = false;
  @override
  final int statusCode;
  @override
  final HttpHeaders headers;
  @override
  int get contentLength => declaredLength;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    listened = true;
    return Stream<List<int>>.value(body).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  _Request(this.response);
  final _Response response;
  @override
  final HttpHeaders headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements HttpClient {
  _Client(this.response);
  final _Response response;
  final requests = <Uri>[];
  bool closed = false;
  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;
  String Function(Uri)? _proxy = (_) => 'PROXY ambient.invalid:8080';
  int proxyAssignments = 0;
  @override
  set findProxy(String Function(Uri)? callback) {
    proxyAssignments++;
    _proxy = callback;
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    expect(proxyAssignments, 1);
    expect(_proxy, isNull);
    requests.add(url);
    return _Request(response);
  }

  @override
  void close({bool force = false}) {
    expect(force, isTrue);
    closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
