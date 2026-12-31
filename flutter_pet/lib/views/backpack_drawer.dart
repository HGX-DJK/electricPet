import 'package:flutter/material.dart';
import '../theme/poko_theme.dart';
import '../widgets/bouncy_touch_feedback.dart';
import 'package:flutter/services.dart';
import '../models/pet_model.dart';
import '../widgets/poko_tap_target.dart';

/// 波可的奇妙背包 (优雅上拉抽屉 / 萌宠日常照料与生活工具箱)
/// 专注于日常护理、逗猫玩具与实用工具，不与外层换装/绝活重复
class PokoBackpackDrawer extends StatelessWidget {
  final PetModel model;
  final bool isNight;
  final int memoCount;
  final VoidCallback onFeedTap;
  final VoidCallback onLaserTap;
  final VoidCallback onTeaseTap;
  final VoidCallback onMemoTap;
  final VoidCallback onBathTap;
  final VoidCallback onSleepTap;
  final VoidCallback onToggleFloating;
  final VoidCallback? onScanBackupTap;
  final VoidCallback? onCopySaveCodeTap;
  final VoidCallback? onPasteSaveCodeTap;
  final VoidCallback? onForceBackupTap;

  /// 专注计时 / 陪伴统计 / 照顾提醒 —— 三个新工具的入口。
  /// 留成可空是为了不破坏既有调用方（测试里只传旧回调）。
  final VoidCallback? onFocusTap;
  final VoidCallback? onStatsTap;
  final VoidCallback? onReminderTap;

  /// 星愿扭蛋 / 时光相册（扭蛋原先是主界面右下角的悬浮球，收到这里给主界面减负）
  final VoidCallback? onGachaTap;
  final VoidCallback? onAlbumTap;

  /// 沉浸互动与探险快捷入口（逗猫棒 / 接小鱼干 / 今日心愿 / 外出探险）
  final VoidCallback? onWandTap;
  final VoidCallback? onFishGameTap;
  final VoidCallback? onDailyQuestTap;
  final VoidCallback? onExpeditionTap;

  /// 环境开关的初始状态与回调（原先是顶部右岛那排微晶按钮）。
  /// 抽屉是一次性构造的弹层，不会跟着主界面重建，所以面板自己维护开关状态。
  final bool soundEnabled;
  final String ambientMode;
  final bool footprintsEnabled;
  final bool manualSky;
  final bool isNightSky;

  /// 真实天气（Open-Meteo）开关与当前城市。
  final bool weatherEnabled;
  final String weatherCityLabel;
  final VoidCallback? onSoundToggle;
  final VoidCallback? onAmbientToggle;
  final VoidCallback? onFootprintsToggle;
  final VoidCallback? onSkyToggle;
  final VoidCallback? onWeatherToggle;
  final VoidCallback? onWeatherCityTap;

