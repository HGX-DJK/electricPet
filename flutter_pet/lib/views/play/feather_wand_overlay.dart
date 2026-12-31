import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 画布直玩 · 物理羽毛逗猫棒叠加层。
///
/// 指尖拖动竹竿柄，4 节弹簧摆绳与彩色羽毛跟随惯性摇曳，
/// 波可会注视、转身、小跑并扑跃抓羽毛，形成连击反馈与结算奖励。
class FeatherWandOverlay extends StatefulWidget {
  final bool isNight;
  final Offset petPosition;
  final Size screenSize;
  final void Function(Offset featherPos, bool active) onWandFeatherMove;
  final void Function(Offset pos, int combo) onPounce;
  final void Function(int catches, int maxCombo) onClose;

  const FeatherWandOverlay({
    super.key,
    required this.isNight,
    required this.petPosition,
    required this.screenSize,
    required this.onWandFeatherMove,
    required this.onPounce,
    required this.onClose,
  });

  @override
  State<FeatherWandOverlay> createState() => _FeatherWandOverlayState();
}

class _WandSpark {
  Offset pos;
  Offset vel;
  double life;
  Color color;
  _WandSpark({
    required this.pos,
    required this.vel,
    required this.life,
    required this.color,
  });
}

class _PounceRing {
  Offset pos;
  double progress;
  Color color;
  _PounceRing({required this.pos, required this.progress, required this.color});
}

