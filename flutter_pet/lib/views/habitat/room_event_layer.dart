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
/// 定时在房间角落 / 窗台 / 半空刷出可点击的小惊喜：
/// - 蝴蝶：在半空划出 8 字轻舞
/// - 神秘纸箱：落在右侧木地板等待波可探头
/// - 波可献宝：系着粉色丝带的小礼物放在圆毯边缘
/// - 窗台访客：白天胖麻雀 / 夜晚荧光月蛾停在窗台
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
        return Offset(l.screen.width * 0.62, l.floorTop - 52);
      case RoomEncounterType.cardboardBox:
        return Offset(math.max(48.0, l.screen.width - 96), l.floorTop + 82);
      case RoomEncounterType.catGift:
        return Offset(l.screen.width * 0.63, l.nestY + 52);
      case RoomEncounterType.windowVisitor:
        final glass = l.windowGlass;
        if (glass != null) {
          return Offset(glass.center.dx + 18, glass.bottom - 34);
        }
        return Offset(l.screen.width * 0.56, l.floorTop - 88);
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
            ? Offset(math.sin(phase) * 26, math.sin(phase * 2) * 12)
            : active == RoomEncounterType.windowVisitor
                ? Offset(0, math.sin(phase * 2) * 3.0)
                : Offset.zero;
        final pos = anchor + drift;
        return Positioned(
          left: (pos.dx - 34).clamp(8.0, math.max(8.0, widget.roomLayout.screen.width - 76)),
          top: (pos.dy - 34).clamp(68.0, math.max(68.0, widget.roomLayout.screen.height - 140)),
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
                  width: 62,
                  height: 52,
                  child: CustomPaint(
                    painter: _EncounterPainter(
                      type: active,
                      phase: phase,
                      isNight: widget.isNight,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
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
    final c = Offset(size.width / 2, size.height / 2);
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
        _paintWindowVisitor(canvas, c);
        break;
    }
  }

  void _paintButterfly(Canvas canvas, Offset c) {
    final flap = 0.45 + 0.55 * math.sin(phase * 6).abs();
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(flap, 1.0);
    final wingColor = isNight ? PokoPalette.sky_300 : PokoPalette.amber_300;
    final edgeColor = isNight ? PokoPalette.violet_400 : PokoPalette.pink_400;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-11, -5), width: 20, height: 15),
      Paint()..color = wingColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(11, -5), width: 20, height: 15),
      Paint()..color = wingColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-9, 8), width: 14, height: 11),
      Paint()..color = edgeColor.withValues(alpha: 0.85),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(9, 8), width: 14, height: 11),
      Paint()..color = edgeColor.withValues(alpha: 0.85),
    );
    canvas.restore();
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 4.5, height: 18),
      Paint()..color = PokoPalette.slate_700,
    );
  }

  void _paintCardboardBox(Canvas canvas, Offset c) {
    final wiggle = math.sin(phase * 2) * 0.04;
    canvas.save();
    canvas.translate(c.dx, c.dy + 4);
    canvas.rotate(wiggle);
    // 箱体
    final boxRect = Rect.fromCenter(center: const Offset(0, 4), width: 44, height: 30);
    canvas.drawRRect(
      RRect.fromRectAndRadius(boxRect, const Radius.circular(4)),
      Paint()..color = PokoPalette.amber_300,
    );
    // 左右翻盖
    canvas.drawRect(
      const Rect.fromLTWH(-26, -13, 24, 9),
      Paint()..color = PokoPalette.amber_200,
    );
    canvas.drawRect(
      const Rect.fromLTWH(2, -13, 24, 9),
      Paint()..color = PokoPalette.amber_400,
    );
    // 胶带与爪印标识
    canvas.drawRect(
      const Rect.fromLTWH(-5, -11, 10, 26),
      Paint()..color = PokoPalette.amber_500.withValues(alpha: 0.4),
    );
    canvas.drawCircle(const Offset(0, 6), 4, Paint()..color = PokoPalette.amber_700);
    canvas.restore();
  }

  void _paintCatGift(Canvas canvas, Offset c) {
    final pulse = 1.0 + math.sin(phase * 3) * 0.08;
    canvas.drawCircle(
      c,
      20 * pulse,
      Paint()..color = PokoPalette.pink_200.withValues(alpha: 0.45),
    );
    final giftRect = Rect.fromCenter(center: c + const Offset(0, 3), width: 32, height: 26);
    canvas.drawRRect(
      RRect.fromRectAndRadius(giftRect, const Radius.circular(5)),
      Paint()..color = PokoPalette.cream,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(giftRect, const Radius.circular(5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = PokoPalette.pink_400,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c + const Offset(0, 3), width: 6, height: 26),
      Paint()..color = PokoPalette.pink_400,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c + const Offset(0, 3), width: 32, height: 6),
      Paint()..color = PokoPalette.pink_400,
    );
    // 顶部蝴蝶结
    canvas.drawCircle(c + const Offset(-6, -12), 5.5, Paint()..color = PokoPalette.pink_500);
    canvas.drawCircle(c + const Offset(6, -12), 5.5, Paint()..color = PokoPalette.pink_500);
  }

  void _paintWindowVisitor(Canvas canvas, Offset c) {
    if (isNight) {
      // 夜晚发光月蛾
      canvas.drawCircle(
        c,
        18,
        Paint()..color = PokoPalette.yellow_200.withValues(alpha: 0.35),
      );
      _paintButterfly(canvas, c);
      return;
    }
    // 白天胖麻雀
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 3), width: 30, height: 24),
      Paint()..color = PokoPalette.amber_200,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(-4, 0), width: 16, height: 14),
      Paint()..color = PokoPalette.amber_600,
    );
    canvas.drawCircle(c + const Offset(8, -2), 2.5, Paint()..color = PokoPalette.slate_900);
    final beak = Path()
      ..moveTo(c.dx + 14, c.dy - 1)
      ..lineTo(c.dx + 22, c.dy + 2)
      ..lineTo(c.dx + 14, c.dy + 5)
      ..close();
    canvas.drawPath(beak, Paint()..color = PokoPalette.orange_500);
  }

  @override
  bool shouldRepaint(covariant _EncounterPainter oldDelegate) => true;
}
