import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../furniture/cat_dining_station.dart';
import 'habitat_scene.dart';

/// 房间底图的放大系数。
///
/// [RealisticRoomBackdrop] 用它做轻微推近（避免露边），所以家具锚点换算必须用同一个值，
/// 否则家具会整体偏移 —— 改这里时两处一起改。
const double kRoomBackdropZoom = 1.06;

/// 单张房间底图的空间锚点（全部用**归一化图片坐标** 0~1 描述，跟分辨率无关）。
class RoomSpec {
  const RoomSpec({
    required this.imageSize,
    required this.alignment,
    required this.floorV,
    required this.nestV,
    required this.ceilingV,
    required this.polaroidUV,
    this.window,
    this.catTree,
    this.sofa,
    this.scratcherUV,
  });

  /// 底图原始像素尺寸。
  final Size imageSize;

  /// 与 [RealisticRoomBackdrop] 里 `Image.asset(alignment: ...)` 保持一致。
  final Alignment alignment;

  /// 地板线（墙脚踢脚线上沿）所在的纵向位置。
  final double floorV;

  /// 猫窝（猫平时趴的位置）——尽量落在插画自带的圆毯 / 蒲团上。
  final double nestV;

  /// 挂串灯的高度（墙顶石膏线）。
  final double ceilingV;

  /// 拍立得贴纸左上角。
  final Offset polaroidUV;

  /// 插画窗户的**玻璃区域**；null 表示这张底图不画窗天气。
  final Rect? window;

  /// 插画猫爬架可交互热区；null 表示没有。
  final Rect? catTree;

  /// 插画沙发可交互热区；null 表示没有。
  final Rect? sofa;

  /// 猫抓柱左上角（归一化图片坐标）；null 表示沿用右侧默认位置。
  final Offset? scratcherUV;
}

/// 各张底图的锚点表。坐标都是对着原图量出来的，改图时要一起复核。
const Map<String, RoomSpec> _kRoomSpecs = <String, RoomSpec>{
  // 白天插画房：窗在中景，沙发在左、猫爬架在右，圆毯在地板中段
  'assets/rooms/cozy_illustrated_day.jpg': RoomSpec(
    imageSize: Size(756, 1344),
    alignment: Alignment.center,
    floorV: 0.52,
    nestV: 0.63,
    ceilingV: 0.105,
    polaroidUV: Offset(0.115, 0.27),
    window: Rect.fromLTRB(0.335, 0.155, 0.665, 0.40),
    catTree: Rect.fromLTRB(0.71, 0.26, 0.96, 0.51),
    sofa: Rect.fromLTRB(0.01, 0.41, 0.31, 0.59),
    scratcherUV: Offset(0.28, 0.45),
  ),
  // 夜晚插画房：构图不同（左侧落地灯、右侧书架），圆毯位于木地板中段与白天客厅呼应
  'assets/rooms/cozy_illustrated_night.jpg': RoomSpec(
    imageSize: Size(756, 1344),
    alignment: Alignment.center,
    floorV: 0.545,
    nestV: 0.66,
    ceilingV: 0.105,
    polaroidUV: Offset(0.085, 0.195),
    window: Rect.fromLTRB(0.335, 0.115, 0.69, 0.43),
    catTree: Rect.fromLTRB(0.64, 0.30, 0.89, 0.56),
    sofa: Rect.fromLTRB(0.01, 0.43, 0.28, 0.63),
    scratcherUV: Offset(0.27, 0.46),
  ),
  // 禅意插画房：整片榻榻米，蒲团在下方（这张不画窗天气与串灯）
  'assets/rooms/zen_illustrated_day.jpg': RoomSpec(
    imageSize: Size(756, 1344),
    alignment: Alignment.center,
    floorV: 0.545,
    nestV: 0.73,
    ceilingV: 0.12,
    polaroidUV: Offset(0.42, 0.20),
  ),
  // 写实白天客厅：横幅照片，落地窗占满中景
  'assets/rooms/cozy_living_day.png': RoomSpec(
    imageSize: Size(1672, 941),
    alignment: Alignment(0.0, 0.25),
    floorV: 0.595,
    nestV: 0.78,
    ceilingV: 0.03,
    polaroidUV: Offset(0.395, 0.16),
    window: Rect.fromLTRB(0.34, 0.02, 0.63, 0.57),
  ),
  // 写实夜晚客厅：同构图
  'assets/rooms/cozy_living_night.png': RoomSpec(
    imageSize: Size(1672, 941),
    alignment: Alignment(0.0, 0.25),
    floorV: 0.595,
    nestV: 0.78,
    ceilingV: 0.03,
    polaroidUV: Offset(0.395, 0.16),
    window: Rect.fromLTRB(0.34, 0.02, 0.63, 0.57),
  ),
  // 写实榻榻米：横幅照片
  'assets/rooms/zen_tatami_day.png': RoomSpec(
    imageSize: Size(1672, 941),
    alignment: Alignment(0.0, 0.25),
    floorV: 0.58,
    nestV: 0.75,
    ceilingV: 0.03,
    polaroidUV: Offset(0.40, 0.16),
  ),
};