  const PokoBackpackDrawer({
    super.key,
    required this.model,
    required this.isNight,
    this.memoCount = 0,
    required this.onFeedTap,
    required this.onLaserTap,
    required this.onTeaseTap,
    required this.onMemoTap,
    required this.onBathTap,
    required this.onSleepTap,
    required this.onToggleFloating,
    this.onScanBackupTap,
    this.onCopySaveCodeTap,
    this.onPasteSaveCodeTap,
    this.onForceBackupTap,
    this.onFocusTap,
    this.onStatsTap,
    this.onReminderTap,
    this.onGachaTap,
    this.onAlbumTap,
    this.onWandTap,
    this.onFishGameTap,
    this.onDailyQuestTap,
    this.onExpeditionTap,
    this.soundEnabled = true,
    this.ambientMode = 'none',
    this.footprintsEnabled = true,
    this.manualSky = false,
    this.isNightSky = false,
    this.weatherEnabled = false,
    this.weatherCityLabel = '未设置',
    this.onSoundToggle,
    this.onAmbientToggle,
    this.onFootprintsToggle,
    this.onSkyToggle,
    this.onWeatherToggle,
    this.onWeatherCityTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? [
                  t.surface.withValues(alpha: 0.97),
                  PokoPalette.night_deep.withValues(alpha: 0.97),
                ]
              : [
                  PokoPalette.cream.withValues(alpha: 0.98),
                  PokoPalette.glow_soft.withValues(alpha: 0.96),
                ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(PokoRadius.xl)),
        border: Border.all(
          color: isNight
              ? PokoPalette.violet_600.withValues(alpha: 0.42)
              : PokoPalette.amber_200,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (isNight ? PokoTokens.night.shadow : PokoPalette.amber_900)
                .withValues(alpha: isNight ? 0.65 : 0.14),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // 1. 顶部拖拽把手
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isNight
                      ? PokoPalette.night_border
                      : PokoPalette.amber_200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 2. 标题栏与实时健康状态小胶囊 + 资产看板
            //
            // ⚠️ 这里必须拆成两行。
            // 旧版把「标题 + 状态胶囊 + 金币 + 桌面悬浮 + 关闭」全塞进同一个 Row：
            // 胶囊们是固定宽度的非弹性子项，合计约 210px，而 390dp 手机上这一行
            // 只剩约 110px —— 于是标题「波可的奇妙背包」被压成 22px，屏幕上只剩
            // 一个省略号；再窄一点（360/320dp）整行还会直接溢出。
            // 现在标题独占一行，胶囊们下沉一行，各得其所。
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: isNight
                        ? const Color(0xFF262054)
                        : PokoPalette.amber_100,
                    shape: BoxShape.circle,
                  ),
                  child: const Text('🎒', style: TextStyle(fontSize: PokoFont.subtitle)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '波可的奇妙背包',
                        style: TextStyle(
                          fontSize: PokoFont.titleSm,
                          fontWeight: FontWeight.bold,
                          color: isNight ? Colors.white : PokoPalette.slate_800,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '日常照料与逗猫玩具',
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          color: isNight
                              ? PokoPalette.slate_400
                              : PokoPalette.slate_500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // 实时健康状态小胶囊
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: PokoPalette.emerald_500.withValues(alpha: isNight ? 0.25 : 0.12),
                    borderRadius: BorderRadius.circular(PokoRadius.sm),
                    border: Border.all(
                      color: PokoPalette.emerald_500.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    model.isSleeping ? '💤 伴眠中' : '✨ 元气满满',
                    style: TextStyle(
                      fontSize: PokoFont.tiny,
                      fontWeight: FontWeight.bold,
                      color: isNight ? PokoPalette.emerald_300 : PokoPalette.emerald_600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PokoTapTarget(
                  semanticLabel: '关闭背包',
                  // ⚠️ 不扩展命中区：抽屉标题栏在 320dp 窄屏上本就很挤，
                  // 关闭键占宽一点就会把「日常照料与逗猫玩具」挤成省略号。
                  // 它在右上角角落，本来就很好点 —— 留个读屏名字就够了。
                  expandHitArea: false,
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isNight
                          ? const Color(0xFF241F48)
                          : PokoPalette.slate_100,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isNight
                            ? const Color(0xFF3B336A)
                            : PokoPalette.slate_200,
                      ),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: isNight
                          ? PokoPalette.slate_300
                          : PokoPalette.slate_500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 2.1 均衡资产与桌面悬浮快捷条
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isNight
                    ? t.surfaceAlt.withValues(alpha: 0.72)
                    : PokoPalette.amber_50.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(PokoRadius.md),
                border: Border.all(
                  color: isNight
                      ? PokoPalette.night_border.withValues(alpha: 0.75)
                      : PokoPalette.amber_200.withValues(alpha: 0.75),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isNight ? const Color(0xFF2E2452) : Colors.white,
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: PokoPalette.amber_400.withValues(alpha: 0.55),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🪙', style: TextStyle(fontSize: PokoFont.small)),
                        const SizedBox(width: 3.5),
                        Text(
                          '${model.coins}',
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            fontWeight: FontWeight.bold,
                            color: isNight ? PokoPalette.amber_200 : PokoPalette.amber_800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isNight
                          ? PokoPalette.violet_800.withValues(alpha: 0.4)
                          : PokoPalette.violet_100.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                    ),
                    child: Text(
                      'Lv.${model.level}',
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.w700,
                        color: isNight ? PokoPalette.violet_200 : PokoPalette.violet_700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  BouncyTouchFeedback(
                    scaleDown: 0.94,
                    onTap: () {
                      Navigator.of(context).pop();
                      onToggleFloating();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: PokoPalette.brandGradient),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        boxShadow: [
                          BoxShadow(
                            color: PokoPalette.indigo_500.withValues(alpha: isNight ? 0.35 : 0.22),
                            blurRadius: 6,
                            offset: const Offset(0, 1.5),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('📱', style: TextStyle(fontSize: PokoFont.tiny)),
                          SizedBox(width: 3),
                          Text(
                            '桌面悬浮',
                            style: TextStyle(
                              fontSize: PokoFont.tiny,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2.2 环境开关（原先是顶部右岛那排微晶按钮，收进抽屉给主界面减负）
            // 放在宫格**之前**：抽屉一打开就能看到，不用往下翻。
            if (onSoundToggle != null ||
                onAmbientToggle != null ||
                onFootprintsToggle != null ||
                onSkyToggle != null) ...<Widget>[
              _EnvSwitchPanel(
                isNight: isNight,
                soundEnabled: soundEnabled,
                ambientMode: ambientMode,
                footprintsEnabled: footprintsEnabled,
                manualSky: manualSky,
                isNightSky: isNightSky,
                weatherEnabled: weatherEnabled,
                weatherCityLabel: weatherCityLabel,
                onSoundToggle: onSoundToggle,
                onAmbientToggle: onAmbientToggle,
                onFootprintsToggle: onFootprintsToggle,
                onSkyToggle: onSkyToggle,
                onWeatherToggle: onWeatherToggle,
                onWeatherCityTap: onWeatherCityTap,
              ),
              const SizedBox(height: 14),
            ],

            // 3. 规整清爽 8 宫格功能卡片矩阵 (2列 x 4行，无冗余去重)
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.1,
              children: [
                // 1. 美味投喂
                // ⚠️ 饱腹度是**每秒都在变**的数值，而这个抽屉是在打开时
                // 一次性构造好的（不会跟着主界面一起重建）——
                // 所以这张卡片必须自己监听模型，否则读数会一直停在打开那一刻。
                AnimatedBuilder(
                  animation: model,
                  builder: (context, _) => _BackpackCard(
                    icon: '🍱',
                    title: '美味投喂',
                    subtitle: '饱腹又涨好感',
                    badgeText: '${model.hunger.toInt()}%',
                    badgeColor: PokoPalette.amber_500,
                    accentColor: PokoPalette.amber_500,
                    isNight: isNight,
                    onTap: () {
                      Navigator.of(context).pop();
                      onFeedTap();
                    },
                  ),
                ),
                // 2. 神奇激光笔逗猫 (全新超高趣味交互)
                // 标题压在 4 字以内：卡片右半区还要给「新玩具」角标留位置，
                // 5 个字的标题在 360dp 窄屏上会被角标挤成省略号。
                _BackpackCard(
                  icon: '🔴',
                  title: '激光笔',
                  subtitle: '红点逗猫飞扑',
                  badgeText: '新玩具',
                  badgeColor: PokoPalette.red_500,
                  accentColor: PokoPalette.red_500,
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onLaserTap();
                  },
                ),
                // 3. 抛掷毛线球
                _BackpackCard(
                  icon: '🧶',
                  title: '抛毛线球',
                  subtitle: '抛球满地打滚',
                  accentColor: PokoPalette.pink_500,
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onTeaseTap();
                  },
                ),
                // 4. 泡泡沐浴
                // 同上：精力值也是逐秒变化的实时读数
                AnimatedBuilder(
                  animation: model,
                  builder: (context, _) => _BackpackCard(
                    icon: '🫧',
                    title: '泡泡沐浴',
                    subtitle: '香波洗香香',
                    badgeText: '${model.energy.toInt()}%',
                    badgeColor: PokoPalette.emerald_500,
                    accentColor: PokoPalette.emerald_500,
                    isNight: isNight,
                    onTap: () {
                      Navigator.of(context).pop();
                      onBathTap();
                    },
                  ),
                ),
                // 5. 伴眠哄睡 / 唤醒
                _BackpackCard(
                  icon: model.isSleeping ? '☀️' : '🌙',
                  title: model.isSleeping ? '唤醒波可' : '伴眠哄睡',
                  subtitle: model.isSleeping ? '元气满满起床' : '呼噜甜甜梦乡',
                  accentColor: PokoPalette.indigo_500,
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSleepTap();
                  },
                ),
                // 6. 贴心便签 / 桌面悬浮 (便签 + 悬浮融合或便签优先)
                _BackpackCard(
                  icon: '📝',
                  title: '贴心便签',
                  subtitle: '生活备忘待办',
                  badgeText: memoCount > 0 ? '$memoCount 条' : null,
                  badgeColor: const Color(0xFFEAB308),
                  accentColor: const Color(0xFFEAB308),
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onMemoTap();
                  },
                ),
                // 7. 星愿扭蛋（原先是主界面右下角的悬浮球）
                _BackpackCard(
                  key: const ValueKey('cyber_gacha_fab'),
                  icon: '🎁',
                  title: '星愿扭蛋',
                  subtitle: '抽盲盒换装扮',
                  badgeText: '扭蛋',
                  badgeColor: PokoPalette.violet_500,
                  accentColor: PokoPalette.violet_500,
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onGachaTap?.call();
                  },
                ),
                // 8. 时光相册
                _BackpackCard(
                  icon: '📸',
                  title: '时光相册',
                  subtitle: '成长纪念手账',
                  accentColor: PokoPalette.rose_500,
                  isNight: isNight,
                  onTap: () {
                    Navigator.of(context).pop();
                    onAlbumTap?.call();
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3.05 沉浸互动与探险快捷栏
            if (onWandTap != null ||
                onFishGameTap != null ||
                onDailyQuestTap != null ||
                onExpeditionTap != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: isNight
                      ? PokoPalette.night_canvas.withValues(alpha: 0.78)
                      : PokoPalette.rose_50.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(PokoRadius.md),
                  border: Border.all(
                    color: isNight
                        ? PokoPalette.pink_400.withValues(alpha: 0.35)
                        : PokoPalette.pink_200.withValues(alpha: 0.8),
                    width: 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text('🎮 ', style: TextStyle(fontSize: PokoFont.body)),
                            Text(
                              '沉浸互动与探险',
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                fontWeight: FontWeight.bold,
                                color: isNight
                                    ? PokoPalette.slate_200
                                    : PokoPalette.slate_700,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '直玩 · 心愿 · 旅途',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            color: isNight
                                ? PokoPalette.pink_300
                                : PokoPalette.pink_600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _BackupActionChip(
                            icon: '🪶',
                            label: '羽毛逗猫',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onWandTap?.call();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BackupActionChip(
                            icon: '🐟',
                            label: '接小鱼干',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onFishGameTap?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _BackupActionChip(
                            icon: '✨',
                            label: '今日心愿',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onDailyQuestTap?.call();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BackupActionChip(
                            icon: '🧭',
                            label: '外出探险',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onExpeditionTap?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // 3.1 陪伴与成长工具栏（专注计时 / 陪伴统计 / 照顾提醒）
            if (onFocusTap != null || onStatsTap != null || onReminderTap != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: isNight
                      ? PokoPalette.night_canvas.withValues(alpha: 0.78)
                      : PokoPalette.amber_50.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(PokoRadius.md),
                  border: Border.all(
                    color: isNight
                        ? PokoPalette.indigo_700.withValues(alpha: 0.4)
                        : PokoPalette.amber_200.withValues(alpha: 0.72),
                    width: 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text('🌱 ', style: TextStyle(fontSize: PokoFont.body)),
                            Text(
                              '陪伴与成长',
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                fontWeight: FontWeight.bold,
                                color: isNight ? PokoPalette.slate_200 : PokoPalette.slate_700,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '专注 · 统计 · 提醒',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            color: isNight ? PokoPalette.indigo_400 : PokoPalette.indigo_500,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _BackupActionChip(
                            icon: '⏳',
                            label: '专注计时',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onFocusTap?.call();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BackupActionChip(
                            icon: '📊',
                            label: '陪伴统计',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onStatsTap?.call();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BackupActionChip(
                            icon: '🔔',
                            label: '照顾提醒',
                            isNight: isNight,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                              onReminderTap?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // 4. 档案安全与防丢继承快捷工具栏 (Heritage & Backup Bar)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isNight
                    ? PokoPalette.night_canvas.withValues(alpha: 0.78)
                    : PokoPalette.amber_50.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(PokoRadius.md),
                border: Border.all(
                  color: isNight
                      ? PokoPalette.indigo_700.withValues(alpha: 0.4)
                      : PokoPalette.amber_200.withValues(alpha: 0.72),
                  width: 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('🛡️ ', style: TextStyle(fontSize: PokoFont.body)),
                          Text(
                            '档案守护与防丢继承',
                            style: TextStyle(
                              fontSize: PokoFont.small,
                              fontWeight: FontWeight.bold,
                              color: isNight ? PokoPalette.slate_200 : PokoPalette.slate_700,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '防卸载 · 免登录',
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          color: isNight ? PokoPalette.indigo_400 : PokoPalette.indigo_500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      // 1. 扫描历史档案
                      Expanded(
                        child: _BackupActionChip(
                          icon: '🔄',
                          label: '扫描历史档案',
                          isNight: isNight,
                          onTap: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            onScanBackupTap?.call();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      // 2. 复制存档码
                      Expanded(
                        child: _BackupActionChip(
                          icon: '📋',
                          label: '复制存档口令',
                          isNight: isNight,
                          onTap: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            onCopySaveCodeTap?.call();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      // 3. 粘贴口令恢复
                      Expanded(
                        child: _BackupActionChip(
                          icon: '📥',
                          label: '导入口令恢复',
                          isNight: isNight,
                          onTap: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                            onPasteSaveCodeTap?.call();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _BackupActionChip extends StatelessWidget {
  final String icon;
  final String label;
  final bool isNight;
  final VoidCallback onTap;

  const _BackupActionChip({
    required this.icon,
    required this.label,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: isNight ? const Color(0xFF2E2A66) : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(PokoRadius.sm),
          border: Border.all(
            color: isNight
                ? PokoPalette.indigo_700.withValues(alpha: 0.48)
                : PokoPalette.amber_200.withValues(alpha: 0.78),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight ? Colors.black : PokoPalette.amber_900)
                  .withValues(alpha: isNight ? 0.22 : 0.05),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: PokoFont.bodyMd)),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: PokoFont.tiny,
                fontWeight: FontWeight.w600,
                color: isNight ? Colors.white : PokoPalette.amber_900,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BackpackCard extends StatefulWidget {
  final String icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final Color accentColor;
  final bool isNight;
  final VoidCallback onTap;

  const _BackpackCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.badgeColor,
    required this.accentColor,
    required this.isNight,
    required this.onTap,
  });

  @override
  State<_BackpackCard> createState() => _BackpackCardState();
}

class _BackpackCardState extends State<_BackpackCard> {
  @override
  Widget build(BuildContext context) {
    // 缩放手感统一交给 BouncyTouchFeedback ——
    // 原先这里自己维护 _pressed + AnimatedScale，和全 App 的按压反馈是两套实现。
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: widget.isNight
                ? PokoTokens.night.surfaceAlt.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(PokoRadius.md),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: widget.isNight ? 0.38 : 0.24),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: (widget.isNight ? Colors.black : widget.accentColor)
                    .withValues(alpha: widget.isNight ? 0.22 : 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      widget.accentColor.withValues(alpha: widget.isNight ? 0.18 : 0.09),
                      widget.accentColor.withValues(alpha: widget.isNight ? 0.32 : 0.22),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(PokoRadius.sm),
                ),
                alignment: Alignment.center,
                child: Text(widget.icon, style: const TextStyle(fontSize: PokoFont.headline)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            style: TextStyle(
                              fontSize: PokoFont.small,
                              fontWeight: FontWeight.bold,
                              color: widget.isNight
                                  ? Colors.white
                                  : PokoPalette.slate_800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.badgeText != null) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: (widget.badgeColor ?? widget.accentColor).withValues(alpha: widget.isNight ? 0.25 : 0.14),
                              borderRadius: BorderRadius.circular(PokoRadius.pill),
                            ),
                            child: Text(
                              widget.badgeText!,
                              style: TextStyle(
                                fontSize: PokoFont.micro,
                                fontWeight: FontWeight.bold,
                                color: widget.badgeColor ?? widget.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    // 副标题宽度预算：2 列宫格在 320dp 窄屏上，卡片右半区只剩
                    // 约 75px，扣掉 9.5px 字号 → 最多 7 个全角汉字。
                    // 所以文案统一压在 6 字以内留出余量，超了会被省略号切掉
                    // （见 test/mobile_features_test.dart 的守门断言）。
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontSize: PokoFont.microSm,
                        color: widget.isNight
                            ? PokoPalette.slate_400
                            : PokoPalette.slate_500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    );
  }
}


/// 环境开关面板：声音 / 白噪音 / 爪印 / 天象。
///
/// 抽屉是打开时一次性构造的弹层，主界面的 setState 不会让它重建，
/// 所以这里自己记住每个开关的状态，点一下就地翻转。
class _EnvSwitchPanel extends StatefulWidget {
  const _EnvSwitchPanel({
    required this.isNight,
    required this.soundEnabled,
    required this.ambientMode,
    required this.footprintsEnabled,
    required this.manualSky,
    required this.isNightSky,
    required this.weatherEnabled,
    required this.weatherCityLabel,
    this.onSoundToggle,
    this.onAmbientToggle,
    this.onFootprintsToggle,
    this.onSkyToggle,
    this.onWeatherToggle,
    this.onWeatherCityTap,
  });

  final bool isNight;
  final bool soundEnabled;
  final String ambientMode;
  final bool footprintsEnabled;
  final bool manualSky;
  final bool isNightSky;

  /// 真实天气开关与城市名。
  final bool weatherEnabled;
  final String weatherCityLabel;
  final VoidCallback? onSoundToggle;
  final VoidCallback? onAmbientToggle;
  final VoidCallback? onFootprintsToggle;
  final VoidCallback? onSkyToggle;
  final VoidCallback? onWeatherToggle;
  final VoidCallback? onWeatherCityTap;

  @override
  State<_EnvSwitchPanel> createState() => _EnvSwitchPanelState();
}

class _EnvSwitchPanelState extends State<_EnvSwitchPanel> {
  late bool _sound = widget.soundEnabled;
  late String _ambient = widget.ambientMode;
  late bool _footprints = widget.footprintsEnabled;
  late bool _manualSky = widget.manualSky;
  late bool _weather = widget.weatherEnabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: widget.isNight
            ? PokoPalette.night_canvas.withValues(alpha: 0.78)
            : PokoPalette.amber_50.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: widget.isNight
              ? PokoPalette.indigo_700.withValues(alpha: 0.4)
              : PokoPalette.amber_200.withValues(alpha: 0.75),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('🎛️ ', style: TextStyle(fontSize: PokoFont.body)),
                  Text(
                    '环境开关',
                    style: TextStyle(
                      fontSize: PokoFont.small,
                      fontWeight: FontWeight.bold,
                      color: widget.isNight ? PokoPalette.slate_200 : PokoPalette.slate_700,
                    ),
                  ),
                ],
              ),
              // 窄屏（360dp）上这一行会挤：可伸缩 + 省略号，绝不溢出
              Flexible(
                child: Text(
                  '声音 · 白噪音 · 爪印 · 天象 · 天气',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    color: widget.isNight ? PokoPalette.indigo_400 : PokoPalette.indigo_500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('sound_toggle_button'),
                  isNight: widget.isNight,
                  active: _sound,
                  accent: PokoPalette.indigo_500,
                  icon: _sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  label: '声音',
                  onTap: () {
                    setState(() => _sound = !_sound);
                    widget.onSoundToggle?.call();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('ambient_asmr_toggle_button'),
                  isNight: widget.isNight,
                  active: _ambient != 'none',
                  accent: _ambient == 'rain' ? PokoPalette.sky_600 : PokoPalette.violet_500,
                  icon: _ambient == 'rain'
                      ? Icons.water_drop_rounded
                      : (_ambient == 'purr' ? Icons.pets_rounded : Icons.music_note_rounded),
                  label: '白噪音',
                  onTap: () {
                    setState(() => _ambient = _ambient == 'none' ? 'rain' : 'none');
                    widget.onAmbientToggle?.call();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('footprint_toggle_button'),
                  isNight: widget.isNight,
                  active: _footprints,
                  accent: PokoPalette.rose_500,
                  icon: _footprints ? Icons.pets_rounded : Icons.cleaning_services_rounded,
                  label: '爪印',
                  onTap: () {
                    setState(() => _footprints = !_footprints);
                    widget.onFootprintsToggle?.call();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('sky_rhythm_toggle_button'),
                  isNight: widget.isNight,
                  active: _manualSky,
                  accent: PokoPalette.amber_500,
                  icon: widget.isNightSky ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                  label: '天象',
                  onTap: () {
                    setState(() => _manualSky = !_manualSky);
                    widget.onSkyToggle?.call();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('weather_toggle_button'),
                  isNight: widget.isNight,
                  active: _weather,
                  accent: PokoPalette.sky_600,
                  icon: _weather ? Icons.cloud_rounded : Icons.cloud_off_rounded,
                  label: '真实天气',
                  onTap: () {
                    setState(() => _weather = !_weather);
                    widget.onWeatherToggle?.call();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('weather_city_button'),
                  isNight: widget.isNight,
                  active: _weather,
                  accent: PokoPalette.amber_500,
                  icon: Icons.location_on_rounded,
                  label: widget.weatherCityLabel,
                  onTap: () {
                    // 选了城市就等于想用真实天气，本地开关一起点亮
                    setState(() => _weather = true);
                    widget.onWeatherCityTap?.call();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 单个环境开关：图标 + 文字，开启时整块染上强调色。
class _EnvChip extends StatelessWidget {
  const _EnvChip({
    super.key,
    required this.isNight,
    required this.active,
    required this.accent,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool isNight;
  final bool active;
  final Color accent;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: isNight ? 0.26 : 0.14)
              : (isNight ? const Color(0xFF2E2A66) : Colors.white.withValues(alpha: 0.92)),
          borderRadius: BorderRadius.circular(PokoRadius.sm),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.58)
                : (isNight ? t.border : PokoPalette.amber_200.withValues(alpha: 0.65)),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight ? Colors.black : (active ? accent : PokoPalette.amber_900))
                  .withValues(alpha: isNight ? 0.18 : 0.05),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: PokoFont.bodyMd,
              color: active ? accent : t.textMuted,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: PokoFont.tiny,
                fontWeight: FontWeight.w600,
                color: active
                    ? (isNight ? Colors.white : PokoPalette.slate_700)
                    : t.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
