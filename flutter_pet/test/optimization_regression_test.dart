import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_pet/models/pet_model.dart';
import 'package:flutter_pet/renderers/pet_painter.dart';
import 'package:flutter_pet/services/minimax_service.dart';
import 'package:flutter_pet/services/sensor_service.dart';
import 'package:flutter_pet/services/sound_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SensorService 去抖与首帧保护', () {
    setUp(() {
      SensorService.stopListening();
      SensorService.onTilt = null;
      SensorService.onShake = null;
    });

    tearDown(() {
      SensorService.stopListening();
      SensorService.onTilt = null;
      SensorService.onShake = null;
    });

    test('手机平放静止时不得高频重复触发 onTilt，首帧重力基线不得误判摇晃', () {
      int tiltCalls = 0;
      int shakeCalls = 0;
      SensorService.onTilt = (_) => tiltCalls++;
      SensorService.onShake = () => shakeCalls++;

      // 模拟平放静止 30 帧（z=9.8 重力加速度）
      for (int i = 0; i < 30; i++) {
        SensorService.handleSample(0.0, 0.0, 9.8, nowMs: 1000 + i * 20);
      }

      expect(tiltCalls, 0, reason: '静止时倾角始终为 0，不得触发 UI 重建回调');
      expect(shakeCalls, 0, reason: '首帧建立基线，不得把初始重力误判为剧烈摇晃');

      // 明显右倾 -> 应当回调
      SensorService.handleSample(8.0, 0.0, 5.0, nowMs: 2000);
      expect(tiltCalls, 1);

      // 剧烈摇晃 -> 应当触发 onShake
      SensorService.handleSample(-9.0, 8.0, -5.0, nowMs: 2100);
      expect(shakeCalls, 1);
    });
  });

  group('SoundService 静音开关完整收口', () {
    setUp(() {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers.global'),
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'),
        (_) async => null,
      );
    });

    tearDown(() async {
      SoundService.dispose();
      SoundService.soundEnabled = true;
      await Future<void>.delayed(Duration.zero);
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers.global'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'),
        null,
      );
    });

    test('关闭总音效开关时同步停止环境白噪音状态', () async {
      SoundService.soundEnabled = true;
      await SoundService.setAmbientMode('rain');
      expect(SoundService.ambientMode, 'rain');

      SoundService.soundEnabled = false;
      expect(SoundService.ambientMode, 'none');
    });
  });

  group('MinimaxService 音色变更缓存失效', () {
    test('修改 pitch / speed / voiceId 时清空旧语音内存缓存', () async {
      SharedPreferences.setMockInitialValues({});
      final svc = MinimaxService.forTesting();
      await svc.init();
      svc.seedVoiceCacheForTesting('你好主人', Uint8List.fromList([1, 2, 3]));
      expect(svc.voiceCacheCount, 1);

      await svc.updateConfig(pitch: svc.pitch + 1);
      expect(svc.voiceCacheCount, 0);

      svc.seedVoiceCacheForTesting('再见主人', Uint8List.fromList([4, 5, 6]));
      await svc.updateConfig(speed: svc.speed + 0.1);
      expect(svc.voiceCacheCount, 0);
    });
  });

  group('PetPainter.shouldRepaint 精准判定', () {
    test('输入和模型快照完全一致时返回 false，状态或装扮变更时返回 true', () {
      final model = PetModel();
      final p1 = PetPainter(model: model, animTime: 1.0, state: 'IDLE');
      final p2 = PetPainter(model: model, animTime: 1.0, state: 'IDLE');
      expect(p2.shouldRepaint(p1), isFalse);

      final p3 = PetPainter(model: model, animTime: 1.016, state: 'IDLE');
      expect(p3.shouldRepaint(p1), isTrue);

      model.skinId = 'cat_orange';
      final p4 = PetPainter(model: model, animTime: 1.0, state: 'IDLE');
      expect(p4.shouldRepaint(p1), isTrue);
    });
  });
}
