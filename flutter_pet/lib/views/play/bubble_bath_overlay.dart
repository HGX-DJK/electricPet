import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

enum _BathStage { scrub, rinse, dry }

class _FoamBubble {
  Offset pos;
  double radius;
  double phase;
  bool tintedPink;
  _FoamBubble({
    required this.pos,
    required this.radius,
    required this.phase,
    required this.tintedPink,
  });
}

class _WaterDrop {
  Offset pos;
  double vy;
  double life;
  _WaterDrop({required this.pos, required this.vy, required this.life});
}

/// 画布直玩 · 三段式沉浸泡泡澡（揉泡泡 → 温水冲净 → 吹干香喷喷）。
class BubbleBathOverlay extends StatefulWidget {
  final bool isNight;
  final Offset petPosition;
  final VoidCallback onScrubTick;
  final void Function({required bool manualScrub}) onComplete;
  final VoidCallback onCancel;

  const BubbleBathOverlay({
    super.key,
    required this.isNight,
    required this.petPosition,
    required this.onScrubTick,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  State<BubbleBathOverlay> createState() => _BubbleBathOverlayState();
}

class _BubbleBathOverlayState extends State<BubbleBathOverlay>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  final List<_FoamBubble> _bubbles = <_FoamBubble>[];
  final List<_WaterDrop> _drops = <_WaterDrop>[];

  late final AnimationController _loop;
  Timer? _dryTimer;
  DateTime? _lastFeedback;

  _BathStage _stage = _BathStage.scrub;
  double _progress = 0.0; // 0 -> 1 in scrub, 1 -> 0 in rinse
  Offset? _cursorPos;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )
      ..addListener(_tickEffects)
      ..repeat();
  }

  @override
  void dispose() {
    _dryTimer?.cancel();
    _loop.dispose();
    super.dispose();
  }

  void _tickEffects() {
    if (!mounted) return;
    if (_drops.isEmpty && _stage != _BathStage.dry) return;
    for (var i = _drops.length - 1; i >= 0; i--) {
      final d = _drops[i];
      d.pos = Offset(d.pos.dx, d.pos.dy + d.vy);
      d.life -= 0.055;
      if (d.life <= 0) {
        _drops.removeAt(i);
      }
    }
    if (_stage == _BathStage.dry) {
      setState(() {});
    }
  }

  void _handleDrag(Offset localPos) {
    if (_completed) return;
    setState(() {
      _cursorPos = localPos;
    });

    final nearPet = (localPos - widget.petPosition).distance < 125.0;
    final now = DateTime.now();
    final canPing =
        _lastFeedback == null || now.difference(_lastFeedback!).inMilliseconds > 180;

    if (_stage == _BathStage.scrub && nearPet) {
      _progress = (_progress + 0.032).clamp(0.0, 1.0);
      if (_bubbles.length < 44) {
        _bubbles.add(
          _FoamBubble(
            pos: widget.petPosition +
                Offset(
                  (_rng.nextDouble() - 0.5) * 108,
                  (_rng.nextDouble() - 0.5) * 92,
                ),
            radius: 10 + _rng.nextDouble() * 14,
            phase: _rng.nextDouble() * math.pi * 2,
            tintedPink: _rng.nextBool(),
          ),
        );
      }
      if (canPing) {
        _lastFeedback = now;
        HapticService.light();
        SoundService.playPop();
        widget.onScrubTick();
      }
      if (_progress >= 1.0) {
        _stage = _BathStage.rinse;
        HapticService.medium();
        SoundService.playWaterDrop();
      }
      setState(() {});
    } else if (_stage == _BathStage.rinse) {
      for (var i = 0; i < 3 && _drops.length < 36; i++) {
        _drops.add(
          _WaterDrop(
            pos: localPos + Offset((_rng.nextDouble() - 0.5) * 28, 12),
            vy: 6.5 + _rng.nextDouble() * 4.5,
            life: 1.0,
          ),
        );
      }
      if (nearPet) {
        _progress = (_progress - 0.04).clamp(0.0, 1.0);
        if (_bubbles.isNotEmpty) {
          final targetCount = (_progress * 44).round();
          while (_bubbles.length > targetCount && _bubbles.isNotEmpty) {
            _bubbles.removeLast();
          }
        }
        if (canPing) {
          _lastFeedback = now;
          HapticService.selection();
          SoundService.playWaterDrop();
          widget.onScrubTick();
        }
        if (_progress <= 0.0) {
          _enterDryStage();
        }
      }
      setState(() {});
    }
  }

  void _enterDryStage() {
    _stage = _BathStage.dry;
    _bubbles.clear();
    _drops.clear();
    HapticService.medium();
    SoundService.playMeow(tone: MeowTone.soft);
    _dryTimer?.cancel();
    _dryTimer = Timer(const Duration(milliseconds: 1100), () {
      _finish(manualScrub: true);
    });
    setState(() {});
  }

  void _finish({required bool manualScrub}) {
    if (_completed || !mounted) return;
    _completed = true;
    _dryTimer?.cancel();
    widget.onComplete(manualScrub: manualScrub);
  }

  String get _stageTitle {
    switch (_stage) {
      case _BathStage.scrub:
        return '1/3 · 在波可身上搓出绵密泡泡';
      case _BathStage.rinse:
        return '2/3 · 拖动花洒温水冲净泡泡';
      case _BathStage.dry:
        return '3/3 · 暖风吹干，浑身香喷喷！';
    }
  }

  double get _overallProgress {
    switch (_stage) {
      case _BathStage.scrub:
        return _progress * 0.5;
      case _BathStage.rinse:
        return 0.5 + (1.0 - _progress) * 0.45;
      case _BathStage.dry:
        return 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('bubble_bath_canvas'),
            behavior: HitTestBehavior.translucent,
            onPanStart: (d) => _handleDrag(d.localPosition),
            onPanUpdate: (d) => _handleDrag(d.localPosition),
            onPanEnd: (_) => setState(() => _cursorPos = null),
            child: AnimatedBuilder(
              animation: _loop,
              builder: (_, __) => CustomPaint(
                painter: _BubbleBathPainter(
                  bubbles: _bubbles,
                  drops: _drops,
                  stage: _stage,
                  cursorPos: _cursorPos,
                  petPosition: widget.petPosition,
                  t: _loop.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        // 顶部步骤进度卡
        Positioned(
          top: 74,
          left: 14,
          right: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: (widget.isNight ? t.surface : PokoPalette.cream)
                  .withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(PokoRadius.lg),
              border: Border.all(
                color: widget.isNight
                    ? PokoPalette.sky_400.withValues(alpha: 0.45)
                    : PokoPalette.sky_200,
              ),
              boxShadow: PokoShadow.soft(
                widget.isNight ? PokoTokens.night.shadow : PokoPalette.sky_500,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      _stage == _BathStage.rinse ? '🚿' : '🫧',
                      style: const TextStyle(fontSize: PokoFont.bodyLg),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _stageTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          fontWeight: FontWeight.bold,
                          color: widget.isNight ? Colors.white : PokoPalette.slate_800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    BouncyTouchFeedback(
                      key: const ValueKey('bubble_bath_quick_finish'),
                      scaleDown: 0.94,
                      onTap: () => _finish(manualScrub: false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: PokoPalette.sky_500.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                        ),
                        child: Text(
                          '一键洗好',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.bold,
                            color: widget.isNight
                                ? PokoPalette.sky_300
                                : PokoPalette.sky_700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    BouncyTouchFeedback(
                      scaleDown: 0.9,
                      onTap: widget.onCancel,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close_rounded, size: 15, color: t.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _overallProgress,
                    minHeight: 5,
                    backgroundColor: widget.isNight
                        ? PokoPalette.night_border
                        : PokoPalette.sky_100,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _stage == _BathStage.dry
                          ? PokoPalette.amber_400
                          : PokoPalette.sky_500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BubbleBathPainter extends CustomPainter {
  final List<_FoamBubble> bubbles;
  final List<_WaterDrop> drops;
  final _BathStage stage;
  final Offset? cursorPos;
  final Offset petPosition;
  final double t;

  const _BubbleBathPainter({
    required this.bubbles,
    required this.drops,
    required this.stage,
    required this.cursorPos,
    required this.petPosition,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 泡泡层
    for (final b in bubbles) {
      final bob = math.sin(t * math.pi * 2 + b.phase) * 3.0;
      final c = Offset(b.pos.dx, b.pos.dy + bob);
      final tint = b.tintedPink ? PokoPalette.pink_200 : PokoPalette.sky_200;
      final rect = Rect.fromCircle(center: c, radius: b.radius);
      canvas.drawCircle(
        c,
        b.radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            colors: [
              Colors.white.withValues(alpha: 0.92),
              tint.withValues(alpha: 0.56),
              Colors.white.withValues(alpha: 0.80),
            ],
          ).createShader(rect),
      );
      canvas.drawCircle(
        c,
        b.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        c + Offset(-b.radius * 0.3, -b.radius * 0.3),
        b.radius * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    // 冲水水滴
    for (final d in drops) {
      canvas.drawOval(
        Rect.fromCenter(center: d.pos, width: 4.5, height: 9.0),
        Paint()..color = PokoPalette.sky_400.withValues(alpha: d.life.clamp(0.0, 1.0) * 0.85),
      );
    }

    // 吹干暖风星环
    if (stage == _BathStage.dry) {
      for (var i = 0; i < 6; i++) {
        final angle = t * math.pi * 2 + (math.pi * 2 / 6) * i;
        final pos = petPosition + Offset(math.cos(angle) * 66, math.sin(angle) * 44);
        canvas.drawCircle(
          pos,
          5.0,
          Paint()..color = PokoPalette.amber_300.withValues(alpha: 0.8),
        );
      }
    }

    // 跟随指尖的海绵 / 花洒光环
    final cursor = cursorPos;
    if (cursor != null) {
      if (stage == _BathStage.scrub) {
        final sponge = RRect.fromRectAndRadius(
          Rect.fromCenter(center: cursor, width: 42, height: 28),
          const Radius.circular(PokoRadius.xs),
        );
        canvas.drawRRect(sponge, Paint()..color = PokoPalette.amber_300.withValues(alpha: 0.92));
        canvas.drawRRect(
          sponge,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = PokoPalette.amber_600.withValues(alpha: 0.7),
        );
      } else if (stage == _BathStage.rinse) {
        final head = RRect.fromRectAndRadius(
          Rect.fromCenter(center: cursor, width: 46, height: 20),
          const Radius.circular(PokoRadius.xs),
        );
        canvas.drawRRect(head, Paint()..color = PokoPalette.sky_400.withValues(alpha: 0.95));
        canvas.drawRRect(
          head,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BubbleBathPainter oldDelegate) => true;
}
