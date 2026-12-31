import 'package:flutter/material.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 软装家具：左侧就餐角 · 萌宠食水托盘
///
/// [blended] 为 true（插画房）时走**横排矮托盘**：两只碗加一只罐头并排摆在木托盘上，
/// 贴着地板、只占一行高度，不会被底部悬浮栏压住；竖排三格面板在插画房间里既像界面卡片，
/// 又会被底栏吃掉一截。为 false（没有插画底图的场景）时保留原来的竖排三格面板。
class CatDiningStation extends StatelessWidget {
  final bool isNight;
  final bool isHungry;
  final bool isFull;
  final bool showFoodTray;
  final bool isWaterRippling;
  final bool isDrinking;
  final VoidCallback onFoodBowlTap;
  final VoidCallback onFoodBowlDoubleTap;
  final VoidCallback onWaterBowlTap;
  final VoidCallback onCanSummonTap;

  /// 插画房：横排矮托盘。
  final bool blended;

  const CatDiningStation({
    super.key,
    this.blended = false,
    required this.isNight,
    required this.isHungry,
    this.isFull = false,
    required this.showFoodTray,
    required this.isWaterRippling,
    this.isDrinking = false,
    required this.onFoodBowlTap,
    required this.onFoodBowlDoubleTap,
    required this.onWaterBowlTap,
    required this.onCanSummonTap,
  });

  /// 横排落地餐垫尺寸与三件物品中心（相对餐垫左上角）。
  ///
  /// [RoomLayout] 用它们换算猫的站位与互动落点，改这里时两边一起改。
  static const Size blendedTraySize = Size(148, 56);
  static const Offset blendedFoodCenter = Offset(27, 26);
  static const Offset blendedWaterCenter = Offset(74, 26);
  static const Offset blendedCanCenter = Offset(121, 26);

  @override
  Widget build(BuildContext context) {
    return blended ? _buildBlendedTray() : _buildCardedPanel();
  }

  // ---------------------------------------------------------------- 落地融合餐垫

