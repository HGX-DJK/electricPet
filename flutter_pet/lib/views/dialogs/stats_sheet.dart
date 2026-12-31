import 'package:flutter/material.dart';

import '../../models/stats_model.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 陪伴统计与成就面板。
class StatsSheet extends StatelessWidget {
  const StatsSheet({
    super.key,
    required this.stats,
    required this.isNight,
  });

  final StatsModel stats;
  final bool isNight;

  static String _duration(int seconds) {
    if (seconds < 60) return '$seconds 秒';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '$minutes 分钟';
    final hours = minutes ~/ 60;
    return '$hours 小时';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return PokoSheetShell(
      isNight: isNight,
      heightFactor: 0.82,
      child: AnimatedBuilder(
        animation: stats,
        builder: (context, _) {
          final days = stats.last7Days;
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              PokoSpacing.xl,
              PokoSpacing.sm,
              PokoSpacing.xl,
              PokoSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('📊', style: TextStyle(fontSize: PokoFont.displayMd)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '陪伴统计',
                            style: TextStyle(
                              fontSize: PokoFont.title,
                              fontWeight: FontWeight.bold,
                              color: t.textPrimary,
                            ),
                          ),
                          Text(
                            '你和波可一起走过的日子',
                            style: TextStyle(fontSize: PokoFont.caption, color: t.textMuted),
                          ),
                        ],
                      ),
                    ),
                    BouncyTouchFeedback(
                      scaleDown: 0.9,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.border, width: 0.9),
                        ),
                        child: Icon(Icons.close_rounded, size: 17, color: t.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 连续照顾
                Container(
                  padding: const EdgeInsets.all(PokoSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isNight
                          ? [PokoPalette.indigo_600, PokoPalette.violet_800]
                          : [PokoPalette.amber_400, PokoPalette.orange_500],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(PokoRadius.lg),
                    boxShadow: PokoShadow.soft(
                      isNight ? PokoPalette.indigo_600 : PokoPalette.amber_500,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: PokoFont.display)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '连续照顾 ${stats.streak} 天',
                              style: const TextStyle(
                                fontSize: PokoFont.title,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '最长记录 ${stats.bestStreak} 天',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 累计数据
                Wrap(
                  spacing: PokoSpacing.sm,
                  runSpacing: PokoSpacing.sm,
                  children: [
                    _StatTile(isNight: isNight, emoji: '🍱', label: '投喂', value: '${stats.totalFeeds} 次'),
                    _StatTile(isNight: isNight, emoji: '🤚', label: '摸头', value: '${stats.totalPets} 次'),
                    _StatTile(isNight: isNight, emoji: '🎪', label: '才艺', value: '${stats.totalPlays} 次'),
                    _StatTile(isNight: isNight, emoji: '⏳', label: '专注', value: '${stats.totalFocusMinutes} 分钟'),
                    _StatTile(isNight: isNight, emoji: '🛋️', label: '陪伴', value: _duration(stats.totalCompanionSeconds)),
                  ],
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 最近 7 天
                Text(
                  '最近 7 天',
                  style: TextStyle(
                    fontSize: PokoFont.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: PokoSpacing.sm),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(PokoRadius.md),
                    border: Border.all(color: t.border),
                  ),
                  child: SizedBox(
                    height: 130,
                    child: _WeekChart(days: days, isNight: isNight),
                  ),
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 成就
                Text(
                  '成就',
                  style: TextStyle(
                    fontSize: PokoFont.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: PokoSpacing.sm),
                for (final a in StatsModel.achievements)
                  Padding(
                    padding: const EdgeInsets.only(bottom: PokoSpacing.sm),
                    child: _AchievementTile(
                      isNight: isNight,
                      achievement: a,
                      unlocked: stats.isUnlocked(a),
                      progress: a.progressOf(stats),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.isNight,
    required this.emoji,
    required this.label,
    required this.value,
  });

  final bool isNight;
  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return Container(
      width: 108,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(PokoRadius.sm),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: PokoFont.small)),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: PokoFont.tiny, color: t.textMuted)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: PokoFont.bodyLg,
              fontWeight: FontWeight.bold,
              color: t.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days, required this.isNight});

  final List<MapEntry<String, DailyStat>> days;
  final bool isNight;

  static const List<String> _weekday = <String>['一', '二', '三', '四', '五', '六', '日'];

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final values = days.map((e) => e.value.interactions + e.value.focusMinutes).toList();
    final maxValue = values.fold<int>(1, (m, v) => v > m ? v : m);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List<Widget>.generate(days.length, (i) {
        final value = values[i];
        final ratio = value / maxValue;
        final date = DateTime.parse(days[i].key);
        return Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                value == 0 ? '' : '$value',
                style: TextStyle(fontSize: PokoFont.micro, color: t.textMuted),
              ),
              const SizedBox(height: 3),
              Container(
                height: 6 + 76 * ratio,
                width: 20,
                decoration: BoxDecoration(
                  color: value == 0 ? t.border : null,
                  gradient: value == 0
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isNight
                              ? [PokoPalette.indigo_400, PokoPalette.violet_600]
                              : [PokoPalette.amber_400, PokoPalette.orange_400],
                        ),
                  borderRadius: BorderRadius.circular(PokoRadius.xs),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _weekday[date.weekday - 1],
                style: TextStyle(fontSize: PokoFont.tiny, color: t.textMuted),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.isNight,
    required this.achievement,
    required this.unlocked,
    required this.progress,
  });

  final bool isNight;
  final Achievement achievement;
  final bool unlocked;
  final int progress;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final ratio = achievement.target == 0 ? 0.0 : progress / achievement.target;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: unlocked
            ? (isNight
                ? PokoPalette.amber_500.withValues(alpha: 0.16)
                : PokoPalette.amber_50)
            : (isNight ? t.surfaceAlt : Colors.white.withValues(alpha: 0.80)),
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: unlocked ? PokoPalette.amber_400 : t.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked
                  ? (isNight
                      ? PokoPalette.amber_500.withValues(alpha: 0.24)
                      : PokoPalette.amber_100)
                  : t.surfaceAlt,
            ),
            child: Opacity(
              opacity: unlocked ? 1.0 : 0.40,
              child: Text(achievement.emoji, style: const TextStyle(fontSize: PokoFont.subtitle)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.title,
                        style: TextStyle(
                          fontSize: PokoFont.bodyMd,
                          fontWeight: FontWeight.bold,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      unlocked ? '已达成' : '$progress/${achievement.target}',
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.w600,
                        color: unlocked ? t.accentDeep : t.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  achievement.desc,
                  style: TextStyle(fontSize: PokoFont.tiny, color: t.textMuted),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                  child: LinearProgressIndicator(
                    value: ratio.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: t.border,
                    valueColor: AlwaysStoppedAnimation<Color>(unlocked ? t.accent : t.borderStrong),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
