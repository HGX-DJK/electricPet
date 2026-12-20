// 一次性可视化探针：把新加的三个面板（专注计时 / 陪伴统计 / 照顾提醒）
// 和背包抽屉里的「陪伴与成长」入口渲染成 PNG，肉眼核对布局有没有溢出或挤压。
//
// 用法：flutter test tool/render_companion_probe.dart
// 产物：<系统临时目录>/poko_probe/companion.png
//
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/models/pet_model.dart';
import 'package:flutter_pet/models/stats_model.dart';
import 'package:flutter_pet/services/focus_timer.dart';
import 'package:flutter_pet/services/memory_share_card.dart';
import 'package:flutter_pet/views/backpack_drawer.dart';
import 'package:flutter_pet/views/dialogs/focus_timer_sheet.dart';
import 'package:flutter_pet/views/dialogs/reminder_sheet.dart';
import 'package:flutter_pet/views/dialogs/stats_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Size kScene = Size(390, 844);

Widget _scene(Widget child) => SizedBox(
      width: kScene.width,
      height: kScene.height,
      child: Material(color: Colors.black.withValues(alpha: 0.35), child: child),
    );

void main() {
  testWidgets('render companion probe', (tester) async {
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previousOnError?.call(details);
    };

    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.binding.setSurfaceSize(const Size(1560, 844));

    final stats = StatsModel();
    await stats.load();
    stats.recordFeed();
    stats.recordFeed();
    stats.recordPet();
    stats.recordPlay();
    stats.recordFocus(25);
    stats.recordCompanionSeconds(3600);

    final timer = FocusTimer()..start(25);
    final pet = PetModel();

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Wrap(
            children: <Widget>[
              _scene(FocusTimerSheet(timer: timer, isNight: false)),
              _scene(StatsSheet(stats: stats, isNight: false)),
              _scene(const ReminderSheet(isNight: false)),
              _scene(
                PokoBackpackDrawer(
                  model: pet,
                  isNight: false,
                  memoCount: 2,
                  onFeedTap: () {},
                  onLaserTap: () {},
                  onTeaseTap: () {},
                  onMemoTap: () {},
                  onBathTap: () {},
                  onSleepTap: () {},
                  onToggleFloating: () {},
                  onFocusTap: () {},
                  onStatsTap: () {},
                  onReminderTap: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final dir = Directory('${Directory.systemTemp.path}/poko_probe');
    dir.createSync(recursive: true);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${dir.path}/companion.png').writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });

    // 纪念照分享图：直接调渲染函数，肉眼核对排版
    await tester.runAsync(() async {
      final entry = MemoryEntry(
        id: 'probe',
        title: '第一次喂食',
        note: '波可第一次吃到小鱼干，开心得原地转了三圈，尾巴翘得老高。',
        emoji: '🐟',
        badge: '里程碑',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        skinId: 'default',
      );
      final bytes = await renderMemoryShareCard(entry: entry, model: pet, scale: 2.0);
      File('${dir.path}/share_card.png').writeAsBytesSync(bytes);
    });
    // ignore: avoid_print
    print('PROBE_OUT=${dir.path}');

    timer.dispose();
    stats.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
