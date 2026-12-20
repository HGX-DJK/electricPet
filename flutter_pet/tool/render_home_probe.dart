// 一次性可视化探针：把主界面按手机尺寸渲染成 PNG，用来肉眼评估整体样式与信息密度。
// 用法：flutter test tool/render_home_probe.dart
// 产物：<系统临时目录>/poko_probe/home.png
//
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/main.dart';
import 'package:flutter_pet/services/minimax_service.dart';

void main() {
  testWidgets('render home probe', (tester) async {
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previousOnError?.call(details);
    };
    MinimaxService.networkEnabled = false;

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: const DesktopElectricPetApp()),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 1200));

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final dir = Directory('${Directory.systemTemp.path}/poko_probe');
    dir.createSync(recursive: true);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${dir.path}/home.png').writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });

    // 打开背包抽屉再截一张：核对减负后开关与新入口的位置
    await tester.tap(find.text('奇妙背包'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${dir.path}/home_drawer.png').writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('PROBE_OUT=${dir.path}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
