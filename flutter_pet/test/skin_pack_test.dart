import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/services/skin_pack_service.dart';

void main() {
  test('SkinPackManifest supports sequence frames, paper-doll parts, and anchors', () async {
    final tmp = await Directory.systemTemp.createTemp('poko_skin_test_');
    try {
      // 1. 多帧序列皮肤包
      final seqDir = Directory('${tmp.path}/seq_fox')..createSync(recursive: true);
      File('${seqDir.path}/idle_0.png').writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);
      File('${seqDir.path}/idle_1.png').writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);
      File('${seqDir.path}/manifest.json').writeAsStringSync('{"name":"序列狐","fps":10}');

      final seqPack = await SkinPackManifest.loadFromDirectory('custom:seq_fox', seqDir);
      expect(seqPack, isNotNull);
      expect(seqPack!.mode, equals('sequence'));
      expect(seqPack.resolveFramePath('IDLE', 0.0), endsWith('idle_0.png'));
      expect(seqPack.resolveFramePath('IDLE', 0.1), endsWith('idle_1.png'));

      // 2. 分层 Paper-Doll 皮肤包 + 锚点
      final partsDir = Directory('${tmp.path}/doll_fox/parts')..createSync(recursive: true);
      for (final name in ['body.png', 'head.png', 'tail.png', 'eyes_open.png']) {
        File('${partsDir.path}/$name').writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);
      }
      File('${tmp.path}/doll_fox/manifest.json').writeAsStringSync(
        '{"name":"分层狐","anchors":{"head":[4,-12],"neck":[0,8]}}',
      );

      final dollPack = await SkinPackManifest.loadFromDirectory(
        'custom:doll_fox',
        Directory('${tmp.path}/doll_fox'),
      );
      expect(dollPack, isNotNull);
      expect(dollPack!.mode, equals('parts'));
      expect(dollPack.anchors.head, equals(const Offset(4, -12)));
      expect(dollPack.anchors.neck, equals(const Offset(0, 8)));

      SkinPackService.register(dollPack);
      expect(SkinPackService.getPack('custom:doll_fox')?.name, equals('分层狐'));
      SkinPackService.clearCache();

      final builtin = SkinPackService.getPack('custom:golden_kitten');
      expect(builtin, isNotNull);
      expect(builtin!.isAsset, isTrue);
      expect(builtin.mode, equals('sequence'));
      expect(builtin.resolveFramePath('IDLE', 0.0), equals('assets/custom_skins/golden_kitten/idle_0.png'));
      expect(builtin.resolveFramePath('SLEEP', 0.0), equals('assets/custom_skins/golden_kitten/sleep_0.png'));
      expect(builtin.resolveFramePath('PLAY_YARN', 0.0), equals('assets/custom_skins/golden_kitten/happy_0.png'));
    } finally {
      await tmp.delete(recursive: true);
    }
  });
}
