import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/poko_theme.dart';

/// 电影级房间氛围光影层：
/// - 白天：窗外斜射的柔和丁达尔体积光束（God Rays）+ 缓慢漂浮的阳光微尘 + 柔雾流云
/// - 夜晚：呼吸闪烁的矢量星群 + 静谧月晕光斑 + 温暖萤火微尘
/// 全程纯矢量绘制 + RepaintBoundary 隔离，零系统 Emoji 贴纸感。
class AtmosphericLightingLayer extends StatelessWidget {
  final bool isNight;
  final double tiltX;
  final Animation<double> idleAnimation;

  /// 插画窗户玻璃区域（屏幕矩形）。给了它，白天的光束与夜晚的月晕就锚定在真窗上，
  /// 而不是原来那两条和窗户对不上的固定多边形。null 时退回通用位置。
  final Rect? windowGlass;

  /// 地板线（光束落地的高度）。null 时按屏高的经验比例。
  final double? floorTop;

  const AtmosphericLightingLayer({
    super.key,
    required this.isNight,
    required this.tiltX,
    required this.idleAnimation,
    this.windowGlass,
    this.floorTop,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          // 画笔自己订阅呼吸时钟：每帧只重绘，不再重建 widget
          child: CustomPaint(
            painter: _AtmosphericLightingPainter(
              isNight: isNight,
              tiltX: tiltX,
              animation: idleAnimation,
              windowGlass: windowGlass,
              floorTop: floorTop,
            ),
          ),
        ),
      ),
    );
  }
}

class _AtmosphericLightingPainter extends CustomPainter {
  final bool isNight;
  final double tiltX;
  final Animation<double> animation;
  final Rect? windowGlass;
  final double? floorTop;

  _AtmosphericLightingPainter({
    required this.isNight,
    required this.tiltX,
    required this.animation,
    this.windowGlass,
    this.floorTop,
  }) : super(repaint: animation);

  /// 呼吸时钟相位（0 ~ 2π）
  double get phase => animation.value * math.pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final parallaxX = tiltX * 6.0;

