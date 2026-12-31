import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 房间里缓缓漂浮的可互动小精灵：
/// - 白天：两枚虹彩透明小泡泡，轻戳「啪」地破开掉金币与亲密度；
/// - 夜晚：两盏温柔呼吸的小萤火虫，轻触收集星光。
///
/// 完全自管理重生定时器与显示状态，复用外部 [idleAnimation]，
/// 不新增控制器，也不会触发主界面整树重建。
class InteractiveRoomOrbs extends StatefulWidget {
  final bool isNight;
  final Size screenSize;
  final double floorTop;
  final Animation<double> idleAnimation;
  final void Function(Offset pos, bool isNight) onOrbCaught;

  const InteractiveRoomOrbs({
    super.key,
    required this.isNight,
    required this.screenSize,
    required this.floorTop,
    required this.idleAnimation,
    required this.onOrbCaught,
  });

  @override
  State<InteractiveRoomOrbs> createState() => _InteractiveRoomOrbsState();
}

class _InteractiveRoomOrbsState extends State<InteractiveRoomOrbs> {
  final List<bool> _visible = <bool>[true, true];
  final List<Timer?> _respawnTimers = <Timer?>[null, null];

  @override
  void dispose() {
    for (final timer in _respawnTimers) {
      timer?.cancel();
    }
    super.dispose();
  }

  void _catchOrb(int index, Offset pos) {
    if (!_visible[index]) return;
    setState(() => _visible[index] = false);
    widget.onOrbCaught(pos, widget.isNight);
    _respawnTimers[index]?.cancel();
    _respawnTimers[index] = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _visible[index] = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.screenSize.width;
    // 两枚漂浮物分布在中上房间的两侧开阔区，避开顶栏双岛与底部浮动栏
    final bases = <Offset>[
      Offset(w * 0.24, math.max(126.0, widget.floorTop - 52.0)),
      Offset(w * 0.78, math.max(148.0, widget.floorTop + 26.0)),
    ];

    return AnimatedBuilder(
      animation: widget.idleAnimation,
      builder: (context, _) {
        final t = widget.idleAnimation.value * 2 * math.pi;
        return Stack(
          children: List.generate(bases.length, (i) {
            final base = bases[i];
            final phase = i * 2.1;
            final dx = math.sin(t + phase) * 14.0;
            final dy = math.cos(t * 2 + phase) * 9.0;
            final center = Offset(
              (base.dx + dx).clamp(28.0, math.max(28.0, w - 28.0)),
              base.dy + dy,
            );
            final shown = _visible[i];
            return Positioned(
              key: ValueKey('interactive_room_orb_$i'),
              left: center.dx - 18,
              top: center.dy - 18,
              child: IgnorePointer(
                ignoring: !shown,
                child: AnimatedScale(
                  scale: shown ? 1.0 : 0.0,
                  duration: PokoDuration.fast,
                  curve: PokoCurves.playful,
                  child: AnimatedOpacity(
                    opacity: shown ? 1.0 : 0.0,
                    duration: PokoDuration.fast,
                    child: Semantics(
                      button: true,
                      label: widget.isNight ? '轻触小萤火虫' : '轻触漂浮泡泡',
                      child: BouncyTouchFeedback(
                        scaleDown: 0.78,
                        onTap: () => _catchOrb(i, center),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: CustomPaint(
                            painter: _RoomOrbPainter(
                              isNight: widget.isNight,
                              pulse: 0.5 + 0.5 * math.sin(t * 3 + phase),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _RoomOrbPainter extends CustomPainter {
  final bool isNight;
  final double pulse;

  const _RoomOrbPainter({
    required this.isNight,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    if (isNight) {
      // 夜晚温柔呼吸的小萤火虫
      final glowRadius = 12.0 + pulse * 4.5;
      canvas.drawCircle(
        center,
        glowRadius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              PokoPalette.yellow_200.withValues(alpha: 0.65 + pulse * 0.25),
              PokoPalette.amber_300.withValues(alpha: 0.22),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: center, radius: glowRadius)),
      );
      canvas.drawCircle(
        center,
        3.6 + pulse * 0.8,
        Paint()..color = PokoPalette.cream,
      );
      return;
    }

    // 白天晶莹虹彩肥皂泡泡
    final r = 10.5 + pulse * 1.1;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            Colors.white.withValues(alpha: 0.52),
            PokoPalette.sky_100.withValues(alpha: 0.26),
            PokoPalette.pink_200.withValues(alpha: 0.28),
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    // 左上角高光月牙
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(-3.8, -4.0),
        width: 4.8,
        height: 2.6,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    // 右下角微小虹彩反光
    canvas.drawCircle(
      center + const Offset(4.2, 4.4),
      1.3,
      Paint()..color = PokoPalette.pink_200.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(covariant _RoomOrbPainter old) =>
      old.isNight != isNight || (old.pulse - pulse).abs() > 0.02;
}
