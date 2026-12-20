// 一次性可视化探针：把改成「画笔自驱动」的几层背景特效渲染成 PNG，
// 用来肉眼确认代码雨 / 樱花瓣 / 海滩浪缘 / 阳光光斑 / 夜灯光晕 / 细雨都画对了，
// 并且确实跟着呼吸时钟在动（同一批场景渲染两个相位）。
//
// 用法：flutter test tool/render_ambient_probe.dart
// 产物：<系统临时目录>/poko_probe/ambient_0.0.png 与 ambient_0.5.png
//
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/views/habitat/ambient_effects.dart';
import 'package:flutter_pet/views/habitat/atmospheric_lighting_layer.dart';
import 'package:flutter_pet/views/habitat/habitat_scene.dart';
import 'package:flutter_pet/views/furniture/cat_room_items.dart';

const Size kScene = Size(300, 400);
const double kFloorTop = 150;

class _Scene extends StatelessWidget {
  const _Scene({
    required this.habitat,
    required this.isNight,
    required this.animation,
    this.extras = false,
  });

  final String habitat;
  final bool isNight;
  final Animation<double> animation;
  final bool extras;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: kScene.width,
      height: kScene.height,
      child: Stack(
        children: <Widget>[
          Container(color: isNight ? const Color(0xFF0F172A) : const Color(0xFFEDE0CE)),
          ...HabitatBackdropBuilder.buildBackdrop(
            habitat: habitat,
            isNight: isNight,
            screenSize: kScene,
            floorTop: kFloorTop,
            idleAnimation: animation,
            defaultDecorations: const <Widget>[],
          ),
          Positioned(
            top: kFloorTop,
            left: 0,
            right: 0,
            bottom: 0,
            child: HabitatFlooring(
              habitat: habitat,
              isNight: isNight,
              idleAnimation: animation,
            ),
          ),
          AtmosphericLightingLayer(
            isNight: isNight,
            tiltX: 0.0,
            idleAnimation: animation,
          ),
          if (habitat == 'default')
            SunbeamPatch(nestX: 150, nestY: 260, idleAnimation: animation),
          if (extras) ...<Widget>[
            Positioned(
              right: -30,
              top: 200,
              child: SizedBox(
                width: 200,
                height: 200,
                child: CustomPaint(
                  painter: NightLampGlowPainter(animation: animation, isNight: isNight),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(painter: RainStreakPainter(animation)),
            ),
          ],
        ],
      ),
    );
  }
}

void main() {
  testWidgets('render ambient probe', (tester) async {
    // 测试环境的字体比真机宽，HUD 那行文字会溢出十几像素；
    // 这类布局告警与本次要核对的画笔无关，探针里直接忽略。
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previousOnError?.call(details);
    };

    await tester.binding.setSurfaceSize(const Size(1560, 420));

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 10),
    );

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Wrap(
            children: <Widget>[
              _Scene(habitat: 'neon_matrix', isNight: false, animation: controller),
              _Scene(habitat: 'zen_tatami', isNight: false, animation: controller),
              _Scene(habitat: 'summer_beach', isNight: false, animation: controller),
              _Scene(habitat: 'default', isNight: false, animation: controller),
              _Scene(
                habitat: 'default',
                isNight: true,
                animation: controller,
                extras: true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final dir = Directory('${Directory.systemTemp.path}/poko_probe');
    dir.createSync(recursive: true);

    for (final phase in const <double>[0.0, 0.5]) {
      controller.value = phase;
      await tester.pump();
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/ambient_${phase.toStringAsFixed(1)}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    // ignore: avoid_print
    print('PROBE_OUT=${dir.path}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
