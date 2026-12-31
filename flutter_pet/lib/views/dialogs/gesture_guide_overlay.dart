import 'package:flutter/material.dart';

import '../../theme/poko_theme.dart';

/// 首次启动手势引导。
///
/// 波可有 11 个部位级手势（耳朵 / 鼻子 / 下巴 / 尾巴 / 肉垫…）、双击转圈、
/// 长按躲猫猫、慢速抚摸、拖拽、捏合缩放、双击地板呼唤、长按招手，
/// 但此前一个提示都没有 —— 玩家多半只会点一下。首启用这一层把核心手势讲清楚。
class GestureGuideOverlay extends StatelessWidget {
  final bool isNight;
  final VoidCallback onDismiss;

  const GestureGuideOverlay({
    super.key,
    required this.isNight,
    required this.onDismiss,
  });

  static const List<Map<String, String>> _tips = <Map<String, String>>[
    {
      'emoji': '👆',
      'title': '轻点身体不同部位',
      'desc': '耳朵、鼻子、下巴、尾巴……每个部位反应都不同',
    },
    {
      'emoji': '⭕',
      'title': '双击转圈 · 长按躲猫猫',
      'desc': '双击开心转圈；按住它玩躲猫猫',
    },
    {
      'emoji': '🤚',
      'title': '慢慢抚摸会打呼噜',
      'desc': '慢慢拂过会呼噜；拎起来能拖到窝垫上',
    },
    {
      'emoji': '🪵',
      'title': '双击地板把它叫过来',
      'desc': '双击呼唤 · 长按招手 · 双指缩放',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    // ⚠️ 整层 IgnorePointer：引导只负责「讲清楚」，绝不拦截触摸。
    // 玩家读完后随便点一下（背景监听会收到这次按下）就自动收起，
    // 不会像弹窗那样把整屏交互锁死。
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
        // 遮罩从 0.58 降到 0.30，并把卡片沉到屏幕下半部：
        // 原来整屏压暗 + 卡片居中，把宠物和房间全盖住了 ——
        // 而这层引导讲的正是「怎么摸这只猫」，主角不能被遮。
        color: PokoPalette.ink.withValues(alpha: 0.26),
        // 卡片放到**顶岛下方**而不是居中/贴底：宠物在中下部，
        // 居中会把它整个盖住，贴底会盖住就餐角和底栏。
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.fromLTRB(
          PokoSpacing.xl, 76, PokoSpacing.xl, PokoSpacing.xl),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(PokoSpacing.lg),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(PokoRadius.xl),
            boxShadow: PokoShadow.layer(t.shadow),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🐾', style: TextStyle(fontSize: PokoFont.headline)),
                  const SizedBox(width: PokoSpacing.sm),
                  Expanded(
                    child: Text(
                      '和波可打招呼的方式',
                      style: TextStyle(
                        fontSize: PokoFont.bodyLg,
                        fontWeight: FontWeight.bold,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PokoSpacing.sm),
              for (final tip in _tips)
                Padding(
                  padding: const EdgeInsets.only(bottom: PokoSpacing.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip['emoji']!,
                        style: const TextStyle(fontSize: PokoFont.bodyLg),
                      ),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tip['title']!,
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              tip['desc']!,
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                height: 1.3,
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: PokoSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: PokoSpacing.sm),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: PokoPalette.brandGradient,
                  ),
                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                ),
                child: const Center(
                  child: Text(
                    '轻触任意位置开始互动 ✨',
                    style: TextStyle(
                      fontSize: PokoFont.body,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
