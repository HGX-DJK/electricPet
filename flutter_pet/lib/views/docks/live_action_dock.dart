import 'package:flutter/material.dart';
import '../../theme/poko_theme.dart';
import '../../services/haptic_service.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 画布级无遮挡专属绝活滑轨点播台 (彻底消灭阻塞弹窗，全屏无暗色遮罩，零多余操作)
class LiveActionDock extends StatelessWidget {
  final bool isNight;
  final String currentState;
  final List<Map<String, String>> actions;
  final void Function(String actionId) onActionSelected;
  final VoidCallback onClose;

  /// 打开小游戏面板（猜拳 / 骰子）。null 时不显示入口。
  final VoidCallback? onMinigameTap;

  const LiveActionDock({
    super.key,
    required this.isNight,
    required this.currentState,
    required this.actions,
    required this.onActionSelected,
    required this.onClose,
    this.onMinigameTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final borderColor = isNight
        ? PokoPalette.amber_500.withValues(alpha: 0.45)
        : PokoPalette.amber_200;
    final cardBg = isNight
        ? t.surfaceAlt.withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.88);

    final isActing = actions.any((act) => act['id'] == currentState);
    final currentAct = isActing
        ? actions.firstWhere((act) => act['id'] == currentState)
        : null;

    final headerText = isActing
        ? '🎭 正在表演：${currentAct!['name']} · ${currentAct['desc']}'
        : '✨ 绝活点播台 · 点击下方卡片即刻开演 (共${actions.length}项)';

    return Positioned(
      key: const ValueKey('live_action_dock'),
      bottom: 12,
      left: 10,
      right: 10,
      child: TweenAnimationBuilder<double>(
        duration: PokoDuration.settle,
        curve: PokoCurves.standard,
        tween: Tween<double>(begin: 0.0, end: 1.0),
        builder: (context, animVal, child) {
          return Transform.translate(
            offset: Offset(0, (1.0 - animVal) * 20.0),
            child: Opacity(
              opacity: animVal.clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
        child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isNight
                ? [
                    t.surface.withValues(alpha: 0.96),
                    PokoPalette.night_deep.withValues(alpha: 0.96),
                  ]
                : [
                    PokoPalette.cream.withValues(alpha: 0.97),
                    PokoPalette.glow_soft.withValues(alpha: 0.95),
                  ],
          ),
          borderRadius: BorderRadius.circular(PokoRadius.xl),
          border: Border.all(color: borderColor, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: (isNight ? PokoTokens.night.shadow : PokoPalette.amber_900)
                  .withValues(alpha: isNight ? 0.55 : 0.14),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 34,
                height: 3.5,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isNight ? PokoPalette.night_border : PokoPalette.amber_200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // 顶层栏：动态表演状态指示 + 完成退出按钮
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isActing
                              ? PokoPalette.red_500.withValues(alpha: isNight ? 0.3 : 0.12)
                              : PokoPalette.amber_500.withValues(alpha: isNight ? 0.25 : 0.12),
                          borderRadius: BorderRadius.circular(PokoRadius.sm),
                          border: Border.all(
                            color: isActing
                                ? PokoPalette.red_500.withValues(alpha: 0.5)
                                : PokoPalette.amber_500.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          isActing ? '🔴 LIVE' : '✨ 才艺',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.bold,
                            color: isActing
                                ? (isNight ? PokoPalette.red_300 : PokoPalette.red_600)
                                : (isNight ? PokoPalette.amber_200 : PokoPalette.amber_700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          headerText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            fontWeight: FontWeight.w600,
                            color: isActing
                                ? (isNight ? Colors.white : PokoPalette.slate_900)
                                : (isNight ? PokoPalette.slate_300 : PokoPalette.slate_600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // 小游戏入口（猜拳 / 骰子，带胜负与奖励闭环）
                if (onMinigameTap != null) ...[
                  BouncyTouchFeedback(
                    key: const ValueKey('minigame_entry'),
                    scaleDown: 0.94,
                    onTap: onMinigameTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 5),
                      decoration: BoxDecoration(
                        color: isNight
                            ? PokoPalette.violet_800.withValues(alpha: 0.45)
                            : PokoPalette.violet_50,
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: isNight
                              ? PokoPalette.violet_500.withValues(alpha: 0.45)
                              : PokoPalette.violet_200,
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🎲', style: TextStyle(fontSize: PokoFont.small)),
                          const SizedBox(width: 3),
                          Text(
                            '小游戏',
                            style: TextStyle(
                              fontSize: PokoFont.small,
                              fontWeight: FontWeight.bold,
                              color: isNight ? PokoPalette.violet_200 : PokoPalette.violet_700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // 完成退出点播按钮
                BouncyTouchFeedback(
                  scaleDown: 0.96,
        onTap: onClose,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.5, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [PokoPalette.amber_400, PokoPalette.amber_600],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      boxShadow: [
                        BoxShadow(
                          color: PokoPalette.amber_500.withValues(alpha: 0.30),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_rounded, color: Colors.white, size: 14),
                        SizedBox(width: 3),
                        Text(
                          '完成',
                          style: TextStyle(
                            fontSize: PokoFont.small,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 水平滑动卡片展示列表
            SizedBox(
              height: 84,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: actions.length,
                itemBuilder: (context, index) {
                  final act = actions[index];
                  final isCurrent = (currentState == act['id']);

                  return BouncyTouchFeedback(
                    scaleDown: 0.94,
                    onTap: () {
                      HapticService.light();
                      onActionSelected(act['id']!);
                    },
                    child: AnimatedContainer(
                      duration: PokoDuration.base,
                      width: 82,
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
                      decoration: BoxDecoration(
                        gradient: isCurrent
                            ? LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isNight
                                    ? const [PokoPalette.indigo_shadow, PokoPalette.night_surface_alt]
                                    : const [Colors.white, PokoPalette.amber_100],
                              )
                            : null,
                        color: isCurrent ? null : cardBg,
                        borderRadius: BorderRadius.circular(PokoRadius.md),
                        border: Border.all(
                          color: isCurrent
                              ? PokoPalette.amber_500
                              : (isNight ? PokoPalette.indigo_700.withValues(alpha: 0.35) : PokoPalette.amber_200.withValues(alpha: 0.72)),
                          width: isCurrent ? 1.8 : 1.0,
                        ),
                        boxShadow: isCurrent
                            ? [
                                BoxShadow(
                                  color: PokoPalette.amber_500.withValues(alpha: 0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: (isNight ? Colors.black : PokoPalette.amber_900)
                                      .withValues(alpha: isNight ? 0.16 : 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isCurrent
                                        ? PokoPalette.amber_200.withValues(alpha: isNight ? 0.3 : 0.7)
                                        : (isNight
                                            ? Colors.white.withValues(alpha: 0.08)
                                            : PokoPalette.amber_50),
                                  ),
                                  child: Text(
                                    act['icon']!,
                                    style: const TextStyle(fontSize: PokoFont.headline),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  act['name']!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: PokoFont.tiny,
                                    height: 1.2,
                                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                    color: isCurrent
                                        ? (isNight ? PokoPalette.amber_200 : PokoPalette.orange_800)
                                        : (isNight ? PokoPalette.slate_200 : PokoPalette.slate_700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isCurrent)
                            Positioned(
                              top: -1,
                              right: 0,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: PokoPalette.red_500,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
