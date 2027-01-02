import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/nihui_native_controller.dart';
import 'package:object_detector/features/cockpit/cockpit_media_fence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.taha.yoloncnn/nihui_control');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  // The same no-await interval from the local admission proof to the actual
  // MethodChannel invocation as the Cockpit's automatic sample path.
  Future<void> mode(CockpitMediaFence fence, bool media) async {
    final claim = fence.beginMode(media);
    if (claim == null) return;
    final ack = await NihuiNativeController.setMediaMode(media);
    if (fence.settleMode(claim, acknowledged: ack) &&
        media &&
        fence.isCurrentSelection(claim.selectionRevision) &&
        fence.beginSelection() != null) {
      await NihuiNativeController.feedPhoto(
        path: 'assets/samples/sample_street.jpg',
        isAsset: true,
      );
    }
  }

  Future<void> pick(CockpitMediaFence fence, {String type = 'video'}) async {
    final request = CockpitMediaRequest.fromNativeCode(type);
    if (request == null) return;
    final claim = fence.beginPicker();
    if (claim == null) return;
    final value = await NihuiNativeController.pickMedia(request.name);
    if (!fence.settlePicker(claim)) return;
    final selected = CockpitPickedMedia.parse(request, value);
    if (selected == null) return;
    if (selected.kind == CockpitPickedMediaKind.video) {
      await NihuiNativeController.startVideo(
        path: selected.path,
        isAsset: false,
      );
    } else {
      await NihuiNativeController.feedPhoto(
        path: selected.path,
        isAsset: false,
      );
    }
  }

  test(
    'pending mode excludes opposing commands and media until acknowledgement',
    () async {
      final fence = CockpitMediaFence();
      final entered = Completer<void>();
      final reply = Completer<bool>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'setMediaMode' && calls.length == 1) {
          expect(call.arguments, {'enabled': true});
          entered.complete();
          return reply.future;
        }
        return true;
      });
      final pending = mode(fence, true);
      try {
        await entered.future;
        expect(fence.modePending, isTrue);
        expect(fence.canSelectLive, isFalse);
        expect(fence.canSelectMedia, isFalse);
        await mode(fence, false);
        await pick(fence);
        expect(fence.beginSelection(), isNull);
        expect(calls, ['setMediaMode']);
        reply.complete(true);
        await pending;
        expect(fence.canSelectMedia, isTrue);
        expect(calls, ['setMediaMode', 'feedPhoto']);
        await mode(fence, false);
        expect(fence.canSelectLive, isTrue);
        expect(calls, ['setMediaMode', 'feedPhoto', 'setMediaMode']);
      } finally {
        if (!reply.isCompleted) reply.complete(false);
        await pending;
      }
    },
  );

  test(
    'failed mode acknowledgement admits no automatic or manual media',
    () async {
      final fence = CockpitMediaFence();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (calls.length == 1) return false;
        return true;
      });
      await mode(fence, true);
      expect(fence.modePending, isFalse);
      expect(fence.canSelectLive, isFalse);
      expect(fence.canSelectMedia, isFalse);
      expect(fence.beginSelection(), isNull);
      await pick(fence);
      expect(calls, ['setMediaMode']);
      // Explicit retry of the same desired mode uses a fresh claim.
      await mode(fence, true);
      expect(calls, ['setMediaMode', 'setMediaMode', 'feedPhoto']);
      expect(fence.canSelectMedia, isTrue);
    },
  );

  test(
    'disposed mode owner cannot load a delayed sample or clear new owner',
    () async {
      final old = CockpitMediaFence();
      final fresh = CockpitMediaFence();
      final entered = Completer<void>();
      final reply = Completer<bool>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (calls.length == 1) {
          entered.complete();
          return reply.future;
        }
        return true;
      });
      final pending = mode(old, true);
      try {
        await entered.future;
        old.retire();
        reply.complete(true);
        await pending;
        expect(calls, ['setMediaMode']);
        expect(old.canSelectMedia, isFalse);
        expect(old.beginMode(false), isNull);
        expect(fresh.canSelectLive, isTrue);
        await mode(fresh, true);
        expect(calls, ['setMediaMode', 'setMediaMode', 'feedPhoto']);
      } finally {
        if (!reply.isCompleted) reply.complete(false);
        await pending;
      }
    },
  );

  test(
    'held picker is stale across Live Media ABA and cannot start video',
    () async {
      final fence = CockpitMediaFence();
      final entered = Completer<void>();
      final reply = Completer<Object?>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'pickMedia') {
          if (!entered.isCompleted) {
            entered.complete();
            return reply.future;
          }
          return {'path': '/synthetic/fresh.mp4', 'type': 'video'};
        }
        return true;
      });
      await mode(fence, true);
      final held = pick(fence);
      try {
        await entered.future;
        await mode(fence, false);
        await mode(fence, true);
        await pick(fence);
        expect(calls, [
          'setMediaMode',
          'feedPhoto',
          'pickMedia',
          'setMediaMode',
          'setMediaMode',
          'feedPhoto',
        ]);
        reply.complete({'path': '/synthetic/stale.mp4', 'type': 'video'});
        await held;
        expect(calls.where((e) => e == 'startVideo'), isEmpty);
        await pick(fence);
        expect(calls.sublist(calls.length - 2), ['pickMedia', 'startVideo']);
      } finally {
        if (!reply.isCompleted) reply.complete(null);
        await held;
      }
    },
  );

  test(
    'duplicate picker preserves first receipt and sample invalidates stale result',
    () async {
      final fence = CockpitMediaFence();
      final modeClaim = fence.beginMode(true)!;
      expect(fence.settleMode(modeClaim, acknowledged: true), isTrue);
      final first = fence.beginPicker()!;
      expect(fence.beginPicker(), isNull);
      expect(fence.settlePicker(Object()), isFalse);
      expect(fence.isCurrentSelection(first), isTrue);
      expect(fence.settlePicker(first), isTrue);
      final second = fence.beginPicker()!;
      final sample = fence.beginSelection()!;
      expect(fence.isCurrentSelection(sample), isTrue);
      expect(fence.settlePicker(second), isFalse);
      expect(fence.isCurrentSelection(sample), isTrue);
      final third = fence.beginPicker()!;
      fence.invalidateSelections();
      expect(fence.settlePicker(third), isFalse);
      final fourth = fence.beginPicker()!;
      fence.retire();
      expect(fence.settlePicker(fourth), isFalse);
      expect(fence.beginPicker(), isNull);
    },
  );

  test('foreign or repeated receipts cannot settle the current mode owner', () {
    final fence = CockpitMediaFence();
    final other = CockpitMediaFence();
    final claim = fence.beginMode(true)!;
    final foreign = other.beginMode(true)!;
    expect(fence.settleMode(foreign, acknowledged: true), isFalse);
    expect(fence.modePending, isTrue);
    fence.invalidateSelections();
    expect(fence.settleMode(claim, acknowledged: true), isTrue);
    // A newer configuration invalidated automatic sample continuation.
    expect(fence.isCurrentSelection(claim.selectionRevision), isFalse);
    final leave = fence.beginMode(false)!;
    expect(fence.settleMode(claim, acknowledged: true), isFalse);
    expect(fence.modePending, isTrue);
    expect(fence.settleMode(leave, acknowledged: false), isFalse);
    expect(fence.canSelectMedia, isFalse);
    expect(fence.canSelectLive, isFalse);
    expect(fence.beginMode(false), isNotNull);
  });
  test(
    'typed picker accepts only explicit matching native result and exact path',
    () async {
      final fence = CockpitMediaFence();
      final modeClaim = fence.beginMode(true)!;
      expect(fence.settleMode(modeClaim, acknowledged: true), isTrue);
      final calls = <MethodCall>[];
      final validPaths = <String, String>{
        'camera': '/synthetic/camera photo.jpg',
        'image': '/synthetic/gallery image.jpg ',
        'video': '/synthetic/ clip.mp4',
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'pickMedia') {
          final type = (call.arguments as Map)['type'] as String;
          return {
            'path': validPaths[type],
            'type': type == 'camera' ? 'image' : type,
          };
        }
        return true;
      });
      for (final request in CockpitMediaRequest.values) {
        final path = validPaths[request.name]!;
        final result = CockpitPickedMedia.parse(request, {
          'path': path,
          'type': request.expectedKind.name,
        });
        expect(result, isNotNull);
        final admitted = result!;
        expect(admitted.path, path);
        expect(admitted.kind, request.expectedKind);
        await pick(fence, type: request.name);
        expect(calls[calls.length - 2].method, 'pickMedia');
        expect(calls[calls.length - 2].arguments, {'type': request.name});
        expect(
          calls.last.method,
          request == CockpitMediaRequest.video ? 'startVideo' : 'feedPhoto',
        );
        expect(calls.last.arguments, {'path': path, 'isAsset': false});
      }
      expect(calls.length, 6);
    },
  );

  test(
    'null missing mismatched unknown nonstring and blank picker results never dispatch',
    () async {
      final fence = CockpitMediaFence();
      final modeClaim = fence.beginMode(true)!;
      expect(fence.settleMode(modeClaim, acknowledged: true), isTrue);
      final calls = <String>[];
      Map<String, dynamic>? response;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        expect(call.method, 'pickMedia');
        return response;
      });
      for (final request in CockpitMediaRequest.values) {
        final expected = request.expectedKind.name;
        final wrong = expected == 'video' ? 'image' : 'video';
        final cases = <Map<String, dynamic>?>[
          null,
          {},
          {'path': '/synthetic/p', 'type': null},
          {'path': '/synthetic/p'},
          {'type': expected},
          {'path': null, 'type': expected},
          {'path': 11, 'type': expected},
          {'path': '', 'type': expected},
          {'path': ' \t\n ', 'type': expected},
          {'path': '/synthetic/p', 'type': 1},
          {'path': '/synthetic/p', 'type': 'camera'},
          {'path': '/synthetic/p', 'type': expected.toUpperCase()},
          {'path': '/synthetic/p', 'type': '$expected '},
          {'path': '/synthetic/p', 'type': 'unknown'},
          {'path': '/synthetic/p', 'type': wrong},
        ];
        for (final value in cases) {
          response = value;
          expect(CockpitPickedMedia.parse(request, value), isNull);
          final before = calls.length;
          await pick(fence, type: request.name);
          expect(calls.sublist(before), ['pickMedia']);
        }
      }
      expect(calls.length, 45);
      final before = calls.length;
      for (final unknown in ['', 'Camera', ' image', 'audio']) {
        expect(CockpitMediaRequest.fromNativeCode(unknown), isNull);
        await pick(fence, type: unknown);
      }
      expect(calls.length, before);
    },
  );
}
