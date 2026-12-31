import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/pet_model.dart';
import '../../services/haptic_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 双层零滑动换装坞 (Live Wardrobe Dock)
///
/// 视觉与交互打磨要点：
/// 1. 暖奶油玻璃质感外壳 + 顶部微把手，与阳光插画房、顶部双岛和底部浮动栏保持同一套设计语言；
/// 2. 6 大分类槽位收进统一的暖色分段托盘，选中态为轻盈浮起白胶囊，已穿戴槽位显示小圆点提示；
/// 3. 品种卡片采用手绘迷你猫头色卡（`_MiniCatSwatchPainter`），按品种绘制耳斑/面罩/虎斑/瞳色；
/// 4. 选中态改为右上角浮动渐变勾标（不再用半透明黑幕盖住猫咪），锁定态为精致角标与清晰来源标签；
/// 5. 卡片增高至 `94`、加宽至 `82`，彻底告别中文品种名裁切；并新增「随心」一键换装与「一键卸下」。
class LiveWardrobeDock extends StatelessWidget {
  final PetModel petModel;
  final bool isNight;
  final int wardrobeTab;
  final void Function(int tab) onTabChanged;
  final void Function(String skinId) onSkinSelected;
  final void Function(String slot, String itemId) onDecorationSelected;
  final void Function(String habitatId, String icon) onHabitatSelected;
  final VoidCallback onGachaTap;
  final VoidCallback onClose;
  final void Function(String message)? onShowDialogue;

  const LiveWardrobeDock({
    super.key,
    required this.petModel,
    required this.isNight,
    required this.wardrobeTab,
    required this.onTabChanged,
    required this.onSkinSelected,
    required this.onDecorationSelected,
    required this.onHabitatSelected,
    required this.onGachaTap,
    required this.onClose,
    this.onShowDialogue,
  });

  static const headDecos = [
    {'id': 'none', 'name': '无帽子', 'icon': '🚫'},
    {'id': 'band_sport', 'name': '运动发带', 'icon': '🏃'},
    {'id': 'gold_crown_sparkle', 'name': '星辉皇冠', 'icon': '✨', 'minStage': '4'},
    {'id': 'crown', 'name': '璀璨金冠', 'icon': '👑'},
    {'id': 'wizard_hat', 'name': '魔法巫师帽', 'icon': '🧙‍♂️'},
    {'id': 'straw_hat', 'name': '田园草帽', 'icon': '👒'},
    {'id': 'sailor_cap', 'name': '蔚蓝水手帽', 'icon': '⚓'},
  ];

  static const faceDecos = [
    {'id': 'none', 'name': '无面饰', 'icon': '🚫'},
    {'id': 'glasses_black', 'name': '黑框平光镜', 'icon': '🤓'},
    {'id': 'sunglasses_cool', 'name': '飞行员墨镜', 'icon': '😎'},
    {'id': 'hacker_viser', 'name': '战术全息目镜', 'icon': '🕶️'},
  ];

  static const neckDecos = [
    {'id': 'none', 'name': '无配饰', 'icon': '🚫'},
    {'id': 'royal_cape', 'name': '皇家披风', 'icon': '🦸‍♂️', 'minStage': '3'},
    {'id': 'bell', 'name': '经典金铃铛', 'icon': '🔔'},
    {'id': 'ribbon', 'name': '俏皮蝴蝶结', 'icon': '🎀'},
    {'id': 'bowtie', 'name': '绅士领结', 'icon': '🤵'},
    {'id': 'scarf', 'name': '暖冬红围巾', 'icon': '🧣'},
  ];

  static const backDecos = [
    {'id': 'none', 'name': '无背饰', 'icon': '🚫'},
    {'id': 'cape_cyber', 'name': '赛博霓虹披风', 'icon': '🦸‍♂️'},
    {'id': 'wings_angel', 'name': '圣洁天使羽翼', 'icon': '🪽'},
    {'id': 'shell_turtle', 'name': '萌趣龟壳', 'icon': '🐢'},
    {'id': 'cushion_zen', 'name': '禅意软垫', 'icon': '🍵'},
  ];

  static const handDecos = [
    {'id': 'none', 'name': '空着小爪', 'icon': '🚫'},
    {'id': 'keyboard_rgb', 'name': 'RGB机械键盘', 'icon': '⌨️'},
    {'id': 'teaser_laser', 'name': '全息逗猫棒', 'icon': '🪄'},
    {'id': 'coffee_cyber', 'name': '极客冷萃杯', 'icon': '☕'},
    {'id': 'gamepad_retro', 'name': '8-bit复古掌机', 'icon': '🕹️'},
    {'id': 'dumbbell_power', 'name': '赛博能量哑铃', 'icon': '🏋️'},
  ];

