// 临时界面审查截图（跑完即删，不进全量测试）
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pet/models/memo_model.dart';
import 'package:flutter_pet/models/pet_model.dart';
import 'package:flutter_pet/services/minimax_service.dart';
import 'package:flutter_pet/views/pet_screen.dart';

Future<void> _loadFont() async {
  try {
    final bytes = File(r'C:\Windows\Fonts\simhei.ttf').readAsBytesSync();
    final loader = FontLoader('ReviewSans')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  } catch (_) {}
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name, Directory dir) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
    // ignore: avoid_print
    print('SHOT=${dir.path}/$name.png');
  });
}

void main() {
  final dir = Directory('${Directory.systemTemp.path}/poko_review');
  dir.createSync(recursive: true);
  setUpAll(() async {
    MinimaxService.networkEnabled = false;
    await _loadFont();
  });

  void setPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
    });
  }

  Future<void> boot(WidgetTester tester, GlobalKey key) async {
    final model = PetModel();
    await model.isReady;
    model.hasSeenGestureGuide = true;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'ReviewSans'),
      home: RepaintBoundary(key: key, child: PetScreen(petModel: model, memoModel: MemoModel())),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('review shots', (tester) async {
    setPhone(tester);
    final key = GlobalKey();
    await boot(tester, key);
    await _capture(tester, key, '01_home', dir);

    await tester.tap(find.text('装扮小窝'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await _capture(tester, key, '02_wardrobe', dir);

    await tester.tap(find.text('专属绝活'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await _capture(tester, key, '03_action', dir);

    final entry = find.byKey(const ValueKey('minigame_entry'));
    if (entry.evaluate().isNotEmpty) {
      await tester.tap(entry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await _capture(tester, key, '04_minigame', dir);
    } else {
      // ignore: avoid_print
      print('NO_MINIGAME_ENTRY');
    }
  });
}
