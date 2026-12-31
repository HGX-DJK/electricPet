import 'dart:math' as math;
import '../../theme/poko_theme.dart';
import 'package:flutter/material.dart';
import '../../widgets/bouncy_touch_feedback.dart';
import '../../models/weather_model.dart';
import '../habitat/ambient_effects.dart';
import '../habitat/light_spec.dart';

/// 舒睡暖垫羽绒被绗缝暗纹绘制器 (Quilting Diamond Stitches)
class BlanketQuiltPainter extends CustomPainter {
  final bool isNight;
  const BlanketQuiltPainter({required this.isNight});

  @override
  void paint(Canvas canvas, Size size) {
    final stitchPaint = Paint()
      ..color = (isNight ? const Color(0xFFC4B5FD) : Colors.white).withValues(alpha: 0.24)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const step = 22.0;
    for (double x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, 12), Offset(x + size.height, size.height), stitchPaint);
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 12), stitchPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BlanketQuiltPainter oldDelegate) => oldDelegate.isNight != isNight;
}

/// 顶部浪漫温馨小串灯：沿墙顶石膏线垂挂的一串小灯泡（白天晶莹，夜晚散发微黄暖芒，轻触闪耀）
class FairyLightsRow extends StatelessWidget {
  final bool isNight;
  final VoidCallback onTap;

  const FairyLightsRow({
    super.key,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.97,
      onTap: onTap,
      child: SizedBox(
        height: 24,
        width: double.infinity,
        child: CustomPaint(
          painter: _FairyLightsPainter(isNight: isNight),
        ),
      ),
    );
  }
}

/// 串灯画笔：一根自然下垂的电线 + 5 颗小灯泡（夜里带暖芒光晕）。
class _FairyLightsPainter extends CustomPainter {
  const _FairyLightsPainter({required this.isNight});

  final bool isNight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final wireColor = (isNight ? PokoPalette.slate_800 : PokoPalette.amber_900)
        .withValues(alpha: isNight ? 0.55 : 0.42);
    final wire = Paint()
      ..color = wireColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    const bulbCount = 5;
    final span = size.width / bulbCount;
    final path = Path()..moveTo(0, 3);
    for (int i = 0; i < bulbCount; i++) {
      final x0 = i * span;
      path.quadraticBezierTo(x0 + span / 2, 15, x0 + span, 3);
    }
    canvas.drawPath(path, wire);

