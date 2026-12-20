// 一次性可视化探针：把「追尾转圈」按时间轴逐帧渲染成一张 PNG 拼图，
// 用来肉眼核对「预备 → 加速 → 匀速 → 减速 → 收势」以及转身过程是否连续。
//
// 用法：flutter test tool/render_spin_probe.dart
// 产物：<系统临时目录>/poko_probe/spin.png
//
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/models/pet_model.dart';
import 'package:flutter_pet/renderers/pet_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double kCellW = 160;
const double kCellH = 190;

/// 顶部进度条：替代文字标签（测试环境里字体可能不可用）
class _TimeBar extends CustomPainter {
  const _TimeBar(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x33000000));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * fraction, size.height),
      Paint()..color = const Color(0xFF2563EB),
    );
  }

  @override
  bool shouldRepaint(covariant _TimeBar oldDelegate) =>
      oldDelegate.fraction != fraction;
}

Widget _cell(PetModel model, double t) {
  return SizedBox(
    width: kCellW,
    height: kCellH,
    child: Stack(
      children: <Widget>[
        Container(color: const Color(0xFFEDE0CE)),
        Positioned(
          left: 0,
          top: 100,
          child: Container(width: kCellW, height: kCellH - 100, color: const Color(0xFFD9C3A3)),
        ),
        Positioned(
          left: 0,
          top: 8,
          width: kCellW,
          height: kCellH - 8,
          child: FittedBox(
            fit: BoxFit.contain,
            child: CustomPaint(
              size: const Size(200, 200),
              painter: PetPainter(
                model: model,
                animTime: 1.0,
                state: 'HAPPY_SPIN',
                stateElapsed: t,
              ),
            ),
          ),
        ),
        Positioned(
          left: 4,
          top: 4,
          child: CustomPaint(size: const Size(60, 6), painter: _TimeBar(t / 5.2)),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('render spin probe', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.binding.setSurfaceSize(const Size(980, 980));

    final model = PetModel()..skinId = 'cat_orange';

    // 预备 / 加速 / 一整圈匀速 / 减速 / 收势
    const times = <double>[
      0.0, 0.3, 0.55, 0.75, 0.95, 1.15,
      1.35, 1.45, 1.55, 1.65, 1.75, 1.85,
      1.95, 2.05, 2.15, 2.25, 2.35, 2.45,
      2.55, 2.65, 3.9, 4.2, 4.5, 4.65,
      4.8, 4.9, 5.0, 5.1, 5.2, 5.2,
    ];

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Wrap(children: times.map((t) => _cell(model, t)).toList()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    final dir = Directory('${Directory.systemTemp.path}/poko_probe');
    dir.createSync(recursive: true);
    final out = File('${dir.path}/spin.png');

    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      out.writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('PROBE_OUT=${out.path}');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
