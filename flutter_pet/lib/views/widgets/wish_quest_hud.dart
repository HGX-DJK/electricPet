import 'package:flutter/material.dart';

import '../../models/immersion_model.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 主画布轻浮心愿与探险状态条（独立监听 [ImmersionModel]，不拖累整树重建）。
///
/// 当有可领取奖励或探险归来/新明信片时，呼吸外光晕轻柔提醒；
/// 空闲时自动停表，零额外帧开销。
class WishQuestHud extends StatefulWidget {
  final ImmersionModel immersion;
  final bool isNight;
  final bool focusTimerVisible;
  final String? focusClockText;
  final bool focusCompleted;
  final VoidCallback? onFocusTap;
  final void Function(PokoWish wish) onWishTap;
  final VoidCallback onOpenQuests;
  final VoidCallback onOpenExpedition;

  const WishQuestHud({
    super.key,
    required this.immersion,
    required this.isNight,
    this.focusTimerVisible = false,
    this.focusClockText,
    this.focusCompleted = false,
    this.onFocusTap,
    required this.onWishTap,
    required this.onOpenQuests,
    required this.onOpenExpedition,
  });

  @override
  State<WishQuestHud> createState() => _WishQuestHudState();
}

class _WishQuestHudState extends State<WishQuestHud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    widget.immersion.addListener(_syncPulse);
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant WishQuestHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.immersion != widget.immersion) {
      oldWidget.immersion.removeListener(_syncPulse);
      widget.immersion.addListener(_syncPulse);
      _syncPulse();
    }
  }

  void _syncPulse() {
    final shouldPulse = widget.immersion.hasAnyDailyReward ||
        widget.immersion.isExpeditionArrived ||
        widget.immersion.unreadPostcards > 0;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0.0;
    }
  }

  @override
  void dispose() {
    widget.immersion.removeListener(_syncPulse);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.isNight;
    final t = context.poko(isNight);
    return Positioned(
      top: 76,
      left: 14,
      right: 54,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[widget.immersion, _pulse]),
        builder: (context, _) {
          final im = widget.immersion;
          final wish = im.activeWish;
          final hasReward = im.hasAnyDailyReward;
          final expActive = im.isExpeditionActive;
          final expArrived = im.isExpeditionArrived;
          final hasUnread = im.unreadPostcards > 0;
          final showExpAlert = expArrived || hasUnread;
          final glow = _pulse.value;
          final showFocusPill =
              widget.focusClockText != null && widget.onFocusTap != null;

          return Row(
            children: [
              // 0. 专注计时微胶囊（与小心愿、探险并排单行，不再下挤遮挡拍立得）
              if (showFocusPill) ...[
                BouncyTouchFeedback(
                  key: const ValueKey('focus_timer_hud_pill'),
                  scaleDown: 0.92,
                  onTap: widget.onFocusTap!,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (isNight ? t.surface : PokoPalette.cream)
                          .withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: (widget.focusCompleted
                                ? PokoPalette.emerald_400
                                : PokoPalette.amber_400)
                            .withValues(alpha: 0.85),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isNight
                                  ? PokoTokens.night.shadow
                                  : PokoPalette.amber_900)
                              .withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.focusCompleted ? '✨' : '⏳',
                          style: const TextStyle(fontSize: PokoFont.tiny),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          widget.focusClockText!,
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.bold,
                            color: isNight
                                ? PokoPalette.amber_200
                                : PokoPalette.amber_900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 5),
              ],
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
                    boxShadow: [
                      BoxShadow(
                        color: (hasReward
                                ? PokoPalette.amber_400
                                : (isNight
                                    ? PokoTokens.night.shadow
                                    : PokoPalette.amber_900))
                            .withValues(
                          alpha: hasReward ? 0.22 + glow * 0.24 : 0.10,
                        ),
                        blurRadius: hasReward ? 10 + glow * 6 : 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: BouncyTouchFeedback(
                          key: const ValueKey('wish_hud_pill'),
                          scaleDown: 0.95,
                          onTap: () => widget.onWishTap(wish),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            child: AnimatedSwitcher(
                              duration: PokoDuration.normal,
                              switchInCurve: PokoCurves.standard,
                              switchOutCurve: PokoCurves.exit,
                              child: Row(
                                key: ValueKey('${wish.id}_${wish.progress}'),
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
                      ),
                      BouncyTouchFeedback(
                        key: const ValueKey('daily_quest_hud_btn'),
                        scaleDown: 0.9,
                        onTap: widget.onOpenQuests,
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
                            hasReward ? '🎁领奖' : '📋${im.completedQuestCount}/3',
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
              const SizedBox(width: 5),
              // 2. 探险微胶囊
              BouncyTouchFeedback(
                key: const ValueKey('expedition_hud_btn'),
                scaleDown: 0.93,
                onTap: widget.onOpenExpedition,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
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
                    boxShadow: [
                      BoxShadow(
                        color: (showExpAlert
                                ? PokoPalette.pink_500
                                : (isNight
                                    ? PokoTokens.night.shadow
                                    : PokoPalette.amber_900))
                            .withValues(
                          alpha: showExpAlert ? 0.28 + glow * 0.28 : 0.10,
                        ),
                        blurRadius: showExpAlert ? 10 + glow * 6 : 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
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
                                    ? im.expeditionRemainingText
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
