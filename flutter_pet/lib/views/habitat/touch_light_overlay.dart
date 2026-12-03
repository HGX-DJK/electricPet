import 'package:flutter/material.dart';
import '../../theme/poko_theme.dart';

/// 指尖暖光尾迹与触碰波纹数据点
class TouchLightPoint {
  final Offset position;
  final bool isRipple;
  double progress = 0.0; // 0.0 -> 1.0

  TouchLightPoint({
    required this.position,
    this.isRipple = false,
  });
}

/// 指尖划过屏幕时的极简柔光尾迹 + 触碰扩散波纹绘制器
class TouchLightOverlayPainter extends CustomPainter {
  final List<TouchLightPoint> points;
  final bool isNight;

  const TouchLightOverlayPainter({
    required this.points,
    required this.isNight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final baseColor = isNight ? PokoPalette.sky_400 : PokoPalette.amber_400;
    final coreColor = isNight ? Colors.white : PokoPalette.amber_200;

    for (final pt in points) {
      final inv = (1.0 - pt.progress).clamp(0.0, 1.0);
      if (inv <= 0.01) continue;

      if (pt.isRipple) {
        final radius = 8.0 + pt.progress * 34.0;
        canvas.drawCircle(
          pt.position,
          radius,
          Paint()
            ..color = baseColor.withValues(alpha: inv * 0.42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * inv + 0.4,
        );
      } else {
        final radius = 3.0 + inv * 5.0;
        canvas.drawCircle(
          pt.position,
          radius * 1.8,
          Paint()
            ..color = baseColor.withValues(alpha: inv * 0.25)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawCircle(
          pt.position,
          radius * 0.6,
          Paint()..color = coreColor.withValues(alpha: inv * 0.72),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant TouchLightOverlayPainter oldDelegate) => true;
}
