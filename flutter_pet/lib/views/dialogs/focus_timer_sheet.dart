import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/focus_timer.dart';
import '../../widgets/bouncy_touch_feedback.dart';
import '../../theme/poko_theme.dart';

/// 专注计时面板：波可陪你一起专注。
///
/// 计时器本身在主界面里（面板关掉也继续走），这里只负责显示与操作。
class FocusTimerSheet extends StatelessWidget {
  const FocusTimerSheet({
    super.key,
    required this.timer,
    required this.isNight,
    this.onFocusStarted,
    this.onToggleRainAmbient,
    this.isRainAmbient = false,
  });

  final FocusTimer timer;
  final bool isNight;
  final VoidCallback? onFocusStarted;
  final VoidCallback? onToggleRainAmbient;
  final bool isRainAmbient;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return PokoSheetShell(
      isNight: isNight,
      child: AnimatedBuilder(
        animation: timer,
        builder: (context, _) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              PokoSpacing.xl,
              PokoSpacing.sm,
              PokoSpacing.xl,
              PokoSpacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('⏳', style: TextStyle(fontSize: PokoFont.displayMd)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '专注计时',
                            style: TextStyle(
                              fontSize: PokoFont.title,
                              fontWeight: FontWeight.bold,
                              color: t.textPrimary,
                            ),
                          ),
                          Text(
                            '波可在旁边陪着你，时间到了会叫你',
                            style: TextStyle(fontSize: PokoFont.caption, color: t.textMuted),
                          ),
                        ],
                      ),
                    ),
                    BouncyTouchFeedback(
                      scaleDown: 0.9,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.border, width: 0.9),
                        ),
                        child: Icon(Icons.close_rounded, size: 17, color: t.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 环形进度 + 剩余时间
                SizedBox(
                  width: 190,
                  height: 190,
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: timer.progress,
                      trackColor: t.surfaceAlt,
                      valueColor: t.accent,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            timer.clockText,
                            style: TextStyle(
                              fontSize: PokoFont.displayLg,
                              fontWeight: FontWeight.bold,
                              color: t.textPrimary,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            timer.isCompleted
                                ? '完成啦！'
                                : (timer.isRunning ? '专注中' : (timer.isIdle ? '准备开始' : '已暂停')),
                            style: TextStyle(fontSize: PokoFont.caption, color: t.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: PokoSpacing.lg),

                // 时长选择（只在没开始时可选）
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final minutes in const <int>[15, 25, 45])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: _DurationChip(
                          isNight: isNight,
                          label: '$minutes 分钟',
                          selected: timer.plannedMinutes == minutes && timer.isIdle,
                          enabled: timer.isIdle,
                          onTap: () {
                            timer.start(minutes);
                            onFocusStarted?.call();
                          },
                        ),
                      ),
                  ],
                ),
                if (onToggleRainAmbient != null) ...[
                  const SizedBox(height: PokoSpacing.md),
                  BouncyTouchFeedback(
                    scaleDown: 0.95,
                    onTap: onToggleRainAmbient,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isRainAmbient
                            ? PokoPalette.sky_500.withValues(alpha: isNight ? 0.25 : 0.14)
                            : t.surfaceAlt,
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: isRainAmbient ? PokoPalette.sky_400 : t.border,
                        ),
                      ),
                      child: Text(
                        isRainAmbient ? '🌧️ 伴学雨声：已开启' : '🌧️ 开启伴学雨声白噪音',
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          fontWeight: FontWeight.w600,
                          color: isRainAmbient
                              ? (isNight ? PokoPalette.sky_200 : PokoPalette.sky_700)
                              : t.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: PokoSpacing.lg),

                // 主操作
                Row(
                  children: [
                    Expanded(
                      child: _PrimaryButton(
                        isNight: isNight,
                        label: timer.isRunning
                            ? '暂停'
                            : (timer.isCompleted
                                ? '再来一次'
                                : (timer.isIdle ? '开始专注' : '继续')),
                        onTap: () {
                          if (timer.isRunning) {
                            timer.pause();
                          } else if (timer.isIdle || timer.isCompleted) {
                            timer.start(timer.plannedMinutes);
                            onFocusStarted?.call();
                          } else {
                            timer.resume();
                            onFocusStarted?.call();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: PokoSpacing.sm),
                    Expanded(
                      child: _SecondaryButton(
                        isNight: isNight,
                        label: '重置',
                        onTap: timer.isIdle ? null : timer.reset,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PokoSpacing.sm),
                Text(
                  '完成后奖励经验、金币与亲密度，并记入陪伴统计',
                  style: TextStyle(fontSize: PokoFont.tiny, color: t.textMuted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.valueColor,
  });

  final double progress;
  final Color trackColor;
  final Color valueColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;

    // 柔和内圈暖晕
    canvas.drawCircle(
      center,
      radius - 6,
      Paint()..color = valueColor.withValues(alpha: 0.06),
    );

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;
    canvas.drawCircle(center, radius, track);

    if (progress <= 0) return;
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final value = Paint()
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 1.5 * math.pi,
        colors: [PokoPalette.amber_400, PokoPalette.orange_400, PokoPalette.indigo_500],
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      value,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.valueColor != valueColor || old.trackColor != trackColor;
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({
    required this.isNight,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final bool isNight;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.accent : t.surfaceAlt,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          border: Border.all(color: selected ? t.accent : t.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: PokoFont.small,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : (enabled ? t.textPrimary : t.textMuted),
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.isNight,
    required this.label,
    required this.onTap,
  });

  final bool isNight;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.96,
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: PokoPalette.brandGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(PokoRadius.md),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: PokoFont.bodyLg,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.isNight,
    required this.label,
    required this.onTap,
  });

  final bool isNight;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return BouncyTouchFeedback(
      scaleDown: 0.96,
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.surfaceAlt,
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(color: t.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: PokoFont.bodyLg,
            fontWeight: FontWeight.w600,
            color: onTap == null ? t.textMuted : t.textPrimary,
          ),
        ),
      ),
    );
  }
}
