import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一天的陪伴记录。
///
/// 只存计数，不存明细 —— 统计页要的是「这周喂了几顿、陪了多久」，
/// 不是把每次点击都记成一条日志。
class DailyStat {
  int feeds = 0;
  int pets = 0;
  int plays = 0;
  int focusMinutes = 0;
  int companionSeconds = 0;

  /// 今天有没有真的互动过（连续照顾天数只看这个）
  bool get hasInteraction => feeds + pets + plays + focusMinutes > 0;

  int get interactions => feeds + pets + plays;

  Map<String, int> toMap() => <String, int>{
        'f': feeds,
        'p': pets,
        'a': plays,
        'm': focusMinutes,
        's': companionSeconds,
      };

  static DailyStat fromMap(Map<String, dynamic> m) {
    int read(String k) => (m[k] as num?)?.toInt() ?? 0;
    return DailyStat()
      ..feeds = read('f')
      ..pets = read('p')
      ..plays = read('a')
      ..focusMinutes = read('m')
      ..companionSeconds = read('s');
  }
}

/// 一项成就：达成条件就是一个「当前值 >= 目标值」。
class Achievement {
  const Achievement({
    required this.id,
    required this.emoji,
    required this.title,
    required this.desc,
    required this.target,
    required this.value,
  });

  final String id;
  final String emoji;
  final String title;
  final String desc;
  final int target;

  /// 当前进度（由统计模型算出）
  final int Function(StatsModel stats) value;

  int progressOf(StatsModel stats) => value(stats).clamp(0, target);
  bool isReached(StatsModel stats) => value(stats) >= target;
}

/// 陪伴统计与成就。
///
/// 以前 App 只有等级、经验、亲密这几个数字，看不出「这周到底陪了多久」。
/// 这里把每次互动按天记下来，统计页和成就都从这一份数据读。
class StatsModel extends ChangeNotifier {
  static const String _storageKey = 'poko_stats_v1';

  /// 只保留最近这么多天的记录，避免存档无限增长
  static const int _keepDays = 60;

  final Map<String, DailyStat> _days = <String, DailyStat>{};
  final Map<String, int> _unlockedAt = <String, int>{};
  final List<Achievement> _newUnlocks = <Achievement>[];
  int _bestStreak = 0;
  bool _loaded = false;
  Timer? _saveTimer;
  bool _dirty = false;
  bool _disposed = false;

  bool get isLoaded => _loaded;

  static String dayKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  DailyStat get today => _days.putIfAbsent(dayKey(DateTime.now()), DailyStat.new);

  DailyStat statOf(DateTime day) => _days[dayKey(day)] ?? DailyStat();