  Widget _buildBlendedTray() {
    return SizedBox(
      width: blendedTraySize.width,
      height: blendedTraySize.height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _DiningPlacematPainter(isNight: isNight),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildFlatItem(
                key: const ValueKey('cat_food_bowl'),
                active: showFoodTray || isHungry,
                accent: PokoPalette.rose_500,
                onTap: onFoodBowlTap,
                onDoubleTap: onFoodBowlDoubleTap,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 36,
                          height: 23,
                          child: CustomPaint(
                            painter: _FoodBowlPainter(
                              isNight: isNight,
                              isHungry: isHungry,
                              isFull: isFull,
                              isActive: showFoodTray,
                            ),
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        _buildLabelPill(
                          text: showFoodTray ? '投喂中' : '食碗',
                          active: showFoodTray,
                          activeColor: isNight ? PokoPalette.rose_300 : PokoPalette.rose_700,
                        ),
                      ],
                    ),
                    if (isHungry)
                      Positioned(
                        top: -11,
                        left: -10,
                        right: -10,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [PokoPalette.red_500, PokoPalette.orange_500],
                                ),
                                borderRadius: BorderRadius.circular(PokoRadius.xs),
                              ),
                              child: const Text(
                                '求投喂',
                                style: TextStyle(
                                  fontSize: PokoFont.nano,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              _buildFlatItem(
                key: const ValueKey('cat_water_bowl'),
                active: isWaterRippling || isDrinking,
                accent: PokoPalette.sky_600,
                onTap: onWaterBowlTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 36,
                      height: 23,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(36, 23),
                            painter: _WaterDishPainter(
                              isNight: isNight,
                              active: isWaterRippling || isDrinking,
                            ),
                          ),
                          if (isWaterRippling || isDrinking)
                            Positioned(
                              top: 3,
                              child: _WaterRippleEffect(isNight: isNight),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    _buildLabelPill(
                      text: isDrinking ? '舔水中' : (isWaterRippling ? '波光粼粼' : '水碗'),
                      active: isWaterRippling || isDrinking,
                      activeColor: isNight ? PokoPalette.sky_200 : PokoPalette.sky_800,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              _buildFlatItem(
                key: const ValueKey('can_summon_button'),
                active: false,
                accent: PokoPalette.amber_500,
                onTap: onCanSummonTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 23,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 19,
                            height: 20,
                            child: CustomPaint(
                              painter: _CatCanPainter(isNight: isNight),
                            ),
                          ),
                          const SizedBox(width: 1.5),
                          const Text('🔔', style: TextStyle(fontSize: PokoFont.caption)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    _buildLabelPill(
                      text: '敲罐',
                      active: false,
                      activeColor: PokoPalette.amber_700,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLabelPill({
    required String text,
    required bool active,
    required Color activeColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
      decoration: BoxDecoration(
        color: (isNight ? PokoPalette.night_surface : PokoPalette.cream)
            .withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(PokoRadius.pill),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontSize: PokoFont.microSm,
            fontWeight: FontWeight.bold,
            color: active
                ? activeColor
                : (isNight ? PokoPalette.amber_100 : PokoPalette.amber_900),
          ),
        ),
      ),
    );
  }

  /// 餐垫上的一格：平时只有实物，互动时才亮起一圈柔光。
  Widget _buildFlatItem({
    required Key key,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
    VoidCallback? onDoubleTap,
    required Widget child,
  }) {
    return BouncyTouchFeedback(
      key: key,
      scaleDown: 0.92,
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: SizedBox(
        width: 44,
        height: 48,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 1.5),
            decoration: BoxDecoration(
              color: active ? accent.withValues(alpha: 0.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(PokoRadius.pill),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 竖排三格面板

  Widget _buildCardedPanel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 5),
      decoration: BoxDecoration(
        color: isNight
            ? const Color(0xFF1B1635).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        border: Border.all(
          color: isNight
              ? PokoPalette.indigo_500.withValues(alpha: 0.35)
              : PokoPalette.slate_200,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isNight ? 0.35 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: isNight
                ? PokoPalette.indigo_500.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.85),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部：精致小食碗 (点击投喂，双击弹鲜鱼)
          _buildFoodBowl(),
          // 优雅陶瓷横向分隔微线
          Container(
            width: 24,
            height: 1.0,
            margin: const EdgeInsets.symmetric(vertical: 3),
            color: isNight
                ? const Color(0xFF3730A3).withValues(alpha: 0.4)
                : PokoPalette.slate_200,
          ),
          // 中间：清澈小水碗 (点击波光粼粼涟漪，解渴补水)
          _buildWaterBowl(),
          // 优雅陶瓷横向分隔微线
          Container(
            width: 24,
            height: 1.0,
            margin: const EdgeInsets.symmetric(vertical: 3),
            color: isNight
                ? const Color(0xFF3730A3).withValues(alpha: 0.4)
                : PokoPalette.slate_200,
          ),
          // 底部：敲敲罐头召唤按钮 (点击发出清脆开饭叮叮声，猫咪全速冲刺狂奔而来)
          _buildCanSummonButton(),
        ],
      ),
    );
  }

  /// 食碗组件
  Widget _buildFoodBowl() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        BouncyTouchFeedback(
          key: const ValueKey('cat_food_bowl'),
          scaleDown: 0.92,
          onTap: onFoodBowlTap,
          onDoubleTap: onFoodBowlDoubleTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: showFoodTray
                  ? PokoPalette.rose_500.withValues(alpha: 0.18)
                  : (isNight ? const Color(0xFF140F2A) : PokoPalette.slate_100),
              borderRadius: BorderRadius.circular(PokoRadius.md),
              border: Border.all(
                color: showFoodTray
                    ? PokoPalette.rose_500
                    : (isHungry
                        ? PokoPalette.rose_500
                        : (isNight
                            ? PokoPalette.indigo_700.withValues(alpha: 0.3)
                            : PokoPalette.slate_200)),
                width: isHungry ? 1.4 : 1.0,
              ),
              boxShadow: isHungry
                  ? [
                      BoxShadow(
                        color: PokoPalette.rose_500.withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 1.5),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('🥣', style: TextStyle(fontSize: PokoFont.bodyMd)),
                    SizedBox(width: 2),
                    Text('🐟', style: TextStyle(fontSize: PokoFont.caption)),
                  ],
                ),
                const SizedBox(height: 1.5),
                Text(
                  showFoodTray ? '投喂中' : '食碗',
                  style: TextStyle(
                    fontSize: PokoFont.micro,
                    fontWeight: FontWeight.bold,
                    color: showFoodTray
                        ? PokoPalette.rose_500
                        : (isNight ? PokoPalette.indigo_300 : PokoPalette.slate_500),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isHungry)
          Positioned(
            top: -10,
            left: -4,
            right: -4,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [PokoPalette.red_500, Color(0xFFF97316)],
                    ),
                    borderRadius: BorderRadius.circular(PokoRadius.xs),
                    boxShadow: [
                      BoxShadow(
                        color: PokoPalette.red_500.withValues(alpha: 0.35),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: const Text(
                    '求投喂 🥣',
                    style: TextStyle(
                      fontSize: PokoFont.nano,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// 水碗组件 (精致陶瓷浅盆 · 动态清泉水面与同心水波涟漪)
  Widget _buildWaterBowl() {
    final active = isWaterRippling || isDrinking;
    return BouncyTouchFeedback(
      key: const ValueKey('cat_water_bowl'),
      scaleDown: 0.92,
      onTap: onWaterBowlTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: isNight
              ? (active ? PokoPalette.slate_800 : const Color(0xFF140F2A))
              : (active ? PokoPalette.sky_100 : PokoPalette.slate_50),
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: active
                ? PokoPalette.sky_600
                : (isNight
                    ? PokoPalette.sky_400.withValues(alpha: 0.4)
                    : PokoPalette.sky_200),
            width: active ? 1.4 : 1.0,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: PokoPalette.sky_600.withValues(alpha: 0.28),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildWaterBowlGraphic(active: active),
            const SizedBox(height: 2),
            Text(
              isDrinking ? '舔水中' : (active ? '波光粼粼' : '水碗'),
              style: TextStyle(
                fontSize: PokoFont.micro,
                fontWeight: FontWeight.bold,
                color: active
                    ? PokoPalette.sky_600
                    : (isNight ? PokoPalette.sky_300 : PokoPalette.sky_700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 真实陶瓷注水碗 (含水面反光与同心涟漪波纹)
  Widget _buildWaterBowlGraphic({required bool active, bool compact = false}) {
    final w = compact ? 29.0 : 32.0;
    final h = compact ? 18.0 : 20.0;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 陶瓷碗外壁与厚度阴影
          Container(
            width: w,
            height: h - 1,
            decoration: BoxDecoration(
              color: isNight ? PokoPalette.slate_700 : PokoPalette.slate_200,
              borderRadius: BorderRadius.circular(PokoRadius.sm),
              border: Border.all(
                color: isNight ? PokoPalette.slate_600 : Colors.white,
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 3,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
          ),
          // 碗内湛蓝清泉水体
          Container(
            width: w - 6,
            height: h - 6,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [PokoPalette.sky_400, PokoPalette.sky_600],
              ),
              borderRadius: BorderRadius.circular(PokoRadius.xs),
            ),
          ),
          // 水面高光与波光涟漪
          if (active)
            _WaterRippleEffect(isNight: isNight)
          else
            // 静止微光高光点
            Positioned(
              top: 4,
              left: 6,
              child: Container(
                width: 5,
                height: 2,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          // 漂浮小水珠或小气泡
          Center(
            child: Text(
              isDrinking ? '🫧' : (active ? '💧' : ''),
              style: const TextStyle(fontSize: PokoFont.micro),
            ),
          ),
        ],
      ),
    );
  }

  /// 敲罐召唤组件
  Widget _buildCanSummonButton() {
    return BouncyTouchFeedback(
      key: const ValueKey('can_summon_button'),
      scaleDown: 0.92,
      onTap: onCanSummonTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: isNight ? const Color(0xFF140F2A) : PokoPalette.slate_100,
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: isNight
                ? PokoPalette.amber_500.withValues(alpha: 0.4)
                : PokoPalette.amber_200,
            width: 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🥫', style: TextStyle(fontSize: PokoFont.bodyMd)),
                SizedBox(width: 2),
                Text('🔔', style: TextStyle(fontSize: PokoFont.caption)),
              ],
            ),
            const SizedBox(height: 1.5),
            Text(
              '敲罐',
              style: TextStyle(
                fontSize: PokoFont.micro,
                fontWeight: FontWeight.bold,
                color: isNight ? PokoPalette.amber_400 : PokoPalette.amber_600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// 水碗动态水波涟漪组件 (Concentric Water Ripples)
class _WaterRippleEffect extends StatefulWidget {
  final bool isNight;
  const _WaterRippleEffect({required this.isNight});

  @override
  State<_WaterRippleEffect> createState() => _WaterRippleEffectState();
}

class _WaterRippleEffectState extends State<_WaterRippleEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final val = _controller.value;
        return CustomPaint(
          size: const Size(26, 14),
          painter: _RipplePainter(val),
        );
      },
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double progress;
  _RipplePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 2; i++) {
      final p = (progress + i * 0.5) % 1.0;
      final radiusX = 4.0 + p * 8.0;
      final radiusY = 2.0 + p * 4.0;
      final opacity = (1.0 - p).clamp(0.0, 0.85);
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawOval(
        Rect.fromCenter(center: center, width: radiusX * 2, height: radiusY * 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 接地感手绘暖亚麻餐垫（融入插画木地板，告别漂浮白底卡片感）。
class _DiningPlacematPainter extends CustomPainter {
  final bool isNight;
  const _DiningPlacematPainter({required this.isNight});

  @override
  void paint(Canvas canvas, Size size) {
    // 接触投影
    final shadowRect = Rect.fromLTWH(3, 5, size.width - 6, size.height - 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shadowRect, const Radius.circular(PokoRadius.lg)),
      Paint()..color = Colors.black.withValues(alpha: isNight ? 0.30 : 0.13),
    );
    // 半透暖木亚麻底垫
    final matRect = Rect.fromLTWH(1, 2, size.width - 2, size.height - 5);
    final matRRect = RRect.fromRectAndRadius(matRect, const Radius.circular(PokoRadius.lg));
    canvas.drawRRect(
      matRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? [
                  PokoPalette.night_surface_alt.withValues(alpha: 0.72),
                  PokoPalette.night_surface.withValues(alpha: 0.68),
                ]
              : [
                  PokoPalette.amber_100.withValues(alpha: 0.62),
                  PokoPalette.orange_100.withValues(alpha: 0.56),
                ],
        ).createShader(matRect),
    );
    // 柔和轮廓描边
    canvas.drawRRect(
      matRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = isNight
            ? PokoPalette.amber_400.withValues(alpha: 0.28)
            : PokoPalette.amber_800.withValues(alpha: 0.30),
    );
    // 内圈针脚线
    canvas.drawRRect(
      matRRect.deflate(3.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = isNight
            ? PokoPalette.amber_200.withValues(alpha: 0.16)
            : PokoPalette.amber_700.withValues(alpha: 0.20),
    );
  }

  @override
  bool shouldRepaint(covariant _DiningPlacematPainter old) => old.isNight != isNight;
}

/// 精致手绘陶瓷小水碗（替代平面蓝色方块）。
class _WaterDishPainter extends CustomPainter {
  final bool isNight;
  final bool active;

  const _WaterDishPainter({required this.isNight, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h - 2.2), width: w * 0.86, height: 4.5),
      Paint()..color = Colors.black.withValues(alpha: isNight ? 0.34 : 0.14),
    );

    final bowlPath = Path()
      ..moveTo(w * 0.08, h * 0.38)
      ..quadraticBezierTo(w * 0.12, h * 0.90, w * 0.30, h * 0.90)
      ..lineTo(w * 0.70, h * 0.90)
      ..quadraticBezierTo(w * 0.88, h * 0.90, w * 0.92, h * 0.38)
      ..close();
    canvas.drawPath(
      bowlPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: active
              ? const [PokoPalette.sky_200, PokoPalette.sky_500]
              : (isNight
                  ? const [PokoPalette.slate_600, PokoPalette.slate_800]
                  : const [PokoPalette.sky_100, PokoPalette.sky_300]),
        ).createShader(Rect.fromLTWH(0, h * 0.35, w, h * 0.6)),
    );
    canvas.drawPath(
      bowlPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = isNight ? PokoPalette.sky_300 : PokoPalette.amber_900.withValues(alpha: 0.72),
    );

    final rimRect = Rect.fromCenter(center: Offset(w / 2, h * 0.38), width: w * 0.84, height: h * 0.42);
    canvas.drawOval(rimRect, Paint()..color = PokoPalette.cream);
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = isNight ? PokoPalette.slate_400 : PokoPalette.amber_900.withValues(alpha: 0.65),
    );
    // 清澈水面
    final waterRect = rimRect.deflate(2.0);
    canvas.drawOval(
      waterRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [PokoPalette.sky_300, PokoPalette.sky_500],
        ).createShader(waterRect),
    );
    // 月牙反光
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.38, h * 0.34), width: 7.5, height: 2.8),
      Paint()..color = Colors.white.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _WaterDishPainter old) =>
      old.isNight != isNight || old.active != active;
}

/// 精致手绘迷你陶瓷猫粮碗（动态粮量 + 绘本描边）
class _FoodBowlPainter extends CustomPainter {
  final bool isNight;
  final bool isHungry;
  final bool isFull;
  final bool isActive;

  const _FoodBowlPainter({
    required this.isNight,
    required this.isHungry,
    this.isFull = false,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 接触微阴影
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h - 2.2), width: w * 0.88, height: 4.5),
      Paint()..color = Colors.black.withValues(alpha: isNight ? 0.35 : 0.14),
    );

    // 碗身（暖杏/珊瑚陶瓷 + 暖棕绘本描边）
    final bowlPath = Path()
      ..moveTo(w * 0.08, h * 0.40)
      ..quadraticBezierTo(w * 0.12, h * 0.90, w * 0.30, h * 0.90)
      ..lineTo(w * 0.70, h * 0.90)
      ..quadraticBezierTo(w * 0.88, h * 0.90, w * 0.92, h * 0.40)
      ..close();
    final bowlColors = isActive || isHungry
        ? const [PokoPalette.rose_300, PokoPalette.rose_500]
        : (isNight
            ? const [PokoPalette.slate_600, PokoPalette.slate_800]
            : const [PokoPalette.amber_100, PokoPalette.amber_300]);
    canvas.drawPath(
      bowlPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bowlColors,
        ).createShader(Rect.fromLTWH(0, h * 0.35, w, h * 0.6)),
    );
    canvas.drawPath(
      bowlPath,
      Paint()
        ..color = isActive || isHungry
            ? PokoPalette.rose_700.withValues(alpha: 0.78)
            : (isNight ? PokoPalette.slate_400 : PokoPalette.amber_900.withValues(alpha: 0.72))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );

    // 碗沿椭圆高光
    final rimRect = Rect.fromCenter(center: Offset(w / 2, h * 0.40), width: w * 0.84, height: h * 0.42);
    canvas.drawOval(
      rimRect,
      Paint()..color = isNight ? PokoPalette.slate_700 : PokoPalette.cream,
    );
    canvas.drawOval(
      rimRect.deflate(1.6),
      Paint()..color = isNight ? PokoPalette.amber_900 : PokoPalette.amber_200,
    );

    // 动态猫粮小颗粒（饿了只剩 2 颗；正常中等；饱/投喂中堆满！）
    final kibbleCoords = isHungry
        ? <Offset>[
            Offset(w * 0.40, h * 0.42),
            Offset(w * 0.58, h * 0.40),
          ]
        : (isFull || isActive
            ? <Offset>[
                Offset(w * 0.30, h * 0.39),
                Offset(w * 0.42, h * 0.28),
                Offset(w * 0.56, h * 0.26),
                Offset(w * 0.69, h * 0.38),
                Offset(w * 0.38, h * 0.42),
                Offset(w * 0.50, h * 0.35),
                Offset(w * 0.60, h * 0.42),
              ]
            : <Offset>[
                Offset(w * 0.33, h * 0.40),
                Offset(w * 0.45, h * 0.32),
                Offset(w * 0.57, h * 0.32),
                Offset(w * 0.67, h * 0.40),
                Offset(w * 0.46, h * 0.42),
              ]);
    for (var i = 0; i < kibbleCoords.length; i++) {
      canvas.drawCircle(
        kibbleCoords[i],
        2.3,
        Paint()..color = i.isEven ? PokoPalette.amber_700 : PokoPalette.orange_700,
      );
      canvas.drawCircle(
        kibbleCoords[i] + const Offset(-0.6, -0.6),
        0.7,
        Paint()..color = PokoPalette.amber_200.withValues(alpha: 0.7),
      );
    }

    // 碗前小肉垫徽章
    canvas.drawCircle(
      Offset(w / 2, h * 0.70),
      1.7,
      Paint()..color = Colors.white.withValues(alpha: isNight ? 0.45 : 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _FoodBowlPainter old) =>
      old.isNight != isNight ||
      old.isHungry != isHungry ||
      old.isFull != isFull ||
      old.isActive != isActive;
}

/// 精致手绘迷你猫罐头（搭配 🔔 召唤铃铛）
class _CatCanPainter extends CustomPainter {
  final bool isNight;
  const _CatCanPainter({required this.isNight});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 罐身圆柱
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.12, h * 0.22, w * 0.76, h * 0.68),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [PokoPalette.rose_600, PokoPalette.rose_400, PokoPalette.rose_600],
        ).createShader(bodyRect.outerRect),
    );
    // 罐身奶油标签带
    canvas.drawRect(
      Rect.fromLTWH(w * 0.14, h * 0.42, w * 0.72, h * 0.28),
      Paint()..color = isNight ? PokoPalette.amber_100 : PokoPalette.cream,
    );
    // 金属顶盖
    final lidRect = Rect.fromCenter(center: Offset(w / 2, h * 0.22), width: w * 0.78, height: h * 0.22);
    canvas.drawOval(lidRect, Paint()..color = PokoPalette.slate_200);
    canvas.drawOval(
      lidRect,
      Paint()
        ..color = PokoPalette.slate_400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    // 拉环
    canvas.drawCircle(
      Offset(w * 0.56, h * 0.21),
      1.6,
      Paint()
        ..color = PokoPalette.slate_500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    // 标签小鱼圆点
    canvas.drawCircle(Offset(w / 2, h * 0.56), 1.8, Paint()..color = PokoPalette.amber_500);
  }

  @override
  bool shouldRepaint(covariant _CatCanPainter old) => old.isNight != isNight;
}