class _FeatherWandOverlayState extends State<FeatherWandOverlay>
    with SingleTickerProviderStateMixin {
  static const int _kSegments = 4;
  static const double _kSegLen = 22.0;

  late final Ticker _ticker;
  Duration? _lastElapsed;
  late Offset _handlePos;
  late List<Offset> _nodes;
  late List<Offset> _vels;
  final List<_WandSpark> _sparks = <_WandSpark>[];
  final List<_PounceRing> _rings = <_PounceRing>[];
  final math.Random _rng = math.Random();

  bool _isDragging = false;
  int _catches = 0;
  int _combo = 0;
  int _maxCombo = 0;
  DateTime? _lastPounceAt;

  @override
  void initState() {
    super.initState();
    _handlePos = Offset(
      widget.screenSize.width * 0.62,
      widget.screenSize.height * 0.34,
    );
    _nodes = List<Offset>.generate(
      _kSegments + 1,
      (i) => _handlePos + Offset(-i * 4.0, i * _kSegLen),
    );
    _vels = List<Offset>.filled(_kSegments + 1, Offset.zero);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? 0.016
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.004, 0.04);

    // 弹簧摆绳物理更新
    _nodes[0] = _handlePos;
    _vels[0] = Offset.zero;
    const gravity = 520.0;
    const stiffness = 62.0;
    const damping = 0.88;

    for (var i = 1; i <= _kSegments; i++) {
      final parent = _nodes[i - 1];
      final cur = _nodes[i];
      final diff = cur - parent;
      final dist = diff.distance;
      Offset springForce = Offset.zero;
      if (dist > 0.001) {
        final dir = diff / dist;
        final stretch = dist - _kSegLen;
        springForce = dir * (-stretch * stiffness);
      }
      final sway = math.sin(elapsed.inMilliseconds * 0.004 + i) * 32.0;
      final nextVel = (_vels[i] +
              Offset(springForce.dx + sway, springForce.dy + gravity) * dt) *
          damping;
      _vels[i] = nextVel;
      _nodes[i] = cur + nextVel * dt;

      // 约束最大绳长，避免拉丝
      final after = _nodes[i] - parent;
      if (after.distance > _kSegLen * 1.18) {
        _nodes[i] = parent + (after / after.distance) * (_kSegLen * 1.18);
      }
    }

    final tip = _nodes.last;
    if (_vels.last.distance > 180 && _sparks.length < 24) {
      _sparks.add(
        _WandSpark(
          pos: tip + Offset((_rng.nextDouble() - 0.5) * 14, (_rng.nextDouble() - 0.5) * 14),
          vel: Offset((_rng.nextDouble() - 0.5) * 36, -18 - _rng.nextDouble() * 24),
          life: 1.0,
          color: _rng.nextBool() ? PokoPalette.pink_300 : PokoPalette.amber_300,
        ),
      );
    }

    for (var i = _sparks.length - 1; i >= 0; i--) {
      _sparks[i].pos += _sparks[i].vel * dt;
      _sparks[i].life -= dt * 2.2;
      if (_sparks[i].life <= 0) {
        _sparks.removeAt(i);
      }
    }
    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i].progress += dt * 2.6;
      if (_rings[i].progress >= 1.0) {
        _rings.removeAt(i);
      }
    }

    widget.onWandFeatherMove(tip, _isDragging);

    // 扑跃命中检测
    final now = DateTime.now();
    final sinceLast =
        _lastPounceAt == null ? 99999 : now.difference(_lastPounceAt!).inMilliseconds;
    if (_combo > 0 && sinceLast > 4500) {
      _combo = 0;
    }
    if ((tip - widget.petPosition).distance < 72.0 && sinceLast > 780) {
      _lastPounceAt = now;
      _catches++;
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;
      SoundService.playPop();
      HapticService.medium();
      for (var i = 0; i < 8; i++) {
        final angle = (math.pi * 2 / 8) * i + _rng.nextDouble() * 0.4;
        _sparks.add(
          _WandSpark(
            pos: tip,
            vel: Offset(math.cos(angle) * 90, math.sin(angle) * 90 - 20),
            life: 1.0,
            color: i.isEven ? PokoPalette.pink_400 : PokoPalette.amber_400,
          ),
        );
      }
      _rings.add(
        _PounceRing(
          pos: tip,
          progress: 0.0,
          color: _combo >= 4 ? PokoPalette.amber_400 : PokoPalette.pink_400,
        ),
      );
      widget.onPounce(tip, _combo);
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _updateHandle(Offset pos) {
    _handlePos = Offset(
      pos.dx.clamp(28.0, widget.screenSize.width - 28.0),
      pos.dy.clamp(112.0, widget.screenSize.height - 96.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('feather_wand_canvas'),
            behavior: HitTestBehavior.translucent,
            onPanStart: (d) {
              _isDragging = true;
              _updateHandle(d.localPosition);
              HapticService.selection();
            },
            onPanUpdate: (d) {
              _isDragging = true;
              _updateHandle(d.localPosition);
            },
            onPanEnd: (_) {
              _isDragging = false;
            },
            child: CustomPaint(
              painter: _FeatherWandPainter(
                nodes: _nodes,
                sparks: _sparks,
                rings: _rings,
                isNight: widget.isNight,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        // 顶部紧凑计分胶囊
        Positioned(
          top: 74,
          left: 14,
          right: 14,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: (widget.isNight ? t.surface : PokoPalette.cream)
                          .withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: widget.isNight
                            ? PokoPalette.pink_400.withValues(alpha: 0.45)
                            : PokoPalette.amber_200,
                      ),
                      boxShadow: PokoShadow.soft(
                        widget.isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🪶', style: TextStyle(fontSize: PokoFont.body)),
                        const SizedBox(width: 5),
                        Text(
                          '扑中 $_catches 次',
                          style: TextStyle(
                            fontSize: PokoFont.small,
                            fontWeight: FontWeight.bold,
                            color: widget.isNight ? Colors.white : PokoPalette.amber_900,
                          ),
                        ),
                        if (_combo >= 2) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: PokoPalette.pink_500.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(PokoRadius.pill),
                            ),
                            child: Text(
                              _combo >= 8
                                  ? '🔥 x$_combo 空中猫影'
                                  : _combo >= 5
                                      ? '🔥 x$_combo 飞扑狂热'
                                      : _combo >= 3
                                          ? '🔥 x$_combo 渐入佳境'
                                          : '🔥 x$_combo',
                              style: TextStyle(
                                fontSize: PokoFont.tiny,
                                fontWeight: FontWeight.bold,
                                color: widget.isNight
                                    ? PokoPalette.pink_300
                                    : PokoPalette.pink_600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              BouncyTouchFeedback(
                key: const ValueKey('feather_wand_close'),
                scaleDown: 0.94,
                onTap: () => widget.onClose(_catches, _maxCombo),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [PokoPalette.pink_400, PokoPalette.pink_600],
                    ),
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    boxShadow: PokoShadow.soft(PokoPalette.pink_500),
                  ),
                  child: const Text(
                    '收起领奖',
                    style: TextStyle(
                      fontSize: PokoFont.small,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_catches == 0)
          Positioned(
            bottom: 24,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: (widget.isNight ? t.surface : PokoPalette.cream)
                        .withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: Border.all(
                      color: widget.isNight
                          ? PokoPalette.night_border
                          : PokoPalette.amber_200,
                    ),
                  ),
                  child: Text(
                    '拖动屏幕晃动羽毛，引诱波可扑跃连击~',
                    style: TextStyle(
                      fontSize: PokoFont.caption,
                      fontWeight: FontWeight.w600,
                      color: widget.isNight ? PokoPalette.slate_200 : PokoPalette.amber_900,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FeatherWandPainter extends CustomPainter {
  final List<Offset> nodes;
  final List<_WandSpark> sparks;
  final List<_PounceRing> rings;
  final bool isNight;

  const _FeatherWandPainter({
    required this.nodes,
    required this.sparks,
    required this.rings,
    required this.isNight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.length < 2) return;

    // 0. 扑中扩散冲击波环
    for (final r in rings) {
      canvas.drawCircle(
        r.pos,
        12 + r.progress * 44,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 * (1.0 - r.progress)
          ..color = r.color.withValues(alpha: (1.0 - r.progress).clamp(0.0, 1.0)),
      );
    }

    // 1. 闪粉拖尾与命中火花
    for (final s in sparks) {
      final paint = Paint()
        ..color = s.color.withValues(alpha: s.life.clamp(0.0, 1.0) * 0.85);
      canvas.drawCircle(s.pos, 2.5 + s.life * 2.5, paint);
    }

    // 2. 竹竿手柄（从右上斜向伸至手指节点）
    final handleTip = nodes.first;
    final rodStart = handleTip + const Offset(58, -42);
    final rodShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.16)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(rodStart + const Offset(0, 3), handleTip + const Offset(0, 3), rodShadow);

    final rodPaint = Paint()
      ..shader = const LinearGradient(
        colors: [PokoPalette.amber_600, PokoPalette.amber_300],
      ).createShader(Rect.fromPoints(rodStart, handleTip))
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(rodStart, handleTip, rodPaint);

    // 3. 柔软弹力细绳
    final path = Path()..moveTo(nodes.first.dx, nodes.first.dy);
    for (var i = 1; i < nodes.length; i++) {
      final prev = nodes[i - 1];
      final cur = nodes[i];
      final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    path.lineTo(nodes.last.dx, nodes.last.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = isNight ? PokoPalette.amber_200 : PokoPalette.amber_700
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // 4. 金色小铃铛 + 三层羽毛
    final tip = nodes.last;
    final prev = nodes[nodes.length - 2];
    final angle = math.atan2(tip.dy - prev.dy, tip.dx - prev.dx);

    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(angle - math.pi / 2);

    _drawFeather(canvas, -0.35, 26, PokoPalette.amber_300, PokoPalette.amber_500);
    _drawFeather(canvas, 0.35, 24, PokoPalette.sky_300, PokoPalette.sky_500);
    _drawFeather(canvas, 0.0, 30, PokoPalette.pink_300, PokoPalette.pink_500);

    // 铃铛珠
    canvas.drawCircle(
      Offset.zero,
      5.5,
      Paint()..color = PokoPalette.amber_400,
    );
    canvas.drawCircle(
      const Offset(-1.5, -1.5),
      1.8,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.restore();
  }

  void _drawFeather(
    Canvas canvas,
    double tilt,
    double length,
    Color fill,
    Color vein,
  ) {
    canvas.save();
    canvas.rotate(tilt);
    final p = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(9, length * 0.45, 0, length)
      ..quadraticBezierTo(-9, length * 0.45, 0, 0);
    canvas.drawPath(p, Paint()..color = fill.withValues(alpha: 0.94));
    canvas.drawLine(
      Offset.zero,
      Offset(0, length * 0.9),
      Paint()
        ..color = vein.withValues(alpha: 0.55)
        ..strokeWidth = 1.1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FeatherWandPainter oldDelegate) => true;
}
