import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/pet_model.dart';
import '../theme/poko_theme.dart';
import '../widgets/bouncy_touch_feedback.dart';
import '../widgets/poko_tap_target.dart';

/// 波可的奇妙背包（半屏三页签抽屉：照料玩耍 / 陪伴手账 / 环境档案）
/// 主界面不增加额外按钮，所有能力按频率与场景分层，切页签零长滚。
class PokoBackpackDrawer extends StatefulWidget {
  final PetModel model;
  final bool isNight;
  final int memoCount;
  final int initialTab;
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
  final VoidCallback? onFocusTap;
  final VoidCallback? onStatsTap;
  final VoidCallback? onReminderTap;

  /// 星愿扭蛋 / 时光相册
  final VoidCallback? onGachaTap;
  final VoidCallback? onAlbumTap;

  /// 沉浸互动与探险快捷入口（逗猫棒 / 接小鱼干 / 今日心愿 / 外出探险）
  final VoidCallback? onWandTap;
  final VoidCallback? onFishGameTap;
  final VoidCallback? onDailyQuestTap;
  final VoidCallback? onExpeditionTap;

  /// 环境开关的初始状态与回调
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
    this.initialTab = 0,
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
  State<PokoBackpackDrawer> createState() => _PokoBackpackDrawerState();
}

class _PokoBackpackDrawerState extends State<PokoBackpackDrawer> {
  late int _activeTab = widget.initialTab.clamp(0, 2);

  // 环境开关状态提升到抽屉 State，切换页签不会丢失用户刚刚翻转的开关态
  late bool _sound = widget.soundEnabled;
  late String _ambient = widget.ambientMode;
  late bool _footprints = widget.footprintsEnabled;
  late bool _manualSky = widget.manualSky;
  late bool _weather = widget.weatherEnabled;

