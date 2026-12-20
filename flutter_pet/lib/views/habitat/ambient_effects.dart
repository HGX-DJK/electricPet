import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/poko_theme.dart';

/// 房间氛围小特效画笔集合。
///
/// 这些特效原本都是「AnimatedBuilder + 一堆 Positioned/Container」，
/// 呼吸时钟每跳一帧就要重建整棵子树并重新布局。改成画笔自己订阅时钟
/// （`CustomPainter(repaint:)`）之后，widget 树只建一次，每帧只剩一次重绘。

/// 助眠细雨：14 道雨丝斜向下落。
class RainStreakPainter extends CustomPainter {
  RainStreakPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.28);
    final v = animation.value;
    for (int i = 0; i < 14; i++) {
      final left = (i * 27.0 + v * 350.0) % size.width;
      final top = (i * 59.0 + v * 650.0) % size.height;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, 1.5, 12.0),
          const Radius.circular(1),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant RainStreakPainter old) => false;
}

/// 小夜灯暖光晕：整圈光斑随呼吸缓慢涨缩。
class NightLampGlowPainter extends CustomPainter {
  NightLampGlowPainter({required this.animation, required this.isNight})
      : super(repaint: animation);

  final Animation<double> animation;
  final bool isNight;

  @override
  void paint(Canvas canvas, Size size) {
    final pulse = 1.0 + math.sin(animation.value * 2 * math.pi) * 0.04;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 * pulse;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (isNight ? PokoPalette.yellow_300 : PokoPalette.amber_400).withValues(alpha: 0.38),
            PokoPalette.amber_500.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(covariant NightLampGlowPainter old) => old.isNight != isNight;
}

/// 地板上的阳光光斑 + 丁达尔浮动金尘。
class SunbeamPainter extends CustomPainter {
  SunbeamPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const double _w = 120.0;
  static const double _h = 62.0;

  static final TextPainter _sun = TextPainter(
    text: TextSpan(
      text: '☀️',
      style: TextStyle(
        fontSize: PokoFont.subtitle,
        color: PokoPalette.amber_500.withValues(alpha: 0.28),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _sparkle = TextPainter(
    text: const TextSpan(text: '✨', style: TextStyle(fontSize: PokoFont.tiny)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _star = TextPainter(
    text: const TextSpan(text: '⭐', style: TextStyle(fontSize: PokoFont.microSm)),
    textDirection: TextDirection.ltr,
  )..layout();

  /// 画一粒金尘。
  ///
  /// emoji 是彩色字形，改字色透明度是不生效的（会原样画出来），
  /// 所以只能开一层很小的离屏层，用图层的 alpha 来整体调透明度。
  void _paintMote(Canvas canvas, TextPainter painter, Offset topLeft, double opacity) {
    final bounds = Rect.fromLTWH(topLeft.dx, topLeft.dy, painter.width, painter.height);
    canvas.saveLayer(
      bounds,
      Paint()
        ..color = Color.fromARGB((opacity.clamp(0.0, 1.0) * 255).round(), 255, 255, 255),
    );
    painter.paint(canvas, topLeft);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final animVal = animation.value * 2 * math.pi;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.16);

    final rect = Rect.fromCenter(center: Offset.zero, width: _w, height: _h);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.elliptical(60, 31),
        topRight: const Radius.elliptical(60, 31),
        bottomLeft: const Radius.elliptical(60, 31),
        bottomRight: const Radius.elliptical(60, 31),
      ),
      Paint()
        ..shader = RadialGradient(
          colors: [
            PokoPalette.yellow_200.withValues(alpha: 0.36),
            PokoPalette.yellow_300.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(rect),
    );

    // ☀️ 居中（透明度固定，直接烘进字色，省掉一层离屏）
    _sun.paint(canvas, Offset(-_sun.width / 2, -_sun.height / 2));

    // 丁达尔金光微尘
    _paintMote(
      canvas,
      _sparkle,
      Offset(-_w / 2 + 28 + math.cos(animVal) * 4, -_h / 2 + 14 + math.sin(animVal) * 3),
      0.45 + math.sin(animVal).abs() * 0.35,
    );
    _paintMote(
      canvas,
      _star,
      Offset(
        _w / 2 - 24 - math.cos(animVal) * 4 - _star.width,
        _h / 2 - 12 + math.sin(animVal) * 3 - _star.height,
      ),
      0.35 + math.cos(animVal).abs() * 0.35,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SunbeamPainter old) => false;
}
