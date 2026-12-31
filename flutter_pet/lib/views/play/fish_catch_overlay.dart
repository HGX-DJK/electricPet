import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

enum _TreatKind { fish, salmon, star, pepper }

class _FallingTreat {
  Offset pos;
  double vy;
  _TreatKind kind;
  double wobble;
  _FallingTreat({
    required this.pos,
    required this.vy,
    required this.kind,
    required this.wobble,
  });
}

class _CatchRing {
  Offset pos;
  double progress;
  Color color;
  _CatchRing({required this.pos, required this.progress, required this.color});
}

/// 画布直玩 · 20 秒接小鱼干挑战（直接在房间地板上左右滑动波可接住飘落美味）。
class FishCatchOverlay extends StatefulWidget {
  final bool isNight;
  final double floorY;
  final double initialPetX;
  final int bestScore;
  final void Function(double x, bool facingLeft) onMovePetX;
  final void Function(Offset pos, String emoji, int delta, int combo) onCatchItem;
  final void Function(int score, int maxCombo) onRoundFinish;
  final VoidCallback onClose;

  const FishCatchOverlay({
    super.key,
    required this.isNight,
    required this.floorY,
    required this.initialPetX,
    required this.bestScore,
    required this.onMovePetX,
    required this.onCatchItem,
    required this.onRoundFinish,
    required this.onClose,
  });

  @override
  State<FishCatchOverlay> createState() => _FishCatchOverlayState();
}