    for (int i = 0; i < bulbCount; i++) {
      final cx = i * span + span / 2;
      const cy = 10.5;
      if (isNight) {
        canvas.drawCircle(
          Offset(cx, cy + 2),
          9,
          Paint()
            ..color = PokoPalette.yellow_300.withValues(alpha: 0.30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      // 灯头
      canvas.drawRect(
        Rect.fromLTWH(cx - 1.6, cy - 3.5, 3.2, 3),
        Paint()..color = wireColor,
      );
      // 灯泡
      canvas.drawOval(
        Rect.fromLTWH(cx - 3.2, cy - 1, 6.4, 8),
        Paint()..color = isNight ? PokoPalette.yellow_200 : PokoPalette.amber_100,
      );
      // 高光
      canvas.drawOval(
        Rect.fromLTWH(cx - 1.6, cy + 0.5, 2.2, 3),
        Paint()..color = Colors.white.withValues(alpha: isNight ? 0.75 : 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FairyLightsPainter oldDelegate) =>
      oldDelegate.isNight != isNight;
}

/// 墙面拍立得相框 (初遇温馨纪念，轻触阻尼微晃与触感微缩放)
class PolaroidFrame extends StatelessWidget {
  final bool isNight;
  final double photoAngle;
  final VoidCallback onTap;

  const PolaroidFrame({
    super.key,
    required this.isNight,
    required this.photoAngle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: onTap,
      child: AnimatedRotation(
        turns: photoAngle / (2 * math.pi),
        duration: PokoDuration.lazy,
        curve: PokoCurves.playful,
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 6),
          decoration: BoxDecoration(
            color: isNight ? const Color(0xFF241D49) : PokoPalette.cream,
            borderRadius: BorderRadius.circular(PokoRadius.xs),
            border: Border.all(
              color: isNight ? PokoPalette.indigo_500.withValues(alpha: 0.32) : PokoPalette.amber_200,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: PokoLight.umbra.withValues(alpha: isNight ? 0.44 : 0.16),
                blurRadius: 9,
                offset: const Offset(1.4, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 和纸胶带（带微微半透明斜切质感）
              Transform.rotate(
                angle: -0.05,
                child: Container(
                  width: 22,
                  height: 5,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        PokoPalette.pink_300.withValues(alpha: 0.85),
                        PokoPalette.rose_300.withValues(alpha: 0.88),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              // 照片内框（带温润胶片晕角）
              Container(
                width: 44,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isNight
                        ? const [Color(0xFF1A143A), Color(0xFF120D28)]
                        : const [PokoPalette.blue_50, PokoPalette.amber_50],
                  ),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: (isNight ? Colors.white : PokoPalette.amber_200).withValues(alpha: 0.35),
                    width: 0.7,
                  ),
                ),
                child: const Center(
                  child: Text('🐾❤️', style: TextStyle(fontSize: PokoFont.body)),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Day 1 · 相遇',
                style: TextStyle(
                  fontSize: PokoFont.nano,
                  fontWeight: FontWeight.w600,
                  color: isNight ? PokoPalette.slate_300 : PokoPalette.slate_500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 落地阴影：让家具"站"在地板上，而不是浮在画面上。
class FloorContactShadow extends StatelessWidget {
  final double width;
  final double height;
  final bool isNight;

  const FloorContactShadow({
    super.key,
    required this.width,
    required this.isNight,
    this.height = 9,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.elliptical(width / 2, height / 2)),
          boxShadow: [
            BoxShadow(
              color: PokoLight.umbra.withValues(alpha: isNight ? 0.52 : 0.28),
              blurRadius: 6,
              spreadRadius: 1.5,
              offset: const Offset(1, 2),
            ),
          ],
        ),
      ),
    );
  }
}

/// 插画房里的家具小字标：柔和磨砂暖奶油微胶囊，保证在深浅木地板上都清晰易读。
class FloorItemLabel extends StatelessWidget {
  final String text;
  final bool isNight;
  final Color? color;

  const FloorItemLabel({
    super.key,
    required this.text,
    required this.isNight,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: isNight
            ? PokoPalette.night_surface.withValues(alpha: 0.84)
            : PokoPalette.cream.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(PokoRadius.pill),
        border: Border.all(
          color: isNight
              ? PokoPalette.night_border.withValues(alpha: 0.8)
              : PokoPalette.amber_200.withValues(alpha: 0.85),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: PokoLight.umbra.withValues(alpha: isNight ? 0.30 : 0.08),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: PokoFont.microSm,
          fontWeight: FontWeight.bold,
          height: 1.15,
          color: color ?? (isNight ? PokoPalette.amber_100 : PokoPalette.amber_900),
        ),
      ),
    );
  }
}

/// 软装家具 1：萌宠有机猫草盆栽 (轻触轻摇，散发清香与青草粒子)
///
/// [blended] 为 true 时走"插画房"外观：只有花盆 + 落地阴影 + 柔和微胶囊字标。
class CatGrassPlanter extends StatelessWidget {
  final bool isNight;
  final double plantTilt;
  final VoidCallback onTap;
  final bool blended;
  final Animation<double>? idleAnimation;

  const CatGrassPlanter({
    super.key,
    required this.isNight,
    required this.plantTilt,
    required this.onTap,
    this.blended = false,
    this.idleAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final plant = _buildPlant();
    return BouncyTouchFeedback(
      scaleDown: 0.92,
      onTap: onTap,
      child: Transform.rotate(
        angle: plantTilt,
        origin: const Offset(0, 24),
        child: blended ? _buildBlended(plant) : _buildCarded(plant),
      ),
    );
  }

  /// 插画房：花盆直接立在地板上。
  Widget _buildBlended(Widget plant) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        plant,
        FloorContactShadow(width: 42, isNight: isNight, height: 7),
        const SizedBox(height: 2),
        FloorItemLabel(text: '猫草', isNight: isNight),
      ],
    );
  }

  /// 无插画底图的场景：保留原来的界面卡片外壳。
  Widget _buildCarded(Widget plant) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isNight ? PokoPalette.night_surface : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        border: Border.all(
          color: isNight ? PokoPalette.emerald_500.withValues(alpha: 0.6) : PokoPalette.emerald_200,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: PokoPalette.emerald_500.withValues(alpha: isNight ? 0.22 : 0.16),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          plant,
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: isNight ? const Color(0xFF065F46) : PokoPalette.emerald_100,
              borderRadius: BorderRadius.circular(PokoRadius.xs),
            ),
            child: Text(
              '猫草',
              style: TextStyle(
                fontSize: PokoFont.micro,
                fontWeight: FontWeight.bold,
                color: isNight ? PokoPalette.emerald_200 : PokoPalette.emerald_700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 手绘多层次猫草盆栽 (带微风摇曳的 7 片翠绿麦苗 + 奶油陶土盆 + 小肉垫徽章)
  Widget _buildPlant() {
    return SizedBox(
      width: 44,
      height: 40,
      child: CustomPaint(
        painter: _CatGrassPainter(
          isNight: isNight,
          sway: idleAnimation,
        ),
      ),
    );
  }
}

/// 精致手绘猫草盆栽画笔（替代重叠生硬的 emoji 组合）
class _CatGrassPainter extends CustomPainter {
  final bool isNight;
  final Animation<double>? sway;

  _CatGrassPainter({required this.isNight, this.sway}) : super(repaint: sway);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = (sway?.value ?? 0.0) * 2 * math.pi;

    // 7 株层次分明的鲜嫩猫草叶片（从后到前绘制，随微风轻轻摇曳）
    const blades = <({double bx, double tipX, double tipY, double width, double phase, bool dark})>[
      (bx: 0.30, tipX: 0.10, tipY: 0.18, width: 3.6, phase: 0.2, dark: true),
      (bx: 0.70, tipX: 0.90, tipY: 0.22, width: 3.6, phase: 1.5, dark: true),
      (bx: 0.44, tipX: 0.34, tipY: 0.04, width: 3.8, phase: 0.7, dark: true),
      (bx: 0.58, tipX: 0.68, tipY: 0.08, width: 3.8, phase: 2.1, dark: true),
      (bx: 0.36, tipX: 0.20, tipY: 0.14, width: 3.2, phase: 1.1, dark: false),
      (bx: 0.50, tipX: 0.52, tipY: 0.02, width: 3.6, phase: 0.0, dark: false),
      (bx: 0.64, tipX: 0.80, tipY: 0.16, width: 3.2, phase: 2.6, dark: false),
    ];

    for (final b in blades) {
      final swayDx = math.sin(t + b.phase) * 2.1;
      final start = Offset(w * b.bx, h * 0.60);
      final tip = Offset(w * b.tipX + swayDx, h * b.tipY);
      final ctrl = Offset((start.dx + tip.dx) / 2, h * 0.28);
      final path = Path()
        ..moveTo(start.dx - b.width / 2, start.dy)
        ..quadraticBezierTo(ctrl.dx - b.width * 0.35, ctrl.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(ctrl.dx + b.width * 0.35, ctrl.dy, start.dx + b.width / 2, start.dy)
        ..close();
      final color = b.dark
          ? (isNight ? PokoPalette.emerald_700 : PokoPalette.emerald_600)
          : (isNight ? PokoPalette.emerald_500 : PokoPalette.emerald_400);
      canvas.drawPath(path, Paint()..color = color);
    }

    // 肥沃土壤椭圆表层
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h * 0.58), width: w * 0.68, height: h * 0.16),
      Paint()..color = isNight ? PokoPalette.slate_900 : PokoPalette.amber_900,
    );

    // 陶瓷花盆主体
    final potPath = Path()
      ..moveTo(w * 0.14, h * 0.56)
      ..lineTo(w * 0.86, h * 0.56)
      ..lineTo(w * 0.77, h * 0.96)
      ..quadraticBezierTo(w * 0.50, h * 1.00, w * 0.23, h * 0.96)
      ..close();
    canvas.drawPath(
      potPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isNight
              ? const [PokoPalette.slate_700, PokoPalette.slate_600, PokoPalette.slate_800]
              : const [PokoPalette.amber_200, PokoPalette.cream, PokoPalette.amber_300],
        ).createShader(Rect.fromLTWH(w * 0.14, h * 0.56, w * 0.72, h * 0.44)),
    );
    canvas.drawPath(
      potPath,
      Paint()
        ..color = isNight ? PokoPalette.slate_500 : PokoPalette.amber_600.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // 花盆圆润上沿
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.11, h * 0.52, w * 0.78, h * 0.12),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..color = isNight ? PokoPalette.slate_600 : PokoPalette.amber_100,
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..color = isNight ? PokoPalette.slate_500 : PokoPalette.amber_600.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // 盆身小肉垫装饰点
    final pawColor = isNight ? PokoPalette.emerald_300.withValues(alpha: 0.7) : PokoPalette.amber_700.withValues(alpha: 0.55);
    canvas.drawCircle(Offset(w * 0.50, h * 0.80), 2.1, Paint()..color = pawColor);
    canvas.drawCircle(Offset(w * 0.44, h * 0.74), 0.95, Paint()..color = pawColor);
    canvas.drawCircle(Offset(w * 0.50, h * 0.72), 0.95, Paint()..color = pawColor);
    canvas.drawCircle(Offset(w * 0.56, h * 0.74), 0.95, Paint()..color = pawColor);
  }

  @override
  bool shouldRepaint(covariant _CatGrassPainter old) =>
      old.isNight != isNight || old.sway != sway;
}

/// 软装家具 2：原木剑麻猫抓柱 (磨爪解压，轻触咔嚓磨爪与木屑火花)
///
/// [blended] 为 true 时走"插画房"外观：原木 + 落地阴影 + 小字标，不套白卡片。
class CatScratchingPost extends StatelessWidget {
  final bool isNight;
  final double postWiggle;
  final VoidCallback onTap;
  final bool blended;

  const CatScratchingPost({
    super.key,
    required this.isNight,
    required this.postWiggle,
    required this.onTap,
    this.blended = false,
  });

  @override
  Widget build(BuildContext context) {
    final isScratching = postWiggle.abs() > 0.1;
    return BouncyTouchFeedback(
      scaleDown: 0.95,
      onTap: onTap,
      child: Transform.translate(
        offset: Offset(postWiggle, 0),
        child: Transform.scale(
          scaleX: 1.0 + (postWiggle.abs() * 0.04),
          scaleY: 1.0 - (postWiggle.abs() * 0.03),
          child: blended ? _buildBlended(isScratching) : _buildCarded(isScratching),
        ),
      ),
    );
  }

  /// 插画房：画出来的剑麻立柱（底座 + 缠绳柱身 + 顶层小平台），直接立在地板上。
  Widget _buildBlended(bool isScratching) {
    final woodLight = isNight ? const Color(0xFF6B4F38) : const Color(0xFFE7C9A0);
    final woodDark = isNight ? const Color(0xFF4A3626) : const Color(0xFFC99E6B);
    final woodEdge = isNight ? PokoPalette.amber_900 : PokoPalette.amber_700;
    final ropeLight = isNight ? PokoPalette.slate_500 : PokoPalette.amber_100;
    final ropeDark = isNight ? PokoPalette.slate_700 : PokoPalette.amber_300;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 44,
          height: 54,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // 实木底座
              Positioned(
                bottom: 0,
                child: Container(
                  width: 42,
                  height: 11,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [woodLight, woodDark],
                    ),
                    borderRadius: const BorderRadius.all(Radius.elliptical(21, 5.5)),
                    border: Border.all(color: woodEdge, width: 1.0),
                  ),
                ),
              ),
              // 缠满剑麻绳的柱身
              Positioned(
                bottom: 6,
                child: Container(
                  width: 15,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [ropeDark, ropeLight, ropeDark],
                    ),
                    borderRadius: BorderRadius.circular(PokoRadius.xs),
                    border: Border.all(color: woodEdge, width: 1.0),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(
                      6,
                      (i) => Container(
                        height: 1.0,
                        color: Colors.black.withValues(alpha: isNight ? 0.30 : 0.18),
                      ),
                    ),
                  ),
                ),
              ),
              // 顶层小平台
              Positioned(
                top: 0,
                child: Container(
                  width: 38,
                  height: 13,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [woodLight, woodDark],
                    ),
                    borderRadius: const BorderRadius.all(Radius.elliptical(19, 6.5)),
                    border: Border.all(color: woodEdge, width: 1.0),
                  ),
                ),
              ),
              // 悬垂小毛球玩具（随柱子晃动摆动）
              Positioned(
                top: 11,
                right: 3,
                child: Transform.rotate(
                  angle: (postWiggle * 0.18).clamp(-0.55, 0.55),
                  alignment: Alignment.topCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 1.1,
                        height: 12,
                        color: woodEdge.withValues(alpha: 0.7),
                      ),
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-0.3, -0.3),
                            colors: isNight
                                ? const [PokoPalette.pink_200, PokoPalette.pink_400]
                                : const [PokoPalette.cream, PokoPalette.pink_300],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: PokoPalette.pink_400.withValues(alpha: 0.35),
                              blurRadius: 3,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 磨爪时的小爪印
              if (isScratching)
                const Positioned(
                  top: -2,
                  right: -2,
                  child: Text('🐾', style: TextStyle(fontSize: PokoFont.small)),
                ),
            ],
          ),
        ),
        FloorContactShadow(width: 48, isNight: isNight, height: 8),
        const SizedBox(height: 2),
        FloorItemLabel(
          text: isScratching ? '解压中' : '磨爪',
          isNight: isNight,
          color: isScratching ? PokoPalette.amber_600 : null,
        ),
      ],
    );
  }

  /// 无插画底图的场景：保留原来的界面卡片外壳。
  Widget _buildCarded(bool isScratching) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isNight
            ? (isScratching ? const Color(0xFF2C2250) : PokoPalette.night_surface)
            : (isScratching ? PokoPalette.yellow_100 : Colors.white.withValues(alpha: 0.96)),
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        border: Border.all(
          color: isScratching
              ? PokoPalette.amber_500
              : (isNight ? PokoPalette.amber_500.withValues(alpha: 0.6) : PokoPalette.amber_200),
          width: isScratching ? 2.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: PokoPalette.amber_500.withValues(alpha: isScratching ? 0.38 : (isNight ? 0.22 : 0.14)),
            blurRadius: isScratching ? 14 : 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(isScratching ? '🐾' : '🪵', style: const TextStyle(fontSize: PokoFont.display)),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: isScratching
                  ? PokoPalette.amber_500
                  : (isNight ? PokoPalette.amber_900 : PokoPalette.amber_100),
              borderRadius: BorderRadius.circular(PokoRadius.xs),
            ),
            child: Text(
              isScratching ? '解压中' : '磨爪',
              style: TextStyle(
                fontSize: PokoFont.microSm,
                fontWeight: FontWeight.bold,
                color: isScratching
                    ? Colors.white
                    : (isNight ? PokoPalette.amber_200 : PokoPalette.amber_700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 空间环境 1：法式优雅复古拱窗 (French Arch Window)
class FrenchArchWindow extends StatelessWidget {
  final bool isNight;
  final int windowWeather;
  final double windowScale;
  final VoidCallback onTap;

  const FrenchArchWindow({
    super.key,
    required this.isNight,
    required this.windowWeather,
    required this.windowScale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // 0: ☀️ 暖阳晴空, 1: 🌧️ 治愈雨季, 2: 🌸 春日落樱, 3: 🌙 浪漫星空
    final gradients = [
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PokoPalette.sky_400, PokoPalette.sky_200],
      ),
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PokoPalette.slate_600, PokoPalette.slate_400],
      ),
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PokoPalette.pink_400, PokoPalette.pink_100],
      ),
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PokoPalette.slate_900, Color(0xFF312E81)],
      ),
    ];

    final weatherTags = ['☀️ 晴空', '🌧️ 细雨', '🌸 落樱', '🌙 星夜'];

    return BouncyTouchFeedback(
      scaleDown: 0.96,
        key: const ValueKey('french_arch_window'),
      onTap: onTap,
      child: AnimatedScale(
        scale: windowScale,
        duration: PokoDuration.base,
        curve: PokoCurves.playful,
        child: Container(
          width: 86,
          height: 112,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(43), bottom: Radius.circular(6)),
            border: Border.all(
              color: isNight ? PokoPalette.indigo_700.withValues(alpha: 0.8) : PokoPalette.slate_200,
              width: 3.5,
            ),
            boxShadow: [
              BoxShadow(
                color: PokoLight.umbra.withValues(alpha: isNight ? 0.40 : 0.12),
                blurRadius: 10,
                offset: const Offset(1, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(39), bottom: Radius.circular(3)),
            child: Stack(
              children: [
                Container(decoration: BoxDecoration(gradient: gradients[windowWeather])),
                if (windowWeather == 0) ...[
                  const Positioned(top: 10, right: 10, child: Text('☀️', style: TextStyle(fontSize: PokoFont.titleSm))),
                  const Positioned(bottom: 22, left: 10, child: Text('☁️', style: TextStyle(fontSize: PokoFont.bodyMd))),
                ] else if (windowWeather == 1) ...[
                  const Positioned(top: 8, left: 12, child: Text('🌧️', style: TextStyle(fontSize: PokoFont.titleSm))),
                  Positioned(
                    bottom: 20,
                    right: 14,
                    child: Text('💧', style: TextStyle(fontSize: PokoFont.tiny, color: Colors.white.withValues(alpha: 0.8))),
                  ),
                  Positioned(
                    top: 36,
                    left: 22,
                    child: Container(
                      width: 1.5,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 55,
                    right: 28,
                    child: Container(
                      width: 1.5,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                ] else if (windowWeather == 2) ...[
                  const Positioned(top: 12, left: 10, child: Text('🌸', style: TextStyle(fontSize: PokoFont.bodyMd))),
                  const Positioned(bottom: 22, right: 10, child: Text('🌸', style: TextStyle(fontSize: PokoFont.caption))),
                ] else ...[
                  const Positioned(top: 8, right: 10, child: Text('🌙', style: TextStyle(fontSize: PokoFont.bodyMd))),
                  const Positioned(bottom: 22, left: 12, child: Text('✨', style: TextStyle(fontSize: PokoFont.caption))),
                ],
                Center(
                  child: Container(
                    width: 2.0,
                    height: double.infinity,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                Positioned(
                  top: 48,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 2.0,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                Positioned(
                  bottom: 3,
                  left: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(PokoRadius.xs),
                    ),
                    child: Center(
                      child: Text(
                        weatherTags[windowWeather],
                        style: const TextStyle(fontSize: PokoFont.micro, color: Colors.white, fontWeight: FontWeight.bold),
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

/// 空间环境 2：阳光光斑 (Sunbeam Patch - 晴空暖阳下映照在木地板上的柔和光斑 + 丁达尔浮动金尘)
class SunbeamPatch extends StatelessWidget {
  final double nestX;
  final double nestY;
  final Animation<double> idleAnimation;

  const SunbeamPatch({
    super.key,
    required this.nestX,
    required this.nestY,
    required this.idleAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      // 画布比原来的 120×62 光斑大一圈（要容纳旋转后的外接框），
      // 所以左上角要往回挪，保证光斑中心仍在原来的位置
      left: nestX + 17,
      top: nestY - 39,
      child: IgnorePointer(
        // 画笔自驱动：光斑与金尘每帧只重绘，不再重建 Container + Stack + 3 个 Text
        child: SizedBox(
          width: 150,
          height: 96,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: SunbeamPainter(idleAnimation),
            ),
          ),
        ),
      ),
    );
  }
}

/// 暖绒云朵舒睡圆垫主体 (置于猫咪身下地板，极简轻奢)
class CatRugBed extends StatelessWidget {
  final double nestX;
  final double nestY;
  final bool isNight;
  final VoidCallback onTap;

  const CatRugBed({
    super.key,
    required this.nestX,
    required this.nestY,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const rugWidth = 148.0;
    const rugHeight = 68.0;

    return Positioned(
      left: nestX - rugWidth / 2,
      top: nestY + 12.0,
      width: rugWidth,
      height: rugHeight,
      child: RepaintBoundary(
        child: BouncyTouchFeedback(
        scaleDown: 0.96,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: 2,
              child: Container(
                width: rugWidth * 0.92,
                height: rugHeight * 0.44,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.elliptical(rugWidth * 0.92 / 2, rugHeight * 0.44 / 2)),
                  boxShadow: [
                    BoxShadow(
                      color: PokoLight.penumbra.withValues(alpha: isNight ? 0.30 : 0.09),
                      blurRadius: 14,
                      offset: const Offset(1.4, 4),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: rugWidth,
              height: rugHeight,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.elliptical(rugWidth / 2, rugHeight / 2)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isNight
                      ? [const Color(0xFF2B2252).withValues(alpha: 0.55), const Color(0xFF1D1739).withValues(alpha: 0.60)]
                      : [const Color(0xFFFFFDF5).withValues(alpha: 0.68), PokoPalette.amber_100.withValues(alpha: 0.45)],
                ),
                border: Border.all(
                  color: isNight
                      ? PokoPalette.indigo_500.withValues(alpha: 0.28)
                      : PokoPalette.amber_200.withValues(alpha: 0.60),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: Opacity(
                  opacity: isNight ? 0.14 : 0.16,
                  child: Text(
                    '🐾',
                    style: TextStyle(
                      fontSize: PokoFont.titleSm,
                      color: isNight ? const Color(0xFFC7D2FE) : PokoPalette.amber_600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}

/// 暖绒圆垫前侧轻触响应区 (位于圆垫前缘，零遮挡猫爪，支持轻触触发幸福踩奶，长按一键就寝)
class CozyCatRug extends StatelessWidget {
  final double nestX;
  final double nestY;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const CozyCatRug({
    super.key,
    required this.nestX,
    required this.nestY,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      key: const ValueKey('cozy_cat_rug'),
      left: nestX - 85.0,
      top: nestY + 65.0,
      width: 170.0,
      height: 28.0,
      // 这是一块**不可见热区**（毯子本体由别的组件绘制），没有可缩放的视觉，
      // 所以保持裸 GestureDetector —— 加按压反馈在这里没有意义。
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

/// 舒睡暖垫小被子 (Tuck-in Blanket - 支持盖被被与掀被被微互动)
class CoveredBlanket extends StatelessWidget {
  final double nestX;
  final double nestY;
  final double petX;
  final double petY;
  final double screenWidth;
  final bool isNight;
  final bool isCoveredWithBlanket;
  final Animation<double> idleAnimation;
  final VoidCallback onToggleBlanket;
  final VoidCallback onBlanketTap;
  final bool isWardrobeMode;

  const CoveredBlanket({
    super.key,
    required this.nestX,
    required this.nestY,
    required this.petX,
    required this.petY,
    required this.screenWidth,
    required this.isNight,
    required this.isCoveredWithBlanket,
    required this.idleAnimation,
    required this.onToggleBlanket,
    required this.onBlanketTap,
    this.isWardrobeMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isCatAtBed = (petX - nestX).abs() < 45 && (petY - nestY).abs() < 45;
    if (!isCatAtBed && !isCoveredWithBlanket) {
      return const Positioned(child: SizedBox.shrink());
    }

    if (!isCoveredWithBlanket) {
      // 「盖被被」胶囊徽标的落位 —— 铁律：**绝不能压到波可本体**。
      //
      // ⚠️ 旧实现把徽标钉死在 nestX + 48，可波可默认就趴在圆垫正中心
      // （petX ≈ nestX），而猫身半宽约 50px —— 徽标左缘正好切进猫身右缘，
      // 看上去就是「一枚粉色胶囊黏在猫身上」，胡须也被压住。
      // 现在改成跟着猫的实际站位来算，三重保险：
      //   1) 下限：猫身右缘 + 安全留白，任何站位都留得出空隙；
      //   2) 兜底：贴着圆垫右下角，视觉上像别在窝边上；
      //   3) 上限：夹进屏幕右边界，窄屏也不会溢出。
      const chipWidth = 58.0; // 胶囊实际宽度（含左右各 7px 内边距）
      const catHalfWidth = 52.0; // 猫身半宽（含耳朵余量）
      const chipGap = 8.0; // 猫身与胶囊之间的安全留白
      final chipLeft = math.min(
        math.max(nestX + 72.0, petX + catHalfWidth + chipGap),
        screenWidth - chipWidth - 10.0,
      );
      return Positioned(
        key: const ValueKey('tuck_in_blanket_button'),
        left: chipLeft,
        top: nestY + 52,
        child: AnimatedOpacity(
          opacity: isWardrobeMode ? 0.0 : 1.0,
          duration: PokoDuration.normal,
          child: IgnorePointer(
            ignoring: isWardrobeMode,
            child: BouncyTouchFeedback(
              scaleDown: 0.92,
              onTap: onToggleBlanket,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [PokoPalette.rose_400, PokoPalette.rose_500]),
                  borderRadius: BorderRadius.circular(PokoRadius.sm),
                  boxShadow: [
                    BoxShadow(
                      color: PokoPalette.rose_500.withValues(alpha: 0.35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('🛏️', style: TextStyle(fontSize: PokoFont.tiny)),
                    SizedBox(width: 2.5),
                    Text('盖被被', style: TextStyle(color: Colors.white, fontSize: PokoFont.microSm, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final breathOffset = math.sin(idleAnimation.value * 2 * math.pi) * 2.2;

    return Positioned(
      key: const ValueKey('covered_blanket'),
      left: petX - 54,
      top: petY + 18 + breathOffset,
      child: AnimatedOpacity(
        opacity: isWardrobeMode ? 0.0 : 1.0,
        duration: PokoDuration.normal,
        child: IgnorePointer(
          ignoring: isWardrobeMode,
          child: BouncyTouchFeedback(
            scaleDown: 0.95,
            onTap: onBlanketTap,
            child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 108,
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isNight
                      ? const [PokoPalette.indigo_shadow, Color(0xFF312E81)]
                      : const [PokoPalette.rose_200, PokoPalette.rose_300],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(PokoRadius.lg),
                  topRight: Radius.circular(PokoRadius.lg),
                  bottomLeft: Radius.circular(PokoRadius.md),
                  bottomRight: Radius.circular(PokoRadius.md),
                ),
                border: Border.all(
                  color: isNight ? PokoPalette.violet_600 : PokoPalette.rose_300,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: PokoLight.penumbra.withValues(alpha: 0.16),
                    blurRadius: 8,
                    offset: const Offset(1.2, 3.5),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(PokoRadius.lg),
                        topRight: Radius.circular(PokoRadius.lg),
                        bottomLeft: Radius.circular(PokoRadius.md),
                        bottomRight: Radius.circular(PokoRadius.md),
                      ),
                      child: CustomPaint(
                        painter: BlanketQuiltPainter(isNight: isNight),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 11,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(PokoRadius.lg)),
                        border: Border(
                          bottom: BorderSide(
                            color: (isNight ? PokoPalette.violet_600 : PokoPalette.rose_300).withValues(alpha: 0.55),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 11,
                    left: 0,
                    right: 0,
                    height: 5,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.14),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 22,
                    left: 18,
                    child: Text('🐾', style: TextStyle(fontSize: PokoFont.tiny, color: Colors.white70)),
                  ),
                  const Positioned(
                    top: 32,
                    right: 22,
                    child: Text('⭐', style: TextStyle(fontSize: PokoFont.tiny, color: Colors.white70)),
                  ),
                ],
              ),
            ),
            Positioned(
              top: -8,
              right: -6,
              child: BouncyTouchFeedback(
                scaleDown: 0.90,
                onTap: onToggleBlanket,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(PokoRadius.xs),
                    border: Border.all(color: PokoPalette.rose_500, width: 1),
                    boxShadow: [
                      BoxShadow(color: PokoLight.umbra.withValues(alpha: 0.16), blurRadius: 4, offset: const Offset(0.5, 1.5)),
                    ],
                  ),
                  child: const Text('掀被 ☀️', style: TextStyle(fontSize: PokoFont.micro, fontWeight: FontWeight.bold, color: PokoPalette.rose_600)),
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

/// 软装家具 4：萌猫床头立式暖光小台灯 (陶瓷底座 + 复古褶皱柔光灯罩 + 实体拉绳“啪嗒”开关)
class KittenNightLamp extends StatelessWidget {
  final bool isNight;
  final bool isNightLampOn;
  final bool isLampSwitchDepressed;
  final String ambientMode;
  final VoidCallback? onAmbientTap;
  final VoidCallback onLampTap;

  /// 插画房：底座铭牌用实木色，不用白色界面胶囊。
  final bool blended;

  const KittenNightLamp({
    super.key,
    required this.isNight,
    required this.isNightLampOn,
    required this.isLampSwitchDepressed,
    this.ambientMode = 'none',
    this.onAmbientTap,
    required this.onLampTap,
    this.blended = false,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      key: const ValueKey('cat_night_lamp_furniture'),
      scaleDown: 0.94,
      onTap: onLampTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. 复古柔光小灯罩 (带微光猫爪暗纹与温润暖黄光晕)
            Container(
              width: 38,
              height: 24,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isNightLampOn
                      ? [
                          PokoPalette.amber_100,
                          PokoPalette.amber_200,
                          PokoPalette.amber_500,
                        ]
                      : (isNight
                          ? [PokoPalette.slate_700, PokoPalette.slate_800]
                          : [PokoPalette.slate_100, PokoPalette.slate_200]),
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(PokoRadius.sm),
                  topRight: Radius.circular(PokoRadius.sm),
                  bottomLeft: Radius.circular(5),
                  bottomRight: Radius.circular(5),
                ),
                border: Border.all(
                  color: isNightLampOn
                      ? PokoPalette.amber_500
                      : (isNight ? PokoPalette.slate_600 : PokoPalette.slate_300),
                  width: 1.2,
                ),
                boxShadow: isNightLampOn
                    ? [
                        BoxShadow(
                          color: PokoPalette.amber_500.withValues(alpha: 0.5),
                          blurRadius: 14,
                          spreadRadius: 2,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: PokoLight.umbra.withValues(alpha: 0.12),
                          blurRadius: 4,
                          offset: const Offset(0.5, 1.5),
                        ),
                      ],
              ),
              child: Center(
                child: Text(
                  isNightLampOn ? '🐾' : '💡',
                  style: TextStyle(
                    fontSize: PokoFont.small,
                    color: isNightLampOn
                        ? PokoPalette.amber_700.withValues(alpha: 0.8)
                        : (isNight ? Colors.white38 : Colors.black26),
                  ),
                ),
              ),
            ),

            // 2. 拟真中轴灯柱与垂落拉绳开关 (拉绳随点击位移动态回弹)
            SizedBox(
              width: 34,
              height: 12,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 中轴细灯柱
                  Container(
                    width: 3,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isNight ? PokoPalette.slate_500 : PokoPalette.slate_400,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                  // 右侧垂挂拉绳开关 (拉拽位移)
                  Positioned(
                    right: 6,
                    top: 0,
                    child: Transform.translate(
                      offset: Offset(0, isLampSwitchDepressed ? 3.5 : 0.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 1.2,
                            height: 6,
                            color: isNight ? PokoPalette.slate_400 : PokoPalette.slate_500,
                          ),
                          Container(
                            width: 4.5,
                            height: 4.5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isNightLampOn
                                  ? PokoPalette.amber_500
                                  : (isNight ? PokoPalette.slate_500 : PokoPalette.slate_400),
                              boxShadow: isNightLampOn
                                  ? [
                                      BoxShadow(
                                        color: PokoPalette.amber_500.withValues(alpha: 0.5),
                                        blurRadius: 3,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. 复古实木/陶瓷圆形底座 + 铭刻 ON/OFF 开关铭牌 (满足测试并模拟真实开关状态)
            FloorContactShadow(width: 42, isNight: isNight, height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: blended
                    ? (isNight
                        ? PokoPalette.night_surface.withValues(alpha: 0.88)
                        : PokoPalette.cream.withValues(alpha: 0.90))
                    : (isNight ? PokoPalette.slate_800 : Colors.white),
                borderRadius: BorderRadius.circular(PokoRadius.pill),
                border: Border.all(
                  color: isNightLampOn
                      ? PokoPalette.amber_500.withValues(alpha: 0.65)
                      : (isNight ? PokoPalette.slate_600 : PokoPalette.slate_200),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: PokoLight.umbra.withValues(alpha: isNight ? 0.36 : 0.12),
                    blurRadius: 4,
                    offset: const Offset(0.5, 1.5),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isNightLampOn ? PokoPalette.emerald_500 : PokoPalette.slate_400,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    isNightLampOn ? 'ON' : 'OFF',
                    style: TextStyle(
                      fontSize: PokoFont.micro,
                      fontWeight: FontWeight.bold,
                      color: isNightLampOn
                          ? (isNight ? PokoPalette.amber_200 : PokoPalette.amber_600)
                          : (isNight ? PokoPalette.slate_500 : PokoPalette.slate_400),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 空间环境 3：春日落樱花瓣 (Sakura Petals)
class SakuraPetalsBuilder {
  static List<Widget> build({
    required Size screenSize,
    required Animation<double> idleAnimation,
    required void Function(int index, double x, double y) onPetalTap,
  }) {
    final basePositions = [
      Offset(screenSize.width * 0.22, 175),
      Offset(screenSize.width * 0.76, 215),
      Offset(screenSize.width * 0.48, 290),
    ];

    return List.generate(basePositions.length, (index) {
      final base = basePositions[index];
      final phase = index * 1.8;
      final animVal = idleAnimation.value * 2 * math.pi;
      final floatX = base.dx + math.sin(animVal + phase) * 14;
      final floatY = base.dy + math.cos(animVal + phase) * 10;
      final angle = math.sin(animVal + phase) * 0.35;

      return Positioned(
        key: ValueKey('sakura_petal_$index'),
        left: floatX,
        top: floatY,
        child: BouncyTouchFeedback(
          scaleDown: 0.88,
        onTap: () => onPetalTap(index, floatX, floatY),
          child: Transform.rotate(
            angle: angle,
            child: Container(
              padding: const EdgeInsets.all(4),
              child: const Text('🌸', style: TextStyle(fontSize: PokoFont.titleSm)),
            ),
          ),
        ),
      );
    });
  }
}

/// 插画房窗天气：不再另画一扇窗，而是给插画**自带的窗玻璃**蒙一层天气。
///
/// 两种来源：
/// * **氛围天气**（默认）：手动切换的晴空 / 细雨 / 落樱 / 星夜；
/// * **真实天气**：接上 Open-Meteo 后由实况接管，阴、雨、雾、雪、雷暴各有各的画法，
///   夜里自动叠上星点。
class IllustratedWindowWeather extends StatelessWidget {
  final Rect glass;
  final bool isNight;
  final int weather;
  final CurrentWeather? realWeather;
  final Animation<double> animation;
  final VoidCallback onTap;

  const IllustratedWindowWeather({
    super.key,
    required this.glass,
    required this.isNight,
    required this.weather,
    required this.animation,
    required this.onTap,
    this.realWeather,
  });

  static const List<String> _manualTags = <String>['☀️ 晴空', '🌧️ 细雨', '🌸 落樱', '🌙 星夜'];

  @override
  Widget build(BuildContext context) {
    final fx = realWeather != null
        ? WeatherFx.real(realWeather!.condition, realWeather!.isDay)
        : WeatherFx.manual(weather);
    final tag = realWeather?.tag ??
        _manualTags[weather.clamp(0, _manualTags.length - 1)];

    return Positioned.fromRect(
      rect: glass,
      child: BouncyTouchFeedback(
        key: const ValueKey('french_arch_window'),
        scaleDown: 0.98,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PokoRadius.xs),
                  child: CustomPaint(
                    painter: WindowWeatherPainter(fx: fx, animation: animation),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: (isNight ? PokoPalette.night_canvas : PokoPalette.cream)
                          .withValues(alpha: isNight ? 0.72 : 0.86),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: (isNight ? Colors.white : PokoPalette.amber_800).withValues(alpha: 0.2),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: PokoLight.umbra.withValues(alpha: isNight ? 0.28 : 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: PokoFont.microSm,
                        fontWeight: FontWeight.w600,
                        color: isNight ? Colors.white : PokoPalette.amber_900,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一层天气的"画法参数"：氛围天气与真实天气都先归一成它，画笔只认这一套。
class WeatherFx {
  /// 玻璃上那层纱的颜色与浓度。
  final Color veil;
  final double veilAlpha;

  /// 雨丝数量（0 表示不下雨）。
  final int rain;

  /// 雪花数量。
  final int snow;

  /// 樱花瓣数量（只有氛围天气的「落樱」用）。
  final int sakura;

  /// 星点数量。
  final int stars;

  /// 是否会闪电。
  final bool lightning;

  /// 暖光强度 0~1（晴天才有）。
  final double warmth;

  const WeatherFx({
    this.veil = const Color(0x00000000),
    this.veilAlpha = 0,
    this.rain = 0,
    this.snow = 0,
    this.sakura = 0,
    this.stars = 0,
    this.lightning = false,
    this.warmth = 0,
  });

  /// 手动氛围天气（晴空 / 细雨 / 落樱 / 星夜）。
  factory WeatherFx.manual(int index) {
    switch (index) {
      case 1:
        return const WeatherFx(
          veil: PokoPalette.slate_600,
          veilAlpha: 0.24,
          rain: 12,
        );
      case 2:
        return const WeatherFx(
          veil: PokoPalette.pink_300,
          veilAlpha: 0.18,
          sakura: 6,
        );
      case 3:
        return const WeatherFx(
          veil: PokoPalette.slate_900,
          veilAlpha: 0.30,
          stars: 14,
        );
      default:
        return const WeatherFx(
          veil: PokoPalette.yellow_100,
          veilAlpha: 0.10,
          warmth: 1,
        );
    }
  }

  /// 真实天气。
  factory WeatherFx.real(WeatherCondition condition, bool isDay) {
    final night = !isDay;
    switch (condition) {
      case WeatherCondition.clear:
        return WeatherFx(
          veil: night ? PokoPalette.slate_900 : PokoPalette.yellow_100,
          veilAlpha: night ? 0.28 : 0.08,
          stars: night ? 16 : 0,
          warmth: night ? 0 : 1,
        );
      case WeatherCondition.partlyCloudy:
        return WeatherFx(
          veil: night ? PokoPalette.slate_900 : PokoPalette.slate_200,
          veilAlpha: night ? 0.24 : 0.10,
          stars: night ? 11 : 0,
          warmth: night ? 0 : 0.6,
        );
      case WeatherCondition.cloudy:
        return WeatherFx(
          veil: night ? PokoPalette.slate_900 : PokoPalette.slate_300,
          veilAlpha: night ? 0.34 : 0.22,
          stars: night ? 5 : 0,
        );
      case WeatherCondition.fog:
        return WeatherFx(
          veil: night ? PokoPalette.slate_700 : PokoPalette.slate_200,
          veilAlpha: night ? 0.38 : 0.32,
        );
      case WeatherCondition.drizzle:
        return WeatherFx(
          veil: night ? PokoPalette.slate_800 : PokoPalette.slate_500,
          veilAlpha: night ? 0.32 : 0.24,
          rain: 8,
        );
      case WeatherCondition.rain:
        return WeatherFx(
          veil: night ? PokoPalette.slate_800 : PokoPalette.slate_600,
          veilAlpha: night ? 0.36 : 0.30,
          rain: 14,
        );
      case WeatherCondition.heavyRain:
        return WeatherFx(
          veil: night ? PokoPalette.slate_900 : PokoPalette.slate_700,
          veilAlpha: night ? 0.42 : 0.36,
          rain: 22,
        );
      case WeatherCondition.sleet:
        return const WeatherFx(
          veil: PokoPalette.slate_500,
          veilAlpha: 0.28,
          rain: 10,
          snow: 8,
        );
      case WeatherCondition.snow:
        return const WeatherFx(
          veil: PokoPalette.slate_200,
          veilAlpha: 0.22,
          snow: 18,
        );
      case WeatherCondition.thunderstorm:
        return const WeatherFx(
          veil: PokoPalette.slate_900,
          veilAlpha: 0.40,
          rain: 20,
          lightning: true,
        );
    }
  }
}

/// 窗玻璃上的天气层（画笔自驱动：雨丝 / 雪花 / 花瓣 / 星点跟着呼吸时钟动）。
class WindowWeatherPainter extends CustomPainter {
  WindowWeatherPainter({required this.fx, required this.animation})
      : super(repaint: animation);

  final WeatherFx fx;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final t = animation.value;

    // 玻璃上那层纱
    if (fx.veilAlpha > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = fx.veil.withValues(alpha: fx.veilAlpha),
      );
    }

    // 晴天暖光
    if (fx.warmth > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.7, -0.8),
            radius: 1.1,
            colors: [
              PokoPalette.yellow_100.withValues(alpha: 0.28 * fx.warmth),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size),
      );
    }

    // 雨丝
    if (fx.rain > 0) {
      final rain = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.1
        ..style = PaintingStyle.stroke;
      for (int i = 0; i < fx.rain; i++) {
        final x = ((i * 23.0) + t * 60.0) % (size.width + 20) - 10;
        final y = ((i * 37.0) + t * 220.0) % (size.height + 24) - 12;
        canvas.drawLine(Offset(x, y), Offset(x - 3, y + 11), rain);
      }
    }

    // 雪花（比雨丝慢、左右飘）
    if (fx.snow > 0) {
      for (int i = 0; i < fx.snow; i++) {
        final x = ((i * 41.0) + math.sin(t * 6.283 + i) * 9.0) % (size.width + 12) - 6;
        final y = ((i * 29.0) + t * 70.0) % (size.height + 12) - 6;
        canvas.drawCircle(
          Offset(x, y),
          2.2 + (i % 3) * 0.7,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
      }
    }

    // 樱花瓣
    if (fx.sakura > 0) {
      for (int i = 0; i < fx.sakura; i++) {
        final x = (i * 29.0 + t * 40.0) % size.width;
        final y = (i * 31.0 + t * 90.0) % size.height;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(i * 1.1 + t * 6.283);
        canvas.drawOval(
          const Rect.fromLTWH(-3.5, -2, 7, 4),
          Paint()..color = PokoPalette.pink_200.withValues(alpha: 0.9),
        );
        canvas.restore();
      }
    }

    // 星点
    if (fx.stars > 0) {
      for (int i = 0; i < fx.stars; i++) {
        final x = (i * 37.0 + 11) % size.width;
        final y = (i * 53.0 + 7) % (size.height * 0.8);
        final twinkle = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(t * 6.283 * 2 + i * 1.7));
        canvas.drawCircle(
          Offset(x, y),
          1.1 + (i % 3) * 0.4,
          Paint()..color = PokoPalette.yellow_100.withValues(alpha: twinkle),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant WindowWeatherPainter oldDelegate) =>
      oldDelegate.fx != fx;
}
