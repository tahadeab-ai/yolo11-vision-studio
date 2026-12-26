import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:object_detector/core/services/model_store.dart';
import 'package:object_detector/core/services/nihui_native_controller.dart';

void main() {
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
}
