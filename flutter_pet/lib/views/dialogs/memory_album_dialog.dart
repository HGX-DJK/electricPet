import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../widgets/bouncy_touch_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/pet_model.dart';
import '../../services/memory_share_card.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';

/// 萌宠时光拍立得相册与成长纪念手账
///
/// ⚠️ 这里展示的**不是写死的假卡片**，而是 `PetModel.memories` 里
/// 真实发生过、并已落盘的纪念：
///   - 系统自动记下的里程碑（初遇 / 第一次投喂 / 第一次洗澡 / 升级 / 羁绊进阶 / 换装 / 陪伴满 N 天）
///   - 用户自己拍下的「今日纪念照」
/// 以前这里只有五张编好的卡片和编好的日期，「拍下一张今日纪念照」按钮
/// 只播了个音效、什么也没存 —— 现在每按一次都会真的多一张，并且重启还在。
class MemoryAlbumDialog extends StatefulWidget {
  final PetModel model;
  final bool isNight;

  const MemoryAlbumDialog({
    super.key,
    required this.model,
    this.isNight = false,
  });

  @override
  State<MemoryAlbumDialog> createState() => _MemoryAlbumDialogState();
}

/// 相册卡片的视觉配色（按纪念性质区分）
class _CardStyle {
  final Color badgeBg;
  final Color badgeColor;
  final Color photoBg;

  const _CardStyle(this.badgeBg, this.badgeColor, this.photoBg);
}

_CardStyle _styleOf(MemoryEntry entry) {
  final id = entry.id;
  if (entry.isSnapshot) {
    return _CardStyle(
      PokoPalette.rose_500.withValues(alpha: 0.16),
      PokoPalette.rose_600,
      PokoPalette.rose_500.withValues(alpha: 0.14),
    );
  }
  if (id == 'meet') {
    return const _CardStyle(
      PokoPalette.blue_50,
      PokoPalette.blue_600,
      Color(0x220E7490),
    );
  }
  if (id == 'first_feed') {
    return const _CardStyle(
      PokoPalette.amber_50,
      PokoPalette.amber_700,
      Color(0x22F59E0B),
    );
  }
  if (id == 'first_wash') {
    return const _CardStyle(
      PokoPalette.violet_50,
      PokoPalette.violet_800,
      Color(0x228B5CF6),
    );
  }
  if (id.startsWith('level_')) {
    return const _CardStyle(
      PokoPalette.amber_50,
      PokoPalette.amber_500,
      Color(0x22FBBF24),
    );
  }
  if (id.startsWith('bond_')) {
    return const _CardStyle(
      PokoPalette.rose_50,
      PokoPalette.rose_600,
      Color(0x22F43F5E),
    );
  }
  if (id.startsWith('skin_')) {
    return const _CardStyle(
      PokoPalette.blue_50,
      PokoPalette.blue_600,
      Color(0x220EA5E9),
    );
  }
  // 陪伴里程碑
  return const _CardStyle(
    PokoPalette.violet_50,
    PokoPalette.violet_800,
    Color(0x22A78BFA),
  );
}

class _MemoryAlbumDialogState extends State<MemoryAlbumDialog> {
  int _selectedCardIndex = 0;
  bool _isFlashing = false;
  String? _lastSnapMessage;
  bool _isExporting = false;
  String? _exportMessage;

  /// 纪念发生的那天是"陪伴第几天"
  int _dayOf(MemoryEntry entry) {
    final birth = widget.model.birthTime;
    if (birth <= 0) return 1;
    final diff = entry.timestamp - birth;
    if (diff < 0) return 1;
    return (diff ~/ 86400000) + 1;
  }

  /// 点击“即时快门咔嚓”拍照留念 —— 真的会进相册
  void _takeSnapshot() {
    SoundService.playShutter();
    if (widget.model.enableHaptics) {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      _isFlashing = true;
    });

    final entry = widget.model.takeSnapshot();
    setState(() {
      _selectedCardIndex = 0;
      _lastSnapMessage =
          '咔嚓！已把这一刻的波可收入纪念相册（${entry.dateText}）~ 📸💕';
    });

