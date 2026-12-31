import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_pet/main.dart';
import 'package:flutter_pet/models/weather_model.dart';
import 'package:flutter_pet/services/weather_service.dart';

/// 真实天气：天气码映射、缓存与失败回落、抽屉里的开关与城市选择。
void main() {
  const hangzhou = WeatherCity(
    name: '杭州',
    admin: '浙江省',
    country: '中国',
    latitude: 30.2936,
    longitude: 120.1614,
  );

  late Future<String> Function(String url) originalTransport;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    originalTransport = WeatherService.transport;
  });

  tearDown(() {
    WeatherService.transport = originalTransport;
  });

  group('天气数据', () {
    test('WMO 天气码映射到房间用得上的天气状况', () {
      expect(WeatherCondition.fromCode(0), WeatherCondition.clear);
      expect(WeatherCondition.fromCode(2), WeatherCondition.partlyCloudy);
      expect(WeatherCondition.fromCode(3), WeatherCondition.cloudy);
      expect(WeatherCondition.fromCode(45), WeatherCondition.fog);
      expect(WeatherCondition.fromCode(61), WeatherCondition.drizzle);
      expect(WeatherCondition.fromCode(63), WeatherCondition.rain);
      expect(WeatherCondition.fromCode(65), WeatherCondition.heavyRain);
      expect(WeatherCondition.fromCode(66), WeatherCondition.sleet);
      expect(WeatherCondition.fromCode(71), WeatherCondition.snow);
      expect(WeatherCondition.fromCode(95), WeatherCondition.thunderstorm);
      expect(WeatherCondition.fromCode(999), WeatherCondition.cloudy);
    });

    test('阴雨天属于"该把小夜灯打开"的那一类', () {
      expect(WeatherCondition.rain.isDim, isTrue);
      expect(WeatherCondition.cloudy.isDim, isTrue);
      expect(WeatherCondition.snow.isDim, isTrue);
      expect(WeatherCondition.clear.isDim, isFalse);
      expect(WeatherCondition.snow.isWet, isTrue);
      expect(WeatherCondition.thunderstorm.isStorm, isTrue);
    });

    test('窗口标签带图标、天气名与温度', () {
      final weather = CurrentWeather(
        condition: WeatherCondition.rain,
        temperatureC: 12.4,
        isDay: true,
        windKph: 8,
        city: hangzhou,
        updatedAt: DateTime.now(),
      );
      expect(weather.tag.contains('下雨'), isTrue);
      expect(weather.tag.contains('12'), isTrue);
      expect(weather.temperatureRounded, 12);
    });
  });

  group('天气服务', () {
    test('城市搜索能解析出城市名、行政区与经纬度', () async {
      WeatherService.transport = (url) async => jsonEncode(<String, Object>{
            'results': <Object>[
              <String, Object>{
                'name': '杭州',
                'admin1': '浙江省',
                'country': '中国',
                'latitude': 30.2936,
                'longitude': 120.1614,
              },
            ],
          });
      final hits = await WeatherService.searchCities('杭州');
      expect(hits.length, 1);
      expect(hits.first.name, '杭州');
      expect(hits.first.displayName, '杭州 · 浙江省');
      expect(hits.first.latitude, closeTo(30.2936, 0.001));
    });

    test('实时天气解析出天气状况、昼夜与温度', () async {
      WeatherService.transport = (url) async => jsonEncode(<String, Object>{
            'current': <String, Object>{
              'temperature_2m': 8.3,
              'weather_code': 63,
              'is_day': 1,
              'wind_speed_10m': 12.4,
            },
          });
      final weather = await WeatherService.fetchWeather(hangzhou, force: true);
      expect(weather, isNotNull);
      expect(weather!.condition, WeatherCondition.rain);
      expect(weather.isDay, isTrue);
      expect(weather.temperatureRounded, 8);
    });

    test('缓存期内命中缓存，不再打接口', () async {
      var calls = 0;
      WeatherService.transport = (url) async {
        calls++;
        return jsonEncode(<String, Object>{
          'current': <String, Object>{
            'temperature_2m': 20,
            'weather_code': 0,
            'is_day': 1,
          },
        });
      };
      await WeatherService.fetchWeather(hangzhou, force: true);
      expect(calls, 1);
      await WeatherService.fetchWeather(hangzhou);
      expect(calls, 1, reason: '缓存有效期（30 分钟）内不该再打接口');
    });

    test('接口挂了回落到旧数据并标记为过期', () async {
      WeatherService.transport = (url) async => jsonEncode(<String, Object>{
            'current': <String, Object>{
              'temperature_2m': 20,
              'weather_code': 0,
              'is_day': 1,
            },
          });
      await WeatherService.fetchWeather(hangzhou, force: true);

      WeatherService.transport = (url) async => throw const WeatherException('断网');
      final fallback = await WeatherService.fetchWeather(hangzhou, force: true);
      expect(fallback, isNotNull, reason: '断网时也要让窗外有东西看');
      expect(fallback!.isStale, isTrue);
      expect(fallback.temperatureRounded, 20);
    });

    test('接口挂了又从没缓存过，返回 null', () async {
      WeatherService.transport = (url) async => throw const WeatherException('断网');
      final result = await WeatherService.fetchWeather(hangzhou, force: true);
      expect(result, isNull);
    });
  });

  group('界面接入', () {
    testWidgets('抽屉里有真实天气开关与城市入口，选城市后窗外接管', (WidgetTester tester) async {
      WeatherService.transport = (url) async {
        if (url.contains('geocoding')) {
          return jsonEncode(<String, Object>{
            'results': <Object>[
              <String, Object>{
                'name': '杭州',
                'admin1': '浙江省',
                'country': '中国',
                'latitude': 30.2936,
                'longitude': 120.1614,
              },
            ],
          });
        }
        return jsonEncode(<String, Object>{
          'current': <String, Object>{
            'temperature_2m': 6.5,
            'weather_code': 63,
            'is_day': 1,
          },
        });
      };

      await tester.pumpWidget(const DesktopElectricPetApp());
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('奇妙背包'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('backpack_tab_env')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const ValueKey('weather_toggle_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('weather_city_button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weather_city_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('窗外天气 · 选择城市'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '杭州');
      await tester.tap(find.text('搜索'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // 用行 key 定位城市条目（输入框里的提示文字也含"杭州"，不能拿它当城市行）
      final cityRow = find.byKey(const ValueKey('weather_city_杭州_30.2936'));
      expect(cityRow, findsOneWidget);
      expect(find.text('杭州 · 浙江省'), findsOneWidget);

      await tester.tap(cityRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // 选完城市后拉实况，窗口标签应当显示真实天气
      expect(find.textContaining('下雨'), findsWidgets);
    });
  });
}