/// 房间里的空间锚点（屏幕坐标）。
///
/// 房间底图是 `BoxFit.cover` + 轻微推近铺满的，**屏幕上的地板线并不在固定比例处**；
/// 家具要"站"在插画的地板上，就得先按底图把地板线换算出来。
/// 没有房间底图的场景（极客房 / 电玩厅 / 海滩）沿用原来的假地板线。
class RoomLayout {
  const RoomLayout._({
    required this.screen,
    required this.hasRoom,
    required this.floorTop,
    required this.nestX,
    required this.nestY,
    required this.ceilingY,
    required this.polaroid,
    required this.dining,
    required this.foodSpot,
    required this.waterSpot,
    required this.canSpot,
    required this.diningStandY,
    required this.lampTop,
    required this.scratcherPos,
    this.windowGlass,
    this.catTreeRect,
    this.sofaRect,
  });

  final Size screen;

  /// 是否铺了房间底图（家具需要按插画风落地）。
  final bool hasRoom;

  /// 地板线：猫能走的最高处、家具落地的基准线。
  final double floorTop;

  final double nestX;
  final double nestY;

  /// 串灯悬挂高度。
  final double ceilingY;

  /// 拍立得左上角。
  final Offset polaroid;

  /// 插画窗户玻璃区域（屏幕矩形）；null 表示不画窗天气。
  final Rect? windowGlass;

  /// 插画猫爬架热区（屏幕矩形）；null 表示没有。
  final Rect? catTreeRect;

  /// 插画沙发热区（屏幕矩形）；null 表示没有。
  final Rect? sofaRect;

  /// 食水托盘（屏幕矩形）。
  final Rect dining;

  /// 食碗 / 水碗 / 敲罐三件物品的中心（屏幕坐标）。
  final Offset foodSpot;
  final Offset waterSpot;
  final Offset canSpot;

  /// 猫走到托盘边"站"的位置：站在托盘后沿，爪子正好搭在碗边。
  final double diningStandY;

  /// 小夜灯顶边（同样要避开底部悬浮栏）。
  final double lampTop;

  /// 猫抓柱左上角（屏幕坐标）。
  final Offset scratcherPos;

