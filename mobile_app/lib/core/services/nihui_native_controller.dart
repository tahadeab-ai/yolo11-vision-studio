import 'package:flutter/services.dart';

enum NihuiTask {
  coco(0, 'Detection', 'كشف الكائنات'),
  seg(1, 'Segmentation', 'التقطيع المقطعي'),
  pose(2, 'Pose', 'تقدير الوضعية'),
  cls(3, 'Classification', 'تصنيف الصور'),
  obb(4, 'OBB', 'الصناديق المائلة');

  final int id;
  final String labelEn;
  final String labelAr;
  const NihuiTask(this.id, this.labelEn, this.labelAr);
}

enum NihuiModel {
  n320(0, 'n-320'),
  n480(3, 'n-480'),
  n640(6, 'n-640');

  final int id;
  final String label;
  const NihuiModel(this.id, this.label);
}

enum NihuiBackend {
  cpu(0, 'CPU', 'معالج CPU'),
  gpu(1, 'GPU', 'معالج GPU');

  final int id;
  final String labelEn;
  final String labelAr;
  const NihuiBackend(this.id, this.labelEn, this.labelAr);
}

class NihuiNativeController {
  static bool _pickingMedia = false;

  static const MethodChannel _channel = MethodChannel(
    'com.taha.yoloncnn/nihui_control',
  );

  static Future<bool> reloadModel({
    required int taskId,
    required int modelId,
    required int cpuGpu,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('reloadModel', {
        'taskid': taskId,
        'modelid': modelId,
        'cpugpu': cpuGpu,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<int> switchCamera() async {
    try {
      final res = await _channel.invokeMethod<int>('switchCamera');
      return res ?? 1;
    } catch (e) {
      return 1;
    }
  }

  static Future<bool> setPaused(bool paused) async {
    try {
      final res = await _channel.invokeMethod<bool>('setPaused', {
        'paused': paused,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> setMediaMode(bool enabled) async {
    try {
      final res = await _channel.invokeMethod<bool>('setMediaMode', {
        'enabled': enabled,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> feedPhoto({
    required String path,
    required bool isAsset,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('feedPhoto', {
        'path': path,
        'isAsset': isAsset,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> startVideo({
    required String path,
    required bool isAsset,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('startVideo', {
        'path': path,
        'isAsset': isAsset,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> pickMedia(String type) async {
    // Android owns one pending picker result. Keep this isolate's first
    // caller in flight until its platform response actually settles.
    if (_pickingMedia) return null;
    _pickingMedia = true;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('pickMedia', {
        'type': type,
      });
      return res;
    } catch (e) {
      return null;
    } finally {
      _pickingMedia = false;
    }
  }
}
