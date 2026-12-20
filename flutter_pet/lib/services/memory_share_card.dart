import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/pet_model.dart';
import '../theme/poko_theme.dart';

/// 把一张纪念卡渲染成可以直接发出去的分享图（PNG 字节）。
///
/// 走离屏画布直接画，而不是给某个 widget 截图：截图要求目标 widget
/// 必须在树里并且已经绘制过，弹窗里塞一张「隐藏的分享卡」既挤布局，
/// 又容易因为没绘制完截出半张白图。画笔自己画就没有这些坑。
///
/// 坐标按 360×480 的逻辑像素绘制，再整体放大 [scale] 倍（默认 3 倍 → 1080×1440），
/// 这样字号与圆角都能直接用 PokoFont / PokoRadius 令牌。
Future<Uint8List> renderMemoryShareCard({
  required MemoryEntry entry,
  required PetModel model,
  double scale = 3.0,
}) async {
  const logicalWidth = 360.0;
  const logicalHeight = 480.0;
  final width = logicalWidth * scale;
  final height = logicalHeight * scale;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height))
    ..scale(scale, scale);
  MemoryShareCardPainter(entry: entry, model: model)
      .paint(canvas, const Size(logicalWidth, logicalHeight));

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  if (data == null) {
    throw StateError('纪念照渲染失败');
  }
  return data.buffer.asUint8List();
}

/// 分享用纪念照画笔。
class MemoryShareCardPainter {
  const MemoryShareCardPainter({required this.entry, required this.model});

  final MemoryEntry entry;
  final PetModel model;

  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 背景：品牌渐变 + 两团柔光
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          colors: PokoPalette.brandGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawCircle(
      Offset(w * 0.86, h * 0.10),
      w * 0.34,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      Offset(w * 0.08, h * 0.92),
      w * 0.30,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );

    // 拍立得白卡（先画一层投影，再画卡面）
    final cardRect = Rect.fromLTWH(w * 0.09, h * 0.10, w * 0.82, h * 0.74);
    final card = RRect.fromRectAndRadius(cardRect, const Radius.circular(PokoRadius.xl));
    canvas.drawRRect(
      card.shift(const Offset(0, 5)),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawRRect(card, Paint()..color = Colors.white);

    // 相片窗
    final photo = Rect.fromLTWH(w * 0.13, h * 0.14, w * 0.74, h * 0.34);
    canvas.drawRRect(
      RRect.fromRectAndRadius(photo, const Radius.circular(PokoRadius.lg)),
      Paint()..color = PokoPalette.rose_50,
    );
    _centeredText(canvas, entry.emoji, photo, fontSize: 48, color: PokoPalette.gray_800);

    // 角标
    final badge = _measure(
      entry.badge,
      fontSize: PokoFont.small,
      maxWidth: w * 0.5,
      color: PokoPalette.rose_600,
    );
    final badgeRect = Rect.fromLTWH(
      photo.right - badge.width - 16,
      photo.top + 8,
      badge.width + 16,
      badge.height + 6,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(PokoRadius.pill)),
      Paint()..color = PokoPalette.rose_500.withValues(alpha: 0.16),
    );
    badge.paint(canvas, Offset(badgeRect.left + 8, badgeRect.top + 3));
    badge.dispose();

    // 标题 / 日期 / 寄语
    final textLeft = w * 0.15;
    final textWidth = w * 0.70;
    var y = photo.bottom + 14;

    final title = _measure(
      entry.title,
      fontSize: PokoFont.displayLg,
      maxWidth: textWidth,
      color: PokoPalette.gray_800,
    );
    title.paint(canvas, Offset(textLeft, y));
    y += title.height + 6;
    title.dispose();

    final date = _measure(
      '${entry.dateText} · 陪伴第 ${_dayOfEntry(entry)} 天',
      fontSize: PokoFont.bodyLg,
      maxWidth: textWidth,
      weight: FontWeight.w500,
      color: const Color(0xFF6B7280),
    );
    date.paint(canvas, Offset(textLeft, y));
    y += date.height + 8;
    date.dispose();

    final note = _measure(
      entry.note,
      fontSize: PokoFont.bodyMd,
      maxWidth: textWidth,
      weight: FontWeight.w400,
      color: const Color(0xFF4B5563),
      maxLines: 4,
    );
    note.paint(canvas, Offset(textLeft, y));
    note.dispose();

    // 底部落款
    final footer = _measure(
      '波可 · 已陪伴 ${model.totalDays} 天 · Lv.${model.level} · ${model.currentSkin.name}',
      fontSize: PokoFont.bodyMd,
      maxWidth: w * 0.9,
      weight: FontWeight.w600,
      color: Colors.white,
    );
    footer.paint(canvas, Offset((w - footer.width) / 2, h * 0.86));

    final brand = _measure(
      '波可的时光纪念相册',
      fontSize: PokoFont.small,
      maxWidth: w * 0.9,
      weight: FontWeight.w500,
      color: Colors.white.withValues(alpha: 0.85),
    );
    brand.paint(canvas, Offset((w - brand.width) / 2, h * 0.86 + footer.height + 4));
    brand.dispose();
    footer.dispose();
  }

  int _dayOfEntry(MemoryEntry e) {
    final birth = model.birthTime;
    if (birth <= 0) return 1;
    final diff = e.timestamp - birth;
    if (diff < 0) return 1;
    return (diff ~/ 86400000) + 1;
  }

  TextPainter _measure(
    String text, {
    required double fontSize,
    required double maxWidth,
    FontWeight weight = FontWeight.bold,
    Color color = PokoPalette.gray_800,
    int maxLines = 1,
  }) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
          height: 1.4,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
  }

  void _centeredText(
    Canvas canvas,
    String text,
    Rect box, {
    required double fontSize,
    required Color color,
  }) {
    final tp = _measure(text, fontSize: fontSize, maxWidth: box.width, color: color);
    tp.paint(canvas, Offset(box.center.dx - tp.width / 2, box.center.dy - tp.height / 2));
    tp.dispose();
  }
}