    Timer(PokoDuration.settle, () {
      if (mounted) {
        setState(() => _isFlashing = false);
      }
    });
  }

  /// 把当前选中的纪念卡渲染成一张分享图。
  Future<Uint8List> _renderShareCard(MemoryEntry entry) =>
      renderMemoryShareCard(entry: entry, model: widget.model);

  /// 导出当前选中的纪念照并拉起系统分享面板。
  Future<void> _exportAndShare() async {
    if (_isExporting) return;
    final memories = widget.model.memories;
    if (memories.isEmpty) return;
    final entry = memories[_selectedCardIndex.clamp(0, memories.length - 1)];

    setState(() {
      _isExporting = true;
      _exportMessage = null;
    });

    try {
      final bytes = await _renderShareCard(entry);
      final dir = await getTemporaryDirectory();
      final safeId = entry.id.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
      final file = File('${dir.path}/poko_memory_$safeId.png');
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          text: '波可的时光纪念：${entry.title}（${entry.dateText}）',
        ),
      );
      if (!mounted) return;
      setState(() => _exportMessage = '纪念照已生成：${file.path}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _exportMessage = '导出失败：$e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return PokoSheetShell(
      isNight: widget.isNight,
      maxHeightFactor: 0.82,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PokoSpacing.xl,
          0,
          PokoSpacing.xl,
          PokoSpacing.xxl,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: AnimatedBuilder(
            animation: widget.model,
            builder: (context, _) {
              final memories = widget.model.memories;
              final safeIndex = memories.isEmpty
                  ? 0
                  : (_selectedCardIndex.clamp(0, memories.length - 1));
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题与关闭按钮
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // ⚠️ 这一层必须用 Flexible 包住：
                      // 外层 Row 的 mainAxisSize 是 max，它给**非弹性子项**的是无界宽度，
                      // 直接放带 Expanded 的内层 Row 会抛
                      //「RenderFlex children have non-zero flex but incoming width constraints are unbounded」。
                      Flexible(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(PokoSpacing.sm),
                              decoration: BoxDecoration(
                                color: PokoPalette.rose_500.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(PokoRadius.sm),
                              ),
                              child: const Text(
                                '📸',
                                style: TextStyle(fontSize: PokoFont.headline),
                              ),
                            ),
                            const SizedBox(width: PokoSpacing.sm),
                            // ⚠️ 必须用 Expanded 收窄：标题 + 副标题是长中文文案，
                            // 不加约束会把整行撑爆（实测右侧溢出 24px，副标题被硬切半个字）。
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '波可的时光纪念相册',
                                    style: TextStyle(
                                      fontSize: PokoFont.title,
                                      fontWeight: FontWeight.bold,
                                      color: t.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '成长里程碑与随手拍都会真实留在这里 · 已收藏 ${memories.length} 张',
                                    style: TextStyle(
                                      fontSize: PokoFont.caption,
                                      color: t.textSecondary,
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
                      BouncyTouchFeedback(
                        scaleDown: 0.9,
        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(PokoSpacing.xs),
                          decoration: BoxDecoration(
                            color: t.surfaceAlt,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.close, size: 18, color: t.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PokoSpacing.md),

                  // 陪伴羁绊数据横幅
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PokoSpacing.md,
                      vertical: PokoSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: widget.isNight
                            ? [
                                t.surfaceAlt.withValues(alpha: 0.85),
                                PokoPalette.amber_500.withValues(alpha: 0.16),
                              ]
                            : [
                                PokoPalette.amber_50,
                                PokoPalette.amber_500.withValues(alpha: 0.22),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      border: Border.all(
                        color: PokoPalette.amber_500.withValues(alpha: widget.isNight ? 0.35 : 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(
                            '已陪伴', '${widget.model.totalDays} 天', '📅'),
                        Container(
                          width: 1,
                          height: 24,
                          color: PokoPalette.amber_500.withValues(alpha: 0.55),
                        ),
                        _buildStatItem(
                            '当前品种', widget.model.currentSkin.name, '🐾'),
                        Container(
                          width: 1,
                          height: 24,
                          color: PokoPalette.amber_500.withValues(alpha: 0.55),
                        ),
                        _buildStatItem(
                          '亲密羁绊',
                          "${widget.model.intimacyBondInfo['title']} · ${widget.model.intimacy} 点",
                          '💖',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PokoSpacing.md),

                  // 拍立得照片卡片滑动区（真实纪念，最新在前）
                  if (memories.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: PokoSpacing.md,
                        vertical: PokoSpacing.xl,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(PokoRadius.md),
                        border: Border.all(color: t.border),
                      ),
                      child: Column(
                        children: [
                          const Text('📭', style: TextStyle(fontSize: 34)),
                          const SizedBox(height: PokoSpacing.sm),
                          Text(
                            '还没有回忆呢',
                            style: TextStyle(
                              fontSize: PokoFont.body,
                              fontWeight: FontWeight.bold,
                              color: t.textPrimary,
                            ),
                          ),
                          const SizedBox(height: PokoSpacing.xs),
                          Text(
                            '喂一次小鱼干、搓一次澡、换一次造型，\n都会自动变成一张纪念照。',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: PokoFont.caption,
                              color: t.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    SizedBox(
                      height: 220,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: memories.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: PokoSpacing.md),
                        itemBuilder: (context, index) {
                          final card = memories[index];
                          final isSelected = safeIndex == index;
                          return BouncyTouchFeedback(
                            scaleDown: 0.96,
        onTap: () {
                              HapticFeedback.selectionClick();
                              SoundService.playMeow(tone: MeowTone.short);
                              setState(() => _selectedCardIndex = index);
                            },
                            child: _buildPolaroidCard(card, isSelected),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: PokoSpacing.md),

                  // 当前卡片手账详情寄语
                  if (memories.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: PokoSpacing.md,
                        vertical: PokoSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(PokoRadius.md),
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('📝', style: TextStyle(fontSize: PokoFont.titleSm)),
                          const SizedBox(width: PokoSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  memories[safeIndex].note,
                                  style: TextStyle(
                                    fontSize: PokoFont.small,
                                    color: t.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '— ${memories[safeIndex].dateText} · 陪伴第 ${_dayOf(memories[safeIndex])} 天',
                                  style: TextStyle(
                                    fontSize: PokoFont.tiny,
                                    color: t.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (_lastSnapMessage != null) ...[
                    const SizedBox(height: PokoSpacing.sm),
                    Text(
                      _lastSnapMessage!,
                      style: const TextStyle(
                        fontSize: PokoFont.caption,
                        color: PokoPalette.rose_500,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: PokoSpacing.md),

                  // 底部：咔嚓！即时快门拍立得纪念按钮
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _takeSnapshot,
                      icon: const Text('📷', style: TextStyle(fontSize: PokoFont.subtitle)),
                      label: const Text(
                        '咔嚓！拍下一张今日纪念照',
                        style: TextStyle(
                          fontSize: PokoFont.bodyLg,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: PokoSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(PokoRadius.md),
                        ),
                        elevation: 3,
                        shadowColor: t.accent.withValues(alpha: 0.35),
                      ),
                    ),
                  ),

                  // 导出并分享当前选中的那张纪念照
                  if (memories.isNotEmpty) ...<Widget>[
                    const SizedBox(height: PokoSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isExporting ? null : _exportAndShare,
                        icon: Text(
                          _isExporting ? '⏳' : '📤',
                          style: const TextStyle(fontSize: PokoFont.body),
                        ),
                        label: Text(
                          _isExporting ? '正在生成纪念照…' : '导出并分享这张纪念照',
                          style: const TextStyle(
                            fontSize: PokoFont.body,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.accent,
                          side: BorderSide(
                            color: t.accent.withValues(alpha: 0.6),
                            width: 1.4,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: PokoSpacing.sm + 2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(PokoRadius.md),
                          ),
                        ),
                      ),
                    ),
                    if (_exportMessage != null) ...<Widget>[
                      const SizedBox(height: PokoSpacing.sm),
                      Text(
                        _exportMessage!,
                        style: TextStyle(fontSize: PokoFont.tiny, color: t.textMuted),
                      ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String val, String icon) {
    final textColor = widget.isNight ? PokoPalette.amber_200 : PokoPalette.amber_700;
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: PokoFont.bodyMd)),
        const SizedBox(width: PokoSpacing.xs),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: PokoFont.tiny,
                color: textColor,
              ),
            ),
            Text(
              val,
              style: TextStyle(
                fontSize: PokoFont.caption,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 绘制复古纯白纸感拍立得相片（含按当时品种绘出的 Q 版波可头像 + 胶带贴角）
  Widget _buildPolaroidCard(MemoryEntry card, bool isSelected) {
    final t = context.poko(widget.isNight);
    final style = _styleOf(card);
    final skin = PetModel.availableSkins[card.skinId] ??
        PetModel.realisticSkins[card.skinId] ??
        widget.model.currentSkin;
    return AnimatedContainer(
      duration: PokoDuration.normal,
      width: 154,
      padding: const EdgeInsets.fromLTRB(
        PokoSpacing.sm,
        PokoSpacing.sm,
        PokoSpacing.sm,
        PokoSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: isSelected ? t.accent : t.border,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? PokoShadow.card(t.accent)
            : PokoShadow.soft(t.shadow),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 相片显影窗口
          Container(
            width: double.infinity,
            height: 110,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  style.photoBg,
                  PokoPalette.cream.withValues(alpha: widget.isNight ? 0.14 : 0.78),
                ],
              ),
              borderRadius: BorderRadius.circular(PokoRadius.xs),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 迷你 Q 版波可手绘显影肖像
                Positioned(
                  bottom: 6,
                  child: SizedBox(
                    width: 84,
                    height: 82,
                    child: CustomPaint(
                      painter: _PolaroidPokoPortraitPainter(
                        primaryColor: Color(skin.primaryColor),
                        secondaryColor: Color(skin.secondaryColor),
                        eyeColor: Color(skin.eyeColor),
                      ),
                    ),
                  ),
                ),
                // 顶部纸胶带装饰
                Positioned(
                  top: 0,
                  child: Container(
                    width: 34,
                    height: 9,
                    decoration: BoxDecoration(
                      color: PokoPalette.amber_200.withValues(alpha: 0.72),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(2),
                      ),
                    ),
                  ),
                ),
                // 左下角回忆贴纸
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.90),
                      shape: BoxShape.circle,
                      boxShadow: PokoShadow.soft(PokoPalette.amber_900),
                    ),
                    child: Text(
                      card.emoji,
                      style: const TextStyle(fontSize: PokoFont.bodyLg),
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PokoSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: style.badgeBg,
                      borderRadius: BorderRadius.circular(PokoRadius.xs),
                    ),
                    child: Text(
                      card.badge,
                      style: TextStyle(
                        fontSize: PokoFont.tiny,
                        fontWeight: FontWeight.bold,
                        color: style.badgeColor,
                      ),
                    ),
                  ),
                ),
                if (_isFlashing && isSelected)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(PokoRadius.xs),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: PokoSpacing.sm),
          // 拍立得手写签名栏
          Text(
            card.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: PokoFont.small,
              fontWeight: FontWeight.bold,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: PokoSpacing.xxs),
          Text(
            '${card.dateText} · 第 ${_dayOf(card)} 天',
            style: TextStyle(
              fontSize: PokoFont.tiny,
              color: t.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// 拍立得显影框内迷你 Q 版波可手绘头像。
class _PolaroidPokoPortraitPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;
  final Color eyeColor;

  const _PolaroidPokoPortraitPainter({
    required this.primaryColor,
    required this.secondaryColor,
    required this.eyeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 6);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = PokoPalette.amber_900;

    // 背景暖光散景
    canvas.drawCircle(const Offset(18, 18), 7, Paint()..color = Colors.white.withValues(alpha: 0.36));
    canvas.drawCircle(const Offset(68, 22), 5, Paint()..color = Colors.white.withValues(alpha: 0.32));

    // 双耳
    for (final side in const <double>[-1, 1]) {
      final ear = Path()
        ..moveTo(c.dx + side * 12, c.dy - 14)
        ..lineTo(c.dx + side * 24, c.dy - 30)
        ..lineTo(c.dx + side * 27, c.dy - 8)
        ..close();
      canvas.drawPath(ear, Paint()..color = side < 0 ? secondaryColor : primaryColor);
      canvas.drawPath(ear, outline);
      final inner = Path()
        ..moveTo(c.dx + side * 15, c.dy - 14)
        ..lineTo(c.dx + side * 22, c.dy - 24)
        ..lineTo(c.dx + side * 24, c.dy - 11)
        ..close();
      canvas.drawPath(inner, Paint()..color = PokoPalette.pink_200);
    }

    // 圆润猫头
    final headRect = Rect.fromCenter(center: c, width: 54, height: 44);
    canvas.drawOval(headRect, Paint()..color = PokoPalette.cream);
    canvas.save();
    canvas.clipPath(Path()..addOval(headRect));
    canvas.drawCircle(c + const Offset(17, -14), 16, Paint()..color = primaryColor.withValues(alpha: 0.72));
    canvas.drawCircle(c + const Offset(-19, -15), 14, Paint()..color = secondaryColor.withValues(alpha: 0.65));
    canvas.restore();
    canvas.drawOval(headRect, outline);

    // 亮眼与高光
    for (final side in const <double>[-1, 1]) {
      final ec = c + Offset(side * 12, -2);
      canvas.drawCircle(ec, 4.2, Paint()..color = eyeColor);
      canvas.drawCircle(ec, 2.2, Paint()..color = PokoPalette.slate_900);
      canvas.drawCircle(ec + const Offset(-1.2, -1.2), 1.3, Paint()..color = Colors.white);
      canvas.drawOval(
        Rect.fromCenter(center: c + Offset(side * 17, 6), width: 8, height: 4.5),
        Paint()..color = PokoPalette.pink_300.withValues(alpha: 0.6),
      );
    }
    // 小鼻子与笑嘴
    canvas.drawOval(Rect.fromCenter(center: c + const Offset(0, 4), width: 5, height: 3.5), Paint()..color = PokoPalette.pink_400);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 5, c.dy + 8)
        ..quadraticBezierTo(c.dx - 2, c.dy + 12, c.dx, c.dy + 8)
        ..quadraticBezierTo(c.dx + 2, c.dy + 12, c.dx + 5, c.dy + 8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = PokoPalette.amber_900,
    );
  }

  @override
  bool shouldRepaint(covariant _PolaroidPokoPortraitPainter old) =>
      old.primaryColor != primaryColor ||
      old.secondaryColor != secondaryColor ||
      old.eyeColor != eyeColor;
}

