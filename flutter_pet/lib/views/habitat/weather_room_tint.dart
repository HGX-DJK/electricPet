import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/weather_model.dart';
import '../../theme/poko_theme.dart';

/// 一层色调的具体取值（颜色 + 浓度）。
///
/// 单独抽出来是为了让预览工具和界面用同一份规则 —— 免得"预览好看、真机跑偏"。
class RoomWeatherTint {
  final Color color;
  final double alpha;

  const RoomWeatherTint(this.color, this.alpha);

  static RoomWeatherTint of(WeatherCondition condition, bool isDay) {
    switch (condition) {
      case WeatherCondition.clear:
        return RoomWeatherTint(PokoPalette.amber_200, isDay ? 0.05 : 0.16);
      case WeatherCondition.partlyCloudy:
        return RoomWeatherTint(PokoPalette.slate_300, isDay ? 0.07 : 0.18);
      case WeatherCondition.cloudy:
        return RoomWeatherTint(PokoPalette.slate_400, isDay ? 0.14 : 0.24);
      case WeatherCondition.fog:
        return RoomWeatherTint(PokoPalette.slate_300, isDay ? 0.16 : 0.26);
      case WeatherCondition.drizzle:
        return RoomWeatherTint(PokoPalette.slate_500, isDay ? 0.16 : 0.26);
      case WeatherCondition.rain:
        return RoomWeatherTint(PokoPalette.slate_600, isDay ? 0.20 : 0.30);
      case WeatherCondition.heavyRain:
        return RoomWeatherTint(PokoPalette.slate_700, isDay ? 0.24 : 0.34);
      case WeatherCondition.sleet:
        return RoomWeatherTint(PokoPalette.slate_400, isDay ? 0.18 : 0.28);
      case WeatherCondition.snow:
        return RoomWeatherTint(PokoPalette.blue_50, isDay ? 0.12 : 0.20);
      case WeatherCondition.thunderstorm:
        return RoomWeatherTint(PokoPalette.slate_800, isDay ? 0.26 : 0.36);
    }
  }
}

/// 天气给整间屋子蒙的一层色调。
///
/// 窗玻璃只管窗外，屋里其实也得跟着变：阴雨天房间要暗一档、下雪要泛冷白、
/// 雷暴时偶尔闪一下。这层纱放在房间底图之上、界面之下。
class WeatherRoomTint extends StatelessWidget {
  final WeatherCondition? condition;
  final bool isDay;

  /// 闪电闪烁强度 0~1（雷暴时由动画驱动）。
  ///
  /// 用 [ValueListenable] 而不是裸 double：闪电每帧都在变，
  /// 走 notifier 只有这一层会重建，不会把整棵界面树拖着刷一遍。
  final ValueListenable<double>? flashListenable;

  const WeatherRoomTint({
    super.key,
    required this.condition,
    required this.isDay,
    this.flashListenable,
  });

  @override
  Widget build(BuildContext context) {
    final c = condition;
    if (c == null && flashListenable == null) return const SizedBox.shrink();

    final tint = c == null ? null : RoomWeatherTint.of(c, isDay);
    final alpha = tint?.alpha ?? 0.0;
    final color = tint?.color ?? Colors.transparent;

    return IgnorePointer(
      child: Stack(
        children: [
          if (alpha > 0)
            Positioned.fill(
              child: ColoredBox(color: color.withValues(alpha: alpha)),
            ),
          if (flashListenable != null)
            ValueListenableBuilder<double>(
              valueListenable: flashListenable!,
              builder: (_, value, __) {
                if (value <= 0) return const SizedBox.shrink();
                return Positioned.fill(
                  child: ColoredBox(
                    color: Colors.white.withValues(alpha: (value * 0.42).clamp(0.0, 0.42)),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// 雷暴闪电节奏：随机间隔的一次白闪。
///
/// 只在雷暴天气启用；用 [AnimationController] 播 0→1→0 的短脉冲，
/// [LightningPulse] 自己管触发时机，界面只要把 [value] 传给 [WeatherRoomTint]。
class LightningPulse extends StatefulWidget {
  final bool enabled;
  final ValueChanged<double> onPulse;

  const LightningPulse({
    super.key,
    required this.enabled,
    required this.onPulse,
  });

  @override
  State<LightningPulse> createState() => _LightningPulseState();
}

class _LightningPulseState extends State<LightningPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..addListener(() {
        widget.onPulse(_controller.value);
      });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LightningPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _scheduleNext();
    } else if (!widget.enabled && oldWidget.enabled) {
      _timer?.cancel();
    }
  }

  void _scheduleNext() {
    _timer?.cancel();
    if (!widget.enabled || !mounted) return;
    final delay = 5 + math.Random().nextInt(11);
    _timer = Timer(Duration(seconds: delay), () {
      if (!mounted) return;
      _controller.forward(from: 0).then((_) {
        if (mounted) _scheduleNext();
      });
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