  /// 最近 7 天（从旧到新），没有记录的那天补零
  List<MapEntry<String, DailyStat>> get last7Days {
    final now = DateTime.now();
    return List<MapEntry<String, DailyStat>>.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i));
      return MapEntry(dayKey(day), statOf(day));
    });
  }

  int get totalFeeds => _days.values.fold(0, (s, d) => s + d.feeds);
  int get totalPets => _days.values.fold(0, (s, d) => s + d.pets);
  int get totalPlays => _days.values.fold(0, (s, d) => s + d.plays);
  int get totalFocusMinutes => _days.values.fold(0, (s, d) => s + d.focusMinutes);
  int get totalCompanionSeconds => _days.values.fold(0, (s, d) => s + d.companionSeconds);

  /// 连续照顾天数：今天互动过就从今天往前数，今天还没互动就从昨天往前数
  int get streak {
    var n = 0;
    var day = DateTime.now();
    if (!(statOf(day).hasInteraction)) {
      day = day.subtract(const Duration(days: 1));
    }
    while (statOf(day).hasInteraction) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  int get bestStreak => _bestStreak;

  static final List<Achievement> achievements = <Achievement>[
    Achievement(id: 'feed_1', emoji: '🍱', title: '第一口饭', desc: '第一次喂波可', target: 1, value: (s) => s.totalFeeds),
    Achievement(id: 'feed_20', emoji: '🍽️', title: '投喂达人', desc: '累计投喂 20 次', target: 20, value: (s) => s.totalFeeds),
    Achievement(id: 'pet_50', emoji: '🤚', title: '摸头大师', desc: '累计摸头 50 次', target: 50, value: (s) => s.totalPets),
    Achievement(id: 'play_10', emoji: '🎪', title: '绝活表演', desc: '让波可表演 10 次才艺', target: 10, value: (s) => s.totalPlays),
    Achievement(id: 'focus_25', emoji: '⏳', title: '第一次专注', desc: '完成一次专注计时', target: 25, value: (s) => s.totalFocusMinutes),
    Achievement(id: 'focus_300', emoji: '🎯', title: '专注常客', desc: '累计专注 300 分钟', target: 300, value: (s) => s.totalFocusMinutes),
    Achievement(id: 'streak_3', emoji: '📅', title: '三天不缺席', desc: '连续照顾 3 天', target: 3, value: (s) => s.bestStreak),
    Achievement(id: 'streak_7', emoji: '🗓️', title: '一周相伴', desc: '连续照顾 7 天', target: 7, value: (s) => s.bestStreak),
    Achievement(id: 'streak_30', emoji: '🏆', title: '月度铲屎官', desc: '连续照顾 30 天', target: 30, value: (s) => s.bestStreak),
    Achievement(id: 'company_60', emoji: '🛋️', title: '陪伴一小时', desc: '累计陪伴 60 分钟', target: 3600, value: (s) => s.totalCompanionSeconds),
    Achievement(id: 'company_600', emoji: '🏠', title: '陪伴十小时', desc: '累计陪伴 10 小时', target: 36000, value: (s) => s.totalCompanionSeconds),
  ];

  bool isUnlocked(Achievement a) => _unlockedAt.containsKey(a.id);

  int? unlockedAt(Achievement a) => _unlockedAt[a.id];

  /// 取走「刚解锁」的成就（给界面弹庆祝用），取过就清空
  List<Achievement> takeNewUnlocks() {
    if (_newUnlocks.isEmpty) return const <Achievement>[];
    final out = List<Achievement>.from(_newUnlocks);
    _newUnlocks.clear();
    return out;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final days = map['days'] as Map<String, dynamic>?;
        days?.forEach((k, v) {
          if (v is Map) _days[k] = DailyStat.fromMap(Map<String, dynamic>.from(v));
        });
        final unlocked = map['unlocked'] as Map<String, dynamic>?;
        unlocked?.forEach((k, v) => _unlockedAt[k] = (v as num).toInt());
        _bestStreak = (map['bestStreak'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
      // 存档坏了就当没有统计记录 —— 绝不能因此影响养猫本身
    }
    _loaded = true;
    // 读盘是异步的：用户可能在读回来之前就把页面关掉了
    if (_disposed) return;
    notifyListeners();
  }

  void recordFeed() => _record((d) => d.feeds++);
  void recordPet() => _record((d) => d.pets++);
  void recordPlay() => _record((d) => d.plays++);
  void recordFocus(int minutes) => _record((d) => d.focusMinutes += minutes);

  /// 陪伴时长按秒累加（每秒一次），所以**不**每次都通知界面重建。
  void recordCompanionSeconds(int seconds) {
    today.companionSeconds += seconds;
    final newly = _checkAchievements();
    if (newly.isNotEmpty) notifyListeners();
    _scheduleSave();
  }

  void _record(void Function(DailyStat d) mutate) {
    mutate(today);
    final nowStreak = streak;
    if (nowStreak > _bestStreak) _bestStreak = nowStreak;
    _checkAchievements();
    _scheduleSave();
    notifyListeners();
  }

  List<Achievement> _checkAchievements() {
    final newly = <Achievement>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final a in achievements) {
      if (_unlockedAt.containsKey(a.id)) continue;
      if (!a.isReached(this)) continue;
      _unlockedAt[a.id] = now;
      _newUnlocks.add(a);
      newly.add(a);
    }
    return newly;
  }

  /// 合并写盘：互动可能一秒好几下，没必要每次都落盘。
  ///
  /// ⚠️ 已经有排期就**不重排**。陪伴时长每秒都会调进来一次，
  /// 写成「取消再重排」的话定时器永远等不到触发 —— App 开着时一次盘都不写，
  /// 只有退出那一刻才落，中途被杀掉就全丢了。
  void _scheduleSave() {
    _dirty = true;
    if (_saveTimer != null) return;
    _saveTimer = Timer(const Duration(seconds: 2), flush);
  }

  /// 立即落盘（退到后台时调用，避免丢掉最后几秒的记录）
  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_dirty) return;
    _dirty = false;
    try {
      _prune();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          'days': _days.map((k, v) => MapEntry(k, v.toMap())),
          'unlocked': _unlockedAt,
          'bestStreak': _bestStreak,
        }),
      );
    } catch (_) {
      // 写盘失败不该打断交互
    }
  }

  void _prune() {
    final cutoff = dayKey(DateTime.now().subtract(const Duration(days: _keepDays)));
    _days.removeWhere((k, _) => k.compareTo(cutoff) < 0);
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    super.dispose();
  }
}