  static const habitatDecos = [
    {'id': 'default', 'name': '极简空间', 'icon': '🏡'},
    {'id': 'neon_matrix', 'name': '霓虹极客房', 'icon': '💻'},
    {'id': 'retro_arcade', 'name': '像素电玩厅', 'icon': '🕹️'},
    {'id': 'summer_beach', 'name': '夏日海滩', 'icon': '🏖️'},
    {'id': 'zen_tatami', 'name': '禅意蒲团室', 'icon': '🍵'},
  ];

  static const Map<int, String> _tabSlots = {
    1: 'head',
    2: 'face',
    3: 'neck',
    4: 'back',
    5: 'hand',
  };

  static String getBreedSummary(String skinId) {
    switch (skinId) {
      case 'cat_golden_shaded':
        return '富贵金渐层 · 绿宝石大眼 · 包子发腮';
      case 'cat_silver_shaded':
        return '仙气银霜 · 薄荷绿大眼 · 软萌白胖';
      case 'cat_ragdoll':
        return '蓝双开脸 · 宝石海蓝眸 · 仙气领圈';
      case 'cat_tuxedo':
        return '黑白燕尾服 · 四蹄踏雪 · 琥珀明眸';
      case 'cat_maine_coon':
        return '猞猁耳尖羽 · 霸气狮鬃领 · 狐尾丛林';
      case 'cat_sakura_peach':
        return '蜜桃粉晶 · 樱花肉垫 · 梦幻仙境';
      case 'cat_british_blue':
        return '包子脸发腮 · 矮胖躯干 · 水獭尾';
      case 'cat_orange':
        return '大橘肚腩 · 虎斑环纹尾 · 肥肉爪';
      case 'cat_persian_white':
        return '金银双眸异瞳 · 飘逸鬃毛 · 纯白羽尾';
      case 'cat_calico':
        return '日系甜心 · 柔杏软灰斑 · 招财吉猫';
      case 'cat_american_tabby':
        return '虎斑M纹 · 大理石回旋 · 斑纹尾';
      case 'cat_siamese':
        return '焦糖拿铁脸 · 电光天青眸 · 灵动敏捷';
      case 'cat_black':
        return '曜石流线 · 踏雪寻梅白爪 · 金瞳';
      default:
        return '纯洁灵动小萌宠';
    }
  }

  /// 一键随心切换品种或随机搭配 1~2 件已解锁配饰
  void _onShuffleTap(List<SkinConfig> skins) {
    final rng = math.Random();
    if (wardrobeTab == 0) {
      final candidates = skins.where((s) => s.id != petModel.skinId).toList();
      if (candidates.isEmpty) return;
      final picked = candidates[rng.nextInt(candidates.length)];
      if (petModel.enableHaptics) HapticService.light();
      onSkinSelected(picked.id);
      onShowDialogue?.call('✨ 随心变身【${picked.name}】！${getBreedSummary(picked.id)}');
      return;
    }

    final slotConfigs = <({String slot, List<Map<String, String>> items})>[
      (slot: 'head', items: headDecos),
      (slot: 'face', items: faceDecos),
      (slot: 'neck', items: neckDecos),
      (slot: 'back', items: backDecos),
      (slot: 'hand', items: handDecos),
    ];

    // 先清空当前穿戴，再挑 1~2 个部位换上已解锁饰品
    for (final cfg in slotConfigs) {
      if ((petModel.decorations[cfg.slot] ?? 'none') != 'none') {
        onDecorationSelected(cfg.slot, 'none');
      }
    }
    slotConfigs.shuffle(rng);
    final pickCount = 1 + rng.nextInt(2);
    var equipped = 0;
    for (final cfg in slotConfigs) {
      if (equipped >= pickCount) break;
      final unlocked = cfg.items.where((item) {
        final id = item['id']!;
        if (id == 'none') return false;
        final minStage = int.tryParse(item['minStage'] ?? '') ?? 0;
        return petModel.isItemAvailable(id, minStage: minStage);
      }).toList();
      if (unlocked.isEmpty) continue;
      final chosen = unlocked[rng.nextInt(unlocked.length)];
      onDecorationSelected(cfg.slot, chosen['id']!);
      equipped++;
    }
    if (petModel.enableHaptics) HapticService.light();
    onShowDialogue?.call('🎲 叮咚！波可随机换上一身新行头啦~ ✨');
  }