class _FishCatchOverlayState extends State<FishCatchOverlay>
    with SingleTickerProviderStateMixin {
  static const double _kRoundSeconds = 20.0;

  late final Ticker _ticker;
  final math.Random _rng = math.Random();
  final List<_FallingTreat> _treats = <_FallingTreat>[];
  final List<_CatchRing> _rings = <_CatchRing>[];

  Duration? _lastElapsed;
  double _timeLeft = _kRoundSeconds;
  double _spawnCooldown = 0.25;
  double _petX = 180;
  bool _facingLeft = false;
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  bool _finished = false;
  bool _isNewRecord = false;
  double _width = 390;

  @override
  void initState() {
    super.initState();
    _petX = widget.initialPetX;
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _restart() {
    setState(() {
      _treats.clear();
      _rings.clear();
      _timeLeft = _kRoundSeconds;
      _spawnCooldown = 0.2;
      _score = 0;
      _combo = 0;
      _maxCombo = 0;
      _finished = false;
      _isNewRecord = false;
      _lastElapsed = null;
    });
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? 0.016
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.004, 0.05);

    if (_finished) return;

    _timeLeft = (_timeLeft - dt).clamp(0.0, _kRoundSeconds);
    _spawnCooldown -= dt;
    if (_spawnCooldown <= 0) {
      _spawnTreat();
      final speedUp = (1.0 - _timeLeft / _kRoundSeconds) * 0.22;
      _spawnCooldown = (0.68 - speedUp + _rng.nextDouble() * 0.24).clamp(0.32, 0.85);
    }

    for (var i = _treats.length - 1; i >= 0; i--) {
      final item = _treats[i];
      item.wobble += dt * 4.0;
      item.pos = Offset(
        item.pos.dx + math.sin(item.wobble) * 18.0 * dt,
        item.pos.dy + item.vy * dt,
      );

      final caught = (item.pos.dx - _petX).abs() < 48.0 &&
          (item.pos.dy - (widget.floorY - 12)).abs() < 42.0;
      if (caught) {
        _handleCatch(item);
        _treats.removeAt(i);
        continue;
      }
      if (item.pos.dy > widget.floorY + 56) {
        if (item.kind != _TreatKind.pepper) {
          _combo = 0;
        }
        _treats.removeAt(i);
      }
    }

    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i].progress += dt * 2.8;
      if (_rings[i].progress >= 1.0) {
        _rings.removeAt(i);
      }
    }

    if (_timeLeft <= 0) {
      _finished = true;
      _isNewRecord = _score > widget.bestScore;
      _ticker.stop();
      HapticService.medium();
      SoundService.playMeow(tone: MeowTone.sweet);
      widget.onRoundFinish(_score, _maxCombo);
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _spawnTreat() {
    final roll = _rng.nextDouble();
    final kind = roll < 0.60
        ? _TreatKind.fish
        : roll < 0.78
            ? _TreatKind.salmon
            : roll < 0.90
                ? _TreatKind.star
                : _TreatKind.pepper;
    final x = 36.0 + _rng.nextDouble() * math.max(120.0, _width - 72.0);
    final vy = 155.0 + _rng.nextDouble() * 85.0;
    _treats.add(
      _FallingTreat(
        pos: Offset(x, 128.0),
        vy: vy,
        kind: kind,
        wobble: _rng.nextDouble() * math.pi * 2,
      ),
    );
  }

  void _handleCatch(_FallingTreat item) {
    if (item.kind == _TreatKind.pepper) {
      _combo = 0;
      _score = math.max(0, _score - 1);
      HapticService.light();
      _rings.add(
        _CatchRing(pos: item.pos, progress: 0.0, color: PokoPalette.red_400),
      );
      widget.onCatchItem(item.pos, '🌶️', -1, 0);
      return;
    }

    _combo++;
    if (_combo > _maxCombo) _maxCombo = _combo;
    var delta = switch (item.kind) {
      _TreatKind.fish => 1,
      _TreatKind.salmon => 3,
      _TreatKind.star => 2,
      _TreatKind.pepper => -1,
    };
    if (_combo >= 5 && _combo % 5 == 0) {
      delta += 1;
    }
    _score += delta;
    SoundService.playPop();
    if (_combo >= 5) {
      HapticService.medium();
    } else {
      HapticService.selection();
    }
    final emoji = switch (item.kind) {
      _TreatKind.fish => '🐟',
      _TreatKind.salmon => '🍣',
      _TreatKind.star => '⭐',
      _TreatKind.pepper => '🌶️',
    };
    final ringColor = switch (item.kind) {
      _TreatKind.fish => PokoPalette.sky_400,
      _TreatKind.salmon => PokoPalette.orange_400,
      _TreatKind.star => PokoPalette.amber_400,
      _TreatKind.pepper => PokoPalette.red_400,
    };
    _rings.add(_CatchRing(pos: item.pos, progress: 0.0, color: ringColor));
    widget.onCatchItem(item.pos, emoji, delta, _combo);
  }

  void _moveTo(double x) {
    final clamped = x.clamp(44.0, math.max(44.0, _width - 44.0)).toDouble();
    if ((clamped - _petX).abs() > 0.5) {
      _facingLeft = clamped < _petX;
    }
    _petX = clamped;
    widget.onMovePetX(_petX, _facingLeft);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('fish_catch_canvas'),
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (d) => _moveTo(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => _moveTo(d.localPosition.dx),
                onPanUpdate: (d) => _moveTo(d.localPosition.dx),
                child: CustomPaint(
                  painter: _FishCatchPainter(
                    treats: _treats,
                    rings: _rings,
                    petX: _petX,
                    floorY: widget.floorY,
                    isFever: _combo >= 5,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            // 顶部计时与计分条（含 Fever 徽章与倒计时进度条）
            Positioned(
              top: 74,
              left: 14,
              right: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: (widget.isNight ? t.surface : PokoPalette.cream)
                              .withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                          border: Border.all(
                            color: _combo >= 5
                                ? PokoPalette.orange_400
                                : (widget.isNight
                                    ? PokoPalette.amber_500.withValues(alpha: 0.45)
                                    : PokoPalette.amber_200),
                            width: _combo >= 5 ? 1.4 : 1.0,
                          ),
                          boxShadow: _combo >= 5
                              ? PokoShadow.soft(PokoPalette.orange_400)
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🐟', style: TextStyle(fontSize: PokoFont.body)),
                            const SizedBox(width: 5),
                            Text(
                              '$_score 分',
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                fontWeight: FontWeight.bold,
                                color: widget.isNight ? Colors.white : PokoPalette.amber_900,
                              ),
                            ),
                            if (_combo >= 2) ...[
                              const SizedBox(width: 6),
                              Text(
                                _combo >= 5 ? '🔥x$_combo' : 'x$_combo',
                                style: TextStyle(
                                  fontSize: PokoFont.tiny,
                                  fontWeight: FontWeight.bold,
                                  color: widget.isNight
                                      ? PokoPalette.orange_300
                                      : PokoPalette.orange_600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: (widget.isNight ? t.surface : PokoPalette.cream)
                              .withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                          border: Border.all(
                            color: _timeLeft <= 5
                                ? PokoPalette.red_400
                                : (widget.isNight
                                    ? PokoPalette.night_border
                                    : PokoPalette.sky_200),
                          ),
                        ),
                        child: Text(
                          '⏱ ${_timeLeft.ceil()}s',
                          style: TextStyle(
                            fontSize: PokoFont.small,
                            fontWeight: FontWeight.bold,
                            color: _timeLeft <= 5
                                ? PokoPalette.red_500
                                : (widget.isNight ? Colors.white : PokoPalette.sky_700),
                          ),
                        ),
                      ),
                      const Spacer(),
                      BouncyTouchFeedback(
                        scaleDown: 0.92,
                        onTap: widget.onClose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: (widget.isNight ? t.surfaceAlt : Colors.white)
                                .withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                            border: Border.all(color: t.border),
                          ),
                          child: Text(
                            '退出',
                            style: TextStyle(
                              fontSize: PokoFont.small,
                              fontWeight: FontWeight.w600,
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (_timeLeft / _kRoundSeconds).clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: widget.isNight
                          ? PokoPalette.night_border.withValues(alpha: 0.7)
                          : Colors.white.withValues(alpha: 0.7),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _timeLeft <= 5
                            ? PokoPalette.red_400
                            : (_combo >= 5
                                ? PokoPalette.orange_400
                                : PokoPalette.amber_400),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!_finished)
              Positioned(
                bottom: 24,
                left: 24,
                right: 24,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: (widget.isNight ? t.surface : PokoPalette.cream)
                            .withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: widget.isNight
                              ? PokoPalette.night_border
                              : PokoPalette.amber_200,
                        ),
                      ),
                      child: Text(
                        '左右拖动波可接小鱼干，躲开红辣椒🌶️',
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
            if (_finished)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.28),
                  alignment: Alignment.center,
                  child: Container(
                    width: math.min(310, _width - 40),
                    padding: const EdgeInsets.all(PokoSpacing.xl),
                    decoration: BoxDecoration(
                      color: widget.isNight ? t.surface : PokoPalette.cream,
                      borderRadius: BorderRadius.circular(PokoRadius.xl),
                      border: Border.all(
                        color: widget.isNight
                            ? PokoPalette.amber_500.withValues(alpha: 0.5)
                            : PokoPalette.amber_200,
                      ),
                      boxShadow: PokoShadow.layer(
                        widget.isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🐟', style: TextStyle(fontSize: 40)),
                        const SizedBox(height: PokoSpacing.xs),
                        Text(
                          _isNewRecord ? '破纪录啦！' : '小鱼干满载而归~',
                          style: TextStyle(
                            fontSize: PokoFont.title,
                            fontWeight: FontWeight.bold,
                            color: t.textPrimary,
                          ),
                        ),
                        const SizedBox(height: PokoSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _summaryStat('本局得分', '$_score', t),
                            _summaryStat('最高连击', 'x$_maxCombo', t),
                            _summaryStat(
                              '历史最佳',
                              '${math.max(_score, widget.bestScore)}',
                              t,
                            ),
                          ],
                        ),
                        const SizedBox(height: PokoSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: BouncyTouchFeedback(
                                scaleDown: 0.95,
                                onTap: widget.onClose,
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: t.surfaceAlt,
                                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                                    border: Border.all(color: t.border),
                                  ),
                                  child: Text(
                                    '回到小窝',
                                    style: TextStyle(
                                      fontSize: PokoFont.body,
                                      fontWeight: FontWeight.w600,
                                      color: t.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: PokoSpacing.sm),
                            Expanded(
                              child: BouncyTouchFeedback(
                                scaleDown: 0.95,
                                onTap: _restart,
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        PokoPalette.amber_400,
                                        PokoPalette.amber_600,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                                  ),
                                  child: const Text(
                                    '再来一局',
                                    style: TextStyle(
                                      fontSize: PokoFont.body,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _summaryStat(String label, String value, PokoTokens t) => Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: PokoFont.headline,
              fontWeight: FontWeight.bold,
              color: widget.isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: PokoFont.tiny, color: t.textSecondary),
          ),
        ],
      );
}

class _FishCatchPainter extends CustomPainter {
  final List<_FallingTreat> treats;
  final List<_CatchRing> rings;
  final double petX;
  final double floorY;
  final bool isFever;

  const _FishCatchPainter({
    required this.treats,
    required this.rings,
    required this.petX,
    required this.floorY,
    required this.isFever,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 脚下接取柔光提示区
    final padColor = isFever ? PokoPalette.orange_300 : PokoPalette.amber_200;
    final padRect = Rect.fromCenter(
      center: Offset(petX, floorY + 26),
      width: isFever ? 108 : 92,
      height: 22,
    );
    canvas.drawOval(
      padRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            padColor.withValues(alpha: isFever ? 0.55 : 0.34),
            padColor.withValues(alpha: 0.0),
          ],
        ).createShader(padRect),
    );

    for (final r in rings) {
      final radius = 14.0 + r.progress * 34.0;
      canvas.drawCircle(
        r.pos,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 * (1.0 - r.progress)
          ..color = r.color.withValues(alpha: (1.0 - r.progress).clamp(0.0, 1.0)),
      );
    }

    for (final item in treats) {
      final glow = switch (item.kind) {
        _TreatKind.fish => PokoPalette.sky_300,
        _TreatKind.salmon => PokoPalette.orange_300,
        _TreatKind.star => PokoPalette.amber_300,
        _TreatKind.pepper => PokoPalette.red_300,
      };
      // 下落动态拖尾
      canvas.drawCircle(
        item.pos + const Offset(0, -24),
        4.5,
        Paint()..color = glow.withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        item.pos + const Offset(0, -34),
        2.8,
        Paint()..color = glow.withValues(alpha: 0.18),
      );

      canvas.save();
      canvas.translate(item.pos.dx, item.pos.dy);
      canvas.rotate(math.sin(item.wobble) * 0.14);
      canvas.drawCircle(
        Offset.zero,
        20,
        Paint()..color = glow.withValues(alpha: 0.38),
      );
      canvas.drawCircle(
        Offset.zero,
        20,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.85),
      );
      final glyph = switch (item.kind) {
        _TreatKind.fish => '🐟',
        _TreatKind.salmon => '🍣',
        _TreatKind.star => '⭐',
        _TreatKind.pepper => '🌶️',
      };
      final tp = TextPainter(
        text: TextSpan(
          text: glyph,
          style: const TextStyle(fontSize: PokoFont.display),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FishCatchPainter oldDelegate) => true;
}
