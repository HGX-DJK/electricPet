import 'package:flutter/material.dart';

import '../../models/immersion_model.dart';
import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 今日心愿清单 & 星愿宝箱弹层。
class DailyQuestSheet extends StatelessWidget {
  final ImmersionModel immersion;
  final bool isNight;
  final void Function(int coins, int exp, int intimacy) onGrantReward;
  final void Function(String actionKey) onJumpToAction;

  const DailyQuestSheet({
    super.key,
    required this.immersion,
    required this.isNight,
    required this.onGrantReward,
    required this.onJumpToAction,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return PokoSheetShell(
      isNight: isNight,
      child: AnimatedBuilder(
        animation: immersion,
        builder: (context, _) {
          final wish = immersion.activeWish;
          final completed = immersion.completedQuestCount;
          final canChest = immersion.canClaimDailyChest;
          final chestDone = immersion.dailyChestClaimed;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              PokoSpacing.lg,
              0,
              PokoSpacing.lg,
              PokoSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('✨', style: TextStyle(fontSize: PokoFont.displayMd)),
                    const SizedBox(width: PokoSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '今日心愿清单',
                            style: TextStyle(
                              fontSize: PokoFont.title,
                              fontWeight: FontWeight.bold,
                              color: t.textPrimary,
                            ),
                          ),
                          Text(
                            '完成 3 项小目标即可开启星愿宝箱',
                            style: TextStyle(
                              fontSize: PokoFont.caption,
                              color: t.textSecondary,
                            ),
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
                        ),
                        child: Icon(Icons.close_rounded, size: 17, color: t.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PokoSpacing.md),

                // 每日星愿宝箱横幅
                Container(
                  padding: const EdgeInsets.all(PokoSpacing.md),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isNight
                          ? [
                              PokoPalette.violet_800.withValues(alpha: 0.55),
                              PokoPalette.indigo_shadow.withValues(alpha: 0.55),
                            ]
                          : [PokoPalette.amber_50, PokoPalette.rose_50],
                    ),
                    borderRadius: BorderRadius.circular(PokoRadius.lg),
                    border: Border.all(
                      color: canChest
                          ? PokoPalette.amber_400
                          : (isNight
                              ? PokoPalette.violet_500.withValues(alpha: 0.4)
                              : PokoPalette.amber_200),
                      width: canChest ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text('🎁', style: TextStyle(fontSize: 34)),
                      const SizedBox(width: PokoSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '每日星愿宝箱 ($completed/3)',
                              style: TextStyle(
                                fontSize: PokoFont.body,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '+${ImmersionModel.dailyChestCoins}🪙 · +${ImmersionModel.dailyChestExp}EXP · +${ImmersionModel.dailyChestIntimacy}💖',
                              style: TextStyle(
                                fontSize: PokoFont.tiny,
                                color: isNight
                                    ? PokoPalette.amber_200
                                    : PokoPalette.amber_700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (completed / 3).clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: isNight
                                    ? PokoPalette.night_border
                                    : PokoPalette.amber_100,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  PokoPalette.amber_500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: PokoSpacing.sm),
                      if (canChest)
                        BouncyTouchFeedback(
                          key: const ValueKey('claim_daily_chest_btn'),
                          scaleDown: 0.93,
                          onTap: () {
                            final r = immersion.claimDailyChest();
                            if (r == null) return;
                            HapticService.medium();
                            SoundService.playMeow(tone: MeowTone.sweet);
                            onGrantReward(
                              r['coins'] ?? 0,
                              r['exp'] ?? 0,
                              r['intimacy'] ?? 0,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  PokoPalette.amber_400,
                                  PokoPalette.orange_500,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(PokoRadius.pill),
                            ),
                            child: const Text(
                              '开启',
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: t.surfaceAlt,
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                          ),
                          child: Text(
                            chestDone ? '已开启✓' : '待达成',
                            style: TextStyle(
                              fontSize: PokoFont.tiny,
                              fontWeight: FontWeight.bold,
                              color: chestDone
                                  ? PokoPalette.emerald_500
                                  : t.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: PokoSpacing.md),

                // 波可此刻小心愿
                Container(
                  padding: const EdgeInsets.all(PokoSpacing.md),
                  decoration: BoxDecoration(
                    color: isNight
                        ? t.surfaceAlt.withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(PokoRadius.md),
                    border: Border.all(
                      color: isNight
                          ? PokoPalette.pink_400.withValues(alpha: 0.35)
                          : PokoPalette.pink_200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(wish.emoji, style: const TextStyle(fontSize: PokoFont.display)),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '此刻小心愿：${wish.prompt}',
                              style: TextStyle(
                                fontSize: PokoFont.body,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              '进度 ${wish.progress}/${wish.target} · 奖励 +${wish.rewardCoins}🪙 +${wish.rewardIntimacy}💖',
                              style: TextStyle(
                                fontSize: PokoFont.tiny,
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      BouncyTouchFeedback(
                        scaleDown: 0.94,
                        onTap: () {
                          Navigator.of(context).pop();
                          onJumpToAction(wish.actionKey);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: PokoPalette.pink_500,
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                          ),
                          child: const Text(
                            '去满足',
                            style: TextStyle(
                              fontSize: PokoFont.tiny,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: PokoSpacing.md),

                // 每日 3 项任务列表
                for (final q in immersion.dailyQuests) ...[
                  _questCard(context, q, t),
                  const SizedBox(height: PokoSpacing.sm),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _questCard(BuildContext context, DailyQuest q, PokoTokens t) {
    final ratio = (q.progress / q.target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(PokoSpacing.md),
      decoration: BoxDecoration(
        color: isNight
            ? t.surfaceAlt.withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: q.canClaim
              ? PokoPalette.emerald_400
              : (isNight ? t.border : PokoPalette.amber_200.withValues(alpha: 0.75)),
          width: q.canClaim ? 1.2 : 0.9,
        ),
      ),
      child: Row(
        children: [
          Text(q.emoji, style: const TextStyle(fontSize: PokoFont.display)),
          const SizedBox(width: PokoSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.title,
                  style: TextStyle(
                    fontSize: PokoFont.body,
                    fontWeight: FontWeight.bold,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${q.subtitle} · +${q.rewardCoins}🪙 +${q.rewardExp}EXP',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 4.5,
                          backgroundColor: isNight
                              ? PokoPalette.night_border
                              : PokoPalette.amber_100,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            q.isCompleted
                                ? PokoPalette.emerald_500
                                : PokoPalette.amber_500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${q.progress}/${q.target}',
                      style: TextStyle(
                        fontSize: PokoFont.nano,
                        fontWeight: FontWeight.bold,
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: PokoSpacing.sm),
          if (q.canClaim)
            BouncyTouchFeedback(
              key: ValueKey('claim_quest_${q.id}'),
              scaleDown: 0.93,
              onTap: () {
                final r = immersion.claimQuest(q.id);
                if (r == null) return;
                HapticService.light();
                SoundService.playPop();
                onGrantReward(r['coins'] ?? 0, r['exp'] ?? 0, 0);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: PokoPalette.emerald_500,
                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                ),
                child: const Text(
                  '领取',
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else if (q.claimed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(PokoRadius.pill),
              ),
              child: const Text(
                '已领✓',
                style: TextStyle(
                  fontSize: PokoFont.tiny,
                  fontWeight: FontWeight.bold,
                  color: PokoPalette.emerald_500,
                ),
              ),
            )
          else
            BouncyTouchFeedback(
              scaleDown: 0.94,
              onTap: () {
                Navigator.of(context).pop();
                onJumpToAction(q.actionKey);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isNight
                      ? PokoPalette.amber_500.withValues(alpha: 0.25)
                      : PokoPalette.amber_100,
                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                ),
                child: Text(
                  '去完成',
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    fontWeight: FontWeight.bold,
                    color: isNight
                        ? PokoPalette.amber_200
                        : PokoPalette.amber_800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
