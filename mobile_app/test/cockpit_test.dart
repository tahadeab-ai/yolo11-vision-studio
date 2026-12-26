import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/model_store.dart';
import 'package:object_detector/main.dart';

void main() {
  testWidgets('empty cache asks before downloading or opening camera', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ModelStore.channel,
      (MethodCall call) async {
        calls.add(call.method);
        return dir.path;
      },
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(const YoloNcnnCockpitApp());
      for (
        var i = 0;
        i < 100 && find.text('Download model').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    expect(calls, ['directory']);
    expect(find.text('Download model'), findsOneWidget);
    expect(find.byType(AndroidView), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AGPL-3.0'), findsOneWidget);
  });
}
