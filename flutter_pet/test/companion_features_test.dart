import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pet/models/stats_model.dart';
import 'package:flutter_pet/services/focus_timer.dart';
import 'package:flutter_pet/services/reminder_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 专注计时 / 陪伴统计 / 照顾提醒 这三块新模块的单元测试。
void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('陪伴统计', () {
    test('记录互动会累加当天数据，并解锁对应成就', () async {
      final stats = StatsModel();
      await stats.load();

      stats.recordFeed();
      expect(stats.today.feeds, 1);
      expect(stats.totalFeeds, 1);

      final unlocked = stats.takeNewUnlocks();
      expect(unlocked.map((a) => a.id), contains('feed_1'));
      // 取走之后不会重复播报
      expect(stats.takeNewUnlocks(), isEmpty);

      stats.dispose();
    });

    test('今天互动过，连续照顾天数从 1 起算', () async {
      final stats = StatsModel();
      await stats.load();
      expect(stats.streak, 0);

      stats.recordPet();
      expect(stats.streak, 1);
      expect(stats.bestStreak, 1);

      stats.dispose();
    });

    test('陪伴时长按秒累加但不会每帧通知界面', () async {
      final stats = StatsModel();
      await stats.load();
      var notified = 0;
      stats.addListener(() => notified++);

      stats.recordCompanionSeconds(1);
      stats.recordCompanionSeconds(1);
      expect(stats.totalCompanionSeconds, 2);
      // 没有新成就解锁时不该通知（否则每秒重建统计页）
      expect(notified, 0);

      stats.dispose();
    });

    test('陪伴时长持续累加时也会定时落盘', () async {
      // 回归：陪伴时长每秒调一次 recordCompanionSeconds，
      // 写盘调度如果写成「取消再重排」，定时器永远等不到触发，
      // App 开着的时候一次盘都不写 —— 这里盯着 SharedPreferences 确认它真的写了。
      final stats = StatsModel();
      await stats.load();
      for (var i = 0; i < 4; i++) {
        stats.recordCompanionSeconds(1);
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
      await Future<void>.delayed(const Duration(seconds: 2));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('poko_stats_v1'), isNotNull);
      stats.dispose();
    });

    test('落盘后重新读档数据还在', () async {
      final stats = StatsModel();
      await stats.load();
      stats.recordFeed();
      stats.recordPlay();
      await stats.flush();
      stats.dispose();

      final reloaded = StatsModel();
      await reloaded.load();
      expect(reloaded.totalFeeds, 1);
      expect(reloaded.totalPlays, 1);
      // 已解锁的成就不会在读档后再弹一次
      expect(reloaded.takeNewUnlocks(), isEmpty);
      reloaded.dispose();
    });
  });

  group('专注计时', () {
    test('开始 / 暂停 / 重置的状态机', () {
      final timer = FocusTimer();
      expect(timer.isIdle, isTrue);
      expect(timer.clockText, '25:00');

      timer.start(15);
      expect(timer.isRunning, isTrue);
      expect(timer.remainingSeconds, 15 * 60);
      expect(timer.clockText, '15:00');
      expect(timer.progress, 0.0);

      timer.pause();
      expect(timer.isRunning, isFalse);
      expect(timer.isIdle, isFalse);

      timer.reset();
      expect(timer.isIdle, isTrue);
      expect(timer.remainingSeconds, 15 * 60);

      timer.dispose();
    });

    test('暂停后继续不会从头再来', () {
      final timer = FocusTimer();
      timer.start(25);
      timer.pause();
      final left = timer.remainingSeconds;
      timer.resume();
      expect(timer.isRunning, isTrue);
      expect(timer.remainingSeconds, lessThanOrEqualTo(left));
      timer.dispose();
    });
  });

  group('照顾提醒', () {
    test('默认三条提醒且默认全关', () {
      final items = ReminderService.defaults();
      expect(items.length, 3);
      expect(items.every((i) => !i.enabled), isTrue);
      expect(items.first.timeText, '08:00');
    });
  });
}
