import 'package:flutter/material.dart';

/// 全场景统一光影规格。
///
/// 此前投影有三套互不相干的写法：宠物用暖棕贴地影（pet_painter）、
/// 家具用纯黑 `BoxShadow`、照片皮肤用纯黑径向影；光束则完全不读窗位。
/// 这里把「主光方向 + 投影色 + 环境浓度」收成一份，三处共用：
///
///  * 主光来自**左上**（插画窗户与 God Rays 都在这一侧），投影一律落向右下；
///  * 投影用**暖棕色**而不是纯黑 —— 与原木地板 / 编织地毯融合；
///  * 夜晚与阴雨天环境光更弱，投影更浓。
class PokoLight {
  const PokoLight._();

  /// 暖棕半影（与 pet_painter 的贴地外晕同源：ARGB(74, 48, 30)）。
  static const Color penumbra = Color(0xFF4A301E);

  /// 暖棕本影（接触暗核：ARGB(62, 38, 22)）。
  static const Color umbra = Color(0xFF3E2616);

  /// 投影落点方向（单位化前的比例）：向右下。
  static const Offset castDirection = Offset(0.35, 1.0);

  /// 环境光强度系数：夜晚更浓，阴雨额外加浓。
  static double ambient({required bool isNight, double weatherDim = 0.0}) =>
      (isNight ? 1.35 : 1.0) + weatherDim.clamp(0.0, 1.0) * 0.45;

  /// 接触阴影：落地物体的贴地投影（窝垫、食盆、罐头、矮家具…）。
  static List<BoxShadow> contact({
    required bool isNight,
    double strength = 0.24,
    double blur = 10,
    double dy = 4,
    double spread = 0,
    double weatherDim = 0.0,
  }) {
    final k = ambient(isNight: isNight, weatherDim: weatherDim);
    return [
      BoxShadow(
        color: umbra.withValues(alpha: (strength * k).clamp(0.0, 0.6)),
        blurRadius: blur,
        spreadRadius: spread,
        offset: Offset(castDirection.dx * dy, dy),
      ),
    ];
  }

  /// 悬浮阴影：离地 / 立体物件（猫爬架、抽屉、凸起按钮…）。
  static List<BoxShadow> lifted({
    required bool isNight,
    double strength = 0.12,
    double blur = 14,
    double dy = 6,
    double spread = 0,
    double weatherDim = 0.0,
  }) {
    final k = ambient(isNight: isNight, weatherDim: weatherDim);
    return [
      BoxShadow(
        color: penumbra.withValues(alpha: (strength * k).clamp(0.0, 0.5)),
        blurRadius: blur,
        spreadRadius: spread,
        offset: Offset(castDirection.dx * dy, dy),
      ),
    ];
  }
}
