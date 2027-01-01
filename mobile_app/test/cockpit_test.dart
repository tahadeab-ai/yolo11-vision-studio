import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/model_store.dart';
import 'package:object_detector/main.dart';

const _captureKey = ValueKey('vision-cockpit-fixture-capture');
const _fixtureApp = RepaintBoundary(
  key: _captureKey,
  child: YoloNcnnCockpitApp(),
);

Future<void> _capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['YOLO_UI_FIXTURE_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  expect(boundary.debugNeedsPaint, isFalse);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(data, isNotNull);
      final bytes = data!.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      expect(bytes.length, inInclusiveRange(256, 2 * 1024 * 1024));
      final file = File('$directory/$name.png');
      await file.create(exclusive: true);
      await file.writeAsBytes(bytes, flush: true);
    } finally {
      image.dispose();
    }
  });
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Flutter's test default Ahem font is not a valid visual approximation.
    final cairo = FontLoader('Cairo');
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$name.ttf'));
    }
    await cairo.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  testWidgets('empty cache asks before downloading or opening camera', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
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
      await tester.pumpWidget(_fixtureApp);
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
    await tester.pumpAndSettle();
    await _capture(tester, 'en-normal-model');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AGPL-3.0'), findsOneWidget);
  });

  testWidgets(
    'configuration sheet changes only one requested task without downloading',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return dir.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      tester.binding.platformDispatcher.localeTestValue = const Locale(
        'en',
        'US',
      );
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      await tester.runAsync(() async {
        await tester.pumpWidget(_fixtureApp);
        for (
          var i = 0;
          i < 100 && find.text('Download model').evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      final config = find.byKey(const ValueKey('vision-configuration'));
      expect(tester.getSize(config).height, greaterThanOrEqualTo(48));
      await tester.tap(config);
      await tester.pumpAndSettle();
      expect(find.text('Task'), findsOneWidget);
      await _capture(tester, 'en-normal-sheet');
      final obb = find.byKey(const ValueKey('vision-option-NihuiTask.obb'));
      await tester.scrollUntilVisible(
        obb,
        60,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(obb);
      await tester.runAsync(() async {
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 15));
          if (calls.length == 2 &&
              find.text('Download model').evaluate().isNotEmpty) {
            break;
          }
        }
      });
      await tester.pumpAndSettle();
      expect(calls, ['directory', 'directory']);
      expect(find.text('OBB · n-320 · CPU'), findsOneWidget);
      expect(find.text('Download model'), findsOneWidget);
      expect(find.byType(AndroidView), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact Arabic large-text layout keeps model and settings accessible',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        calls.add(call.method);
        return dir.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(ModelStore.channel, null),
      );
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.binding.platformDispatcher.localeTestValue = const Locale(
        'en',
        'US',
      );
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.binding.platformDispatcher.clearLocaleTestValue();
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue();
        tester.binding.platformDispatcher.clearPlatformBrightnessTestValue();
      });
      await tester.runAsync(() async {
        await tester.pumpWidget(_fixtureApp);
        for (
          var i = 0;
          i < 100 && find.text('Download model').evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('vision-configuration'))),
        ).brightness,
        Brightness.dark,
      );
      await _capture(tester, 'en-compact-dark-model');
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.light;
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('vision-configuration'))),
        ).brightness,
        Brightness.light,
      );
      await _capture(tester, 'en-compact-light-model');
      await tester.tap(find.byTooltip('العربية'));
      await tester.pumpAndSettle();
      final config = find.byKey(const ValueKey('vision-configuration'));
      expect(Directionality.of(tester.element(config)), TextDirection.rtl);
      expect(find.text('تنزيل النموذج'), findsOneWidget);
      expect(tester.getSize(config).height, greaterThanOrEqualTo(48));
      await _capture(tester, 'ar-compact-light-model');
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(config)).brightness, Brightness.dark);
      await _capture(tester, 'ar-compact-dark-model');
      await tester.ensureVisible(find.text('تنزيل النموذج'));
      await tester.pumpAndSettle();
      expect(find.text('تنزيل النموذج').hitTestable(), findsOneWidget);
      await _capture(tester, 'ar-compact-dark-action');
      await tester.tap(config);
      await tester.pumpAndSettle();
      final task = find.byKey(const ValueKey('vision-option-NihuiTask.coco'));
      await tester.scrollUntilVisible(
        task,
        60,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(Directionality.of(tester.element(task)), TextDirection.rtl);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'ar-compact-dark-sheet');
      Navigator.of(tester.element(task)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('الإعدادات'));
      await tester.pumpAndSettle();
      final about = find.text('حول التطبيق');
      expect(Directionality.of(tester.element(about)), TextDirection.rtl);
      expect(find.textContaining('AGPL-3.0'), findsOneWidget);
      expect(calls, ['directory']);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'ar-compact-dark-settings');
    },
  );
}
