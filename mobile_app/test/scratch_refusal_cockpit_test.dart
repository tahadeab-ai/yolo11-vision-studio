import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/model_store.dart';
import 'package:object_detector/features/cockpit/cockpit_screen.dart';
import 'package:object_detector/main.dart';

const _captureKey = ValueKey('retained-scratch-refusal-fixture');
const _configurationKey = ValueKey('vision-configuration');
const _native = MethodChannel('com.taha.yoloncnn/nihui_control');
const _permission = MethodChannel('com.taha.yoloncnn/permission');

const _englishRecovery =
    'Interrupted download storage cannot be admitted safely. Choose an installed model or contact support to recover space without clearing app data.';
const _arabicRecovery =
    'تعذر تجهيز مساحة التنزيلات المتوقفة بأمان. اختر نموذجًا مثبتًا أو تواصل مع الدعم لاستعادة المساحة دون مسح بيانات التطبيق.';

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 10));
    if (finder.evaluate().length == 1) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('The expected retained-scratch fixture state did not appear');
}

void _wholeIn(Rect outer, Rect inner) {
  expect(inner.width, greaterThan(0));
  expect(inner.height, greaterThan(0));
  expect(inner.left, greaterThanOrEqualTo(outer.left - 0.5));
  expect(inner.top, greaterThanOrEqualTo(outer.top - 0.5));
  expect(inner.right, lessThanOrEqualTo(outer.right + 0.5));
  expect(inner.bottom, lessThanOrEqualTo(outer.bottom + 0.5));
}