  static RoomLayout of({
    required Size screen,
    required String habitat,
    required bool isNight,
    required bool illustratedSkin,
    double verticalInset = 0.0,
  }) {
    // Stack 在 SafeArea 内部，真实可用高度必须扣除顶部状态栏与底部导航手势条
    final usableHeight = math.max(300.0, screen.height - verticalInset);
    final usableScreen = Size(screen.width, usableHeight);
    // 底部浮动栏/投喂坞安全线：留出充足空间让食水餐垫落在左下角木地板（离开圆毯）
    final dockClearanceBottom = usableHeight - 162.0;

    final path = RealisticRoomBackdrop.assetPathFor(
      habitat,
      isNight,
      illustrated: illustratedSkin,
    );
    final spec = path == null ? null : _kRoomSpecs[path];
    if (spec == null) {
      final floorTop = (usableHeight * 0.33).clamp(240.0, 290.0);
      final nestY = floorTop + 130.0;
      return RoomLayout._(
        screen: usableScreen,
        hasRoom: false,
        floorTop: floorTop,
        nestX: screen.width / 2,
        nestY: nestY,
        ceilingY: 92.0,
        polaroid: const Offset(18.0, 138.0),
        dining: Rect.fromLTWH(
          16.0,
          math.min(nestY + 36.0, math.max(floorTop + 20.0, dockClearanceBottom - 176.0)),
          62.0,
          176.0,
        ),
        foodSpot: Offset(38.0, nestY + 52.0),
        waterSpot: Offset(78.0, nestY + 72.0),
        canSpot: Offset(78.0, nestY + 85.0),
        diningStandY: nestY + 72.0,
        lampTop: math.min(
          nestY + 86.0,
          math.max(floorTop + 40.0, dockClearanceBottom - 68.0),
        ),
        scratcherPos: Offset(screen.width - 24.0 - 48.0, floorTop + 16.0),
      );
    }

    final floorTop = _project(usableScreen, spec, 0.0, spec.floorV).dy;
    final rawNestY = _project(usableScreen, spec, 0.5, spec.nestV).dy;
    // 猫窝留出足够空间给前方小被子（最深呼吸下沿 nestY + 73）和左下角横排托盘；
    // 矮屏上 minNestY 不得越过 maxNestY，避免小被子被顶下去压到食水托盘。
    final maxNestY = math.max(floorTop + 34.0, dockClearanceBottom - 140.0);
    final minNestY = math.min(floorTop + 62.0, maxNestY);
    final nestY = rawNestY.clamp(minNestY, maxNestY);

    // 地面融合餐垫：摆放在左下角木地板（圆毯外缘前侧），避开猫草标签与小被子下沿，
    // 且底边严格高于底部悬浮栏与展开的投喂坞。
    const traySize = CatDiningStation.blendedTraySize;
    final minTrayTop = floorTop + 86.0;
    final maxTrayTop = math.max(minTrayTop, dockClearanceBottom - traySize.height);
    final dining = Rect.fromLTWH(
      14.0,
      (nestY + 104.0).clamp(minTrayTop, maxTrayTop),
      traySize.width,
      traySize.height,
    );

    // 小夜灯移到原猫抓柱位置（右侧地板上沿附近），给右下方留出呼吸感
    final lampTop = math.min(
      floorTop + 24.0,
      math.max(floorTop + 12.0, dockClearanceBottom - 68.0),
    );
    final scratcherUV = spec.scratcherUV;
    final scratcherPos = scratcherUV == null
        ? Offset(screen.width - 24.0 - 48.0, floorTop + 16.0)
        : _project(usableScreen, spec, scratcherUV.dx, scratcherUV.dy);

    final window = spec.window;
    final catTree = spec.catTree;
    final sofa = spec.sofa;
    return RoomLayout._(
      screen: usableScreen,
      hasRoom: true,
      floorTop: floorTop,
      nestX: screen.width / 2,
      nestY: nestY,
      ceilingY: _project(usableScreen, spec, 0.0, spec.ceilingV).dy,
      polaroid: (() {
        final raw = _project(usableScreen, spec, spec.polaroidUV.dx, spec.polaroidUV.dy);
        return Offset(
          raw.dx.clamp(12.0, math.max(12.0, usableScreen.width - 78.0)),
          raw.dy.clamp(122.0, math.max(122.0, floorTop - 68.0)),
        );
      })(),
      dining: dining,
      foodSpot: dining.topLeft + CatDiningStation.blendedFoodCenter,
      waterSpot: dining.topLeft + CatDiningStation.blendedWaterCenter,
      canSpot: dining.topLeft + CatDiningStation.blendedCanCenter,
      diningStandY: dining.top - 30.0,
      lampTop: lampTop,
      scratcherPos: scratcherPos,
      windowGlass: window == null
          ? null
          : Rect.fromPoints(
              _project(usableScreen, spec, window.left, window.top),
              _project(usableScreen, spec, window.right, window.bottom),
            ),
      catTreeRect: catTree == null
          ? null
          : Rect.fromPoints(
              _project(usableScreen, spec, catTree.left, catTree.top),
              _project(usableScreen, spec, catTree.right, catTree.bottom),
            ),
      sofaRect: sofa == null
          ? null
          : Rect.fromPoints(
              _project(usableScreen, spec, sofa.left, sofa.top),
              _project(usableScreen, spec, sofa.right, sofa.bottom),
            ),
    );
  }

  /// 把底图上的归一化坐标换算成屏幕坐标。
  ///
  /// 复刻 [RealisticRoomBackdrop] 的铺法：cover 等比铺满 → 按 alignment 对齐 →
  /// 以屏幕中心为原点放大 [kRoomBackdropZoom]。
  static Offset _project(Size screen, RoomSpec spec, double u, double v) {
    final scale = math.max(
      screen.width / spec.imageSize.width,
      screen.height / spec.imageSize.height,
    );
    final drawnWidth = spec.imageSize.width * scale;
    final drawnHeight = spec.imageSize.height * scale;
    final originX = (screen.width - drawnWidth) * (spec.alignment.x + 1) / 2;
    final originY = (screen.height - drawnHeight) * (spec.alignment.y + 1) / 2;
    final px = originX + u * drawnWidth;
    final py = originY + v * drawnHeight;
    final cx = screen.width / 2;
    final cy = screen.height / 2;
    return Offset(
      cx + (px - cx) * kRoomBackdropZoom,
      cy + (py - cy) * kRoomBackdropZoom,
    );
  }
}
