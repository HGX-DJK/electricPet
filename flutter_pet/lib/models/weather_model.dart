import 'dart:convert';

/// 天气状况。
///
/// 只保留**房间里能看出来**的差别：晴 / 多云 / 阴 / 雾 / 雨 / 大雨 / 雪 / 雷暴，
/// 不做气象学的精确分级 —— 窗外那一层薄纱要的是氛围，不是预报。
enum WeatherCondition {
  clear,        // 晴
  partlyCloudy, // 多云
  cloudy,       // 阴
  fog,          // 雾
  drizzle,      // 小雨 / 毛毛雨
  rain,         // 下雨
  heavyRain,    // 大雨
  sleet,        // 雨夹雪
  snow,         // 下雪
  thunderstorm; // 雷阵雨

  /// WMO 天气代码 → 天气状况。
  static WeatherCondition fromCode(int code) {
    switch (code) {
      case 0:
        return WeatherCondition.clear;
      case 1:
      case 2:
        return WeatherCondition.partlyCloudy;
      case 3:
        return WeatherCondition.cloudy;
      case 45:
      case 48:
        return WeatherCondition.fog;
      case 51:
      case 52:
      case 53:
        return WeatherCondition.drizzle;
      case 56:
      case 57:
      case 66:
      case 67:
        return WeatherCondition.sleet;
      case 61:
      case 80:
        return WeatherCondition.drizzle;
      case 63:
      case 81:
        return WeatherCondition.rain;
      case 65:
      case 82:
        return WeatherCondition.heavyRain;
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return WeatherCondition.snow;
      case 95:
      case 96:
      case 99:
        return WeatherCondition.thunderstorm;
      default:
        return WeatherCondition.cloudy;
    }
  }
}

extension WeatherConditionX on WeatherCondition {
  /// 这类天气把室内环境光削弱的程度（0~1）：阴雨雪雾越重，房间越暗。
  /// 照片皮肤、投影浓度都读这一份，避免各处各写一套「阴天=多暗」。
  double get lightDim {
    switch (this) {
      case WeatherCondition.clear:
        return 0.0;
      case WeatherCondition.partlyCloudy:
        return 0.12;
      case WeatherCondition.cloudy:
        return 0.25;
      case WeatherCondition.fog:
        return 0.30;
      case WeatherCondition.drizzle:
        return 0.40;
      case WeatherCondition.rain:
        return 0.55;
      case WeatherCondition.heavyRain:
        return 0.70;
      case WeatherCondition.sleet:
        return 0.60;
      case WeatherCondition.snow:
        return 0.30;
      case WeatherCondition.thunderstorm:
        return 0.85;
    }
  }

  /// 中文标签（抽屉与窗口标签用）。
  String get label {
    switch (this) {
      case WeatherCondition.clear:
        return '晴';
      case WeatherCondition.partlyCloudy:
        return '多云';
      case WeatherCondition.cloudy:
        return '阴';
      case WeatherCondition.fog:
        return '雾';
      case WeatherCondition.drizzle:
        return '小雨';
      case WeatherCondition.rain:
        return '下雨';
      case WeatherCondition.heavyRain:
        return '大雨';
      case WeatherCondition.sleet:
        return '雨夹雪';
      case WeatherCondition.snow:
        return '下雪';
      case WeatherCondition.thunderstorm:
        return '雷阵雨';
    }
  }

  /// 天气图标。
  String get emoji {
    switch (this) {
      case WeatherCondition.clear:
        return '☀️';
      case WeatherCondition.partlyCloudy:
        return '⛅';
      case WeatherCondition.cloudy:
        return '☁️';
      case WeatherCondition.fog:
        return '🌫️';
      case WeatherCondition.drizzle:
        return '🌦️';
      case WeatherCondition.rain:
        return '🌧️';
      case WeatherCondition.heavyRain:
        return '🌧️';
      case WeatherCondition.sleet:
        return '🌨️';
      case WeatherCondition.snow:
        return '❄️';
      case WeatherCondition.thunderstorm:
        return '⛈️';
    }
  }

  /// 是否有降水（雨雪都算）。
  bool get isWet =>
      this == WeatherCondition.drizzle ||
      this == WeatherCondition.rain ||
      this == WeatherCondition.heavyRain ||
      this == WeatherCondition.sleet ||
      this == WeatherCondition.snow ||
      this == WeatherCondition.thunderstorm;

  /// 是否在下雪（含雨夹雪）。
  bool get isSnowy =>
      this == WeatherCondition.snow || this == WeatherCondition.sleet;

  /// 是否雷暴（会闪电）。
  bool get isStorm => this == WeatherCondition.thunderstorm;

  /// 是不是那种"该把小夜灯打开"的天气（阴雨天白天的房间会暗）。
  bool get isDim =>
      this == WeatherCondition.cloudy ||
      this == WeatherCondition.fog ||
      this == WeatherCondition.drizzle ||
      this == WeatherCondition.rain ||
      this == WeatherCondition.heavyRain ||
      this == WeatherCondition.sleet ||
      this == WeatherCondition.snow ||
      this == WeatherCondition.thunderstorm;
}

/// 一个城市（地理编码结果）。
class WeatherCity {
  final String name;
  final String admin;
  final String country;
  final double latitude;
  final double longitude;

  const WeatherCity({
    required this.name,
    required this.admin,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  /// 抽屉里显示的名字：杭州市 · 浙江省
  String get displayName {
    if (admin.isEmpty) return name;
    if (admin == name) return name;
    return '$name · $admin';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'admin': admin,
        'country': country,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory WeatherCity.fromJson(Map<String, dynamic> json) => WeatherCity(
        name: (json['name'] as String?) ?? '',
        admin: (json['admin'] as String?) ?? '',
        country: (json['country'] as String?) ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      );
}

/// 实时天气快照。
class CurrentWeather {
  final WeatherCondition condition;
  final double temperatureC;
  final bool isDay;
  final double windKph;
  final WeatherCity city;
  final DateTime updatedAt;

  /// true 表示这是断网时拿到的旧数据（界面要提示"数据可能过期"）。
  final bool isStale;

  const CurrentWeather({
    required this.condition,
    required this.temperatureC,
    required this.isDay,
    required this.windKph,
    required this.city,
    required this.updatedAt,
    this.isStale = false,
  });

  /// 温度取整（带正负号）。
  int get temperatureRounded => temperatureC.round();

  /// 窗口上的天气标签，例如「🌧️ 下雨 12°」。
  String get tag => '${condition.emoji} ${condition.label} $temperatureRounded°';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'condition': condition.name,
        'temperatureC': temperatureC,
        'isDay': isDay,
        'windKph': windKph,
        'city': city.toJson(),
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  factory CurrentWeather.fromJson(Map<String, dynamic> json) => CurrentWeather(
        condition: WeatherCondition.values.firstWhere(
          (c) => c.name == json['condition'],
          orElse: () => WeatherCondition.cloudy,
        ),
        temperatureC: (json['temperatureC'] as num?)?.toDouble() ?? 0,
        isDay: (json['isDay'] as bool?) ?? true,
        windKph: (json['windKph'] as num?)?.toDouble() ?? 0,
        city: WeatherCity.fromJson(
          ((json['city'] as Map?) ?? const <String, dynamic>{}).cast<String, dynamic>(),
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (json['updatedAt'] as num?)?.toInt() ?? 0,
        ),
      );

  String encode() => jsonEncode(toJson());

  static CurrentWeather decode(String raw) =>
      CurrentWeather.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
}
