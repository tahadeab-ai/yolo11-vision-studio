import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/nihui_native_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.taha.yoloncnn/nihui_control');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> exercise({
    required void Function(Completer<Object?>) settle,
    required Map<String, dynamic>? expected,
  }) async {
    final entered = Completer<void>();
    final reply = Completer<Object?>();
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickMedia');
      calls.add((call.arguments as Map)['type'] as String);
      if (calls.length == 1) {
        entered.complete();
        return reply.future;
      }
      return {'path': '/synthetic/next.jpg', 'type': 'image'};
    });

    final first = NihuiNativeController.pickMedia('video');
    try {
      await entered.future;
      expect(await NihuiNativeController.pickMedia('camera'), isNull);
      expect(await NihuiNativeController.pickMedia('image'), isNull);
      expect(calls, ['video']);

      settle(reply);
      expect(await first, expected);
      expect(calls, ['video']);

      expect(await NihuiNativeController.pickMedia('image'), {
        'path': '/synthetic/next.jpg',
        'type': 'image',
      });
      expect(calls, ['video', 'image']);
    } finally {
      if (!reply.isCompleted) reply.complete(null);
      await first;
    }
  }

  test(
    'pending video picker preserves first result and rejects duplicates',
    () {
      const selected = {'path': '/synthetic/first.mp4', 'type': 'video'};
      return exercise(
        settle: (reply) => reply.complete(selected),
        expected: selected,
      );
    },
  );

  test('picker cancellation permits a fresh selection after settlement', () {
    return exercise(settle: (reply) => reply.complete(null), expected: null);
  });

  test('picker platform error permits a fresh selection after settlement', () {
    return exercise(
      settle: (reply) => reply.completeError(PlatformException(code: 'test')),
      expected: null,
    );
  });
}
