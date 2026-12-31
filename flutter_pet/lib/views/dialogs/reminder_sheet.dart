import 'package:flutter/material.dart';

import '../../services/reminder_service.dart';
import '../../widgets/bouncy_touch_feedback.dart';
import '../../theme/poko_theme.dart';

/// 每日照顾提醒设置。
///
/// 默认全关：没问过用户就弹通知是最讨人嫌的行为，所以打开某一条时才申请权限。
class ReminderSheet extends StatefulWidget {
  const ReminderSheet({super.key, required this.isNight});

  final bool isNight;

  @override
  State<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<ReminderSheet> {
  List<ReminderItem> _items = <ReminderItem>[];
  bool _loading = true;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ReminderService.instance.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _toggle(ReminderItem item, bool value) async {
    if (value) {
      final granted = await ReminderService.instance.requestPermission();
      if (!granted) {
        if (!mounted) return;
        setState(() => _hint = '没有拿到通知权限，提醒发不出来。可以在系统设置里打开。');
        return;
      }
      item.enabled = true;
      await ReminderService.instance.scheduleDaily(item);
    } else {
      item.enabled = false;
      await ReminderService.instance.cancel(item.id);
    }
    await ReminderService.instance.save(_items);
    if (!mounted) return;
    setState(() => _hint = null);
  }

  Future<void> _pickTime(ReminderItem item) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: item.hour, minute: item.minute),
    );
    if (picked == null) return;
    item.hour = picked.hour;
    item.minute = picked.minute;
    if (item.enabled) {
      await ReminderService.instance.scheduleDaily(item);
    }
    await ReminderService.instance.save(_items);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return PokoSheetShell(
      isNight: widget.isNight,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          PokoSpacing.xl,
          PokoSpacing.sm,
          PokoSpacing.xl,
          PokoSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('🔔', style: TextStyle(fontSize: PokoFont.displayMd)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '照顾提醒',
                        style: TextStyle(
                          fontSize: PokoFont.title,
                          fontWeight: FontWeight.bold,
                          color: t.textPrimary,
                        ),
                      ),
                      Text(
                        '每天固定时刻提醒一次，点时间可以改',
                        style: TextStyle(fontSize: PokoFont.caption, color: t.textMuted),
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
                      border: Border.all(color: t.border, width: 0.9),
                    ),
                    child: Icon(Icons.close_rounded, size: 17, color: t.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: PokoSpacing.lg),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: PokoSpacing.sm),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: widget.isNight
                          ? t.surfaceAlt.withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      border: Border.all(
                        color: item.enabled
                            ? PokoPalette.amber_400.withValues(alpha: 0.55)
                            : t.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.enabled
                                ? (widget.isNight
                                    ? PokoPalette.amber_500.withValues(alpha: 0.22)
                                    : PokoPalette.amber_100)
                                : t.surfaceAlt,
                          ),
                          child: Text(item.emoji, style: const TextStyle(fontSize: PokoFont.subtitle)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: PokoFont.bodyMd,
                                  fontWeight: FontWeight.bold,
                                  color: t.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              BouncyTouchFeedback(
                                scaleDown: 0.94,
                                onTap: () => _pickTime(item),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: widget.isNight
                                        ? PokoPalette.amber_500.withValues(alpha: 0.16)
                                        : PokoPalette.amber_50,
                                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 12,
                                        color: widget.isNight
                                            ? PokoPalette.amber_300
                                            : PokoPalette.amber_700,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '每天 ${item.timeText}',
                                        style: TextStyle(
                                          fontSize: PokoFont.tiny,
                                          fontWeight: FontWeight.w600,
                                          color: widget.isNight
                                              ? PokoPalette.amber_200
                                              : PokoPalette.amber_800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: item.enabled,
                          activeThumbColor: PokoPalette.amber_500,
                          activeTrackColor: PokoPalette.amber_200,
                          onChanged: (v) => _toggle(item, v),
                        ),
                      ],
                    ),
                  ),
                ),
            if (_hint != null) ...<Widget>[
              const SizedBox(height: PokoSpacing.sm),
              Text(
                _hint!,
                style: const TextStyle(fontSize: PokoFont.tiny, color: PokoPalette.rose_600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
