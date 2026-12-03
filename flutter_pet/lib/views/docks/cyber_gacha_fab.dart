import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 独立发光微动扭蛋机悬浮球 (Cyber Gacha FAB)
/// 悬浮于右侧上方，仪式感拉满，支持微光呼吸动效与高光 SSR 保底角标
class CyberGachaFab extends StatefulWidget {
  final bool isNight;
  final VoidCallback onTap;

  const CyberGachaFab({
    super.key,
    required this.isNight,
    required this.onTap,
  });

  @override
  State<CyberGachaFab> createState() => _CyberGachaFabState();
}

class _CyberGachaFabState extends State<CyberGachaFab> with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _glowAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: PokoCurves.gentle),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);

    return BouncyTouchFeedback(
      key: const ValueKey('cyber_gacha_fab'),
      scaleDown: 0.90,
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _glowAnimation,
        builder: (context, child) {
          final scale = _glowAnimation.value;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // 1. 底层极克制呼吸微光
              Container(
                width: 48 * scale,
                height: 48 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      PokoPalette.violet_500.withValues(alpha: widget.isNight ? 0.24 : 0.14),
                      PokoPalette.sky_500.withValues(alpha: widget.isNight ? 0.12 : 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),

              // 2. 主体极简毛玻璃水晶扭蛋球（矢量图标替代塑料 Emoji）
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: widget.isNight
                        ? [t.surfaceAlt, t.accentAlt]
                        : const [PokoPalette.violet_50, PokoPalette.blue_50],
                  ),
                  border: Border.all(
                    color: PokoPalette.violet_500.withValues(alpha: widget.isNight ? 0.55 : 0.45),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: PokoPalette.violet_500.withValues(alpha: widget.isNight ? 0.25 : 0.16),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: PokoFont.headline,
                    color: widget.isNight ? PokoPalette.violet_400 : PokoPalette.violet_500,
                  ),
                ),
              ),

              // 3. 极简克制微型标签
              Positioned(
                bottom: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: widget.isNight ? PokoPalette.slate_900 : PokoPalette.violet_500,
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: Border.all(
                      color: widget.isNight
                          ? PokoPalette.violet_400.withValues(alpha: 0.6)
                          : Colors.white,
                      width: 0.9,
                    ),
                  ),
                  child: const Text(
                    '扭蛋',
                    style: TextStyle(
                      fontSize: PokoFont.micro,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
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
