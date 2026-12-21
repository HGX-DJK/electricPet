import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/weather_model.dart';

/// 天气接口调用失败。
class WeatherException implements Exception {
  final String message;
  const WeatherException(this.message);

  @override
  String toString() => message;
}

/// 真实天气服务（Open-Meteo 公开接口，无需密钥）。
///
/// * 城市地理编码：`geocoding-api.open-meteo.com/v1/search`
/// * 实时天气：`api.open-meteo.com/v1/forecast`
///
/// 设计上刻意不引入定位权限：用户自己挑城市，隐私更干净，也不会因为
/// "没授予定位权限"就用不了。
class WeatherService {
  static const String prefEnabled = 'poko_weather_enabled';
  static const String prefCity = 'poko_weather_city';
  static const String prefCache = 'poko_weather_cache';

  /// 缓存有效期：半小时内不重复打接口。
  static const Duration cacheTtl = Duration(minutes: 30);
  static const Duration requestTimeout = Duration(seconds: 8);

  /// 传输层。生产走 http 包；测试里换成假实现即可离线跑。
  static Future<String> Function(String url) transport = _httpTransport;

  static Future<String> _httpTransport(String url) async {
    final response = await http.get(Uri.parse(url)).timeout(requestTimeout);
    if (response.statusCode != 200) {
      throw WeatherException('天气服务返回 ${response.statusCode}');
    }
    return response.body;
  }

  // ---------------------------------------------------------------- 开关与城市

  static Future<bool> loadEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefEnabled, enabled);
    } catch (_) {
      // 存不下就当没存，下次启动再设一次即可
    }
  }

  static Future<WeatherCity?> loadCity() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefCity);
      if (raw == null || raw.isEmpty) return null;
      return WeatherCity.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCity(WeatherCity city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefCity, jsonEncode(city.toJson()));
    } catch (_) {
      // 同上：存不下不影响当次使用
    }
  }

  // ---------------------------------------------------------------- 缓存

  static Future<CurrentWeather?> readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefCache);
      if (raw == null || raw.isEmpty) return null;
      return CurrentWeather.decode(raw);
    } catch (_) {
      // 读盘失败就当没有缓存，绝不能让它把天气查询一起带崩
      return null;
    }
  }

  static Future<void> writeCache(CurrentWeather weather) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefCache, weather.encode());
    } catch (_) {
      // 缓存写不下不影响当次显示
    }
  }

  // ---------------------------------------------------------------- 查询

  /// 搜索城市。
  static Future<List<WeatherCity>> searchCities(String keyword) async {
    final query = keyword.trim();
    if (query.isEmpty) return const <WeatherCity>[];
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', <String, String>{
      'name': query,
      'count': '8',
      'language': 'zh',
      'format': 'json',
    });
    final body = await transport(uri.toString());
    final decoded = jsonDecode(body);
    if (decoded is! Map) return const <WeatherCity>[];
    final results = decoded['results'];
    if (results is! List) return const <WeatherCity>[];
    return results.whereType<Map>().map((raw) {
      final map = raw.cast<String, dynamic>();
      return WeatherCity(
        name: (map['name'] as String?) ?? '',
        admin: (map['admin1'] as String?) ?? '',
        country: (map['country'] as String?) ?? '',
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }

  /// 拉取实时天气。
  ///
  /// [force] 为 true 时跳过缓存；失败时**回落到缓存**（标记为过期），
  /// 断网也不至于让房间空着一扇窗。
  static Future<CurrentWeather?> fetchWeather(
    WeatherCity city, {
    bool force = false,
  }) async {
    final cached = await readCache();
    final cacheFresh = cached != null &&
        DateTime.now().difference(cached.updatedAt) < cacheTtl &&
        cached.city.name == city.name;
    if (!force && cacheFresh) return cached;

    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', <String, String>{
        'latitude': city.latitude.toString(),
        'longitude': city.longitude.toString(),
        'current': 'temperature_2m,weather_code,is_day,wind_speed_10m',
        'timezone': 'auto',
        'wind_speed_unit': 'kmh',
      });
      final body = await transport(uri.toString());
      final decoded = jsonDecode(body);
      if (decoded is! Map) throw const WeatherException('天气数据格式异常');
      final current = decoded['current'];
      if (current is! Map) throw const WeatherException('天气数据不完整');
      final map = current.cast<String, dynamic>();
      final weather = CurrentWeather(
        condition: WeatherCondition.fromCode(
          (map['weather_code'] as num?)?.toInt() ?? 3,
        ),
        temperatureC: (map['temperature_2m'] as num?)?.toDouble() ?? 0,
        isDay: ((map['is_day'] as num?)?.toInt() ?? 1) == 1,
        windKph: (map['wind_speed_10m'] as num?)?.toDouble() ?? 0,
        city: city,
        updatedAt: DateTime.now(),
      );
      await writeCache(weather);
      return weather;
    } catch (_) {
      // 拿不到新数据就用旧的（哪怕过期），别让房间的窗空着
      if (cached != null) {
        return CurrentWeather(
          condition: cached.condition,
          temperatureC: cached.temperatureC,
          isDay: cached.isDay,
          windKph: cached.windKph,
          city: cached.city,
          updatedAt: cached.updatedAt,
          isStale: true,
        );
      }
      return null;
    }
  }
}
