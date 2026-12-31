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
      'desc': '耳朵、鼻子、下巴、尾巴、肉垫、肚皮……每个部位的反应都不一样',
    },
    {
      'emoji': '⭕',
      'title': '双击转圈 · 长按躲猫猫',
      'desc': '双击波可会开心转圈；按住它会捂眼跟你玩躲猫猫',
    },
    {
      'emoji': '🤚',
      'title': '慢慢抚摸会打呼噜',
      'desc': '在它身上慢慢拂过就会呼噜呼噜；拎起来可以拖到窝垫上踩奶',
    },
    {
      'emoji': '🪵',
      'title': '双击地板把它叫过来',
      'desc': '双击空地板 = 呼唤；长按地板 = 招手即来；双指可以缩放大小',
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
        color: PokoPalette.ink.withValues(alpha: 0.58),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: PokoSpacing.xl),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(PokoSpacing.xl),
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
                  const Text('🐾', style: TextStyle(fontSize: PokoFont.display)),
                  const SizedBox(width: PokoSpacing.sm),
                  Expanded(
                    child: Text(
                      '和波可打招呼的方式',
                      style: TextStyle(
                        fontSize: PokoFont.title,
                        fontWeight: FontWeight.bold,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PokoSpacing.md),
              for (final tip in _tips)
                Padding(
                  padding: const EdgeInsets.only(bottom: PokoSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip['emoji']!,
                        style: const TextStyle(fontSize: PokoFont.headline),
                      ),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tip['title']!,
                              style: TextStyle(
                                fontSize: PokoFont.body,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            const SizedBox(height: PokoSpacing.xxs),
                            Text(
                              tip['desc']!,
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                height: 1.35,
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
