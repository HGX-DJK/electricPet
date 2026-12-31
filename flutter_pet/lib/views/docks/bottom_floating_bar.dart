import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 底部统一浮动坞 —— 暖奶油玻璃灵动岛胶囊承载核心入口。
///
/// 视觉与交互要点：
/// 1. 暖奶油玻璃渐变外壳 + 顶部轻巧上滑把手，整条底栏支持上滑唤出奇妙背包；
/// 2. 左侧三项使用统一粉彩珐琅圆章（琥珀 / 薰衣草紫 / 珊瑚粉），居中对称无杂点；
/// 3. 右侧「AI语聊」收成珠宝感渐变主按钮，内嵌毛玻璃麦克风圆章与微声波饰条，
///    与左侧三项基线对齐、比例均衡。
class BottomFloatingBar extends StatelessWidget {
  final bool isNight;
  final VoidCallback onBackpackTap;
  final VoidCallback onWardrobeTap;
  final VoidCallback onActionTap;
  final VoidCallback? onVoiceChatTap;
  final VoidCallback? onGachaTap;

  const BottomFloatingBar({
    super.key,
    required this.isNight,
    required this.onBackpackTap,
    required this.onWardrobeTap,
    required this.onActionTap,
    this.onVoiceChatTap,
    this.onGachaTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);

    return Positioned(
      key: const ValueKey('bottom_floating_bar'),
      bottom: 14,
      left: 10,
      right: 10,
      child: TweenAnimationBuilder<double>(
        duration: PokoDuration.settle,
        curve: PokoCurves.standard,
        tween: Tween<double>(begin: 0.0, end: 1.0),
        builder: (context, animVal, child) {
          return Transform.translate(
            offset: Offset(0, (1.0 - animVal) * 16.0),
            child: Opacity(
              opacity: animVal.clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
        child: RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double maxWidth = constraints.maxWidth;
              final bool isLargeScreen = maxWidth >= 380;
              final bool isCompact = maxWidth < 340;

              final double charmSize = isCompact ? 30.0 : (isLargeScreen ? 34.0 : 32.0);
              final double iconSize = isCompact ? 16.0 : (isLargeScreen ? 18.0 : 17.0);
              final double fontSize = isCompact ? 10.0 : (isLargeScreen ? 11.0 : 11.0);
              final double hPad = isCompact ? 7.0 : (isLargeScreen ? 12.0 : 10.0);
              final double vPad = isCompact ? 5.0 : (isLargeScreen ? 6.0 : 5.5);
              final double dividerMargin = isCompact ? 2.5 : (isLargeScreen ? 4.5 : 3.5);
              final double iconTextGap = isCompact ? 3.0 : 4.0;

              final items = <Widget>[
                _DockItem(
                  isNight: isNight,
                  iconData: Icons.backpack_rounded,
                  iconColor: isNight ? PokoPalette.amber_300 : PokoPalette.amber_600,
                  medallionColors: isNight
                      ? [
                          PokoPalette.amber_900.withValues(alpha: 0.55),
                          PokoPalette.amber_800.withValues(alpha: 0.35),
                        ]
                      : const [PokoPalette.amber_50, PokoPalette.amber_200],
                  medallionRim: isNight
                      ? PokoPalette.amber_500.withValues(alpha: 0.35)
                      : PokoPalette.amber_200,
                  glowColor: PokoPalette.amber_500,
                  label: '奇妙背包',
                  onTap: onBackpackTap,
                  charmSize: charmSize,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  hPad: hPad,
                  vPad: vPad,
                  iconTextGap: iconTextGap,
                ),
                _DockItem(
                  isNight: isNight,
                  iconData: Icons.checkroom_rounded,
                  iconColor: isNight ? PokoPalette.violet_200 : PokoPalette.violet_600,
                  medallionColors: isNight
                      ? [
                          PokoPalette.violet_800.withValues(alpha: 0.52),
                          PokoPalette.indigo_shadow.withValues(alpha: 0.45),
                        ]
                      : const [PokoPalette.violet_50, PokoPalette.violet_200],
                  medallionRim: isNight
                      ? PokoPalette.violet_400.withValues(alpha: 0.35)
                      : PokoPalette.violet_200,
                  glowColor: PokoPalette.violet_500,
                  label: '装扮小窝',
                  onTap: onWardrobeTap,
                  charmSize: charmSize,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  hPad: hPad,
                  vPad: vPad,
                  iconTextGap: iconTextGap,
                ),
                _DockItem(
                  isNight: isNight,
                  iconData: Icons.auto_awesome_rounded,
                  iconColor: isNight ? PokoPalette.pink_200 : PokoPalette.rose_500,
                  medallionColors: isNight
                      ? [
                          PokoPalette.rose_900.withValues(alpha: 0.52),
                          PokoPalette.violet_900.withValues(alpha: 0.38),
                        ]
                      : const [PokoPalette.pink_100, PokoPalette.rose_200],
                  medallionRim: isNight
                      ? PokoPalette.rose_400.withValues(alpha: 0.35)
                      : PokoPalette.rose_200,
                  glowColor: PokoPalette.rose_400,
                  label: '专属绝活',
                  onTap: onActionTap,
                  charmSize: charmSize,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  hPad: hPad,
                  vPad: vPad,
                  iconTextGap: iconTextGap,
                ),
              ];

              final children = <Widget>[];
              for (var i = 0; i < items.length; i++) {
                if (i > 0) {
                  children.add(Container(
                    width: 1,
                    height: isCompact ? 18 : 22,
                    margin: EdgeInsets.symmetric(horizontal: dividerMargin),
                    color: isNight
                        ? t.border.withValues(alpha: 0.45)
                        : PokoPalette.amber_200.withValues(alpha: 0.65),
                  ));
                }
                children.add(items[i]);
              }

              if (onVoiceChatTap != null) {
                children.add(SizedBox(width: isCompact ? 5.0 : 8.0));
                children.add(
                  _VoiceCtaPill(
                    isNight: isNight,
                    isCompact: isCompact,
                    isLargeScreen: isLargeScreen,
                    fontSize: fontSize,
                    iconTextGap: iconTextGap,
                    onTap: onVoiceChatTap!,
                  ),
                );
              }

              return Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragEnd: (details) {
                    if (details.primaryVelocity != null &&
                        details.primaryVelocity! < -50) {
                      HapticService.light();
                      onBackpackTap();
                    }
                  },
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 6 : (isLargeScreen ? 9 : 7),
                      isCompact ? 4 : 5,
                      isCompact ? 6 : (isLargeScreen ? 9 : 7),
                      isCompact ? 5 : (isLargeScreen ? 6.5 : 5.5),
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isNight
                            ? [
                                t.surface.withValues(alpha: 0.95),
                                PokoPalette.night_deep.withValues(alpha: 0.95),
                              ]
                            : [
                                PokoPalette.cream.withValues(alpha: 0.97),
                                PokoPalette.glow_soft.withValues(alpha: 0.95),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.xl),
                      border: Border.all(
                        color: isNight
                            ? PokoPalette.violet_600.withValues(alpha: 0.42)
                            : PokoPalette.amber_200,
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isNight ? PokoTokens.night.shadow : PokoPalette.amber_900)
                              .withValues(alpha: isNight ? 0.48 : 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 顶部精致上滑提示条（支持整条底栏上滑打开奇妙背包）
                        Container(
                          width: 24,
                          height: 2.5,
                          margin: const EdgeInsets.only(bottom: 3),
                          decoration: BoxDecoration(
                            color: isNight
                                ? PokoPalette.night_border.withValues(alpha: 0.9)
                                : PokoPalette.amber_200.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: children,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 浮动坞左侧三个常规入口：柔和粉彩珐琅圆章 + 清晰文字
class _DockItem extends StatelessWidget {
  final bool isNight;
  final IconData iconData;
  final Color iconColor;
  final List<Color> medallionColors;
  final Color medallionRim;
  final Color glowColor;
  final String label;
  final VoidCallback onTap;
  final double charmSize;
  final double iconSize;
  final double fontSize;
  final double hPad;
  final double vPad;
  final double iconTextGap;

  const _DockItem({
    required this.isNight,
    required this.iconData,
    required this.iconColor,
    required this.medallionColors,
    required this.medallionRim,
    required this.glowColor,
    required this.label,
    required this.onTap,
    required this.charmSize,
    required this.iconSize,
    required this.fontSize,
    required this.hPad,
    required this.vPad,
    required this.iconTextGap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);

    return Flexible(
      child: BouncyTouchFeedback(
        scaleDown: 0.92,
        onTap: () {
          HapticService.light();
          onTap();
        },
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PokoRadius.md),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: charmSize,
                height: charmSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: medallionColors,
                  ),
                  border: Border.all(
                    color: medallionRim.withValues(alpha: isNight ? 0.6 : 0.85),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: isNight ? 0.24 : 0.14),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  iconData,
                  size: iconSize,
                  color: iconColor,
                ),
              ),
              SizedBox(height: iconTextGap),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  height: 1.15,
                  color: isNight ? t.textPrimary : PokoPalette.amber_900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 右侧珠宝感「AI语聊」主按钮：与左侧三项等高齐平、比例协调
class _VoiceCtaPill extends StatelessWidget {
  final bool isNight;
  final bool isCompact;
  final bool isLargeScreen;
  final double fontSize;
  final double iconTextGap;
  final VoidCallback onTap;

  const _VoiceCtaPill({
    required this.isNight,
    required this.isCompact,
    required this.isLargeScreen,
    required this.fontSize,
    required this.iconTextGap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeSize = isCompact ? 28.0 : (isLargeScreen ? 30.0 : 29.0);
    return BouncyTouchFeedback(
      scaleDown: 0.92,
      onTap: () {
        HapticService.light();
        onTap();
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 11.0 : (isLargeScreen ? 15.0 : 13.0),
          vertical: isCompact ? 5.5 : 6.5,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: PokoPalette.brandGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(PokoRadius.lg),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.30),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: PokoPalette.indigo_500.withValues(alpha: isNight ? 0.44 : 0.30),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _waveBar(7),
                const SizedBox(width: 2.5),
                Container(
                  width: badgeSize,
                  height: badgeSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                  child: Icon(
                    Icons.mic_rounded,
                    size: isCompact ? 16 : 17,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 2.5),
                _waveBar(7),
              ],
            ),
            SizedBox(height: iconTextGap),
            Text(
              'AI语聊',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.2,
                height: 1.15,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _waveBar(double height) {
    return Container(
      width: 2,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(1.5),
      ),
    );
  }
}
