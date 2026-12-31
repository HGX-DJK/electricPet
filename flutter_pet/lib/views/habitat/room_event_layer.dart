import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';
import '../habitat/room_layout.dart';

/// 房间随机奇遇类型（让房间不再静止）。
enum RoomEncounterType {
  butterfly,
  cardboardBox,
  catGift,
  windowVisitor,
}

/// 活起来的房间随机奇遇层。
///
/// 定时在房间角落 / 窗格 / 半空刷出可点击的小惊喜：
/// - 蝴蝶：在半空划出 8 字轻舞
/// - 神秘纸箱：落在右侧空木地板等待波可钻进去探头
/// - 波可献宝：系着粉色丝带的小礼物放在地板空白处
/// - 窗台访客：白天胖麻雀 / 夜晚荧光月蛾停在左侧窗格横梁上（避开居中天气标签）
class RoomEventLayer extends StatefulWidget {
  final RoomLayout roomLayout;
  final bool isNight;
  final bool enabled;
  final void Function(RoomEncounterType type, Offset pos)? onEncounterAppear;
  final void Function(RoomEncounterType type, Offset pos) onEncounterTap;

  /// 测试用：可强制显示指定奇遇，避免依赖定时器。
  final RoomEncounterType? debugForcedType;

  const RoomEventLayer({
    super.key,
    required this.roomLayout,
    required this.isNight,
    required this.enabled,
    required this.onEncounterTap,
    this.onEncounterAppear,
    this.debugForcedType,
  });

  @override
  State<RoomEventLayer> createState() => _RoomEventLayerState();
}