    if (isNight) {
      _paintNightAtmosphere(canvas, w, h, parallaxX);
    } else {
      _paintDayAtmosphere(canvas, w, h, parallaxX);
    }
  }

  void _paintDayAtmosphere(Canvas canvas, double w, double h, double px) {
    // 1. 柔和丁达尔斜射体积光束 (God Rays)
    //
    // 主光在左上（与 PokoLight.castDirection 一致：投影落向右下），
    // 所以光束从窗玻璃上沿射入、向右下铺到地板线，而不是原来那两条固定多边形。
    final beamBreath = 0.88 + 0.12 * math.sin(phase);
    final win = windowGlass;
    final floorY = floorTop ?? h * 0.68;
    final srcLeft = win?.left ?? w * 0.36;
    final srcRight = win?.right ?? w * 0.92;
    final srcTop = win?.top ?? 0.0;
    final srcBottom = win?.bottom ?? floorY * 0.6;
    final shift = w * 0.16;

    final ray1 = Path()
      ..moveTo(srcLeft + px, srcTop)
      ..lineTo(srcRight + px, srcTop)
      ..lineTo(srcRight + shift + px, floorY)
      ..lineTo(srcLeft + shift * 0.55 + px, floorY)
      ..close();

    final rayPaint1 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.22 * beamBreath),
          PokoPalette.amber_300.withValues(alpha: 0.08 * beamBreath),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(0, srcTop, w, floorY));
    canvas.drawPath(ray1, rayPaint1);

    final mid = (srcLeft + srcRight) / 2;
    final ray2 = Path()
      ..moveTo(mid - w * 0.06 + px * 0.7, srcBottom)
      ..lineTo(mid + w * 0.05 + px * 0.7, srcBottom)
      ..lineTo(mid + w * 0.05 + shift * 1.3 + px * 0.7, floorY)
      ..lineTo(mid - w * 0.10 + shift * 1.3 + px * 0.7, floorY)
      ..close();

    final rayPaint2 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.14 * beamBreath),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(0, srcBottom, w, floorY));
    canvas.drawPath(ray2, rayPaint2);

    // 2. 极淡柔雾流云（双层圆润矢量，随时间微移）
    final cloudShift = math.sin(phase * 0.5) * 8.0 + px * 0.8;
    _drawSoftCloud(canvas, Offset(w * 0.22 + cloudShift, h * 0.17), 34, 0.26);
    _drawSoftCloud(canvas, Offset(w * 0.76 - cloudShift * 0.6, h * 0.22), 26, 0.18);

    // 3. 光束中漂浮的温暖微尘光斑
    for (int i = 0; i < 12; i++) {
      final seed = i * 1.618;
      final baseX = (w * (0.18 + ((i * 73) % 68) / 100.0)) + px * 1.1;
      final baseY = h * (0.14 + ((i * 41) % 48) / 100.0);
      final dx = math.sin(phase + seed) * 7.0;
      final dy = math.cos(phase * 0.7 + seed) * 9.0;
      final alpha = (0.16 + 0.22 * (0.5 + 0.5 * math.sin(phase * 1.3 + seed))).clamp(0.0, 0.45);
      final r = 1.6 + (i % 3) * 0.8;
      canvas.drawCircle(
        Offset(baseX + dx, baseY + dy),
        r,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  void _drawSoftCloud(Canvas canvas, Offset center, double radius, double alpha) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(center, radius * 0.55, paint);
    canvas.drawCircle(center.translate(-radius * 0.45, radius * 0.12), radius * 0.42, paint);
    canvas.drawCircle(center.translate(radius * 0.48, radius * 0.14), radius * 0.40, paint);
  }

  void _paintNightAtmosphere(Canvas canvas, double w, double h, double px) {
    // 1. 静谧月晕光瀑
    // 月晕同样锚定真窗：有窗时从窗玻璃中心晕开，而不是固定在右上角
    final moonCenter = windowGlass == null
        ? Offset(w * 0.80 + px * 0.5, h * 0.16)
        : Offset(windowGlass!.center.dx + px * 0.5, windowGlass!.center.dy);
    final moonRadius = windowGlass == null
        ? w * 0.42
        : math.max(w * 0.42, windowGlass!.width * 1.6);
    final moonGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          PokoPalette.indigo_300.withValues(alpha: 0.18),
          PokoPalette.sky_400.withValues(alpha: 0.06),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: moonCenter, radius: moonRadius));
    canvas.drawCircle(moonCenter, moonRadius, moonGlow);

    // 2. 呼吸闪烁矢量星空（四角微星 + 细腻星点）
    const starCoords = <List<double>>[
      [0.12, 0.14, 3.6],
      [0.28, 0.19, 2.4],
      [0.44, 0.13, 3.2],
      [0.64, 0.17, 2.6],
      [0.86, 0.22, 3.4],
      [0.18, 0.27, 2.0],
      [0.54, 0.25, 2.2],
      [0.74, 0.28, 2.8],
      [0.35, 0.30, 1.9],
      [0.90, 0.12, 2.2],
    ];
    for (int i = 0; i < starCoords.length; i++) {
      final s = starCoords[i];
      final cx = w * s[0] + px * 0.6;
      final cy = h * s[1];
      final r = s[2];
      final twinkle = 0.28 + 0.62 * (0.5 + 0.5 * math.sin(phase * 1.4 + i * 1.1));
      _drawFourPointStar(
        canvas,
        Offset(cx, cy),
        r,
        (i.isEven ? Colors.white : PokoPalette.amber_200).withValues(alpha: twinkle),
      );
    }

    // 3. 低空温暖萤火微尘
    for (int i = 0; i < 8; i++) {
      final seed = i * 2.1;
      final fx = w * (0.14 + ((i * 53) % 72) / 100.0) + math.sin(phase + seed) * 10.0 + px;
      final fy = h * (0.34 + ((i * 37) % 30) / 100.0) + math.cos(phase * 0.8 + seed) * 8.0;
      final alpha = 0.20 + 0.35 * (0.5 + 0.5 * math.sin(phase * 1.6 + seed));
      canvas.drawCircle(
        Offset(fx, fy),
        4.2,
        Paint()
          ..color = PokoPalette.amber_300.withValues(alpha: alpha * 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        Offset(fx, fy),
        1.5,
        Paint()..color = PokoPalette.amber_200.withValues(alpha: alpha),
      );
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _AtmosphericLightingPainter old) =>
      old.isNight != isNight ||
      (old.tiltX - tiltX).abs() > 0.005 ||
      old.windowGlass != windowGlass ||
      old.floorTop != floorTop;
}