  /// 计算当前 5 个配饰槽位已穿戴数量
  int get _equippedCount {
    var count = 0;
    for (final slot in _tabSlots.values) {
      if ((petModel.decorations[slot] ?? 'none') != 'none') {
        count++;
      }
    }
    return count;
  }

  /// 为 5 大家园小窝生成缩略氛围渐变色
  List<Color> _habitatPreviewGradient(String id) {
    switch (id) {
      case 'neon_matrix':
        return const [Color(0xFF0A192F), PokoPalette.cyan_500];
      case 'retro_arcade':
        return const [PokoPalette.violet_900, PokoPalette.pink_500];
      case 'summer_beach':
        return const [PokoPalette.sky_400, PokoPalette.amber_200];
      case 'zen_tatami':
        return const [PokoPalette.emerald_100, PokoPalette.amber_200];
      default:
        return isNight
            ? const [PokoPalette.night_surface_alt, PokoPalette.indigo_shadow]
            : const [PokoPalette.glow_soft, PokoPalette.amber_200];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final borderColor = isNight
        ? PokoPalette.violet_600.withValues(alpha: 0.42)
        : PokoPalette.amber_200;
    final cardBg = isNight
        ? t.surfaceAlt.withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.88);
    final cardBorder = isNight
        ? PokoPalette.indigo_700.withValues(alpha: 0.36)
        : PokoPalette.amber_200.withValues(alpha: 0.72);
    final titleColor = isNight ? Colors.white : PokoPalette.slate_800;

    // 展示高颜值卡通手绘品种（排重 cat_white）
    final skins = PetModel.availableSkins.values
        .where((s) => s.id != 'cat_white')
        .toList();

    return Positioned(
      key: const ValueKey('live_wardrobe_dock'),
      bottom: 12,
      left: 10,
      right: 10,
      child: TweenAnimationBuilder<double>(
        duration: PokoDuration.settle,
        curve: PokoCurves.standard,
        tween: Tween<double>(begin: 0.0, end: 1.0),
        builder: (context, animVal, child) {
          return Transform.translate(
            offset: Offset(0, (1.0 - animVal) * 20.0),
            child: Opacity(
              opacity: animVal.clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isNight
                  ? [
                      t.surface.withValues(alpha: 0.96),
                      PokoPalette.night_deep.withValues(alpha: 0.96),
                    ]
                  : [
                      PokoPalette.cream.withValues(alpha: 0.97),
                      PokoPalette.glow_soft.withValues(alpha: 0.95),
                    ],
            ),
            borderRadius: BorderRadius.circular(PokoRadius.xl),
            border: Border.all(color: borderColor, width: 1.0),
            boxShadow: [
              BoxShadow(
                color: (isNight ? PokoTokens.night.shadow : PokoPalette.amber_900)
                    .withValues(alpha: isNight ? 0.55 : 0.14),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部精致拖拽指示把手
              Center(
                child: Container(
                  width: 34,
                  height: 3.5,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isNight
                        ? PokoPalette.night_border
                        : PokoPalette.amber_200,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // 【第一层级】顶层模式切换与快捷操作条
              Row(
                children: [
                  // 1. 核心模式分段切换 (👗 猫咪装扮 ⇄ 🏠 小窝全景)
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: isNight
                          ? t.surfaceAlt
                          : PokoPalette.amber_50,
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: isNight
                            ? PokoPalette.night_border
                            : PokoPalette.amber_200.withValues(alpha: 0.85),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildModePill(
                          active: wardrobeTab != 6,
                          emoji: '👗',
                          label: '猫咪装扮',
                          gradientColors: PokoPalette.brandGradient,
                          shadowColor: PokoPalette.indigo_500,
                          onTap: () {
                            if (wardrobeTab == 6) {
                              if (petModel.enableHaptics) HapticFeedback.selectionClick();
                              onTabChanged(0);
                            }
                          },
                        ),
                        const SizedBox(width: 2),
                        _buildModePill(
                          active: wardrobeTab == 6,
                          emoji: '🏠',
                          label: '小窝全景',
                          gradientColors: const [PokoPalette.emerald_400, PokoPalette.emerald_600],
                          shadowColor: PokoPalette.emerald_500,
                          onTap: () {
                            if (wardrobeTab != 6) {
                              if (petModel.enableHaptics) HapticFeedback.selectionClick();
                              onTabChanged(6);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),

                  // 2. 盲盒快捷胶囊（仅猫咪装扮模式显示；「随心」放在下方信息条，窄屏也不拥挤）
                  if (wardrobeTab != 6) ...[
                    BouncyTouchFeedback(
                      scaleDown: 0.92,
                      onTap: onGachaTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: isNight
                              ? const Color(0xFF262054)
                              : PokoPalette.violet_50,
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                          border: Border.all(
                            color: isNight
                                ? PokoPalette.violet_600.withValues(alpha: 0.45)
                                : PokoPalette.violet_200,
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🔮', style: TextStyle(fontSize: PokoFont.caption)),
                            const SizedBox(width: 2.5),
                            Text(
                              '盲盒',
                              style: TextStyle(
                                fontSize: PokoFont.tiny,
                                fontWeight: FontWeight.w700,
                                color: isNight
                                    ? PokoPalette.violet_200
                                    : PokoPalette.violet_700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],

                  // 3. 完成退出按钮
                  BouncyTouchFeedback(
                    scaleDown: 0.92,
                    onTap: onClose,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: isNight
                            ? t.surfaceAlt
                            : PokoPalette.amber_100.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: isNight
                              ? PokoPalette.night_border
                              : PokoPalette.amber_300.withValues(alpha: 0.8),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            color: isNight ? PokoPalette.slate_200 : PokoPalette.amber_900,
                            size: 13,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '完成',
                            style: TextStyle(
                              fontSize: PokoFont.tiny,
                              fontWeight: FontWeight.w700,
                              color: isNight ? PokoPalette.slate_200 : PokoPalette.amber_900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 【第二层级】统一暖色托盘 · 6 大槽位零滑动直选栏
              if (wardrobeTab != 6) ...[
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: isNight
                        ? t.surfaceAlt.withValues(alpha: 0.75)
                        : PokoPalette.amber_50.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(PokoRadius.md),
                    border: Border.all(
                      color: isNight
                          ? PokoPalette.night_border.withValues(alpha: 0.7)
                          : PokoPalette.amber_200.withValues(alpha: 0.65),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildZeroScrollTabPill(0, '🐱 品种', isNight),
                      _buildZeroScrollTabPill(1, '🎩 头部', isNight),
                      _buildZeroScrollTabPill(2, '👓 面部', isNight),
                      _buildZeroScrollTabPill(3, '🎀 颈部', isNight),
                      _buildZeroScrollTabPill(4, '🦸‍♂️ 背部', isNight),
                      _buildZeroScrollTabPill(5, '🪄 手持', isNight),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                _buildInfoStrip(t, skins),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isNight
                        ? PokoPalette.emerald_700.withValues(alpha: 0.25)
                        : PokoPalette.emerald_50,
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: Border.all(
                      color: isNight
                          ? PokoPalette.emerald_500.withValues(alpha: 0.35)
                          : PokoPalette.emerald_200,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text('🏡', style: TextStyle(fontSize: PokoFont.small)),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '5大主题小窝实时切换 · 昼夜光影同步',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.w600,
                            color: isNight
                                ? PokoPalette.emerald_200
                                : PokoPalette.emerald_700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),

              // 【第三层级】宽敞零裁切横向精品卡片列表
              SizedBox(
                height: 94,
                child: wardrobeTab == 0
                    ? _buildSkinList(skins, cardBg, cardBorder, titleColor)
                    : (wardrobeTab == 6
                        ? _buildHabitatList(cardBg, cardBorder, titleColor)
                        : _buildAccessoryList(cardBg, cardBorder, titleColor)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶栏模式切换胶囊
  Widget _buildModePill({
    required bool active,
    required String emoji,
    required String label,
    required List<Color> gradientColors,
    required Color shadowColor,
    required VoidCallback onTap,
  }) {
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: PokoDuration.base,
        padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
        decoration: BoxDecoration(
          gradient: active ? LinearGradient(colors: gradientColors) : null,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: shadowColor.withValues(alpha: 0.28),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: PokoFont.caption)),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: PokoFont.caption,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
                color: active
                    ? Colors.white
                    : (isNight ? PokoPalette.slate_300 : PokoPalette.amber_900),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 当前品种简介 / 已穿戴配饰计数、随心换装与一键卸下
  Widget _buildInfoStrip(PokoTokens t, List<SkinConfig> skins) {
    final shuffleChip = BouncyTouchFeedback(
      key: const ValueKey('wardrobe_shuffle_button'),
      scaleDown: 0.92,
      onTap: () => _onShuffleTap(skins),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
        decoration: BoxDecoration(
          color: isNight
              ? PokoPalette.amber_900.withValues(alpha: 0.45)
              : PokoPalette.amber_50,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          border: Border.all(
            color: isNight
                ? PokoPalette.amber_600.withValues(alpha: 0.5)
                : PokoPalette.amber_200,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎲', style: TextStyle(fontSize: PokoFont.microSm)),
            const SizedBox(width: 2.5),
            Text(
              '随心',
              style: TextStyle(
                fontSize: PokoFont.microSm,
                fontWeight: FontWeight.w700,
                color: isNight ? PokoPalette.amber_200 : PokoPalette.amber_800,
              ),
            ),
          ],
        ),
      ),
    );

    if (wardrobeTab == 0) {
      final currentSkin = petModel.currentSkin;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isNight
                    ? PokoPalette.violet_800.withValues(alpha: 0.5)
                    : PokoPalette.violet_100,
                borderRadius: BorderRadius.circular(PokoRadius.pill),
              ),
              child: Text(
                '✨ ${currentSkin.title}',
                style: TextStyle(
                  fontSize: PokoFont.microSm,
                  fontWeight: FontWeight.w700,
                  color: isNight ? PokoPalette.violet_200 : PokoPalette.violet_700,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                getBreedSummary(petModel.skinId),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: PokoFont.microSm,
                  color: t.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
            shuffleChip,
          ],
        ),
      );
    }

    final count = _equippedCount;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Text(
            '🎀 已穿搭 $count/5 件配饰',
            style: TextStyle(
              fontSize: PokoFont.microSm,
              fontWeight: FontWeight.w600,
              color: t.textMuted,
            ),
          ),
          const Spacer(),
          shuffleChip,
          if (count > 0) ...[
            const SizedBox(width: 5),
            BouncyTouchFeedback(
              scaleDown: 0.92,
              onTap: () {
                if (petModel.enableHaptics) HapticService.light();
                for (final slot in _tabSlots.values) {
                  if ((petModel.decorations[slot] ?? 'none') != 'none') {
                    onDecorationSelected(slot, 'none');
                  }
                }
                onShowDialogue?.call('已帮波可卸下全部配饰，回归清爽自然喵~ 🐾');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isNight
                      ? PokoPalette.rose_900.withValues(alpha: 0.45)
                      : PokoPalette.rose_50,
                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                  border: Border.all(
                    color: isNight
                        ? PokoPalette.rose_400.withValues(alpha: 0.4)
                        : PokoPalette.rose_200,
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '一键卸下',
                  style: TextStyle(
                    fontSize: PokoFont.microSm,
                    fontWeight: FontWeight.w600,
                    color: isNight ? PokoPalette.rose_300 : PokoPalette.rose_600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 猫咪品种卡片列表（手绘迷你猫头色卡 + 完整名字 + 称号）
  Widget _buildSkinList(
    List<SkinConfig> skins,
    Color cardBg,
    Color cardBorder,
    Color titleColor,
  ) {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: skins.length,
      itemBuilder: (context, index) {
        final skin = skins[index];
        final isSelected = (petModel.skinId == skin.id);

        return BouncyTouchFeedback(
          scaleDown: 0.94,
          onTap: () {
            if (petModel.enableHaptics) HapticFeedback.mediumImpact();
            onSkinSelected(skin.id);
          },
          child: AnimatedContainer(
            duration: PokoDuration.base,
            width: 82,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
            decoration: _cardDecoration(
              isSelected: isSelected,
              cardBg: cardBg,
              cardBorder: cardBorder,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 38,
                        child: CustomPaint(
                          painter: _MiniCatSwatchPainter(
                            skin: skin,
                            isNight: isNight,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        skin.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          height: 1.2,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? (isNight ? PokoPalette.violet_200 : PokoPalette.violet_800)
                              : titleColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        skin.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: PokoFont.micro,
                          height: 1.15,
                          color: isSelected
                              ? (isNight ? PokoPalette.violet_300 : PokoPalette.violet_600)
                              : (isNight ? PokoPalette.slate_400 : PokoPalette.amber_800),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(
                    top: -2,
                    right: -1,
                    child: _selectedBadge(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 5 大主题小窝卡片列表（缩略氛围渐变圆托 + 完整名字）
  Widget _buildHabitatList(Color cardBg, Color cardBorder, Color titleColor) {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: habitatDecos.length,
      itemBuilder: (context, index) {
        final item = habitatDecos[index];
        final id = item['id']!;
        final isSelected = (petModel.habitat == id) ||
            (id == 'default' && petModel.habitat == 'none');
        final isLocked = !petModel.isItemAvailable(id);

        return BouncyTouchFeedback(
          scaleDown: 0.94,
          onTap: () {
            if (isLocked) {
              if (petModel.enableHaptics) HapticService.heavy();
              onShowDialogue?.call('🔒 这个小窝还没抽到 —— 去「盲盒」扭蛋试试手气吧！🔮');
              return;
            }
            if (petModel.enableHaptics) HapticService.light();
            onHabitatSelected(id, item['icon']!);
          },
          child: AnimatedContainer(
            duration: PokoDuration.base,
            width: 82,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
            decoration: _cardDecoration(
              isSelected: isSelected,
              cardBg: cardBg,
              cardBorder: cardBorder,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _habitatPreviewGradient(id),
                          ),
                          borderRadius: BorderRadius.circular(PokoRadius.sm),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: isNight ? 0.22 : 0.7),
                            width: 1.0,
                          ),
                        ),
                        child: Opacity(
                          opacity: isLocked ? 0.55 : 1.0,
                          child: Text(
                            item['icon']!,
                            style: const TextStyle(fontSize: PokoFont.headline),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item['name']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          height: 1.2,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isLocked
                              ? PokoPalette.slate_400
                              : (isSelected
                                  ? (isNight ? PokoPalette.violet_200 : PokoPalette.violet_800)
                                  : titleColor),
                        ),
                      ),
                      if (isLocked) ...[
                        const SizedBox(height: 1),
                        Text(
                          '盲盒解锁',
                          style: TextStyle(
                            fontSize: PokoFont.micro,
                            height: 1.15,
                            color: isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(top: -2, right: -1, child: _selectedBadge())
                else if (isLocked)
                  Positioned(top: -2, right: -1, child: _lockedBadge()),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 5 大配饰槽位卡片列表（圆形浅色展台 + 清晰角标）
  Widget _buildAccessoryList(Color cardBg, Color cardBorder, Color titleColor) {
    final slotMap = {
      1: ('head', headDecos),
      2: ('face', faceDecos),
      3: ('neck', neckDecos),
      4: ('back', backDecos),
      5: ('hand', handDecos),
    };
    final tuple = slotMap[wardrobeTab] ?? ('head', headDecos);
    final slot = tuple.$1;
    final list = tuple.$2;
    final current = petModel.decorations[slot] ?? 'none';

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        final id = item['id']!;
        final isSelected = (current == id);
        final minStage = int.tryParse(item['minStage'] ?? '') ?? 0;
        // 与衣橱弹窗共用模型层判定，避免「弹窗能穿、坞里锁着」
        final isLocked = !petModel.isItemAvailable(id, minStage: minStage);
        final lockText = petModel.lockReason(id, minStage: minStage);

        return BouncyTouchFeedback(
          scaleDown: 0.94,
          onTap: () {
            if (isLocked) {
              if (petModel.enableHaptics) HapticService.heavy();
              onShowDialogue?.call(lockText.startsWith('羁绊')
                  ? '🔒 专属装扮：亲密度羁绊需达到第 $minStage 阶解锁！多与波可互动吧~ 💖'
                  : '🔒 这件装扮还没抽到 —— 去「盲盒」扭蛋试试手气吧！🔮');
              return;
            }
            if (petModel.enableHaptics) HapticService.light();
            onDecorationSelected(slot, id);
          },
          child: AnimatedContainer(
            duration: PokoDuration.base,
            width: 82,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
            decoration: _cardDecoration(
              isSelected: isSelected,
              cardBg: cardBg,
              cardBorder: cardBorder,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? (isNight
                                  ? PokoPalette.violet_700.withValues(alpha: 0.45)
                                  : PokoPalette.violet_100)
                              : (isNight
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : PokoPalette.amber_50),
                        ),
                        child: Opacity(
                          opacity: isLocked ? 0.55 : 1.0,
                          child: Text(
                            item['icon']!,
                            style: const TextStyle(fontSize: PokoFont.headline),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item['name']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          height: 1.2,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isLocked
                              ? PokoPalette.slate_400
                              : (isSelected
                                  ? (isNight ? PokoPalette.violet_200 : PokoPalette.violet_800)
                                  : titleColor),
                        ),
                      ),
                      if (isLocked) ...[
                        const SizedBox(height: 1),
                        Text(
                          minStage > 0 ? '羁绊$minStage阶' : '盲盒解锁',
                          style: TextStyle(
                            fontSize: PokoFont.micro,
                            height: 1.15,
                            color: isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(top: -2, right: -1, child: _selectedBadge())
                else if (isLocked)
                  Positioned(top: -2, right: -1, child: _lockedBadge()),
              ],
            ),
          ),
        );
      },
    );
  }

  BoxDecoration _cardDecoration({
    required bool isSelected,
    required Color cardBg,
    required Color cardBorder,
  }) {
    return BoxDecoration(
      gradient: isSelected
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isNight
                  ? [
                      PokoPalette.indigo_shadow,
                      PokoPalette.night_surface_alt,
                    ]
                  : [
                      Colors.white,
                      PokoPalette.violet_50,
                    ],
            )
          : null,
      color: isSelected ? null : cardBg,
      borderRadius: BorderRadius.circular(PokoRadius.md),
      border: Border.all(
        color: isSelected ? PokoPalette.violet_500 : cardBorder,
        width: isSelected ? 1.8 : 1.0,
      ),
      boxShadow: isSelected
          ? [
              BoxShadow(
                color: PokoPalette.violet_500.withValues(alpha: isNight ? 0.32 : 0.18),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ]
          : [
              BoxShadow(
                color: (isNight ? Colors.black : PokoPalette.amber_900)
                    .withValues(alpha: isNight ? 0.18 : 0.04),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
    );
  }

  Widget _selectedBadge() {
    return Container(
      width: 16,
      height: 16,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: PokoPalette.brandGradient),
      ),
      child: const Icon(Icons.check_rounded, color: Colors.white, size: 11),
    );
  }

  Widget _lockedBadge() {
    return Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isNight ? PokoPalette.night_surface : PokoPalette.cream,
        border: Border.all(
          color: PokoPalette.amber_400.withValues(alpha: 0.8),
          width: 0.9,
        ),
      ),
      child: const Icon(Icons.lock_rounded, size: 10, color: PokoPalette.amber_500),
    );
  }

  Widget _buildZeroScrollTabPill(int index, String label, bool isNight) {
    final isSelected = (wardrobeTab == index);
    final slot = _tabSlots[index];
    final hasEquipped =
        slot != null && (petModel.decorations[slot] ?? 'none') != 'none';

    return Expanded(
      child: BouncyTouchFeedback(
        scaleDown: 0.93,
        onTap: () {
          if (petModel.enableHaptics) {
            HapticFeedback.selectionClick();
          }
          onTabChanged(index);
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: PokoDuration.fast,
              padding: const EdgeInsets.symmetric(vertical: 5.5, horizontal: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? (isNight
                        ? PokoPalette.indigo_500.withValues(alpha: 0.35)
                        : Colors.white)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(PokoRadius.sm),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: (isNight ? Colors.black : PokoPalette.amber_900)
                              .withValues(alpha: isNight ? 0.25 : 0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: PokoFont.tiny,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? (isNight ? Colors.white : PokoPalette.violet_700)
                          : (isNight ? PokoPalette.slate_400 : PokoPalette.amber_900),
                    ),
                  ),
                ),
              ),
            ),
            if (hasEquipped)
              Positioned(
                top: 2,
                right: 3,
                child: Container(
                  width: 4.5,
                  height: 4.5,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: PokoPalette.rose_500,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 手绘迷你猫头品种色卡 —— 用品种真实主色/辅色/瞳色呈现辨识度极高的可爱猫脸。
class _MiniCatSwatchPainter extends CustomPainter {
  final SkinConfig skin;
  final bool isNight;

  const _MiniCatSwatchPainter({
    required this.skin,
    required this.isNight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final primary = Color(skin.primaryColor);
    final secondary = Color(skin.secondaryColor);
    final eyeColor = Color(skin.eyeColor);
    final isDarkFur = primary.computeLuminance() < 0.22;
    final outlineColor = isDarkFur
        ? PokoPalette.slate_400.withValues(alpha: 0.7)
        : PokoPalette.amber_900.withValues(alpha: 0.35);

    final headCenter = Offset(w * 0.5, h * 0.60);
    final headRect = Rect.fromCenter(
      center: headCenter,
      width: w * 0.80,
      height: h * 0.66,
    );

    // 1. 左耳 / 右耳
    final leftEar = Path()
      ..moveTo(w * 0.16, h * 0.50)
      ..lineTo(w * 0.18, h * 0.08)
      ..lineTo(w * 0.42, h * 0.30)
      ..close();
    final rightEar = Path()
      ..moveTo(w * 0.84, h * 0.50)
      ..lineTo(w * 0.82, h * 0.08)
      ..lineTo(w * 0.58, h * 0.30)
      ..close();

    final earLeftColor = (skin.id == 'cat_calico' || skin.id == 'cat_siamese' || skin.id == 'cat_tuxedo')
        ? secondary
        : primary;
    final earRightColor = (skin.id == 'cat_siamese' || skin.id == 'cat_tuxedo')
        ? secondary
        : (skin.id == 'cat_calico' ? PokoPalette.orange_400 : primary);

    canvas.drawPath(leftEar, Paint()..color = earLeftColor);
    canvas.drawPath(rightEar, Paint()..color = earRightColor);
    canvas.drawPath(
      leftEar,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      rightEar,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeJoin = StrokeJoin.round,
    );

    // 粉色内耳
    final innerEarPaint = Paint()..color = PokoPalette.pink_200.withValues(alpha: 0.9);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.22, h * 0.41)
        ..lineTo(w * 0.22, h * 0.17)
        ..lineTo(w * 0.36, h * 0.31)
        ..close(),
      innerEarPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.78, h * 0.41)
        ..lineTo(w * 0.78, h * 0.17)
        ..lineTo(w * 0.64, h * 0.31)
        ..close(),
      innerEarPaint,
    );

    // 2. 圆润小猫脸底色
    canvas.drawOval(headRect, Paint()..color = primary);

    // 3. 品种特征毛色斑块（裁剪在脸部轮廓内）
    canvas.save();
    canvas.clipPath(Path()..addOval(headRect));
    final patchPaint = Paint()..color = secondary.withValues(alpha: 0.85);
    if (skin.id == 'cat_calico') {
      canvas.drawCircle(Offset(w * 0.22, h * 0.34), w * 0.22, patchPaint);
      canvas.drawCircle(Offset(w * 0.82, h * 0.36), w * 0.20, Paint()..color = PokoPalette.orange_400);
    } else if (skin.id == 'cat_siamese') {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.60), width: w * 0.52, height: h * 0.38),
        patchPaint,
      );
    } else if (skin.id == 'cat_tuxedo') {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.24, h * 0.34), width: w * 0.44, height: h * 0.38),
        patchPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.76, h * 0.34), width: w * 0.44, height: h * 0.38),
        patchPaint,
      );
    } else if (skin.id == 'cat_ragdoll') {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.26, h * 0.44), width: w * 0.34, height: h * 0.34),
        patchPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w * 0.74, h * 0.44), width: w * 0.34, height: h * 0.34),
        patchPaint,
      );
    } else if (skin.id == 'cat_orange' || skin.id == 'cat_american_tabby') {
      final stripePaint = Paint()
        ..color = secondary.withValues(alpha: 0.7)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(w * 0.41, h * 0.31), Offset(w * 0.44, h * 0.42), stripePaint);
      canvas.drawLine(Offset(w * 0.50, h * 0.29), Offset(w * 0.50, h * 0.42), stripePaint);
      canvas.drawLine(Offset(w * 0.59, h * 0.31), Offset(w * 0.56, h * 0.42), stripePaint);
    } else if (skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded') {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h * 0.46),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [secondary.withValues(alpha: 0.45), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, w, h * 0.46)),
      );
    }
    canvas.restore();

    // 脸部柔和描边
    canvas.drawOval(
      headRect,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // 4. 腮红
    final blushPaint = Paint()..color = PokoPalette.rose_300.withValues(alpha: isDarkFur ? 0.35 : 0.55);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.27, h * 0.68), width: 6.5, height: 3.4), blushPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.73, h * 0.68), width: 6.5, height: 3.4), blushPaint);

    // 5. 晶亮圆眼睛（异瞳波斯猫右眼琥珀金）
    final rightEyeColor = skin.id == 'cat_persian_white' ? PokoPalette.amber_500 : eyeColor;
    _drawEye(canvas, Offset(w * 0.36, h * 0.58), eyeColor);
    _drawEye(canvas, Offset(w * 0.64, h * 0.58), rightEyeColor);

    // 6. 小粉鼻与 :3 微笑嘴
    final nosePath = Path()
      ..moveTo(w * 0.47, h * 0.66)
      ..lineTo(w * 0.53, h * 0.66)
      ..lineTo(w * 0.50, h * 0.70)
      ..close();
    canvas.drawPath(nosePath, Paint()..color = PokoPalette.rose_400);

    final smilePaint = Paint()
      ..color = isDarkFur ? Colors.white70 : PokoPalette.amber_900.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(w * 0.41, h * 0.69, w * 0.09, h * 0.08),
      0.1,
      math.pi - 0.2,
      false,
      smilePaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(w * 0.50, h * 0.69, w * 0.09, h * 0.08),
      0.1,
      math.pi - 0.2,
      false,
      smilePaint,
    );
  }

  void _drawEye(Canvas canvas, Offset center, Color iris) {
    canvas.drawCircle(center, 3.6, Paint()..color = iris);
    canvas.drawCircle(center, 2.0, Paint()..color = PokoPalette.slate_900.withValues(alpha: 0.85));
    canvas.drawCircle(center + const Offset(-1.1, -1.2), 1.15, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _MiniCatSwatchPainter old) =>
      old.skin.id != skin.id || old.isNight != isNight;
}