class _RoomEventLayerState extends State<RoomEventLayer>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final AnimationController _anim;
  Timer? _spawnTimer;
  Timer? _expireTimer;
  RoomEncounterType? _active;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
    if (widget.debugForcedType != null) {
      _active = widget.debugForcedType;
    } else {
      _scheduleNext(const Duration(seconds: 8));
    }
  }

  @override
  void didUpdateWidget(covariant RoomEventLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.debugForcedType != oldWidget.debugForcedType) {
      _active = widget.debugForcedType;
    }
  }

  @override
  void dispose() {
    _spawnTimer?.cancel();
    _expireTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _scheduleNext(Duration delay) {
    _spawnTimer?.cancel();
    _spawnTimer = Timer(delay, () {
      if (!mounted) return;
      if (!widget.enabled || _active != null) {
        _scheduleNext(const Duration(seconds: 15));
        return;
      }
      const types = RoomEncounterType.values;
      final picked = types[_rng.nextInt(types.length)];
      setState(() => _active = picked);
      widget.onEncounterAppear?.call(picked, _anchorFor(picked));
      _expireTimer?.cancel();
      _expireTimer = Timer(const Duration(seconds: 24), () {
        if (!mounted || _active == null) return;
        setState(() => _active = null);
        _scheduleNext(Duration(seconds: 35 + _rng.nextInt(30)));
      });
    });
  }

  Offset _anchorFor(RoomEncounterType type) {
    final l = widget.roomLayout;
    switch (type) {
      case RoomEncounterType.butterfly:
        return Offset(l.screen.width * 0.68, l.floorTop - 58);
      case RoomEncounterType.cardboardBox:
        return Offset(
          math.max(60.0, l.screen.width - 78),
          math.min(l.screen.height - 148, l.nestY + 96),
        );
      case RoomEncounterType.catGift:
        return Offset(
          l.screen.width * 0.72,
          math.min(l.screen.height - 148, l.nestY + 98),
        );
      case RoomEncounterType.windowVisitor:
        final glass = l.windowGlass;
        if (glass != null) {
          // 停靠在左侧窗格中腰横梁上，避开底部居中的天气标签与右侧绿植
          return Offset(glass.left + glass.width * 0.27, glass.top + glass.height * 0.50);
        }
        return Offset(l.screen.width * 0.56, l.floorTop - 96);
    }
  }

  String _labelFor(RoomEncounterType type) {
    switch (type) {
      case RoomEncounterType.butterfly:
        return '点点蝴蝶';
      case RoomEncounterType.cardboardBox:
        return '神秘纸箱';
      case RoomEncounterType.catGift:
        return '波可献宝';
      case RoomEncounterType.windowVisitor:
        return widget.isNight ? '月光蛾' : '窗台麻雀';
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    if (!widget.enabled || active == null) {
      return const SizedBox.shrink();
    }
    final anchor = _anchorFor(active);
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final phase = _anim.value * math.pi * 2;
        final drift = active == RoomEncounterType.butterfly
            ? Offset(math.sin(phase) * 20, math.sin(phase * 2) * 10)
            : active == RoomEncounterType.windowVisitor
                ? Offset(0, widget.isNight ? math.sin(phase * 2) * 2.5 : math.sin(phase * 4).abs() * -1.8)
                : Offset.zero;
        final pos = anchor + drift;
        return Positioned(
          left: (pos.dx - 34).clamp(8.0, math.max(8.0, widget.roomLayout.screen.width - 80)),
          top: (pos.dy - 34).clamp(68.0, math.max(68.0, widget.roomLayout.screen.height - 156)),
          child: TweenAnimationBuilder<double>(
            key: ValueKey('room_encounter_anim_${active.name}'),
            tween: Tween<double>(begin: 0.72, end: 1.0),
            duration: PokoDuration.settle,
            curve: PokoCurves.playful,
            builder: (context, scale, child) => Opacity(
              opacity: ((scale - 0.72) / 0.28).clamp(0.0, 1.0),
              child: Transform.scale(scale: scale, child: child),
            ),
            child: BouncyTouchFeedback(
              key: ValueKey('room_encounter_${active.name}'),
              scaleDown: 0.90,
              onTap: () {
                final tapped = active;
                _expireTimer?.cancel();
                setState(() => _active = null);
                widget.onEncounterTap(tapped, pos);
                if (widget.debugForcedType == null) {
                  _scheduleNext(Duration(seconds: 38 + _rng.nextInt(28)));
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 68,
                    height: 56,
                    child: CustomPaint(
                      painter: _EncounterPainter(
                        type: active,
                        phase: phase,
                        isNight: widget.isNight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: (widget.isNight ? PokoPalette.night_surface : PokoPalette.cream)
                          .withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: widget.isNight
                            ? PokoPalette.amber_400.withValues(alpha: 0.45)
                            : PokoPalette.amber_200,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      _labelFor(active),
                      style: TextStyle(
                        fontSize: PokoFont.nano,
                        fontWeight: FontWeight.bold,
                        color: widget.isNight ? PokoPalette.amber_200 : PokoPalette.amber_800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EncounterPainter extends CustomPainter {
  final RoomEncounterType type;
  final double phase;
  final bool isNight;

  const _EncounterPainter({
    required this.type,
    required this.phase,
    required this.isNight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 2);
    switch (type) {
      case RoomEncounterType.butterfly:
        _paintButterfly(canvas, c);
        break;
      case RoomEncounterType.cardboardBox:
        _paintCardboardBox(canvas, c);
        break;
      case RoomEncounterType.catGift:
        _paintCatGift(canvas, c);
        break;
      case RoomEncounterType.windowVisitor:
        if (isNight) {
          _paintMoonMoth(canvas, c);
        } else {
          _paintChibiSparrow(canvas, c);
        }
        break;
    }
  }

  void _paintButterfly(Canvas canvas, Offset c) {
    final flap = 0.52 + 0.48 * math.sin(phase * 6).abs();
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = isNight ? PokoPalette.indigo_600 : PokoPalette.amber_900;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(flap, 1.0);

    final topFill = isNight ? PokoPalette.sky_200 : PokoPalette.amber_200;
    final botFill = isNight ? PokoPalette.violet_300 : PokoPalette.pink_300;

    for (final side in const <double>[-1, 1]) {
      final upper = Path()
        ..moveTo(0, -1)
        ..cubicTo(side * 10, -18, side * 26, -16, side * 22, 0)
        ..cubicTo(side * 20, 7, side * 8, 5, 0, 2)
        ..close();
      canvas.drawPath(upper, Paint()..color = topFill);
      canvas.drawPath(upper, ink);
      canvas.drawCircle(
        Offset(side * 14, -6),
        2.5,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );

      final lower = Path()
        ..moveTo(0, 2)
        ..cubicTo(side * 12, 2, side * 20, 12, side * 12, 18)
        ..cubicTo(side * 6, 20, side * 2, 12, 0, 8)
        ..close();
      canvas.drawPath(lower, Paint()..color = botFill);
      canvas.drawPath(lower, ink);
    }
    canvas.restore();

    // 身体与触角
    final body = Rect.fromCenter(center: c + const Offset(0, 2), width: 4.5, height: 18);
    canvas.drawOval(body, Paint()..color = PokoPalette.amber_900);
    final ant = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = PokoPalette.amber_900;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 1, c.dy - 7)
        ..quadraticBezierTo(c.dx - 6, c.dy - 14, c.dx - 9, c.dy - 13),
      ant,
    );
    canvas.drawPath(
      Path()
        ..moveTo(c.dx + 1, c.dy - 7)
        ..quadraticBezierTo(c.dx + 6, c.dy - 14, c.dx + 9, c.dy - 13),
      ant,
    );
  }

  void _paintMoonMoth(Canvas canvas, Offset c) {
    // 柔光月晕
    canvas.drawCircle(
      c,
      23,
      Paint()
        ..shader = RadialGradient(
          colors: [
            PokoPalette.yellow_200.withValues(alpha: 0.42),
            PokoPalette.yellow_200.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: 23)),
    );
    final flap = 0.62 + 0.38 * math.sin(phase * 4).abs();
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = PokoPalette.indigo_600;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(flap, 1.0);
    for (final side in const <double>[-1, 1]) {
      final upper = Path()
        ..moveTo(0, -2)
        ..cubicTo(side * 12, -16, side * 28, -12, side * 24, 2)
        ..quadraticBezierTo(side * 12, 8, 0, 4)
        ..close();
      canvas.drawPath(upper, Paint()..color = PokoPalette.sky_100);
      canvas.drawPath(upper, ink);
      canvas.drawCircle(
        Offset(side * 14, -4),
        3.2,
        Paint()..color = PokoPalette.yellow_200,
      );

      final tail = Path()
        ..moveTo(0, 4)
        ..quadraticBezierTo(side * 14, 6, side * 12, 18)
        ..quadraticBezierTo(side * 6, 13, 0, 9)
        ..close();
      canvas.drawPath(tail, Paint()..color = PokoPalette.sky_200);
      canvas.drawPath(tail, ink);
    }
    canvas.restore();

    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 2), width: 6, height: 16),
      Paint()..color = PokoPalette.cream,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 2), width: 6, height: 16),
      ink,
    );
  }

  void _paintChibiSparrow(Canvas canvas, Offset c) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = PokoPalette.amber_900;

    // 脚下接触阴影
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(-1, 20), width: 26, height: 6),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    // 细细橙色小爪子
    final legPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = PokoPalette.orange_600;
    for (final dx in const <double>[-5.5, 3.5]) {
      canvas.drawLine(c + Offset(dx, 13), c + Offset(dx, 19), legPaint);
      canvas.drawLine(c + Offset(dx - 2, 19), c + Offset(dx + 4, 19), legPaint);
    }

    // 翘起的栗棕色尾羽
    final tail = Path()
      ..moveTo(c.dx - 13, c.dy + 4)
      ..lineTo(c.dx - 26, c.dy - 5)
      ..lineTo(c.dx - 24, c.dy + 3)
      ..lineTo(c.dx - 29, c.dy + 5)
      ..lineTo(c.dx - 12, c.dy + 11)
      ..close();
    canvas.drawPath(tail, Paint()..color = PokoPalette.amber_800);
    canvas.drawPath(tail, outline);

    // 圆滚滚小身子（奶油肚皮底色）
    final bodyRect = Rect.fromCenter(center: c + const Offset(0, 2), width: 34, height: 28);
    canvas.drawOval(bodyRect, Paint()..color = PokoPalette.cream);

    // 栗棕色头顶与背羽（裁切进圆身轮廓里）
    canvas.save();
    canvas.clipPath(Path()..addOval(bodyRect));
    final cap = Path()
      ..moveTo(c.dx - 20, c.dy - 16)
      ..lineTo(c.dx + 18, c.dy - 16)
      ..quadraticBezierTo(c.dx + 12, c.dy - 2, c.dx - 2, c.dy - 2)
      ..quadraticBezierTo(c.dx - 12, c.dy - 2, c.dx - 20, c.dy + 8)
      ..close();
    canvas.drawPath(cap, Paint()..color = PokoPalette.amber_700);
    // 胸口柔和暖米渐变圆肚
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(6, 10), width: 22, height: 14),
      Paint()..color = PokoPalette.amber_50,
    );
    canvas.restore();
    canvas.drawOval(bodyRect, outline);

    // 头顶呆毛小羽簇
    final tuft = Path()
      ..moveTo(c.dx - 3, c.dy - 11)
      ..quadraticBezierTo(c.dx - 7, c.dy - 18, c.dx - 1, c.dy - 16)
      ..quadraticBezierTo(c.dx + 2, c.dy - 20, c.dx + 3, c.dy - 11)
      ..close();
    canvas.drawPath(tuft, Paint()..color = PokoPalette.amber_700);
    canvas.drawPath(tuft, outline);

    // 收拢的小翅膀（随呼吸微微抖动）
    final wingBob = math.sin(phase * 4) * 1.2;
    canvas.save();
    canvas.translate(c.dx - 6, c.dy + 3 + wingBob);
    canvas.rotate(-0.14);
    final wing = Path()
      ..moveTo(-10, -2)
      ..quadraticBezierTo(0, -8, 10, -1)
      ..quadraticBezierTo(12, 7, 1, 9)
      ..quadraticBezierTo(-9, 8, -10, -2)
      ..close();
    canvas.drawPath(wing, Paint()..color = PokoPalette.amber_800);
    canvas.drawPath(wing, outline);
    // 羽尖浅色弧线
    final featherLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = PokoPalette.amber_300;
    canvas.drawLine(const Offset(-4, 1), const Offset(4, 2), featherLine);
    canvas.drawLine(const Offset(-2, 5), const Offset(5, 5), featherLine);
    canvas.restore();

    // 亮晶晶大眼睛 + 双高光
    final eyeCenter = c + const Offset(8, -2);
    canvas.drawCircle(eyeCenter, 3.3, Paint()..color = PokoPalette.slate_900);
    canvas.drawCircle(eyeCenter + const Offset(1.0, -1.0), 1.15, Paint()..color = Colors.white);
    canvas.drawCircle(eyeCenter + const Offset(-1.0, 1.0), 0.65, Paint()..color = Colors.white);

    // 害羞小腮红
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(9, 4), width: 6.5, height: 3.6),
      Paint()..color = PokoPalette.pink_300.withValues(alpha: 0.72),
    );

    // 小巧弯喙
    final beak = Path()
      ..moveTo(c.dx + 15, c.dy - 2)
      ..quadraticBezierTo(c.dx + 23, c.dy + 0.5, c.dx + 21, c.dy + 2.8)
      ..lineTo(c.dx + 15, c.dy + 4.5)
      ..close();
    canvas.drawPath(beak, Paint()..color = PokoPalette.orange_400);
    canvas.drawPath(beak, outline);

    // 轻轻浮动的啾啾小音符
    final noteY = -20.0 + math.sin(phase * 3) * 2.5;
    final tp = TextPainter(
      text: const TextSpan(
        text: '♪',
        style: TextStyle(
          fontSize: PokoFont.tiny,
          fontWeight: FontWeight.bold,
          color: PokoPalette.amber_700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx + 18, c.dy + noteY));
  }

  void _paintCardboardBox(Canvas canvas, Offset c) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round
      ..color = PokoPalette.amber_900;

    // 接地阴影
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 19), width: 48, height: 9),
      Paint()..color = Colors.black.withValues(alpha: isNight ? 0.28 : 0.14),
    );
    final wiggle = math.sin(phase * 2) * 0.035;
    canvas.save();
    canvas.translate(c.dx, c.dy + 4);
    canvas.rotate(wiggle);

    // 箱内暗色开口
    canvas.drawRect(
      const Rect.fromLTWH(-18, -12, 36, 10),
      Paint()..color = PokoPalette.amber_900.withValues(alpha: 0.72),
    );
    // 左右外翻盖
    final leftFlap = Path()
      ..moveTo(-20, -4)
      ..lineTo(-27, -11)
      ..lineTo(-7, -15)
      ..lineTo(-1, -4)
      ..close();
    canvas.drawPath(leftFlap, Paint()..color = PokoPalette.amber_200);
    canvas.drawPath(leftFlap, outline);

    final rightFlap = Path()
      ..moveTo(20, -4)
      ..lineTo(27, -11)
      ..lineTo(7, -15)
      ..lineTo(1, -4)
      ..close();
    canvas.drawPath(rightFlap, Paint()..color = PokoPalette.amber_400);
    canvas.drawPath(rightFlap, outline);

    // 前箱体
    final boxRect = Rect.fromCenter(center: const Offset(0, 5), width: 42, height: 26);
    final boxRRect = RRect.fromRectAndRadius(boxRect, const Radius.circular(4));
    canvas.drawRRect(boxRRect, Paint()..color = PokoPalette.amber_300);
    // 顶部胶带条
    canvas.drawRect(
      const Rect.fromLTWH(-4.5, -8, 9, 11),
      Paint()..color = PokoPalette.amber_50.withValues(alpha: 0.8),
    );
    canvas.drawRRect(boxRRect, outline);
    // 可爱小猫爪印章
    canvas.drawCircle(const Offset(0, 9), 3.4, Paint()..color = PokoPalette.amber_800);
    for (final toe in const <Offset>[Offset(-4, 4.5), Offset(0, 3), Offset(4, 4.5)]) {
      canvas.drawCircle(toe, 1.5, Paint()..color = PokoPalette.amber_800);
    }
    canvas.restore();
  }

  void _paintCatGift(Canvas canvas, Offset c) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeJoin = StrokeJoin.round
      ..color = PokoPalette.rose_700;
    final pulse = 1.0 + math.sin(phase * 3) * 0.08;

    // 接地阴影
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 17), width: 38, height: 8),
      Paint()..color = Colors.black.withValues(alpha: isNight ? 0.26 : 0.12),
    );
    canvas.drawCircle(
      c,
      20 * pulse,
      Paint()..color = PokoPalette.pink_200.withValues(alpha: 0.42),
    );

    final giftRect = Rect.fromCenter(center: c + const Offset(0, 4), width: 32, height: 24);
    final giftRRect = RRect.fromRectAndRadius(giftRect, const Radius.circular(5));
    canvas.drawRRect(giftRRect, Paint()..color = PokoPalette.cream);
    canvas.drawRect(
      Rect.fromCenter(center: c + const Offset(0, 4), width: 6, height: 24),
      Paint()..color = PokoPalette.pink_400,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c + const Offset(0, 4), width: 32, height: 6),
      Paint()..color = PokoPalette.pink_400,
    );
    canvas.drawRRect(giftRRect, outline);

    // 盒盖
    final lid = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + const Offset(0, -8), width: 35, height: 8),
      const Radius.circular(4),
    );
    canvas.drawRRect(lid, Paint()..color = PokoPalette.pink_100);
    canvas.drawRRect(lid, outline);

    // 蝴蝶结
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(-6, -15), width: 11, height: 7),
      Paint()..color = PokoPalette.pink_500,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(6, -15), width: 11, height: 7),
      Paint()..color = PokoPalette.pink_500,
    );
    canvas.drawCircle(c + const Offset(0, -14), 3.0, Paint()..color = PokoPalette.rose_600);

    // 环绕微光星点
    final sparkleOffset = Offset(math.cos(phase * 2) * 20, -14 + math.sin(phase * 2) * 5);
    canvas.drawCircle(c + sparkleOffset, 2.5, Paint()..color = PokoPalette.amber_300);
  }

  @override
  bool shouldRepaint(covariant _EncounterPainter oldDelegate) => true;
}
