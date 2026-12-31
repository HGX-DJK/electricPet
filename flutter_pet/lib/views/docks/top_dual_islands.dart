import 'package:flutter/material.dart';
import '../../models/pet_model.dart';
import '../../services/solar_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 顶部双浮空栏：左侧萌宠身份牌 + 右侧四维状态牌。
///
/// 视觉与布局重构要点（这一版是"去面板感"重做）：
///  1. **两岛严格等高**：左右都走同一个 [_islandShell]（统一 minHeight / 圆角 /
///     描边 / 阴影），不再出现"左岛两行高、右岛一行矮"的错位；
///  2. **暖奶油纸感**：底色改用暖奶油半透明 + 1px 暖描边 + 单一柔和阴影，
///     和手绘插画房间同色系，不再是冷白面板压在暖色房间上；
///  3. **层级靠字重与颜色，不再靠边框**：名字 / 等级 / 羁绊合成两行，
///     经验改成头像外圈进度环（原来是溢出到头像外的 Lv 徽章，视觉很乱）；
///  4. **四维读数始终上屏**：图标 + 百分比 + 加粗进度条，任何宽度都显示数字。
class TopDualIslands extends StatelessWidget {
  final PetModel petModel;
  final Size screenSize;
  final bool isNight;
  final SkyTheme circadianTheme;
  final bool isManualSky;
  final String ambientMode;
  final VoidCallback? onAmbientToggle;
  final VoidCallback onIntimacyTap;
  final VoidCallback onSoundToggle;
  final VoidCallback onFootprintsToggle;
  final VoidCallback onSkyRhythmToggle;

  /// 点击四维状态格的互动回调（`'hunger'` / `'mood'` / `'cleanliness'` / `'energy'`）。
  final void Function(String statKey)? onStatTap;

  /// 右岛是否显示那排微晶开关（声音 / 白噪音 / 爪印 / 天象）。
  ///
  /// 主界面传 false：开关全部收进背包抽屉，右岛只留四维数值。
  final bool showControls;

  const TopDualIslands({
    super.key,
    required this.petModel,
    required this.screenSize,
    required this.isNight,
    required this.circadianTheme,
    required this.isManualSky,
    this.ambientMode = 'none',
    this.onAmbientToggle,
    required this.onIntimacyTap,
    required this.onSoundToggle,
    required this.onFootprintsToggle,
    required this.onSkyRhythmToggle,
    this.onStatTap,
    this.showControls = true,
  });

