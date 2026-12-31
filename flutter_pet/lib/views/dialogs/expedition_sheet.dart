import 'package:flutter/material.dart';

import '../../models/immersion_model.dart';
import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 波可外出探险弹层（出发探险 / 明信片手账 / 12 件纪念品陈列架）。
class ExpeditionSheet extends StatefulWidget {
  final ImmersionModel immersion;
  final bool isNight;
  final void Function(ExpeditionPostcard postcard) onPostcardClaimed;
  final void Function(ExpeditionRoute route) onExpeditionStarted;

  const ExpeditionSheet({
    super.key,
    required this.immersion,
    required this.isNight,
    required this.onPostcardClaimed,
    required this.onExpeditionStarted,
  });

  @override
  State<ExpeditionSheet> createState() => _ExpeditionSheetState();
}

class _ExpeditionSheetState extends State<ExpeditionSheet> {
  int _tab = 0; // 0: 出发, 1: 明信片, 2: 纪念品
  String _selectedRouteId = ImmersionModel.routes.first.id;
  String _selectedSnackId = ImmersionModel.snacks.first.id;
  String _selectedCharmId = ImmersionModel.charms.first.id;

  @override
  void initState() {
    super.initState();
    if (widget.immersion.unreadPostcards > 0 && !widget.immersion.isExpeditionActive) {
      _tab = 1;
      widget.immersion.markPostcardsRead();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    final maxHeight = MediaQuery.of(context).size.height * 0.80;
    return PokoSheetShell(
      isNight: widget.isNight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: AnimatedBuilder(
          animation: widget.immersion,
          builder: (context, _) {
            final im = widget.immersion;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PokoSpacing.lg,
                    0,
                    PokoSpacing.lg,
                    PokoSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const Text('🧭', style: TextStyle(fontSize: PokoFont.displayMd)),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '波可外出探险',
                              style: TextStyle(
                                fontSize: PokoFont.title,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              '打包小行囊，带回明信片与限定纪念品',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                color: t.textSecondary,
                              ),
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
                          ),
                          child: Icon(Icons.close_rounded, size: 17, color: t.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                // 分段切换
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: PokoSpacing.lg),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: widget.isNight ? t.surfaceAlt : PokoPalette.amber_50,
                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                      border: Border.all(
                        color: widget.isNight
                            ? t.border
                            : PokoPalette.amber_200.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _tabPill(0, '🗺️ 出发', t)),
                        Expanded(
                          child: _tabPill(1, '📬 明信片(${im.postcards.length})', t),
                        ),
                        Expanded(
                          child: _tabPill(
                            2,
                            '🏺 纪念(${im.collectedSouvenirs.length}/12)',
                            t,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: PokoSpacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      PokoSpacing.lg,
                      0,
                      PokoSpacing.lg,
                      PokoSpacing.xl,
                    ),
                    child: _tab == 0
                        ? _buildDispatchTab(im, t)
                        : _tab == 1
                            ? _buildPostcardsTab(im, t)
                            : _buildSouvenirsTab(im, t),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tabPill(int index, String label, PokoTokens t) {
    final active = _tab == index;
    return BouncyTouchFeedback(
      scaleDown: 0.96,
      onTap: () {
        HapticService.selection();
        setState(() => _tab = index);
        if (index == 1) {
          widget.immersion.markPostcardsRead();
        }
      },
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? (widget.isNight ? PokoPalette.amber_500 : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          boxShadow: active
              ? PokoShadow.soft(
                  widget.isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
                )
              : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: PokoFont.tiny,
            fontWeight: FontWeight.bold,
            color: active
                ? (widget.isNight ? Colors.white : PokoPalette.amber_900)
                : t.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildDispatchTab(ImmersionModel im, PokoTokens t) {
    final active = im.activeExpedition;
    if (active != null) {
      final route = ImmersionModel.routeById(active.routeId);
      final snack = ImmersionModel.snackById(active.snackId);
      final charm = ImmersionModel.charmById(active.charmId);
      final arrived = im.isExpeditionArrived;

      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(PokoSpacing.lg),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: widget.isNight
                    ? [
                        PokoPalette.indigo_shadow.withValues(alpha: 0.6),
                        PokoPalette.violet_800.withValues(alpha: 0.5),
                      ]
                    : [PokoPalette.amber_50, PokoPalette.orange_100],
              ),
              borderRadius: BorderRadius.circular(PokoRadius.lg),
              border: Border.all(
                color: arrived ? PokoPalette.pink_400 : PokoPalette.amber_300,
              ),
            ),
            child: Column(
              children: [
                Text(
                  arrived ? '📬' : route.emoji,
                  style: const TextStyle(fontSize: 44),
                ),
                const SizedBox(height: PokoSpacing.xs),
                Text(
                  arrived
                      ? '波可带着明信片回来啦！'
                      : '正在前往「${route.name}」',
                  style: TextStyle(
                    fontSize: PokoFont.titleSm,
                    fontWeight: FontWeight.bold,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: PokoSpacing.xs),
                Text(
                  arrived
                      ? '点击下方拆开信封，看看带回了什么小宝贝~'
                      : '预计归来倒计时：${im.expeditionRemainingText}',
                  style: TextStyle(
                    fontSize: PokoFont.caption,
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: PokoSpacing.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: arrived ? 1.0 : im.expeditionProgress,
                    minHeight: 7,
                    backgroundColor: widget.isNight
                        ? PokoPalette.night_border
                        : Colors.white,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      arrived ? PokoPalette.pink_500 : PokoPalette.amber_500,
                    ),
                  ),
                ),
                const SizedBox(height: PokoSpacing.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _tagChip('${snack.emoji} ${snack.name}', t),
                    _tagChip('${charm.emoji} ${charm.name}', t),
                  ],
                ),
                const SizedBox(height: PokoSpacing.lg),
                if (arrived)
                  BouncyTouchFeedback(
                    key: const ValueKey('claim_expedition_btn'),
                    scaleDown: 0.95,
                    onTap: () {
                      final card = im.claimArrivedExpedition(markRead: true);
                      if (card == null) return;
                      HapticService.medium();
                      SoundService.playShutter();
                      widget.onPostcardClaimed(card);
                      setState(() => _tab = 1);
                    },
                    child: Container(
                      width: double.infinity,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [PokoPalette.pink_400, PokoPalette.pink_600],
                        ),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                      ),
                      child: const Text(
                        '📬 拆开波可寄回的明信片！',
                        style: TextStyle(
                          fontSize: PokoFont.body,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                else
                  BouncyTouchFeedback(
                    scaleDown: 0.95,
                    onTap: () {
                      final card = im.claimArrivedExpedition(
                        earlyRecall: true,
                        markRead: true,
                      );
                      if (card == null) return;
                      HapticService.light();
                      SoundService.playCanChime();
                      widget.onPostcardClaimed(card);
                      setState(() => _tab = 1);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        '🔔 摇铃提前召回（少量奖励）',
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          fontWeight: FontWeight.w600,
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '1. 选择目的地',
          style: TextStyle(
            fontSize: PokoFont.small,
            fontWeight: FontWeight.bold,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: PokoSpacing.sm),
        for (final route in ImmersionModel.routes) ...[
          _routeCard(route, t),
          const SizedBox(height: PokoSpacing.sm),
        ],
        const SizedBox(height: PokoSpacing.xs),
        Text(
          '2. 行囊零食',
          style: TextStyle(
            fontSize: PokoFont.small,
            fontWeight: FontWeight.bold,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: PokoSpacing.xs),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in ImmersionModel.snacks)
              _itemChip(
                item: item,
                selected: _selectedSnackId == item.id,
                onTap: () => setState(() => _selectedSnackId = item.id),
                t: t,
              ),
          ],
        ),
        const SizedBox(height: PokoSpacing.md),
        Text(
          '3. 幸运护身符',
          style: TextStyle(
            fontSize: PokoFont.small,
            fontWeight: FontWeight.bold,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: PokoSpacing.xs),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in ImmersionModel.charms)
              _itemChip(
                item: item,
                selected: _selectedCharmId == item.id,
                onTap: () => setState(() => _selectedCharmId = item.id),
                t: t,
              ),
          ],
        ),
        const SizedBox(height: PokoSpacing.lg),
        BouncyTouchFeedback(
          key: const ValueKey('start_expedition_btn'),
          scaleDown: 0.96,
          onTap: () {
            final ok = im.startExpedition(
              routeId: _selectedRouteId,
              snackId: _selectedSnackId,
              charmId: _selectedCharmId,
            );
            if (!ok) return;
            HapticService.medium();
            SoundService.playMeow(tone: MeowTone.short);
            widget.onExpeditionStarted(ImmersionModel.routeById(_selectedRouteId));
          },
          child: Container(
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [PokoPalette.amber_400, PokoPalette.orange_500],
              ),
              borderRadius: BorderRadius.circular(PokoRadius.pill),
              boxShadow: PokoShadow.soft(PokoPalette.amber_600),
            ),
            child: const Text(
              '🎒 打包出发！',
              style: TextStyle(
                fontSize: PokoFont.bodyLg,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _routeCard(ExpeditionRoute route, PokoTokens t) {
    final selected = _selectedRouteId == route.id;
    return BouncyTouchFeedback(
      scaleDown: 0.97,
      onTap: () {
        HapticService.selection();
        setState(() => _selectedRouteId = route.id);
      },
      child: Container(
        padding: const EdgeInsets.all(PokoSpacing.md),
        decoration: BoxDecoration(
          color: selected
              ? (widget.isNight
                  ? PokoPalette.amber_500.withValues(alpha: 0.22)
                  : PokoPalette.amber_50)
              : (widget.isNight ? t.surfaceAlt : Colors.white),
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: selected
                ? PokoPalette.amber_500
                : (widget.isNight ? t.border : PokoPalette.amber_200.withValues(alpha: 0.7)),
            width: selected ? 1.4 : 0.9,
          ),
        ),
        child: Row(
          children: [
            Text(route.emoji, style: const TextStyle(fontSize: PokoFont.displayLg)),
            const SizedBox(width: PokoSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          route.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PokoFont.body,
                            fontWeight: FontWeight.bold,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: PokoPalette.amber_500.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                        ),
                        child: Text(
                          route.accentTag,
                          style: TextStyle(
                            fontSize: PokoFont.nano,
                            fontWeight: FontWeight.bold,
                            color: widget.isNight
                                ? PokoPalette.amber_200
                                : PokoPalette.amber_700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    route.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: PokoFont.tiny,
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '🪙${route.rewardCoinsMin}+',
              style: TextStyle(
                fontSize: PokoFont.tiny,
                fontWeight: FontWeight.bold,
                color: widget.isNight ? PokoPalette.amber_200 : PokoPalette.amber_700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemChip({
    required ExpeditionItem item,
    required bool selected,
    required VoidCallback onTap,
    required PokoTokens t,
  }) =>
      BouncyTouchFeedback(
        scaleDown: 0.94,
        onTap: () {
          HapticService.selection();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? (widget.isNight
                    ? PokoPalette.pink_500.withValues(alpha: 0.25)
                    : PokoPalette.rose_50)
                : (widget.isNight ? t.surfaceAlt : Colors.white),
            borderRadius: BorderRadius.circular(PokoRadius.md),
            border: Border.all(
              color: selected ? PokoPalette.pink_400 : t.border,
              width: selected ? 1.2 : 0.9,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${item.emoji} ${item.name}',
                style: TextStyle(
                  fontSize: PokoFont.tiny,
                  fontWeight: FontWeight.bold,
                  color: t.textPrimary,
                ),
              ),
              Text(
                item.bonusHint,
                style: TextStyle(
                  fontSize: PokoFont.nano,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _tagChip(String text, PokoTokens t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: (widget.isNight ? t.surfaceAlt : Colors.white).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          border: Border.all(color: t.border),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: PokoFont.tiny,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          ),
        ),
      );

  Widget _buildPostcardsTab(ImmersionModel im, PokoTokens t) {
    if (im.postcards.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: PokoSpacing.xxxl),
        child: Column(
          children: [
            const Text('📮', style: TextStyle(fontSize: 44)),
            const SizedBox(height: PokoSpacing.sm),
            Text(
              '还没有收到明信片呢，先送波可去逛逛吧~',
              style: TextStyle(fontSize: PokoFont.body, color: t.textSecondary),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final card in im.postcards) ...[
          _postcardWidget(card, t),
          const SizedBox(height: PokoSpacing.md),
        ],
      ],
    );
  }

  Widget _postcardWidget(ExpeditionPostcard card, PokoTokens t) {
    final souvenir = ImmersionModel.souvenirById(card.souvenirId);
    return Container(
      decoration: BoxDecoration(
        color: widget.isNight ? t.surfaceAlt : Colors.white,
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        border: Border.all(
          color: widget.isNight ? t.border : PokoPalette.amber_200,
        ),
        boxShadow: PokoShadow.soft(
          widget.isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 82,
            width: double.infinity,
            child: CustomPaint(
              painter: _ExpeditionPostcardPainter(routeId: card.routeId),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(PokoSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        card.title,
                        style: TextStyle(
                          fontSize: PokoFont.body,
                          fontWeight: FontWeight.bold,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      card.dateText,
                      style: TextStyle(
                        fontSize: PokoFont.nano,
                        color: t.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  card.story,
                  style: TextStyle(
                    fontSize: PokoFont.caption,
                    color: t.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _tagChip('${souvenir.emoji} ${souvenir.name}', t),
                    _tagChip('🪙 +${card.coinsEarned}', t),
                    _tagChip('💖 +${card.intimacyEarned}', t),
                    if (card.isNewSouvenir)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PokoPalette.pink_500,
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                        ),
                        child: const Text(
                          '新收藏!',
                          style: TextStyle(
                            fontSize: PokoFont.nano,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSouvenirsTab(ImmersionModel im, PokoTokens t) {
    final collected = im.collectedSouvenirs;
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.92,
      children: [
        for (final s in ImmersionModel.souvenirs)
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: collected.contains(s.id)
                  ? (widget.isNight
                      ? PokoPalette.amber_500.withValues(alpha: 0.16)
                      : PokoPalette.amber_50)
                  : (widget.isNight ? t.surfaceAlt : PokoPalette.slate_50),
              borderRadius: BorderRadius.circular(PokoRadius.md),
              border: Border.all(
                color: collected.contains(s.id)
                    ? PokoPalette.amber_300
                    : t.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  collected.contains(s.id) ? s.emoji : '❔',
                  style: const TextStyle(fontSize: PokoFont.displayLg),
                ),
                const SizedBox(height: 4),
                Text(
                  collected.contains(s.id) ? s.name : '未收集',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    fontWeight: FontWeight.bold,
                    color: collected.contains(s.id)
                        ? t.textPrimary
                        : t.textMuted,
                  ),
                ),
                Text(
                  ImmersionModel.routeById(s.routeId).name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: PokoFont.nano,
                    color: t.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 手绘感明信片顶部风景插画。
class _ExpeditionPostcardPainter extends CustomPainter {
  final String routeId;

  const _ExpeditionPostcardPainter({required this.routeId});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = switch (routeId) {
      'sunlit_bakery' => [PokoPalette.amber_100, PokoPalette.orange_200],
      'sakura_alley' => [PokoPalette.pink_100, PokoPalette.rose_200],
      'starry_pier' => [PokoPalette.sky_200, PokoPalette.indigo_600],
      _ => [PokoPalette.indigo_shadow, PokoPalette.violet_600],
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );
    // 太阳 / 月亮
    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.36),
      18,
      Paint()
        ..color = (routeId == 'starry_pier' || routeId == 'cloud_observatory'
                ? PokoPalette.yellow_200
                : Colors.white)
            .withValues(alpha: 0.78),
    );
    // 远山剪影
    final hill = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.42,
        size.width * 0.56,
        size.height * 0.72,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.52,
        size.width,
        size.height * 0.70,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      hill,
      Paint()
        ..color = (routeId == 'cloud_observatory'
                ? PokoPalette.night_deep
                : PokoPalette.amber_700)
            .withValues(alpha: 0.22),
    );
    // 主题邮戳 emoji
    final glyph = ImmersionModel.routeById(routeId).emoji;
    final tp = TextPainter(
      text: TextSpan(text: glyph, style: const TextStyle(fontSize: 34)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(18, (size.height - tp.height) / 2));
  }

  @override
  bool shouldRepaint(covariant _ExpeditionPostcardPainter oldDelegate) =>
      oldDelegate.routeId != routeId;
}
