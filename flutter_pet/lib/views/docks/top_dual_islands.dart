import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../models/pet_model.dart';
import '../../services/solar_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 顶部双灵动岛浮空栏：左侧萌宠身份水晶勋章 + 右侧活力状态与微晶操控台。
///
/// 视觉与布局重构要点:
///  1. 完美双岛等高基准：两侧高度统一(约56-58px)，彻底消除原先“左瘪右鼓”的失衡视觉倾斜；
///  2. 极光毛玻璃微拟态：引入 [BackdropFilter] 柔和高斯模糊与 1.2px 高光微描边，呈现浮空透气晶体质感；
///  3. 萌宠身份温度：左侧增加立体头像萌猫光环与外嵌 Lv 徽章，名字、亲密度、羁绊勋章呼吸排布；
///  4. 状态与控制去拥挤：右侧上层使用精巧双联芯片展示饱腹、心情与天象，下层统一使用水滴微晶圆纽，
///     消除花里胡哨的五彩方块贴纸感，交互手感丝滑。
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

  /// 右岛是否显示那排微晶开关（声音 / 白噪音 / 爪印 / 天象）。
  ///
  /// 主界面传 false：开关全部收进背包抽屉，右岛只留饱腹与心情两个数值，
  /// 顶部从「两座大岛」变成「一座身份岛 + 一枚小数值胶囊」。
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
    this.showControls = true,
  });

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
              child: _leftIsland(context, t, bondInfo, bondColor, avail),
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

  /// 左侧灵动岛：萌宠头像勋章 + 等级 + 名字 + 亲密胶囊 + 羁绊成就
  Widget _leftIsland(
    BuildContext context,
    PokoTokens t,
    Map<String, dynamic> bondInfo,
    Color bondColor,
    double avail,
  ) {
    return _islandShell(
      context,
      minHeight: 56.0,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 萌宠头像 + 嵌套 Lv 气泡
          _petAvatarBadge(context, t),
          const SizedBox(width: 6),
          // 名字、亲密值与称号 (弹性自适应排版)
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 上行：名字 + 亲密爱心小胶囊
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        petModel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          letterSpacing: 0.2,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3.5),
                    // 亲密度药丸
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isNight
                            ? PokoPalette.rose_500.withValues(alpha: 0.2)
                            : PokoPalette.rose_50,
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: PokoPalette.rose_500.withValues(alpha: isNight ? 0.45 : 0.3),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.favorite_rounded,
                            size: PokoFont.micro + 1,
                            color: isNight ? PokoPalette.rose_400 : PokoPalette.rose_500,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${petModel.intimacy}',
                            style: TextStyle(
                              fontSize: PokoFont.micro,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              color: isNight ? PokoPalette.rose_500 : PokoPalette.rose_600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                // 下行：亲密羁绊称号勋章 (支持点按弹窗)
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, badgeConstraints) {
                      if (badgeConstraints.maxWidth < 18) {
                        return const SizedBox.shrink();
                      }
                      final bool showTitle = badgeConstraints.maxWidth >= 32;
                      return BouncyTouchFeedback(
                        key: const ValueKey('intimacy_bond_badge'),
                        scaleDown: 0.94,
                        onTap: onIntimacyTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: bondColor.withValues(
                              alpha: isNight ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                            border: Border.all(
                              color: bondColor.withValues(
                                alpha: isNight ? 0.6 : 0.45,
                              ),
                              width: 0.9,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                bondInfo['icon'] as String,
                                style: const TextStyle(fontSize: PokoFont.micro),
                              ),
                              if (showTitle) ...[
                                const SizedBox(width: 2.5),
                                Flexible(
                                  child: Text(
                                    bondInfo['title'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: PokoFont.micro,
                                      fontWeight: FontWeight.bold,
                                      height: 1.15,
                                      color: bondColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 1),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 10,
                                  color: bondColor.withValues(alpha: 0.75),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 萌猫微头像 + 嵌套 Lv 等级气泡
  Widget _petAvatarBadge(BuildContext context, PokoTokens t) {
    return BouncyTouchFeedback(
      scaleDown: 0.92,
      onTap: onIntimacyTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 头像圆形光环底座
          Container(
            width: 35,
            height: 35,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isNight
                    ? const [Color(0xFF3730A3), Color(0xFF581C87)]
                    : const [PokoPalette.glow_soft, PokoPalette.red_100, PokoPalette.violet_100],
              ),
              border: Border.all(
                color: isNight
                    ? PokoPalette.indigo_500.withValues(alpha: 0.6)
                    : Colors.white,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isNight ? const Color(0xFF0F0B2E) : PokoPalette.violet_700)
                      .withValues(alpha: isNight ? 0.35 : 0.12),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              Icons.pets_rounded,
              size: PokoFont.title,
              color: isNight ? PokoPalette.indigo_300 : PokoPalette.violet_500,
            ),
          ),
          // 悬浮右下角等级微标
          Positioned(
            bottom: -2,
            right: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: PokoPalette.brandGradient,
                ),
                borderRadius: BorderRadius.circular(PokoRadius.pill),
                border: Border.all(
                  color: Colors.white,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lv.${petModel.level}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: PokoFont.nano,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  // 经验进度细线 —— 让等级徽章自己说明「离下一级还有多远」。
                  // ⚠️ 用 AnimatedBuilder 单独订阅模型：exp 刻意**不进**
                  // pet_screen 的 _modelTreeSignature（那会毁掉
                  // 「每秒只重建必要子树」的整树重建优化）。
                  SizedBox(
                    height: 2,
                    width: 20,
                    child: AnimatedBuilder(
                      animation: petModel,
                      builder: (context, _) => Stack(
                        children: [
                          Container(color: Colors.white.withValues(alpha: 0.35)),
                          FractionallySizedBox(
                            widthFactor: petModel.expProgress,
                            child: Container(color: PokoPalette.amber_400),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 右侧灵动岛：双联状态微晶胶囊 + 微晶操作圆钮
  Widget _rightIsland(BuildContext context, PokoTokens t) {
    // 精简模式：只留饱腹与心情两个数值，开关都收进背包抽屉
    if (!showControls) {
      return _islandShell(
        context,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: _statusCapsule(t),
      );
    }
    return _islandShell(
      context,
      minHeight: 56.0,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 上排：饱腹/心情 + 天象环境徽章
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
            // 右侧只保留简洁的饱腹 & 心情双联药丸（去重天象徽章，告别拥挤截断）
            Expanded(
              child: _statusCapsule(t),
            ),
            ],
          ),
          const SizedBox(height: 3),
          // 下排：统一矢量微晶水滴操控组 (声音、白噪音、足迹、天象)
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
                  color: isManualSky ? PokoPalette.amber_500 : (isNight ? PokoPalette.indigo_400 : PokoPalette.amber_500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 四维状态胶囊：饱腹 / 心情 / 清洁 / 精力（精简模式与完整模式共用）
  ///
  /// 每项 = 图标 + 百分比 + 迷你进度条。数值变化时条形平滑过渡，
  /// 低于阈值时整格变色并呼吸闪烁 —— 让「状态正在掉」一眼可见，
  /// 而不是等气泡提醒。清洁与精力此前在主屏完全不可见，这里一并上屏。
  Widget _statusCapsule(PokoTokens t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.surfaceAlt.withValues(alpha: isNight ? 0.65 : 0.85),
        borderRadius: BorderRadius.circular(PokoRadius.pill),
        border: Border.all(
          color: t.border.withValues(alpha: isNight ? 0.35 : 0.6),
          width: 0.8,
        ),
      ),
      child: AnimatedBuilder(
        animation: petModel,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            // 窄屏（< 190px）下把百分比藏起来，只留图标 + 进度条，避免数字被截成省略号
            final showPercent = constraints.maxWidth >= 190.0;
            return Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: _StatCell(
                icon: Icons.restaurant_rounded,
                label: '饱腹',
                value: petModel.hunger,
                color: PokoPalette.amber_500,
                textColor:
                    isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
                showPercent: showPercent,
              ),
            ),
            _capsuleDivider(t),
            Expanded(
              child: _StatCell(
                icon: Icons.favorite_rounded,
                label: '心情',
                value: petModel.mood,
                color: PokoPalette.pink_400,
                textColor:
                    isNight ? PokoPalette.emerald_400 : PokoPalette.emerald_700,
                showPercent: showPercent,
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
                showPercent: showPercent,
              ),
            ),
            _capsuleDivider(t),
            Expanded(
              child: _StatCell(
                icon: Icons.bolt_rounded,
                label: '精力',
                value: petModel.energy,
                color: PokoPalette.violet_400,
                textColor:
                    isNight ? PokoPalette.violet_300 : PokoPalette.violet_700,
                showPercent: showPercent,
              ),
            ),
          ],
            );
          },
        ),
      ),
    );
  }

  Widget _capsuleDivider(PokoTokens t) => Container(
        width: 1,
        height: 10,
        margin: const EdgeInsets.symmetric(horizontal: 5),
        color: t.border.withValues(alpha: 0.8),
      );

  /// 通用毛玻璃灵动外壳 (统一 22px 药丸圆角 + 高光微描边 + 柔和双层阴影)
  Widget _islandShell(
    BuildContext context, {
    required Widget child,
    double? minHeight,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  }) {
    final t = context.poko(isNight);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        child: BackdropFilter(
          // 适度下调模糊半径（14 -> 10），在保持毛玻璃质感的同时显著减轻移动端每帧 GPU 模糊开销
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            constraints: minHeight != null
                ? BoxConstraints(minHeight: minHeight)
                : null,
            padding: padding,
            decoration: BoxDecoration(
              color: t.surface.withValues(alpha: isNight ? 0.85 : 0.90),
              borderRadius: BorderRadius.circular(PokoRadius.lg),
              border: Border.all(
                color: isNight
                    ? const Color(0xFF4C4282).withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.95),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: t.shadow.withValues(alpha: isNight ? 0.32 : 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
                BoxShadow(
                  color: (isNight ? Colors.black : t.accent)
                      .withValues(alpha: isNight ? 0.18 : 0.03),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  /// 水滴微晶按键：触控果冻弹性回弹 + 统一视觉状态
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.5),
        child: Container(
          width: 30,
          height: 27,
          alignment: Alignment.center,
          decoration: BoxDecoration(
          color: active
              ? (activeAccent ?? PokoPalette.indigo_500)
                  .withValues(alpha: isNight ? 0.28 : 0.14)
              : (isNight
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.035)),
          borderRadius: BorderRadius.circular(PokoRadius.xs),
          border: Border.all(
            color: active
                ? (activeAccent ?? PokoPalette.indigo_500)
                    .withValues(alpha: isNight ? 0.55 : 0.35)
                : t.border.withValues(alpha: isNight ? 0.20 : 0.35),
            width: 0.7,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: (activeAccent ?? PokoPalette.indigo_500)
                        .withValues(alpha: isNight ? 0.25 : 0.12),
                    blurRadius: 5,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: child,
        ),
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

    return Flexible(
      child: content,
    );
  }
}


/// 单格状态：图标 + 百分比 + 迷你进度条；低值时变色呼吸。
class _StatCell extends StatefulWidget {
  final IconData icon;
  final String label;
  final double value;
  final Color color;
  final Color textColor;

  /// 窄屏下隐藏百分比数字，只留图标 + 进度条
  final bool showPercent;

  const _StatCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
    this.showPercent = true,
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
        return Semantics(
          label: '${widget.label} ${widget.value.toInt()}%',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: PokoFont.tiny, color: barColor),
                  if (widget.showPercent) const SizedBox(width: 2),
                  if (widget.showPercent)
                    Flexible(
                      child: Text(
                        '${widget.value.toInt()}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        color: _isLow ? PokoPalette.rose_600 : widget.textColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(1.5),
                  child: Stack(
                    children: [
                      Container(color: widget.color.withValues(alpha: 0.18)),
                      // ⚠️ 以前是 Tween(begin: ratio, end: ratio) —— 起止相同，
                      // 等于没有动画，数值变化时进度条是硬跳的。
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: _prevRatio, end: ratio),
                        duration: PokoDuration.base,
                        builder: (context, animated, _) => FractionallySizedBox(
                          widthFactor: animated.clamp(0.0, 1.0),
                          child: Container(color: barColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
