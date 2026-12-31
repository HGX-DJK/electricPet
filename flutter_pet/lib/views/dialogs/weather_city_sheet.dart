import 'package:flutter/material.dart';

import '../../models/weather_model.dart';
import '../../services/weather_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 选择城市：输入城市名 → Open-Meteo 地理编码 → 选一个。
///
/// 刻意不接定位权限：用户自己挑城市，隐私更干净，
/// 也不会因为"没授予定位"就用不了。
class WeatherCitySheet extends StatefulWidget {
  final WeatherCity? current;
  final bool isNight;

  const WeatherCitySheet({
    super.key,
    this.current,
    this.isNight = false,
  });

  @override
  State<WeatherCitySheet> createState() => _WeatherCitySheetState();
}

class _WeatherCitySheetState extends State<WeatherCitySheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<WeatherCity> _results = const <WeatherCity>[];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final keyword = _controller.text.trim();
    if (keyword.isEmpty || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final hits = await WeatherService.searchCities(keyword);
      if (!mounted) return;
      setState(() {
        _results = hits;
        _loading = false;
        _error = hits.isEmpty ? '没找到这个城市，换个名字试试～' : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '连不上天气服务（可能没网），稍后再试试～';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.isNight;
    final t = context.poko(isNight);
    return PokoSheetShell(
      isNight: isNight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          PokoSpacing.lg,
          0,
          PokoSpacing.lg,
          PokoSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isNight
                        ? PokoPalette.sky_500.withValues(alpha: 0.22)
                        : PokoPalette.sky_100,
                  ),
                  child: const Text('🌤️', style: TextStyle(fontSize: PokoFont.headline)),
                ),
                const SizedBox(width: PokoSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '窗外天气 · 选择城市',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: PokoFont.title,
                          fontWeight: FontWeight.bold,
                          color: t.textPrimary,
                        ),
                      ),
                      Text(
                        '窗外将同步该城市的实时天象与温度',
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
                const SizedBox(width: PokoSpacing.xs),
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
            const SizedBox(height: PokoSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    style: TextStyle(
                      fontSize: PokoFont.body,
                      color: t.textPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '输入城市名，比如 杭州',
                      hintStyle: TextStyle(
                        fontSize: PokoFont.body,
                        color: t.textMuted,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: PokoFont.bodyLg,
                        color: t.textMuted,
                      ),
                      filled: true,
                      fillColor: isNight ? t.surfaceAlt : Colors.white.withValues(alpha: 0.92),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(PokoRadius.md),
                        borderSide: BorderSide(color: t.border, width: 0.9),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(PokoRadius.md),
                        borderSide: BorderSide(color: t.border, width: 0.9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BouncyTouchFeedback(
                  scaleDown: 0.94,
                  onTap: _loading ? null : _search,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [PokoPalette.sky_400, PokoPalette.sky_600],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      boxShadow: PokoShadow.soft(PokoPalette.sky_500),
                    ),
                    child: Text(
                      _loading ? '搜索中' : '搜索',
                      style: const TextStyle(
                        fontSize: PokoFont.body,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: PokoFont.tiny,
                  color: isNight ? PokoPalette.rose_300 : PokoPalette.rose_600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final city in _results) _buildCityRow(city, isNight),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCityRow(WeatherCity city, bool isNight) {
    final selected = widget.current != null &&
        widget.current!.name == city.name &&
        widget.current!.latitude == city.latitude;
    final rowKey = 'weather_city_${city.name}_${city.latitude}';
    return BouncyTouchFeedback(
      key: ValueKey(rowKey),
      scaleDown: 0.97,
      onTap: () => Navigator.of(context).pop(city),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? PokoPalette.sky_500.withValues(alpha: 0.14)
              : (isNight ? PokoPalette.night_surface : PokoPalette.slate_50),
          borderRadius: BorderRadius.circular(PokoRadius.md),
          border: Border.all(
            color: selected
                ? PokoPalette.sky_500
                : (isNight ? PokoPalette.night_border : PokoPalette.slate_200),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_on_rounded,
              size: PokoFont.bodyLg,
              color: selected
                  ? PokoPalette.sky_600
                  : (isNight ? PokoPalette.indigo_300 : PokoPalette.slate_400),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: PokoFont.body,
                      fontWeight: FontWeight.w600,
                      color: isNight ? Colors.white : PokoPalette.slate_800,
                    ),
                  ),
                  if (city.country.isNotEmpty)
                    Text(
                      city.country,
                      style: TextStyle(
                        fontSize: PokoFont.micro,
                        color: isNight ? PokoPalette.indigo_300 : PokoPalette.slate_500,
                      ),
                    ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle_rounded,
                size: PokoFont.bodyLg,
                color: PokoPalette.sky_600,
              ),
          ],
        ),
      ),
    );
  }
}