  void _popAndRun(BuildContext context, VoidCallback? action) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    action?.call();
  }

  void _selectTab(int index) {
    if (_activeTab == index) return;
    HapticFeedback.selectionClick();
    setState(() => _activeTab = index);
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.isNight;
    final t = context.poko(isNight);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? [
                  t.surface.withValues(alpha: 0.97),
                  PokoPalette.night_deep.withValues(alpha: 0.98),
                ]
              : [
                  PokoPalette.cream.withValues(alpha: 0.98),
                  PokoPalette.glow_soft.withValues(alpha: 0.96),
                ],
        ),
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(PokoRadius.xl)),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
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

              // 2. 标题栏与实时健康状态小胶囊
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isNight ? t.surfaceAlt : PokoPalette.amber_100,
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '🎒',
                      style: TextStyle(fontSize: PokoFont.subtitle),
                    ),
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
                            color:
                                isNight ? Colors.white : PokoPalette.slate_800,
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
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: PokoPalette.emerald_500
                          .withValues(alpha: isNight ? 0.25 : 0.12),
                      borderRadius: BorderRadius.circular(PokoRadius.sm),
                      border: Border.all(
                        color: PokoPalette.emerald_500.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      widget.model.isSleeping ? '💤 伴眠中' : '✨ 元气满满',
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.bold,
                        color: isNight
                            ? PokoPalette.emerald_300
                            : PokoPalette.emerald_600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PokoTapTarget(
                    semanticLabel: '关闭背包',
                    expandHitArea: false,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isNight ? t.surfaceAlt : PokoPalette.slate_100,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isNight ? t.border : PokoPalette.slate_200,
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

              // 2.1 资产与桌面悬浮快捷条
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isNight ? PokoPalette.night_canvas : Colors.white,
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: PokoPalette.amber_400.withValues(alpha: 0.55),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '🪙',
                            style: TextStyle(fontSize: PokoFont.small),
                          ),
                          const SizedBox(width: 3.5),
                          Text(
                            '${widget.model.coins}',
                            style: TextStyle(
                              fontSize: PokoFont.caption,
                              fontWeight: FontWeight.bold,
                              color: isNight
                                  ? PokoPalette.amber_200
                                  : PokoPalette.amber_800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isNight
                            ? PokoPalette.violet_800.withValues(alpha: 0.4)
                            : PokoPalette.violet_100.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                      ),
                      child: Text(
                        'Lv.${widget.model.level}',
                        style: TextStyle(
                          fontSize: PokoFont.tiny,
                          fontWeight: FontWeight.w700,
                          color: isNight
                              ? PokoPalette.violet_200
                              : PokoPalette.violet_700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    BouncyTouchFeedback(
                      scaleDown: 0.94,
                      onTap: () =>
                          _popAndRun(context, widget.onToggleFloating),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: PokoPalette.brandGradient,
                          ),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                          boxShadow: [
                            BoxShadow(
                              color: PokoPalette.indigo_500
                                  .withValues(alpha: isNight ? 0.35 : 0.22),
                              blurRadius: 6,
                              offset: const Offset(0, 1.5),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '📱',
                              style: TextStyle(fontSize: PokoFont.tiny),
                            ),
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
              const SizedBox(height: 11),

              // 2.2 优雅三页签分段切换栏（照料玩耍 / 陪伴手账 / 环境档案）
              _BackpackTabBar(
                activeTab: _activeTab,
                isNight: isNight,
                onSelect: _selectTab,
              ),
              const SizedBox(height: 13),

              // 3. 当前页签内容区（平滑高度与淡入切换，半屏直达零长滚）
              AnimatedSize(
                duration: PokoDuration.fast,
                curve: PokoCurves.standard,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: PokoDuration.fast,
                  switchInCurve: PokoCurves.standard,
                  switchOutCurve: PokoCurves.exit,
                  child: KeyedSubtree(
                    key: ValueKey(_activeTab),
                    child: switch (_activeTab) {
                      0 => _buildPlayTab(context, isNight),
                      1 => _buildCompanionTab(context, isNight),
                      _ => _buildEnvTab(context, isNight),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 页签 0：日常照料 + 逗猫玩具
  Widget _buildPlayTab(BuildContext context, bool isNight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          emoji: '🍽️',
          title: '日常照料',
          trailing: '饱腹 · 洁净 · 好眠',
          isNight: isNight,
          trailingColor:
              isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: widget.model,
                builder: (context, _) => _CareQuickCard(
                  icon: '🍱',
                  title: '美味投喂',
                  subtitle: '饱腹又涨好感',
                  badgeText: '${widget.model.hunger.toInt()}%',
                  progress: (widget.model.hunger / 100.0).clamp(0.0, 1.0),
                  accentColor: PokoPalette.amber_500,
                  isNight: isNight,
                  onTap: () => _popAndRun(context, widget.onFeedTap),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedBuilder(
                animation: widget.model,
                builder: (context, _) => _CareQuickCard(
                  icon: '🫧',
                  title: '泡泡沐浴',
                  subtitle: '香波洗香香',
                  badgeText: '${widget.model.energy.toInt()}%',
                  progress: (widget.model.energy / 100.0).clamp(0.0, 1.0),
                  accentColor: PokoPalette.emerald_500,
                  isNight: isNight,
                  onTap: () => _popAndRun(context, widget.onBathTap),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedBuilder(
                animation: widget.model,
                builder: (context, _) => _CareQuickCard(
                  icon: widget.model.isSleeping ? '☀️' : '🌙',
                  title: widget.model.isSleeping ? '唤醒波可' : '伴眠哄睡',
                  subtitle: widget.model.isSleeping ? '元气满满起床' : '呼噜甜甜梦乡',
                  badgeText: widget.model.isSleeping ? '伴眠' : '元气',
                  progress: widget.model.isSleeping ? 0.45 : 1.0,
                  accentColor: PokoPalette.indigo_500,
                  isNight: isNight,
                  onTap: () => _popAndRun(context, widget.onSleepTap),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        _SectionHeader(
          emoji: '🎾',
          title: '逗猫玩具',
          trailing: '画布直玩 · 互动加好感',
          isNight: isNight,
          trailingColor: isNight ? PokoPalette.pink_300 : PokoPalette.pink_600,
        ),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          childAspectRatio: 2.1,
          children: [
            _BackpackCard(
              icon: '🔴',
              title: '激光笔',
              subtitle: '红点逗猫飞扑',
              badgeText: '新玩具',
              badgeColor: PokoPalette.red_500,
              accentColor: PokoPalette.red_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onLaserTap),
            ),
            _BackpackCard(
              icon: '🧶',
              title: '抛毛线球',
              subtitle: '抛球满地打滚',
              accentColor: PokoPalette.pink_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onTeaseTap),
            ),
            _BackpackCard(
              icon: '🪶',
              title: '羽毛逗猫',
              subtitle: '挥杆扑抓互动',
              badgeText: '直玩',
              badgeColor: PokoPalette.amber_500,
              accentColor: PokoPalette.amber_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onWandTap),
            ),
            _BackpackCard(
              icon: '🐟',
              title: '接小鱼干',
              subtitle: '接住香酥鱼干',
              badgeText: '小游戏',
              badgeColor: PokoPalette.sky_500,
              accentColor: PokoPalette.sky_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onFishGameTap),
            ),
          ],
        ),
      ],
    );
  }

  /// 页签 1：专注与生活 + 收集与旅途
  Widget _buildCompanionTab(BuildContext context, bool isNight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          emoji: '⏳',
          title: '专注与生活',
          trailing: '陪伴日常 · 贴心工具',
          isNight: isNight,
          trailingColor:
              isNight ? PokoPalette.indigo_300 : PokoPalette.indigo_600,
        ),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          childAspectRatio: 2.1,
          children: [
            _BackpackCard(
              icon: '⏳',
              title: '专注计时',
              subtitle: '番茄钟陪学习',
              accentColor: PokoPalette.indigo_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onFocusTap),
            ),
            _BackpackCard(
              icon: '📝',
              title: '贴心便签',
              subtitle: '生活备忘待办',
              badgeText: widget.memoCount > 0 ? '${widget.memoCount} 条' : null,
              badgeColor: PokoPalette.amber_500,
              accentColor: PokoPalette.amber_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onMemoTap),
            ),
            _BackpackCard(
              icon: '📊',
              title: '陪伴统计',
              subtitle: '互动成长周报',
              accentColor: PokoPalette.emerald_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onStatsTap),
            ),
            _BackpackCard(
              icon: '🔔',
              title: '照顾提醒',
              subtitle: '定时暖心闹铃',
              accentColor: PokoPalette.rose_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onReminderTap),
            ),
          ],
        ),
        const SizedBox(height: 13),
        _SectionHeader(
          emoji: '📖',
          title: '收集与旅途',
          trailing: '盲盒 · 手账 · 探险',
          isNight: isNight,
          trailingColor:
              isNight ? PokoPalette.violet_300 : PokoPalette.violet_700,
        ),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          childAspectRatio: 2.1,
          children: [
            _BackpackCard(
              key: const ValueKey('cyber_gacha_fab'),
              icon: '🎁',
              title: '星愿扭蛋',
              subtitle: '抽盲盒换装扮',
              badgeText: '扭蛋',
              badgeColor: PokoPalette.violet_500,
              accentColor: PokoPalette.violet_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onGachaTap),
            ),
            _BackpackCard(
              icon: '📸',
              title: '时光相册',
              subtitle: '成长纪念手账',
              accentColor: PokoPalette.rose_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onAlbumTap),
            ),
            _BackpackCard(
              icon: '✨',
              title: '今日心愿',
              subtitle: '每日任务领奖',
              accentColor: PokoPalette.amber_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onDailyQuestTap),
            ),
            _BackpackCard(
              icon: '🧭',
              title: '外出探险',
              subtitle: '旅途明信片集',
              accentColor: PokoPalette.pink_500,
              isNight: isNight,
              onTap: () => _popAndRun(context, widget.onExpeditionTap),
            ),
          ],
        ),
      ],
    );
  }

  /// 页签 2：环境开关 + 档案守护与防丢继承
  Widget _buildEnvTab(BuildContext context, bool isNight) {
    final t = context.poko(isNight);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _EnvSwitchPanel(
          isNight: isNight,
          soundEnabled: _sound,
          ambientMode: _ambient,
          footprintsEnabled: _footprints,
          manualSky: _manualSky,
          isNightSky: widget.isNightSky,
          weatherEnabled: _weather,
          weatherCityLabel: widget.weatherCityLabel,
          onSoundToggle: () {
            setState(() => _sound = !_sound);
            widget.onSoundToggle?.call();
          },
          onAmbientToggle: () {
            setState(() => _ambient = _ambient == 'none' ? 'rain' : 'none');
            widget.onAmbientToggle?.call();
          },
          onFootprintsToggle: () {
            setState(() => _footprints = !_footprints);
            widget.onFootprintsToggle?.call();
          },
          onSkyToggle: () {
            setState(() => _manualSky = !_manualSky);
            widget.onSkyToggle?.call();
          },
          onWeatherToggle: () {
            setState(() => _weather = !_weather);
            widget.onWeatherToggle?.call();
          },
          onWeatherCityTap: () {
            setState(() => _weather = true);
            widget.onWeatherCityTap?.call();
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      const Text(
                        '🛡️ ',
                        style: TextStyle(fontSize: PokoFont.body),
                      ),
                      Text(
                        '档案守护与防丢继承',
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
                    '防卸载 · 免登录',
                    style: TextStyle(
                      fontSize: PokoFont.tiny,
                      color: isNight
                          ? PokoPalette.indigo_400
                          : PokoPalette.indigo_500,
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
                      icon: '🔄',
                      label: '扫描历史档案',
                      isNight: isNight,
                      onTap: () => _popAndRun(context, widget.onScanBackupTap),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BackupActionChip(
                      icon: '📋',
                      label: '复制存档口令',
                      isNight: isNight,
                      onTap: () => _popAndRun(context, widget.onCopySaveCodeTap),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BackupActionChip(
                      icon: '📥',
                      label: '导入口令恢复',
                      isNight: isNight,
                      onTap: () =>
                          _popAndRun(context, widget.onPasteSaveCodeTap),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                '本地自动双写备份，换机或重装前可复制口令留存',
                style: TextStyle(
                  fontSize: PokoFont.tiny,
                  color: t.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 顶部三页签胶囊分段栏
class _BackpackTabBar extends StatelessWidget {
  const _BackpackTabBar({
    required this.activeTab,
    required this.isNight,
    required this.onSelect,
  });

  final int activeTab;
  final bool isNight;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const tabs = <({Key key, String emoji, String label})>[
      (key: ValueKey('backpack_tab_play'), emoji: '🐾', label: '照料玩耍'),
      (key: ValueKey('backpack_tab_companion'), emoji: '🌱', label: '陪伴手账'),
      (key: ValueKey('backpack_tab_env'), emoji: '⚙️', label: '环境档案'),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isNight
            ? PokoPalette.night_canvas.withValues(alpha: 0.90)
            : PokoPalette.amber_50.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(PokoRadius.pill),
        border: Border.all(
          color: isNight
              ? PokoPalette.night_border.withValues(alpha: 0.85)
              : PokoPalette.amber_200.withValues(alpha: 0.85),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: BouncyTouchFeedback(
                key: tabs[i].key,
                scaleDown: 0.95,
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: PokoDuration.fast,
                  curve: PokoCurves.standard,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    gradient: activeTab == i && isNight
                        ? const LinearGradient(
                            colors: PokoPalette.brandGradient,
                          )
                        : null,
                    color: activeTab == i
                        ? (isNight ? null : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                    border: activeTab == i && !isNight
                        ? Border.all(
                            color: PokoPalette.amber_300,
                            width: 0.9,
                          )
                        : null,
                    boxShadow: activeTab == i
                        ? [
                            BoxShadow(
                              color: (isNight
                                      ? PokoPalette.indigo_500
                                      : PokoPalette.amber_900)
                                  .withValues(alpha: isNight ? 0.35 : 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 1.5),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tabs[i].emoji,
                        style: const TextStyle(fontSize: PokoFont.small),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          tabs[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            fontWeight: activeTab == i
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: activeTab == i
                                ? (isNight
                                    ? Colors.white
                                    : PokoPalette.amber_900)
                                : (isNight
                                    ? PokoPalette.slate_400
                                    : PokoPalette.slate_500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 分组小标题
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.emoji,
    required this.title,
    required this.trailing,
    required this.isNight,
    required this.trailingColor,
  });

  final String emoji;
  final String title;
  final String trailing;
  final bool isNight;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: PokoFont.body)),
            const SizedBox(width: 5),
            Text(
              title,
              style: TextStyle(
                fontSize: PokoFont.small,
                fontWeight: FontWeight.bold,
                color: isNight ? PokoPalette.slate_200 : PokoPalette.slate_700,
              ),
            ),
          ],
        ),
        Flexible(
          child: Text(
            trailing,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: PokoFont.tiny,
              fontWeight: FontWeight.w600,
              color: trailingColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// 日常照料 3 列状态快捷卡（带微型进度条，一屏看清饱腹/精力/睡眠）
class _CareQuickCard extends StatelessWidget {
  const _CareQuickCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.progress,
    required this.accentColor,
    required this.isNight,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final double progress;
  final Color accentColor;
  final bool isNight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        decoration: BoxDecoration(
          color: isNight
              ? PokoTokens.night.surfaceAlt.withValues(alpha: 0.86)
              : Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: accentColor.withValues(alpha: isNight ? 0.42 : 0.28),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight ? Colors.black : accentColor)
                  .withValues(alpha: isNight ? 0.22 : 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  icon,
                  style: const TextStyle(fontSize: PokoFont.title),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: isNight ? 0.25 : 0.14),
                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: PokoFont.micro,
                      fontWeight: FontWeight.bold,
                      color: isNight ? Colors.white : accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: PokoFont.small,
                fontWeight: FontWeight.bold,
                color: isNight ? Colors.white : PokoPalette.slate_800,
              ),
            ),
            const SizedBox(height: 1.5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: PokoFont.microSm,
                color: isNight ? PokoPalette.slate_400 : PokoPalette.slate_500,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: accentColor.withValues(
                        alpha: isNight ? 0.22 : 0.16,
                      ),
                    ),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress.clamp(0.06, 1.0),
                      child: ColoredBox(color: accentColor),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
    final t = context.poko(isNight);
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: isNight
              ? t.surfaceAlt
              : Colors.white.withValues(alpha: 0.92),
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

class _BackpackCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return BouncyTouchFeedback(
      scaleDown: 0.94,
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: isNight
              ? PokoTokens.night.surfaceAlt.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: accentColor.withValues(alpha: isNight ? 0.38 : 0.24),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight ? Colors.black : accentColor)
                  .withValues(alpha: isNight ? 0.22 : 0.08),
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
                    accentColor.withValues(alpha: isNight ? 0.18 : 0.09),
                    accentColor.withValues(alpha: isNight ? 0.32 : 0.22),
                  ],
                ),
                borderRadius: BorderRadius.circular(PokoRadius.sm),
              ),
              alignment: Alignment.center,
              child: Text(
                icon,
                style: const TextStyle(fontSize: PokoFont.headline),
              ),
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
                          title,
                          style: TextStyle(
                            fontSize: PokoFont.small,
                            fontWeight: FontWeight.bold,
                            color:
                                isNight ? Colors.white : PokoPalette.slate_800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: (badgeColor ?? accentColor)
                                .withValues(alpha: isNight ? 0.25 : 0.14),
                            borderRadius:
                                BorderRadius.circular(PokoRadius.pill),
                          ),
                          child: Text(
                            badgeText!,
                            style: TextStyle(
                              fontSize: PokoFont.micro,
                              fontWeight: FontWeight.bold,
                              color: badgeColor ?? accentColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: PokoFont.microSm,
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
          ],
        ),
      ),
    );
  }
}

/// 环境开关面板（无状态，状态由 [_PokoBackpackDrawerState] 统一持有）
class _EnvSwitchPanel extends StatelessWidget {
  const _EnvSwitchPanel({
    required this.isNight,
    required this.soundEnabled,
    required this.ambientMode,
    required this.footprintsEnabled,
    required this.manualSky,
    required this.isNightSky,
    required this.weatherEnabled,
    required this.weatherCityLabel,
    required this.onSoundToggle,
    required this.onAmbientToggle,
    required this.onFootprintsToggle,
    required this.onSkyToggle,
    required this.onWeatherToggle,
    required this.onWeatherCityTap,
  });

  final bool isNight;
  final bool soundEnabled;
  final String ambientMode;
  final bool footprintsEnabled;
  final bool manualSky;
  final bool isNightSky;
  final bool weatherEnabled;
  final String weatherCityLabel;
  final VoidCallback onSoundToggle;
  final VoidCallback onAmbientToggle;
  final VoidCallback onFootprintsToggle;
  final VoidCallback onSkyToggle;
  final VoidCallback onWeatherToggle;
  final VoidCallback onWeatherCityTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isNight
            ? PokoPalette.night_canvas.withValues(alpha: 0.78)
            : PokoPalette.amber_50.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: isNight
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
                      color: isNight
                          ? PokoPalette.slate_200
                          : PokoPalette.slate_700,
                    ),
                  ),
                ],
              ),
              Flexible(
                child: Text(
                  '声音 · 白噪音 · 爪印 · 天象 · 天气',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    color: isNight
                        ? PokoPalette.indigo_400
                        : PokoPalette.indigo_500,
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
                  isNight: isNight,
                  active: soundEnabled,
                  accent: PokoPalette.indigo_500,
                  icon: soundEnabled
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  label: '声音',
                  onTap: onSoundToggle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('ambient_asmr_toggle_button'),
                  isNight: isNight,
                  active: ambientMode != 'none',
                  accent: ambientMode == 'rain'
                      ? PokoPalette.sky_600
                      : PokoPalette.violet_500,
                  icon: ambientMode == 'rain'
                      ? Icons.water_drop_rounded
                      : (ambientMode == 'purr'
                          ? Icons.pets_rounded
                          : Icons.music_note_rounded),
                  label: '白噪音',
                  onTap: onAmbientToggle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('footprint_toggle_button'),
                  isNight: isNight,
                  active: footprintsEnabled,
                  accent: PokoPalette.rose_500,
                  icon: footprintsEnabled
                      ? Icons.pets_rounded
                      : Icons.cleaning_services_rounded,
                  label: '爪印',
                  onTap: onFootprintsToggle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('sky_rhythm_toggle_button'),
                  isNight: isNight,
                  active: manualSky,
                  accent: PokoPalette.amber_500,
                  icon: isNightSky
                      ? Icons.nights_stay_rounded
                      : Icons.wb_sunny_rounded,
                  label: '天象',
                  onTap: onSkyToggle,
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
                  isNight: isNight,
                  active: weatherEnabled,
                  accent: PokoPalette.sky_600,
                  icon: weatherEnabled
                      ? Icons.cloud_rounded
                      : Icons.cloud_off_rounded,
                  label: '真实天气',
                  onTap: onWeatherToggle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _EnvChip(
                  key: const ValueKey('weather_city_button'),
                  isNight: isNight,
                  active: weatherEnabled,
                  accent: PokoPalette.amber_500,
                  icon: Icons.location_on_rounded,
                  label: weatherCityLabel,
                  onTap: onWeatherCityTap,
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
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: isNight ? 0.26 : 0.14)
              : (isNight
                  ? t.surfaceAlt
                  : Colors.white.withValues(alpha: 0.92)),
          borderRadius: BorderRadius.circular(PokoRadius.sm),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.58)
                : (isNight
                    ? t.border
                    : PokoPalette.amber_200.withValues(alpha: 0.65)),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: (isNight
                      ? Colors.black
                      : (active ? accent : PokoPalette.amber_900))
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
