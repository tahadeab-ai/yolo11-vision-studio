import 'dart:async';
import 'dart:io';
import 'dart:convert';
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
