import 'package:flutter/material.dart';

import '../../models/immersion_model.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 主画布轻浮心愿与探险状态条（独立监听 [ImmersionModel]，不拖累整树重建）。
class WishQuestHud extends StatelessWidget {
  final ImmersionModel immersion;
  final bool isNight;
  final bool focusTimerVisible;
  final void Function(PokoWish wish) onWishTap;
  final VoidCallback onOpenQuests;
  final VoidCallback onOpenExpedition;

  const WishQuestHud({
    super.key,
    required this.immersion,
    required this.isNight,
    required this.focusTimerVisible,
    required this.onWishTap,
    required this.onOpenQuests,
    required this.onOpenExpedition,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return Positioned(
      top: focusTimerVisible ? 112 : 76,
      left: 14,
      right: 58,
      child: AnimatedBuilder(
        animation: immersion,
        builder: (context, _) {
          final wish = immersion.activeWish;
          final hasReward = immersion.hasAnyDailyReward;
          final expActive = immersion.isExpeditionActive;
          final expArrived = immersion.isExpeditionArrived;
          final hasUnread = immersion.unreadPostcards > 0;
          final showExpAlert = expArrived || hasUnread;

          return Row(
            children: [
              // 1. 波可小心愿胶囊（点击直接去做 / 右侧小图标看每日清单）
              Flexible(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                  decoration: BoxDecoration(
                    color: (isNight ? t.surface : PokoPalette.cream)
                        .withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: Border.all(
                      color: hasReward
                          ? PokoPalette.amber_400
                          : (isNight
                              ? t.border.withValues(alpha: 0.85)
                              : PokoPalette.amber_200.withValues(alpha: 0.88)),
                      width: hasReward ? 1.2 : 0.9,
                    ),
                    boxShadow: PokoShadow.soft(
                      isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: BouncyTouchFeedback(
                          key: const ValueKey('wish_hud_pill'),
                          scaleDown: 0.95,
                          onTap: () => onWishTap(wish),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  wish.emoji,
                                  style: const TextStyle(fontSize: PokoFont.small),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    wish.prompt,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: PokoFont.tiny,
                                      fontWeight: FontWeight.w600,
                                      color: isNight
                                          ? PokoPalette.slate_100
                                          : PokoPalette.amber_900,
                                    ),
                                  ),
                                ),
                                if (wish.target > 1) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '${wish.progress}/${wish.target}',
                                    style: TextStyle(
                                      fontSize: PokoFont.nano,
                                      fontWeight: FontWeight.bold,
                                      color: isNight
                                          ? PokoPalette.amber_300
                                          : PokoPalette.amber_600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      BouncyTouchFeedback(
                        key: const ValueKey('daily_quest_hud_btn'),
                        scaleDown: 0.9,
                        onTap: onOpenQuests,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: hasReward
                                ? PokoPalette.amber_400
                                : (isNight
                                    ? t.surfaceAlt
                                    : PokoPalette.amber_50),
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                          ),
                          child: Text(
                            hasReward ? '🎁领奖' : '📋${immersion.completedQuestCount}/3',
                            style: TextStyle(
                              fontSize: PokoFont.nano,
                              fontWeight: FontWeight.bold,
                              color: hasReward
                                  ? Colors.white
                                  : (isNight
                                      ? PokoPalette.amber_200
                                      : PokoPalette.amber_700),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // 2. 探险微胶囊
              BouncyTouchFeedback(
                key: const ValueKey('expedition_hud_btn'),
                scaleDown: 0.93,
                onTap: onOpenExpedition,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: showExpAlert
                        ? PokoPalette.pink_500
                        : (isNight ? t.surface : PokoPalette.cream)
                            .withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: Border.all(
                      color: showExpAlert
                          ? PokoPalette.pink_300
                          : expActive
                              ? PokoPalette.amber_400
                              : (isNight
                                  ? t.border.withValues(alpha: 0.85)
                                  : PokoPalette.amber_200.withValues(alpha: 0.88)),
                      width: 0.9,
                    ),
                    boxShadow: PokoShadow.soft(
                      showExpAlert
                          ? PokoPalette.pink_500
                          : (isNight ? PokoTokens.night.shadow : PokoPalette.amber_900),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        showExpAlert ? '📬' : (expActive ? '🎒' : '🧭'),
                        style: const TextStyle(fontSize: PokoFont.small),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        expArrived
                            ? '归来啦'
                            : hasUnread
                                ? '新信'
                                : expActive
                                    ? immersion.expeditionRemainingText
                                    : '探险',
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          fontWeight: FontWeight.bold,
                          color: showExpAlert
                              ? Colors.white
                              : (isNight
                                  ? PokoPalette.slate_100
                                  : PokoPalette.amber_900),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
