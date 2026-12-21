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

  const WeatherCitySheet({
    super.key,
    this.current,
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
    final isNight = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: isNight ? PokoPalette.night_canvas : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(PokoRadius.xl)),
        border: Border.all(
          color: isNight ? PokoPalette.indigo_700 : PokoPalette.slate_200,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '窗外天气 · 选择城市',
                style: TextStyle(
                  fontSize: PokoFont.title,
                  fontWeight: FontWeight.bold,
                  color: isNight ? Colors.white : PokoPalette.slate_800,
                ),
              ),
              const Spacer(),
              BouncyTouchFeedback(
                scaleDown: 0.9,
                onTap: () => Navigator.of(context).pop(),
                child: Icon(
                  Icons.close_rounded,
                  size: PokoFont.title,
                  color: isNight ? PokoPalette.indigo_300 : PokoPalette.slate_500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '选定后，波可房间的窗外会跟着实况天气变（Open-Meteo 公开数据，无需密钥）',
            style: TextStyle(
              fontSize: PokoFont.tiny,
              color: isNight ? PokoPalette.indigo_300 : PokoPalette.slate_500,
            ),
          ),
          const SizedBox(height: 12),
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
                    color: isNight ? Colors.white : PokoPalette.slate_800,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '输入城市名，比如 杭州',
                    hintStyle: TextStyle(
                      fontSize: PokoFont.body,
                      color: isNight ? PokoPalette.indigo_400 : PokoPalette.slate_400,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: PokoFont.bodyLg,
                      color: isNight ? PokoPalette.indigo_300 : PokoPalette.slate_400,
                    ),
                    filled: true,
                    fillColor: isNight ? PokoPalette.night_surface : PokoPalette.slate_50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              BouncyTouchFeedback(
                scaleDown: 0.94,
                onTap: _loading ? null : _search,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: PokoPalette.sky_500,
                    borderRadius: BorderRadius.circular(PokoRadius.md),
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
          const SizedBox(height: 8),
          SingleChildScrollView(
            child: Column(
              children: [
                for (final city in _results) _buildCityRow(city, isNight),
              ],
            ),
          ),
        ],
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