  /// 两岛统一高度 —— 左右共用，保证顶部是一条平齐的线。
  static const double islandHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final bondInfo = petModel.intimacyBondInfo;
    final bondColor = Color(bondInfo['color'] as int);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double avail =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 400.0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左岛上限 47%, 右岛 51% —— 自然避开正中央的天窗景致
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: avail * 0.47),
              child: _leftIsland(context, t, bondInfo, bondColor),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: avail * 0.51),
              child: _rightIsland(context, t),
            ),
          ],
        );
      },
    );
  }

  /// 左侧身份牌：头像（外圈经验环）+ 名字 / 等级 + 亲密与羁绊
  Widget _leftIsland(
    BuildContext context,
    PokoTokens t,
    Map<String, dynamic> bondInfo,
    Color bondColor,
  ) {
    return _islandShell(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _petAvatarBadge(context, t),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 第一行：名字 + 等级（等级不再做成溢出头像的徽章）
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        petModel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: PokoFont.body,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Lv.${petModel.level}',
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: t.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                // 第二行：亲密值 + 羁绊称号（整行可点，弹羁绊面板）
                BouncyTouchFeedback(
                  key: const ValueKey('intimacy_bond_badge'),
                  scaleDown: 0.94,
                  onTap: onIntimacyTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.favorite_rounded,
                        size: PokoFont.tiny,
                        color: isNight ? PokoPalette.rose_400 : PokoPalette.rose_500,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${petModel.intimacy}',
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: isNight ? PokoPalette.rose_300 : PokoPalette.rose_600,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 1,
                        height: 8,
                        color: isNight ? t.border : PokoPalette.amber_200,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        bondInfo['icon'] as String,
                        style: const TextStyle(fontSize: PokoFont.tiny),
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          bondInfo['title'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: bondColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 萌猫头像 + 外圈经验环（环 = 离下一级还有多远）
  Widget _petAvatarBadge(BuildContext context, PokoTokens t) {
    return BouncyTouchFeedback(
      scaleDown: 0.92,
      onTap: onIntimacyTap,
      child: SizedBox(
        width: 36,
        height: 36,
        child: AnimatedBuilder(
          animation: petModel,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  value: petModel.expProgress.clamp(0.0, 1.0),
                  strokeWidth: 3,
                  backgroundColor: isNight
                      ? t.border
                      : PokoPalette.amber_100,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isNight ? PokoPalette.amber_300 : PokoPalette.amber_400,
                  ),
                ),
              ),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isNight
                        ? const [PokoPalette.indigo_600, PokoPalette.violet_800]
                        : const [PokoPalette.glow_soft, PokoPalette.violet_100],
                  ),
                ),
                child: Icon(
                  Icons.pets_rounded,
                  size: PokoFont.bodyLg,
                  color: isNight ? PokoPalette.indigo_200 : PokoPalette.violet_500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 右侧状态牌：四维读数（紧凑模式）或读数 + 开关组（完整模式）
  Widget _rightIsland(BuildContext context, PokoTokens t) {
    if (!showControls) {
      return _islandShell(
        context,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: _statusCapsule(t),
      );
    }
    return _islandShell(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _statusCapsule(t),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _actionPearlButton(
                context,
                t,
                key: const ValueKey('sound_toggle_button'),
                active: SoundService.soundEnabled,
                activeAccent: PokoPalette.indigo_500,
                tooltip: '音效开关',
                onTap: onSoundToggle,
                child: Icon(
                  SoundService.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  size: PokoFont.body,
                  color: SoundService.soundEnabled ? PokoPalette.indigo_500 : t.textMuted,
                ),
              ),
              if (onAmbientToggle != null)
                _actionPearlButton(
                  context,
                  t,
                  key: const ValueKey('ambient_asmr_toggle_button'),
                  active: ambientMode != 'none',
                  activeAccent: ambientMode == 'rain'
                      ? PokoPalette.sky_600
                      : PokoPalette.violet_500,
                  tooltip: '助眠音效',
                  onTap: onAmbientToggle!,
                  child: Icon(
                    ambientMode == 'rain'
                        ? Icons.water_drop_rounded
                        : (ambientMode == 'purr' ? Icons.pets_rounded : Icons.music_note_rounded),
                    size: PokoFont.body,
                    color: ambientMode != 'none'
                        ? (ambientMode == 'rain' ? PokoPalette.sky_500 : PokoPalette.violet_500)
                        : t.textMuted,
                  ),
                ),
              _actionPearlButton(
                context,
                t,
                key: const ValueKey('footprint_toggle_button'),
                active: petModel.enableFootprints,
                activeAccent: PokoPalette.rose_500,
                tooltip: '肉垫爪印',
                onTap: onFootprintsToggle,
                child: Icon(
                  petModel.enableFootprints ? Icons.pets_rounded : Icons.cleaning_services_rounded,
                  size: PokoFont.body,
                  color: petModel.enableFootprints ? PokoPalette.rose_500 : t.textMuted,
                ),
              ),
              _actionPearlButton(
                context,
                t,
                key: const ValueKey('sky_rhythm_toggle_button'),
                active: isManualSky,
                activeAccent: PokoPalette.amber_500,
                tooltip: '流转天象',
                onTap: onSkyRhythmToggle,
                child: Icon(
                  isNight ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                  size: PokoFont.body,
                  color: isManualSky
                      ? PokoPalette.amber_500
                      : (isNight ? PokoPalette.indigo_400 : PokoPalette.amber_500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 四维状态：饱腹 / 心情 / 清洁 / 精力
  ///
  /// 每项 = 图标 + 百分比 + 迷你进度条。数值变化时条形平滑过渡，
  /// 低于阈值时整格变色并呼吸闪烁。读数**任何宽度都显示** ——
  /// 只有图标和细条时玩家看不出具体数值，反而更焦虑。
  Widget _statusCapsule(PokoTokens t) {
    return AnimatedBuilder(
      animation: petModel,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.max,
        children: [
          Expanded(
            child: _StatCell(
              icon: Icons.restaurant_rounded,
              label: '饱腹',
              value: petModel.hunger,
              color: PokoPalette.amber_500,
              textColor: isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
              onTap: onStatTap == null ? null : () => onStatTap!('hunger'),
            ),
          ),
          _capsuleDivider(t),
          Expanded(
            child: _StatCell(
              icon: Icons.favorite_rounded,
              label: '心情',
              value: petModel.mood,
              color: PokoPalette.pink_400,
              textColor: isNight ? PokoPalette.pink_300 : PokoPalette.pink_600,
              onTap: onStatTap == null ? null : () => onStatTap!('mood'),
            ),
          ),
          _capsuleDivider(t),
          Expanded(
            child: _StatCell(
              icon: Icons.cleaning_services_rounded,
              label: '清洁',
              value: petModel.cleanliness,
              color: PokoPalette.sky_400,
              textColor: isNight ? PokoPalette.sky_300 : PokoPalette.sky_700,
              onTap: onStatTap == null ? null : () => onStatTap!('cleanliness'),
            ),
          ),
          _capsuleDivider(t),
          Expanded(
            child: _StatCell(
              icon: Icons.bolt_rounded,
              label: '精力',
              value: petModel.energy,
              color: PokoPalette.violet_400,
              textColor: isNight ? PokoPalette.violet_300 : PokoPalette.violet_600,
              onTap: onStatTap == null ? null : () => onStatTap!('energy'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _capsuleDivider(PokoTokens t) => Container(
        width: 1,
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: isNight ? t.border : PokoPalette.amber_200,
      );

  /// 统一外壳：暖奶油纸感底 + 1px 暖描边 + 单一柔和阴影（两岛共用，保证等高）
  Widget _islandShell(
    BuildContext context, {
    required Widget child,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
  }) {
    final t = context.poko(isNight);
    return RepaintBoundary(
      child: Container(
        constraints: const BoxConstraints(minHeight: islandHeight),
        padding: padding,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isNight
                ? [
                    t.surface.withValues(alpha: 0.92),
                    t.surfaceAlt.withValues(alpha: 0.88),
                  ]
                : [
                    PokoPalette.cream.withValues(alpha: 0.96),
                    PokoPalette.glow_soft.withValues(alpha: 0.92),
                  ],
          ),
          borderRadius: BorderRadius.circular(PokoRadius.lg),
          border: Border.all(
            color: isNight ? t.border : PokoPalette.amber_200,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight ? t.shadow : PokoPalette.amber_900)
                  .withValues(alpha: isNight ? 0.24 : 0.10),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  /// 开关圆纽：触控果冻弹性回弹 + 统一视觉状态
  Widget _actionPearlButton(
    BuildContext context,
    PokoTokens t, {
    Key? key,
    required bool active,
    required Widget child,
    required VoidCallback onTap,
    Color? activeAccent,
    String? tooltip,
  }) {
    Widget content = BouncyTouchFeedback(
      key: key,
      scaleDown: 0.88,
      onTap: onTap,
      child: Container(
        width: 30,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? (activeAccent ?? PokoPalette.indigo_500)
                  .withValues(alpha: isNight ? 0.28 : 0.14)
              : (isNight
                  ? Colors.white.withValues(alpha: 0.06)
                  : PokoPalette.amber_100.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(PokoRadius.pill),
        ),
        child: child,
      ),
    );

    if (tooltip != null) {
      // ⚠️ 无障碍：这些是纯图标按钮（🔊 / 💧 / 📈…），不包一层 Semantics 的话，
      // 读屏用户只会听到一串没有名字的符号。现在把 tooltip 复用成读屏名字。
      content = Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: Tooltip(
          message: tooltip,
          waitDuration: PokoDuration.steady,
          child: content,
        ),
      );
    }

    return Flexible(child: content);
  }
}

/// 单格状态：图标 + 百分比 + 迷你进度条；低值时变色呼吸。
class _StatCell extends StatefulWidget {
  final IconData icon;
  final String label;
  final double value;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;

  const _StatCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
    this.onTap,
  });

  @override
  State<_StatCell> createState() => _StatCellState();
}

class _StatCellState extends State<_StatCell> with SingleTickerProviderStateMixin {
  /// 低于该值视为「需要照顾」，触发变色与呼吸提醒。
  static const double lowThreshold = 35;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: PokoDuration.steady,
  );

  bool get _isLow => widget.value < lowThreshold;

  /// 上一次的进度比例 —— 进度条要从**旧值**滑到新值。
  double _prevRatio = 0.0;

  double get _ratio => (widget.value / 100).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _prevRatio = _ratio;
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _StatCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prevRatio = (oldWidget.value / 100).clamp(0.0, 1.0);
    _syncPulse();
  }

  void _syncPulse() {
    if (_isLow) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else if (_pulse.isAnimating || _pulse.value != 0) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _ratio;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final alert = _isLow ? _pulse.value : 0.0;
        final barColor = Color.lerp(
          widget.color,
          PokoPalette.rose_500,
          _isLow ? 0.55 + 0.45 * alert : 0.0,
        )!;
        final cell = Semantics(
          label: '${widget.label} ${widget.value.toInt()}%',
          button: widget.onTap != null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: _isLow
                ? BoxDecoration(
                    color: PokoPalette.rose_500.withValues(alpha: 0.08 + 0.14 * alert),
                    borderRadius: BorderRadius.circular(PokoRadius.xs),
                  )
                : null,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ⚠️ 必须用 FittedBox 而不是 ellipsis：右岛在 390dp 上每格只有约 30px，
              // 「图标 + 100%」放不下时省略号会把数字整个吃掉，玩家就只剩一根条。
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: PokoFont.caption, color: barColor),
                    const SizedBox(width: 2),
                    Text(
                      '${widget.value.toInt()}%',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: PokoFont.caption,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        color: _isLow ? PokoPalette.rose_600 : widget.textColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 4.5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Stack(
                    children: [
                      Container(color: widget.color.withValues(alpha: 0.16)),
                      // ⚠️ 以前是 Tween(begin: ratio, end: ratio) —— 起止相同，
                      // 等于没有动画，数值变化时进度条是硬跳的。
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: _prevRatio, end: ratio),
                        duration: PokoDuration.base,
                        builder: (context, animated, _) => FractionallySizedBox(
                          widthFactor: animated.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  barColor.withValues(alpha: 0.85),
                                  barColor,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: barColor.withValues(alpha: _isLow ? 0.45 : 0.20),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
        );
        if (widget.onTap == null) return cell;
        return BouncyTouchFeedback(
          scaleDown: 0.90,
          onTap: widget.onTap!,
          child: cell,
        );
      },
    );
  }
}