Future<void> _capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['YOLO_SCRATCH_REFUSAL_FIXTURE_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  expect(boundary.debugNeedsPaint, isFalse);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      expect(image.width, 320);
      expect(image.height, 568);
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
    final cairo = FontLoader('Cairo');
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$name.ttf'));
    }
    await cairo.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final arabic in [false, true]) {
    for (final dark in [false, true]) {
      final language = arabic ? 'ar' : 'en';
      final appearance = dark ? 'dark' : 'light';
      testWidgets(
        '$language compact $appearance retained scratch refuses explicit download',
        (tester) async {
          final dir = Directory.systemTemp.createTempSync(
            'yolo-retained-refusal-fixture-',
          );
          addTearDown(() => dir.deleteSync(recursive: true));
          // The real default Detection task, an empty assets directory, and
          // four synthetic unknown stages. No catalog or model bytes written.
          expect(ModelStore.maxRetainedScratchEntries, 4);
          final task = Directory('${dir.path}/0')..createSync();
          final assets = Directory('${task.path}/assets')..createSync();
          final stages = <Directory>[];
          for (var i = 0; i < 4; i++) {
            final stage = Directory('${task.path}/.download-retained-$i')
              ..createSync();
            File('${stage.path}/sentinel.txt').writeAsStringSync('retained-$i');
            stages.add(stage);
          }

          final storageCalls = <String>[];
          final nativeCalls = <String>[];
          final permissionCalls = <String>[];
          var httpClients = 0;
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
            storageCalls.add(call.method);
            if (call.method != 'directory') {
              throw StateError('Unexpected storage dispatch');
            }
            return dir.path;
          });
          messenger.setMockMethodCallHandler(_native, (call) async {
            nativeCalls.add(call.method);
            throw StateError('Unexpected native dispatch');
          });
          messenger.setMockMethodCallHandler(_permission, (call) async {
            permissionCalls.add(call.method);
            throw StateError('Unexpected permission dispatch');
          });
          addTearDown(() {
            messenger.setMockMethodCallHandler(ModelStore.channel, null);
            messenger.setMockMethodCallHandler(_native, null);
            messenger.setMockMethodCallHandler(_permission, null);
          });

          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          final dispatcher = tester.binding.platformDispatcher;
          dispatcher.localeTestValue = arabic
              ? const Locale('ar', 'SA')
              : const Locale('en', 'US');
          dispatcher.textScaleFactorTestValue = 2;
          dispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            dispatcher.clearLocaleTestValue();
            dispatcher.clearTextScaleFactorTestValue();
            dispatcher.clearPlatformBrightnessTestValue();
          });

          final download = find.text(
            arabic ? 'تنزيل النموذج' : 'Download model',
          );
          final recovery = find.text(
            arabic ? _arabicRecovery : _englishRecovery,
          );
          final retry = find.text(arabic ? 'إعادة المحاولة' : 'Retry');
          final config = find.byKey(_configurationKey);
          const screen = Rect.fromLTWH(0, 0, 320, 568);

          // A zone-local fail-closed HTTP constructor, in addition to the
          // Flutter test binding's default network interception.
          await HttpOverrides.runZoned(
            () async {
              final deniedHttp = HttpOverrides.current;
              expect(deniedHttp, isNotNull);
              await tester.runAsync(() async {
                expect(identical(HttpOverrides.current, deniedHttp), isTrue);
                await tester.pumpWidget(
                  const RepaintBoundary(
                    key: _captureKey,
                    child: YoloNcnnCockpitApp(),
                  ),
                );
                await _waitFor(tester, download);
              });
              await tester.pumpAndSettle();
              expect(storageCalls, ['directory']);
              expect(recovery, findsNothing);
              expect(nativeCalls, isEmpty);
              expect(permissionCalls, isEmpty);
              expect(httpClients, 0);
              expect(find.byType(AndroidView), findsNothing);
              expect(
                Directionality.of(tester.element(config)),
                arabic ? TextDirection.rtl : TextDirection.ltr,
              );
              expect(
                Theme.of(tester.element(config)).brightness,
                dark ? Brightness.dark : Brightness.light,
              );
              expect(
                MediaQuery.textScalerOf(tester.element(config)).scale(10),
                20,
              );
              expect(tester.getSize(config).height, greaterThanOrEqualTo(48));
              _wholeIn(screen, tester.getRect(config));
              expect(config.hitTestable(), findsOneWidget);

              await tester.ensureVisible(download);
              await tester.pumpAndSettle();
              expect(download.hitTestable(), findsOneWidget);
              // One explicit user tap goes through the production Cockpit
              // and real ModelStore, not an injected exception or fake store.
              await tester.runAsync(() async {
                expect(identical(HttpOverrides.current, deniedHttp), isTrue);
                await tester.tap(download);
                await _waitFor(tester, recovery);
              });
              await tester.pumpAndSettle();
            },
            createHttpClient: (_) {
              httpClients++;
              throw StateError('Unexpected HTTP client');
            },
          );

          expect(recovery, findsOneWidget);
          expect(
            find.text(arabic ? _englishRecovery : _arabicRecovery),
            findsNothing,
          );
          expect(
            find.text(arabic ? 'تعذر تجهيز النموذج' : 'Model unavailable'),
            findsOneWidget,
          );
          expect(download, findsNothing);
          expect(retry, findsOneWidget);
          expect(storageCalls, ['directory', 'directory']);
          expect(nativeCalls, isEmpty);
          expect(permissionCalls, isEmpty);
          expect(httpClients, 0);
          expect(find.byType(AndroidView), findsNothing);
          expect(find.byType(LinearProgressIndicator), findsNothing);
          expect(tester.takeException(), isNull);

          final message = tester.widget<Text>(recovery);
          expect(message.maxLines, isNull);
          expect(message.overflow, isNot(TextOverflow.ellipsis));
          final paragraph = tester.renderObject<RenderParagraph>(recovery);
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(
            Directionality.of(tester.element(recovery)),
            arabic ? TextDirection.rtl : TextDirection.ltr,
          );
          final viewport = find.ancestor(
            of: recovery,
            matching: find.byType(SingleChildScrollView),
          );
          expect(viewport, findsOneWidget);
          final scrollable = find.descendant(
            of: viewport,
            matching: find.byType(Scrollable),
          );
          expect(scrollable, findsOneWidget);
          final position = tester.state<ScrollableState>(scrollable).position;
          final clip = tester.getRect(viewport);
          _wholeIn(screen, clip);
          // A long message can span the scroll viewport at 200% text.
          // Prove both ends are reachable, not merely found in the tree.
          await Scrollable.ensureVisible(
            tester.element(recovery),
            alignment: 0,
          );
          await tester.pumpAndSettle();
          final start = tester.getRect(recovery);
          expect(start.top, inInclusiveRange(clip.top - 0.5, clip.bottom));
          expect(start.bottom, greaterThan(clip.top));
          await Scrollable.ensureVisible(
            tester.element(recovery),
            alignment: 1,
          );
          await tester.pumpAndSettle();
          final end = tester.getRect(recovery);
          expect(end.bottom, inInclusiveRange(clip.top, clip.bottom + 0.5));
          expect(
            position.pixels,
            inInclusiveRange(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
          );

          await tester.ensureVisible(retry);
          await tester.pumpAndSettle();
          final button = find.ancestor(
            of: retry,
            matching: find.byWidgetPredicate(
              (widget) => widget is FilledButton,
            ),
          );
          expect(button, findsOneWidget);
          expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
          _wholeIn(clip, tester.getRect(button));
          _wholeIn(tester.getRect(button), tester.getRect(retry));
          expect(retry.hitTestable(), findsOneWidget);
          expect(config.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);

          // No stage acquisition, removal, replacement, or model creation.
          expect(assets.listSync(followLinks: false), isEmpty);
          expect(task.listSync(followLinks: false).map((e) => e.path).toSet(), {
            assets.path,
            ...stages.map((e) => e.path),
          });
          expect(dir.listSync(followLinks: false).map((e) => e.path).toList(), [
            task.path,
          ]);
          for (var i = 0; i < stages.length; i++) {
            final sentinel = File('${stages[i].path}/sentinel.txt');
            expect(
              stages[i]
                  .listSync(followLinks: false)
                  .map((e) => e.path)
                  .toList(),
              [sentinel.path],
            );
            expect(sentinel.readAsStringSync(), 'retained-$i');
          }
          await _capture(
            tester,
            '$language-compact-$appearance-retained-refusal',
          );
        },
      );
    }
  }

  testWidgets(
    'same retained scratch failure follows language and clears on task change',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync(
        'yolo-retained-refusal-language-fixture-',
      );
      addTearDown(() => dir.deleteSync(recursive: true));
      final task = Directory('${dir.path}/0')..createSync();
      final assets = Directory('${task.path}/assets')..createSync();
      final stages = <Directory>[];
      expect(ModelStore.maxRetainedScratchEntries, 4);
      for (var i = 0; i < 4; i++) {
        final stage = Directory('${task.path}/.download-retained-$i')
          ..createSync();
        File('${stage.path}/sentinel.txt').writeAsStringSync('retained-$i');
        stages.add(stage);
      }

      final storageCalls = <String>[];
      final nativeCalls = <String>[];
      final permissionCalls = <String>[];
      var httpClients = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(ModelStore.channel, (call) async {
        storageCalls.add(call.method);
        if (call.method != 'directory') {
          throw StateError('Unexpected storage dispatch');
        }
        return dir.path;
      });
      messenger.setMockMethodCallHandler(_native, (call) async {
        nativeCalls.add(call.method);
        throw StateError('Unexpected native dispatch');
      });
      messenger.setMockMethodCallHandler(_permission, (call) async {
        permissionCalls.add(call.method);
        throw StateError('Unexpected permission dispatch');
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(ModelStore.channel, null);
        messenger.setMockMethodCallHandler(_native, null);
        messenger.setMockMethodCallHandler(_permission, null);
      });

      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localeTestValue = const Locale('en', 'US');
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        dispatcher.clearLocaleTestValue();
      });

      final download = find.text('Download model');
      final enRecovery = find.text(_englishRecovery);
      final arRecovery = find.text(_arabicRecovery);
      final config = find.byKey(_configurationKey);
      final cockpit = find.byType(CockpitScreen);
      await HttpOverrides.runZoned(
        () async {
          final deniedHttp = HttpOverrides.current;
          expect(deniedHttp, isNotNull);
          await tester.runAsync(() async {
            expect(identical(HttpOverrides.current, deniedHttp), isTrue);
            await tester.pumpWidget(const YoloNcnnCockpitApp());
            await _waitFor(tester, download);
          });
          await tester.pumpAndSettle();
          expect(storageCalls, ['directory']);
          final owner = tester.state(cockpit);
          await tester.ensureVisible(download);
          await tester.pumpAndSettle();
          expect(download.hitTestable(), findsOneWidget);
          await tester.runAsync(() async {
            expect(identical(HttpOverrides.current, deniedHttp), isTrue);
            await tester.tap(download);
            await _waitFor(tester, enRecovery);
          });
          await tester.pumpAndSettle();
          expect(enRecovery, findsOneWidget);
          expect(arRecovery, findsNothing);
          expect(find.text('Model unavailable'), findsOneWidget);
          expect(find.text('Retry'), findsOneWidget);
          expect(storageCalls, ['directory', 'directory']);

          // The same live error must re-render in the selected language,
          // without retrying storage or resetting the Cockpit state.
          await tester.tap(find.byTooltip('العربية'));
          await tester.pumpAndSettle();
          expect(identical(tester.state(cockpit), owner), isTrue);
          expect(arRecovery, findsOneWidget);
          expect(enRecovery, findsNothing);
          expect(find.text('تعذر تجهيز النموذج'), findsOneWidget);
          expect(find.text('إعادة المحاولة'), findsOneWidget);
          expect(find.text('Retry'), findsNothing);
          expect(
            Directionality.of(tester.element(arRecovery)),
            TextDirection.rtl,
          );
          expect(storageCalls, ['directory', 'directory']);

          await tester.tap(find.byTooltip('English'));
          await tester.pumpAndSettle();
          expect(identical(tester.state(cockpit), owner), isTrue);
          expect(enRecovery, findsOneWidget);
          expect(arRecovery, findsNothing);
          expect(find.text('Model unavailable'), findsOneWidget);
          expect(find.text('Retry'), findsOneWidget);
          expect(find.text('إعادة المحاولة'), findsNothing);
          expect(
            Directionality.of(tester.element(enRecovery)),
            TextDirection.ltr,
          );
          expect(storageCalls, ['directory', 'directory']);
          expect(nativeCalls, isEmpty);
          expect(permissionCalls, isEmpty);
          expect(httpClients, 0);

          // Selecting another task explicitly clears the old failure, but
          // only checks that task's empty cache; no automatic download.
          expect(config.hitTestable(), findsOneWidget);
          await tester.tap(config);
          await tester.pumpAndSettle();
          final obb = find.byKey(const ValueKey('vision-option-NihuiTask.obb'));
          await tester.scrollUntilVisible(
            obb,
            60,
            scrollable: find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ),
          );
          expect(obb.hitTestable(), findsOneWidget);
          await tester.runAsync(() async {
            expect(identical(HttpOverrides.current, deniedHttp), isTrue);
            await tester.tap(obb);
            await _waitFor(tester, download);
          });
          await tester.pumpAndSettle();
          expect(identical(tester.state(cockpit), owner), isTrue);
          expect(find.text('OBB · n-320 · CPU'), findsOneWidget);
          expect(find.text('Model files required'), findsOneWidget);
          expect(download, findsOneWidget);
          expect(enRecovery, findsNothing);
          expect(arRecovery, findsNothing);
          expect(find.text('Retry'), findsNothing);
          expect(storageCalls, ['directory', 'directory', 'directory']);
        },
        createHttpClient: (_) {
          httpClients++;
          throw StateError('Unexpected HTTP client');
        },
      );

      expect(nativeCalls, isEmpty);
      expect(permissionCalls, isEmpty);
      expect(httpClients, 0);
      expect(find.byType(AndroidView), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
      expect(assets.listSync(followLinks: false), isEmpty);
      expect(task.listSync(followLinks: false).map((e) => e.path).toSet(), {
        assets.path,
        ...stages.map((e) => e.path),
      });
      for (var i = 0; i < stages.length; i++) {
        final sentinel = File('${stages[i].path}/sentinel.txt');
        expect(
          stages[i].listSync(followLinks: false).map((e) => e.path).toList(),
          [sentinel.path],
        );
        expect(sentinel.readAsStringSync(), 'retained-$i');
      }
      final obbTask = Directory('${dir.path}/4');
      final obbAssets = Directory('${obbTask.path}/assets');
      expect(obbAssets.listSync(followLinks: false), isEmpty);
      expect(obbTask.listSync(followLinks: false).map((e) => e.path).toList(), [
        obbAssets.path,
      ]);
      expect(dir.listSync(followLinks: false).map((e) => e.path).toSet(), {
        task.path,
        obbTask.path,
      });
    },
  );
}
