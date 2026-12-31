import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pet_model.dart';
import '../services/skin_pack_service.dart';
import '../views/habitat/light_spec.dart';

/// 装饰层绘制模式：full 为完整矢量猫；backOnly / frontOnly 供写实皮肤包前后夹层叠加全部装扮
enum PetDecorationLayer { full, backOnly, frontOnly }

/// 桌面萌宠 · 波可 (Poko) 纯矢量 CustomPainter 渲染引擎
/// 支持 14 种才艺绝活特技、灵动生物呼吸、机敏偶发抖耳、动态瞳孔追焦、自然双眨眼与物理道具
class PetPainter extends CustomPainter {
  // ---------------------------------------------------------------------
  // 常量 shader 缓存
  //
  // createShader() 每次都会新建一个原生 ui.Gradient 对象，而 paint() 每帧
  // 都要跑一次（呼吸动画 60fps）。下面这几个渐变的「颜色 + 矩形」都是编译期
  // 常量，完全可以只建一次然后反复复用，省掉每帧的原生对象分配。
  //
  // 注意：只有当渐变参数确实是常量时才能这样缓存；凡是随动画/尺寸变化的
  // 矩形（例如跟着身体呼吸缩放的躯干渐变），仍然必须每帧重算。
  // ---------------------------------------------------------------------

  /// 皇家披风背面主面料（金紫丝绒）
  static final Shader _kCapeBackShader = const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF4A044E), Color(0xFF581C87), Color(0xFF7E22CE)],
  ).createShader(const Rect.fromLTRB(-42, 16, 42, 74));

  /// 皇家披风正面丝绒主体
  static final Shader _kVelvetCapeShader = const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF4A044E), Color(0xFF581C87), Color(0xFF7E22CE)],
  ).createShader(const Rect.fromLTRB(-66, 18, 66, 84));

  /// 皇家披风外层深蓝披风
  static final Shader _kOuterCapeShader = const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF312E81)],
    stops: [0.0, 0.55, 1.0],
  ).createShader(const Rect.fromLTRB(-70, 16, 70, 88));

  // ---------------------------------------------------------------------
  // 静态画笔与 TextPainter 缓存（避免每帧重复构造 Paint 与重复 layout）
  // ---------------------------------------------------------------------
  static final Paint _kButterflyWingPaint = Paint()..color = const Color(0xFF38BDF8);
  static final Paint _kButterflyBodyPaint = Paint()..color = const Color(0xFF0369A1);
  static final Paint _kCardboardBackPaint = Paint()..color = const Color(0xFFB48356);
  static final Paint _kCardboardFrontPaint = Paint()..color = const Color(0xFFC89868);
  static final Paint _kCardboardTapePaint = Paint()..color = const Color(0x60FDE047);
  static final Paint _kWhitePawPaint = Paint()..color = Colors.white;

  static final List<TextPainter> _kMusicSinglePainters = List<TextPainter>.generate(12, (i) {
    final alpha = ((i + 1) / 12.0).clamp(0.08, 1.0);
    return TextPainter(
      text: TextSpan(
        text: '🎵',
        style: TextStyle(fontSize: 16, color: Colors.indigo.withValues(alpha: alpha)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  });

  static final List<TextPainter> _kMusicDoublePainters = List<TextPainter>.generate(12, (i) {
    final alpha = ((i + 1) / 12.0).clamp(0.08, 1.0);
    return TextPainter(
      text: TextSpan(
        text: '🎶',
        style: TextStyle(fontSize: 16, color: Colors.indigo.withValues(alpha: alpha)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  });

  static final TextPainter _kStar15Painter = TextPainter(
    text: const TextSpan(text: '⭐', style: TextStyle(fontSize: 15)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _kSparkle17Painter = TextPainter(
    text: const TextSpan(text: '✨', style: TextStyle(fontSize: 17)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _kSparkle12Painter = TextPainter(
    text: const TextSpan(text: '✨', style: TextStyle(fontSize: 12)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _kStar17Painter = TextPainter(
    text: const TextSpan(text: '⭐', style: TextStyle(fontSize: 17)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _kStar12Painter = TextPainter(
    text: const TextSpan(text: '⭐', style: TextStyle(fontSize: 12)),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _kBoxLabelPainter = TextPainter(
    text: const TextSpan(
      text: '📦 POKO BOX',
      style: TextStyle(color: Color(0xFF78350F), fontSize: 11, fontWeight: FontWeight.bold),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// 睡眠 Zzz 透明度分级缓存（避免 saveLayer 离屏分配与每帧 layout）
  static final List<TextPainter> _kZzzPainters = List<TextPainter>.generate(20, (i) {
    final alpha = ((i + 1) / 20.0).clamp(0.05, 1.0);
    return TextPainter(
      text: TextSpan(
        text: 'Zzz...',
        style: TextStyle(
          color: const Color(0xFF6366F1).withValues(alpha: alpha),
          fontSize: 16,
          fontWeight: FontWeight.bold,
          fontFamily: 'sans-serif',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  });

  /// 日系绘本风暖棕手绘描边色（与插画房间暖棕墨线完全同源）
  static Color _storybookInkColor(String skinId, {double alpha = 0.78}) {
    if (skinId == 'cat_black' || skinId == 'cat_tuxedo') {
      return const Color(0xFF1F1B24).withValues(alpha: alpha);
    }
    return const Color(0xFF4A3528).withValues(alpha: alpha);
  }

  /// 躯干静态绘制缓存（按 skin.id 缓存 3 个原生 ui.Gradient + 4 个 Paint + 2 个 Rect，
  /// 避免 60fps 下每帧重复创建原生着色器与画笔）
  static final Map<String, _BodyPaintCache> _bodyCache = <String, _BodyPaintCache>{};

  static _BodyPaintCache _getBodyCache(SkinConfig skin) {
    return _bodyCache.putIfAbsent(skin.id, () {
      final baseColor = Color(skin.primaryColor);
      final double bodyW;
      final double bodyH;
      final double bodyY;
      if (skin.id == 'cat_orange' || skin.id == 'cat_maine_coon') {
        bodyW = 114;
        bodyH = 86;
        bodyY = 34;
      } else if (skin.id == 'cat_siamese' || skin.id == 'cat_black') {
        bodyW = 84;
        bodyH = 74;
        bodyY = 31;
      } else if (skin.id == 'cat_british_blue' ||
          skin.id == 'cat_golden_shaded' ||
          skin.id == 'cat_silver_shaded') {
        bodyW = 106;
        bodyH = 80;
        bodyY = 33;
      } else if (skin.id == 'cat_ragdoll' ||
          skin.id == 'cat_persian_white' ||
          skin.id == 'cat_sakura_peach') {
        bodyW = 98;
        bodyH = 78;
        bodyY = 32;
      } else if (skin.id == 'cat_tuxedo') {
        bodyW = 96;
        bodyH = 76;
        bodyY = 32;
      } else {
        bodyW = 94;
        bodyH = 76;
        bodyY = 32;
      }

      final bodyRect = Rect.fromCenter(center: Offset(0, bodyY), width: bodyW, height: bodyH);
      final bodyPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.22, -0.35),
          radius: 0.92,
          colors: [
            _lighten(baseColor, 0.10),
            baseColor,
            _darken(baseColor, 0.08),
          ],
          stops: const [0.0, 0.68, 1.0],
        ).createShader(bodyRect)
        ..style = PaintingStyle.fill;

      final borderPaint = Paint()
        ..color = _storybookInkColor(skin.id)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeJoin = StrokeJoin.round;

      final rimPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.24, -0.32),
          radius: 0.98,
          colors: [
            Colors.transparent,
            _lighten(baseColor, 0.24).withValues(alpha: 0.0),
            _lighten(baseColor, 0.24).withValues(alpha: 0.22),
          ],
          stops: const [0.0, 0.84, 1.0],
        ).createShader(bodyRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;

      final chinOcclusionRect = Rect.fromCenter(
        center: Offset(0, bodyY - bodyH * 0.35),
        width: bodyW * 0.66,
        height: 18,
      );
      final chinOcclusionPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            _darken(baseColor, 0.38).withValues(alpha: 0.38),
            _darken(baseColor, 0.38).withValues(alpha: 0.0),
          ],
        ).createShader(chinOcclusionRect);

      return _BodyPaintCache(
        bodyW: bodyW,
        bodyH: bodyH,
        bodyY: bodyY,
        bodyRect: bodyRect,
        bodyPaint: bodyPaint,
        borderPaint: borderPaint,
        rimPaint: rimPaint,
        chinOcclusionRect: chinOcclusionRect,
        chinOcclusionPaint: chinOcclusionPaint,
      );
    });
  }

  /// 装扮指纹：只在 shouldRepaint 里用到。
  ///
  /// 画笔每帧都会新建一个，原来在构造时就把装扮表拼成字符串，
  /// 等于每帧白做一次字符串分配；改成惰性计算后只在真正要比对时才拼。
  late final String _decorationsKey = model.decorations.entries
      .map((e) => '${e.key}=${e.value}')
      .join('|');

  /// 头部静态绘制缓存（按 skin.id 缓存 3 个原生渐变，避免 60fps 下每帧重建）
  static final Map<String, _HeadPaintCache> _headCache = <String, _HeadPaintCache>{};

  static _HeadPaintCache _getHeadCache(SkinConfig skin) {
    return _headCache.putIfAbsent(skin.id, () {
      final baseColor = Color(skin.primaryColor);
      // 着色器一律按「标准头部位置」建：脑袋挪动时靠平移画布去画，而不是重建渐变
      final canonical = Rect.fromCenter(center: const Offset(0, -18), width: 136, height: 110);

      final headPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.20, -0.34),
          radius: 0.92,
          colors: [
            _lighten(baseColor, 0.10),
            baseColor,
            _darken(baseColor, 0.07),
          ],
          stops: const [0.0, 0.65, 1.0],
        ).createShader(canonical)
        ..style = PaintingStyle.fill;

      final foreheadGlowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.15),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCenter(center: const Offset(-6, -36), width: 52, height: 24));

      final headRimPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.22, -0.32),
          radius: 0.98,
          colors: [
            Colors.transparent,
            _lighten(baseColor, 0.28).withValues(alpha: 0.0),
            _lighten(baseColor, 0.28).withValues(alpha: 0.30),
          ],
          stops: const [0.0, 0.85, 1.0],
        ).createShader(canonical)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      return _HeadPaintCache(
        headPaint: headPaint,
        foreheadGlowPaint: foreheadGlowPaint,
        headRimPaint: headRimPaint,
      );
    });
  }

  final PetModel model;
  final String _skinId;
  final String _habitat;
  final bool _isSleeping;
  final String _personality;
  final double animTime; // 动画时间累计 (秒)
  final String state;    // IDLE, DRAGGING, PEEK_LEFT, PEEK_RIGHT, CARDBOARD_BOX, HAPPY_SPIN, CATCH_MOUSE, PLAY_YARN, WASH_FACE, STRETCH_YAWN, TILT_HEAD, LOOK_AROUND, SIT_WAG_TAIL, HEAD_BOB_MUSIC, CHASE_BUTTERFLY, DOZE_OFF, DIZZY, GLASS_BOOP
  final Offset? touchPos;
  final bool facingLeft;
  final double petProgress; // 0.0 ~ 1.0 (摸头兴奋度)
  final bool isPurring;     // 挠下巴呼噜状态
  final String? twitchEar;  // 'LEFT' | 'RIGHT' 独立抖耳
  final bool isHunting;     // 捕猎/追球/追激光兴奋态 (曜石巨瞳)
  final bool isTailPuffed;  // 揪尾巴炸毛惊跳状态 (尾巴膨胀与毛刺)
  final bool isNight;       // 静谧星夜暗光环境 (瞳孔自然舒张)
  final bool isAirplaneEars;// 飞机耳警戒态 (受惊/开灯时双耳向两侧水平压平)
  final bool isBlep;         // 呆萌吐小舌头 (露粉嫩小舌尖)
  final String? winkEye;     // 'LEFT' | 'RIGHT' 俏皮单眼眨眼放电
  final bool isSlowBlink;    // 慢眨眼“猫咪之吻” (表达极致信任与爱意)
  final double userScale;    // 双指捏合无级缩放 (0.75x ~ 1.45x)
  final double tiltX;        // 手机加速度计/陀螺仪倾角 (-1.0 ~ 1.0)

  /// 当前状态已经持续了多少秒（由页面按「进入该状态」的时刻算起）。
  ///
  /// 有节奏的动作（预备 → 加速 → 减速 → 收势）必须靠它驱动：
  /// animTime 是全局时钟，状态可能在任意时刻切入，直接拿它算进度，
  /// 动作就会从半中间开始播，停的时候也没有收尾。
  final double stateElapsed;

  /// 探身朝向目标强度 (0.0 ~ 1.0)
  ///
  /// 家具交互（啃猫草 / 磨猫抓柱）时，把脑袋和眼神一起探向它正在面对的那件家具。
  /// 波可是**正面朝向**的，光靠尾巴只能读出"朝哪边"，读不出"在跟谁互动"，
  /// 所以必须让头与视线真的转过去，才不会看着像站在旁边发呆。
  ///
  /// ⚠️ 渲染器里**局部 +X 恒等于「朝向前方」**（朝向镜像是绘制在最外层的全局变换），
  /// 所以"朝左啃猫草"和"朝右磨猫抓柱"共用这一套参数即可，不必按左右分别写。
  final double focusLean;
  final PetDecorationLayer decorationLayer;
  final SkinPackAnchors? decorationAnchors;

  /// 追尾转圈（HAPPY_SPIN）本帧的绕圈角度与追尾强度。
  /// 非转圈状态恒为 0，各绘制分支据此判断要不要启用转身形变。
  double _spinOrbit = 0.0;
  double _spinChase = 0.0;

  /// 脑袋朝向的水平分量：+1 = 脸朝右，-1 = 脸朝左
  double get _spinHeadSin => -math.sin(_spinOrbit);

  /// 脑袋朝向的纵深分量：+1 = 正对镜头，-1 = 背对镜头
  double get _spinHeadCos => math.cos(_spinOrbit);

  PetPainter({
    required this.model,
    required this.animTime,
    required this.state,
    this.touchPos,
    this.facingLeft = false,
    this.petProgress = 0.0,
    this.isPurring = false,
    this.twitchEar,
    this.isHunting = false,
    this.isTailPuffed = false,
    this.isNight = false,
    this.isAirplaneEars = false,
    this.isBlep = false,
    this.winkEye,
    this.isSlowBlink = false,
    this.userScale = 1.0,
    this.tiltX = 0.0,
    this.stateElapsed = 0.0,
    this.focusLean = 0.0,
    this.decorationLayer = PetDecorationLayer.full,
    this.decorationAnchors,
  })  : _skinId = model.skinId,
        _habitat = model.habitat,
        _isSleeping = model.isSleeping,
        _personality = model.personality;

  /// 3D 光影自适应色彩提亮：模拟朝光面高光与次表面散射
  static Color _lighten(Color c, [double amount = 0.16]) {
    return Color.lerp(c, Colors.white, amount) ?? c;
  }

  /// 3D 光影自适应色彩加深：模拟背光面环境闭塞与下颌/关节阴影
  static Color _darken(Color c, [double amount = 0.18]) {
    return Color.lerp(c, const Color(0xFF0F172A), amount) ?? c;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    final center = Offset(size.width / 2, size.height / 2);
    final skin = model.currentSkin;

    // 追尾参数每帧重算，非转圈状态必须归零
    _spinOrbit = 0.0;
    _spinChase = 0.0;

    // 0. 绘制家园小窝场景 (Habitat: 代码雨 / 像素电玩 / 夏日海滩 / 榻榻米樱花)
    _drawHabitatEffects(canvas, size, center);

    // 1. 贴边探头模式特殊绘制
    if (state == 'PEEK_LEFT' || state == 'PEEK_RIGHT') {
      _drawEdgePeek(canvas, size, center, skin);
      canvas.restore();
      return;
    }

    // 2. 纸箱藏猫猫模式特殊绘制
    if (state == 'CARDBOARD_BOX') {
      _drawCardboardBoxMode(canvas, size, center, skin);
      canvas.restore();
      return;
    }

    // 双指捏合无级缩放 (以宠物中心为锚点)
    if (userScale != 1.0) {
      canvas.translate(center.dx, center.dy);
      canvas.scale(userScale, userScale);
      canvas.translate(-center.dx, -center.dy);
    }

    // 3. 水平镜像翻转 (朝向控制)
    if (facingLeft) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    // 4. 生动自然呼吸与骨骼形变系统 (告别机械活塞弹跳，升级为真实猫咪有机呼吸与重心摇摆)
    final breathCycle = animTime * 1.8;
    double breathY = math.sin(breathCycle) * 2.2;
    double scaleX = 1.0 - math.sin(breathCycle) * 0.015;
    double scaleY = 1.0 + math.sin(breathCycle) * 0.024;
    double bodySwayX = 0.0;

    bool isSpinBackView = false;
    double spinFeatureShiftX = 0.0;
    double spinTiltAngle = 0.0;

    if (state == 'GLASS_BOOP') {
      // 贴贴屏幕：大头贴近屏幕玻璃，可爱雀跃 (自然透视微前倾 1.06x，杜绝夸张畸变膨胀)
      scaleX = 1.06;
      scaleY = 1.06;
      breathY = math.sin(animTime * 4.0) * 3.0;
    } else if (state == 'IDLE') {
      // 待机时猫咪骨骼自然重心微摆动 (Body sway)
      bodySwayX = math.sin(animTime * 0.9) * 1.8;
      if (isPurring) {
        // 抓挠喉腔打呼噜时高频细腻喉腔有机起伏微颤
        bodySwayX += math.sin(animTime * 24.0) * 0.8;
        breathY += math.sin(animTime * 24.0) * 0.9;
      }
    } else if (state == 'EATING') {
      // 投喂进食欢快咀嚼微动
      breathY = math.sin(animTime * 14.0) * 2.5;
    } else if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴大回旋：预备下蹲 → 加速 → 匀速狂转 → 减速 → 停稳回弹
      final t = stateElapsed;
      final orbit = _SpinTimeline.turnProgress(t) * _SpinTimeline.turns * 2 * math.pi;
      final chase = _SpinTimeline.chase(t);
      final crouch = _SpinTimeline.crouch(t);
      final settle = _SpinTimeline.settle(t);
      _spinOrbit = orbit;
      _spinChase = chase;

      // 沿地面小圆狂奔：头朝圆心、屁股朝外。绕圈角度为 0 时在远端并正对镜头，
      // 转过半圈后在近端并背对镜头 —— 位置、朝向、纵深三者永远自洽。
      const orbitRadiusX = 20.0;
      const orbitRadiusY = 9.0;
      bodySwayX = math.sin(orbit) * orbitRadiusX;
      breathY = -math.cos(orbit) * orbitRadiusY * chase;

      // 步频和位移绑定：每圈 4 步，脚下迈多快身体就转多快（不会原地空踩）
      breathY -= math.sin(orbit * 4.0).abs() * 3.2 * chase;

      // 预备：压低重心蓄力；收势：停稳后回弹两下
      breathY += crouch * 7.0 + settle * 6.0;

      // 朝圆心压弯身体（离心侧倾），预备时反向拧身蓄力
      spinTiltAngle = -0.16 * math.sin(orbit) * chase + crouch * 0.07;

      // 近大远小 + 蓄力压扁 + 收势回弹
      final depthScale = 1.0 - 0.05 * math.cos(orbit) * chase;
      scaleX = (1.0 + crouch * 0.09 + settle * 0.07) * depthScale;
      scaleY = (1.0 - crouch * 0.12 - settle * 0.08) * depthScale;

      // 五官沿球面滑向转头方向，转过 90° 后滑出视野露出后脑勺（不再有硬切换）
      spinFeatureShiftX = _spinHeadSin * 30.0;
      isSpinBackView = _spinHeadCos < 0.0;
    } else if (state == 'STRETCH_YAWN') {
      // 伸懒腰：身体纵向拉长，重心下沉
      scaleX = 1.18;
      scaleY = 0.86;
      breathY = 8.0;
    } else if (state == 'KNEADING_BISCUITS') {
      // 幸福踩奶：身体在温暖窝垫上微幅度左右轻缓摇曳起伏
      scaleX = 1.06;
      scaleY = 0.94;
      breathY = math.sin(animTime * 6.5).abs() * 3.0;
      bodySwayX = math.sin(animTime * 6.5) * 2.0;
    } else if (state == 'HEAD_BOB_MUSIC') {
      // 听歌点头：跟着节奏踩点上下摇摆
      breathY = -math.sin(animTime * 8.0).abs() * 14.0;
    } else if (state == 'DOZE_OFF') {
      // 犯困打瞌睡：身体下沉
      breathY = math.max(0.0, math.sin(animTime * 2.0)) * 12.0;
    } else if (state == 'DIZZY') {
      // 眩晕打转晃悠
      canvas.translate(math.sin(animTime * 6.0) * 8.0, math.cos(animTime * 6.0) * 4.0);
      canvas.rotate(math.sin(animTime * 6.0) * 0.08);
    } else if (state == 'WALK') {
      // 漫步巡视小碎步：轻快弹跳起伏 + 可爱左右摇摆重心（告别僵硬平移）
      final walkPhase = animTime * 10.0;
      breathY = -math.sin(walkPhase).abs() * 6.0;
      scaleX = 1.0 + math.sin(walkPhase) * 0.035;
      scaleY = 1.0 - math.sin(walkPhase) * 0.025;
      bodySwayX = math.sin(walkPhase * 0.5) * 3.0;
      spinTiltAngle = math.sin(walkPhase) * 0.048;
    } else if (state == 'DRAGGING' || state == 'DANGLING') {
      // 方向一：物理悬空与被拎起体态 (身体受重力微拉长，自然轻荡)
      scaleX = 0.93;
      scaleY = 1.09;
      breathY = math.sin(animTime * 4.0) * 3.0;
      bodySwayX = math.sin(animTime * 2.8) * 2.5;
      spinTiltAngle = math.sin(animTime * 3.2) * 0.055;
    } else if (state == 'HIGH_FIVE') {
      // 方向二：默契击掌 (身体微前倾)
      scaleX = 1.03;
      scaleY = 1.02;
      breathY = -2.0;
    } else if (state == 'ROLL_ON_BACK' || state == 'BUNNY_KICKS') {
      // 方向三：翻滚露肚皮与兔子蹬腿 (侧卧横躺下沉)
      scaleX = 1.12;
      scaleY = 0.92;
      breathY = 12.0;
      bodySwayX = math.sin(animTime * 4.0) * 1.5;
    } else if (state == 'DRINK_WATER') {
      // 方向四：就餐角小口舔水 (低头饮水)
      scaleX = 1.05;
      scaleY = 0.95;
      breathY = 14.0;
    } else if (state == 'SPRINT') {
      // 方向五：罐头召唤全速冲刺狂奔！(前倾加速 + 弹性腾空步幅)
      scaleX = 1.16 + math.sin(animTime * 24.0).abs() * 0.04;
      scaleY = 0.86 - math.sin(animTime * 24.0).abs() * 0.03;
      breathY = -math.sin(animTime * 24.0).abs() * 10.0;
      bodySwayX = math.sin(animTime * 18.0) * 3.5;
      spinTiltAngle = 0.09 + math.sin(animTime * 24.0) * 0.03;
    } else if (state == 'CAT_STRETCH') {
      // 方向六：猫式伸展拉伸瑜伽 (前爪贴地、屁股与尾巴高翘)
      scaleX = 1.25;
      scaleY = 0.84;
      breathY = 12.0;
    } else if (state == 'PLAY_YARN') {
      // 玩毛线球：身体压低低重心伏地扑球，左右欢快起伏轻摇，与双爪拍击节奏共振
      scaleX = 1.06 + math.sin(animTime * 7.0) * 0.03;
      scaleY = 0.96 - math.sin(animTime * 7.0) * 0.02;
      breathY = 4.5 + math.sin(animTime * 14.0).abs() * 2.0;
      bodySwayX = math.sin(animTime * 7.0) * 3.5;
    }

    // 手机重力/陀螺仪倾角动态融入待机与巡视重心
    if (state == 'IDLE' || state == 'WALK' || state == 'LOOK_AROUND') {
      bodySwayX += (tiltX * 8.0);
    }

    // 写实皮肤包前后装扮夹层模式：直接复用全部 5 槽位配饰、披风羽翼、手持道具与趣味特效
    if (decorationLayer != PetDecorationLayer.full) {
      final anchors = decorationAnchors ?? const SkinPackAnchors();
      final bucket = SkinPackManifest.stateBucket(state);
      final hideUpperAcc = bucket == 'sleep' || bucket == 'roll' || bucket == 'play';
      canvas.translate(center.dx, center.dy);
      if (decorationLayer == PetDecorationLayer.backOnly) {
        if (!hideUpperAcc) {
          canvas.save();
          canvas.translate(anchors.back.dx, anchors.back.dy);
          _drawBackDecorations(canvas, isBackView: false);
          canvas.restore();
        }
      } else {
        if (!hideUpperAcc) {
          canvas.save();
          canvas.translate(anchors.neck.dx, anchors.neck.dy);
          _drawDecorations(canvas, isBackView: false);
          canvas.restore();

          final headBase = const Offset(0, -18) + anchors.head;
          final faceBase = const Offset(0, -18) + anchors.face;
          _drawFaceDecorations(canvas, faceBase);
          _drawHeadDecorations(canvas, headBase);

          canvas.save();
          canvas.translate(anchors.hand.dx, anchors.hand.dy);
          _drawHandDecorations(canvas);
          canvas.restore();
        }
        _drawActionProps(canvas, skin);
        if (model.isSleeping || bucket == 'sleep') {
          _drawSleepZzz(canvas);
        }
      }
      canvas.restore();
      return;
    }

    // 禅意蒲团软垫 (佛系大懒喵或榻榻米房专属地毯软垫)
    _drawZenCushion(canvas, center);

    // 独立地面阴影：随走路/冲刺/听歌弹跳与悬空拎起实时缩放淡化，强化空间立体落脚感
    final double shadowLiftY;
    if (state == 'DANGLING' || state == 'DRAGGING') {
      shadowLiftY = -28.0; // 被拎在半空：阴影明显散开淡化
    } else if (state == 'HAPPY_SPIN') {
      // 追尾：阴影只随「腾空」缩放，不能被前后景深带偏
      shadowLiftY = -math.sin(_spinOrbit * 4.0).abs() * 3.2 * _spinChase;
    } else if (state == 'WALK' ||
        state == 'SPRINT' ||
        state == 'HEAD_BOB_MUSIC') {
      shadowLiftY = breathY;
    } else {
      shadowLiftY = 0.0;
    }
    // 追尾时阴影要跟着身体一起绕圈，否则猫跑到哪影子都钉在原地
    final shadowCenter =
        (state == 'HAPPY_SPIN') ? center + Offset(bodySwayX, 0.0) : center;
    _drawGroundedShadow(canvas, shadowCenter, shadowLiftY);

    canvas.translate(center.dx + bodySwayX, center.dy + breathY);
    if (spinTiltAngle != 0.0) {
      canvas.rotate(spinTiltAngle);
    }
    canvas.scale(scaleX, scaleY);

    // 绘制尾巴 (背身时在身体前层欢快甩动，正面时在身体后层)
    if (!isSpinBackView) {
      _drawTail(canvas, skin);
    }

    // 绘制背部披风后摆与背部配饰 (挂在后背向两侧舒展，正面时在身体后层，绝不遮挡胸腹与猫爪)
    _drawBackDecorations(canvas, isBackView: isSpinBackView);

    // 绘制身体与背部花纹 (背身时呈现圆滚滚后背与背脊毛色)
    _drawBody(canvas, skin, isBackView: isSpinBackView);

    // 绘制头部与面部五官 (背身时展现后脑勺与耳背，隐去五官，彻底告别纸片感)
    _drawHead(canvas, skin, isBackView: isSpinBackView, featureShiftX: spinFeatureShiftX);

    // 绘制前爪 (背身时两只后爪在身体后侧支撑)
    _drawPaws(canvas, skin, isBackView: isSpinBackView);

    // 绘制前爪手持道具 (RGB机械键盘、全息逗猫棒、极客冷萃、像素掌机、能量哑铃)
    if (!isSpinBackView) {
      _drawHandDecorations(canvas);
    }

    // 背身时尾巴在身体前层欢快甩动
    if (isSpinBackView) {
      _drawTail(canvas, skin);
    }

    // 绘制配饰 (背身时只展现颈圈系带与帽子后檐)
    _drawDecorations(canvas, isBackView: isSpinBackView);

    // 绘制绝活专属道具与特效层
    _drawActionProps(canvas, skin);

    // 绘制睡觉呼吸气泡 Zzz
    if (model.isSleeping) {
      _drawSleepZzz(canvas);
    }

    canvas.restore();
  }

  void _drawGroundedShadow(Canvas canvas, Offset center, double jumpY) {
    final jumpHeight = (-jumpY).clamp(0.0, 40.0);
    final scale = (1.0 - jumpHeight * 0.012).clamp(0.45, 1.0);
    final groundY = center.dy + 72;

    // 1. 半影漫反射柔和暖棕外晕 (Warm Storybook Penumbra) - 与插画原木地板/编织地毯自然融合
    final penumbraWidth = 130.0 * scale;
    final penumbraHeight = 24.0 * scale;
    final penumbraAlpha = (0x24 * (1.0 - jumpHeight * 0.018)).clamp(4, 0x24).toInt();
    final penumbraPaint = Paint()
      ..color = PokoLight.penumbra.withValues(alpha: penumbraAlpha / 255)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx, groundY), width: penumbraWidth, height: penumbraHeight),
      penumbraPaint,
    );

    // 2. 本影接触暗核 (Warm Contact Umbra) - 赋予猫爪与地面紧实有力的物理贴地感，跳跃腾空时自然淡化散开
    final umbraWidth = 90.0 * scale;
    final umbraHeight = 12.0 * scale;
    final umbraAlpha = (0x3A * (1.0 - jumpHeight * 0.032)).clamp(0, 0x3A).toInt();
    if (umbraAlpha > 0) {
      final umbraPaint = Paint()
        ..color = PokoLight.umbra.withValues(alpha: umbraAlpha / 255)
        ..style = PaintingStyle.fill;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(center.dx, groundY + 1.0), width: umbraWidth, height: umbraHeight),
        umbraPaint,
      );
    }
  }

  void _drawTail(Canvas canvas, SkinConfig skin) {
    // ⚠️ 尾巴必须永远拖在**身后**（与朝向相反的一侧）。
    //
    // 波可是正面朝向的，整只猫里唯一能表达"朝哪边"的就是尾巴的位置 ——
    // 尾巴在哪边，就读成"屁股朝哪边"。以前尾巴和朝向画在**同一侧**，
    // 于是波可去啃左边的猫草、去磨右边的猫抓柱时，尾巴正好压在那件家具上，
    // 看起来就是"屁股对着家具"，非常出戏。
    //
    // 这里对尾巴做一次局部水平镜像（绕猫身中心），让它始终待在反方向：
    // 朝左时尾巴在右，朝右时尾巴在左 —— 符合"尾巴拖在身后"的直觉。
    canvas.save();
    canvas.scale(-1, 1);

    if (state == 'HAPPY_SPIN') {
      // 尾巴始终甩在屁股朝外的那一侧（此处已是镜像坐标系，符号取反）
      canvas.translate(-math.sin(_spinOrbit) * 10.0 * _spinChase, 0.0);
    }

    // 尾巴摆动速率：真实猫尾双正弦波涟漪摆动；若炸毛则受惊高频电波震颤 (Puffed tail tremor)
    double tailWag;
    if (isTailPuffed) {
      tailWag = math.sin(animTime * 35.0) * 16.0;
    } else if (state == 'SIT_WAG_TAIL') {
      tailWag = math.sin(animTime * 9.0) * 36.0 + math.sin(animTime * 18.0) * 8.0;
    } else if (state == 'STRETCH_YAWN' || state == 'CAT_STRETCH') {
      tailWag = -16.0 + math.sin(animTime * 14.0) * 6.0;
    } else if (state == 'DANGLING' || state == 'DRAGGING') {
      // 悬空时尾巴受自然重力垂直下垂微摆
      tailWag = math.sin(animTime * 4.0) * 8.0;
    } else if (state == 'ROLL_ON_BACK' || state == 'BUNNY_KICKS') {
      // 肚皮朝天时尾巴在侧边轻拍地面
      tailWag = 20.0 + math.sin(animTime * 6.0) * 10.0;
    } else if (state == 'SPRINT') {
      // 全速冲刺时尾巴向后舒展
      tailWag = -26.0 + math.sin(animTime * 24.0) * 6.0;
    } else if (state == 'HAPPY_SPIN') {
      // 追尾时尾巴跟着步频甩；预备阶段单独慢慢挑逗
      tailWag = math.sin(_spinOrbit * 6.0) * 12.0 * _spinChase +
          math.sin(animTime * 9.0) * 6.0 * (1.0 - _spinChase);
    } else if (state == 'KNEADING_BISCUITS') {
      // 踩奶时尾尖微翘并惬意小幅颤动
      tailWag = 14.0 + math.sin(animTime * 6.5) * 8.0;
    } else if (state == 'WALK') {
      // 漫步巡视时尾巴轻快随动
      tailWag = 8.0 + math.sin(animTime * 10.0) * 16.0;
    } else {
      // IDLE 待机：轻缓而有韧性的猫尾涟漪摆动 (避免机械单摆)
      tailWag = math.sin(animTime * 1.6) * 14.0 + math.sin(animTime * 3.2) * 4.5;
    }

    final isLonghair = (skin.id == 'cat_ragdoll' || skin.id == 'cat_persian_white' || skin.id == 'cat_maine_coon' || skin.id == 'cat_sakura_peach');
    final isSleek = (skin.id == 'cat_siamese' || skin.id == 'cat_black' || skin.id == 'cat_tuxedo');
    final isOtter = (skin.id == 'cat_british_blue' || skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded');
    final isRinged = (skin.id == 'cat_orange' || skin.id == 'cat_american_tabby');

    // 尾巴粗细形态：长毛大羽毛尾 (24) vs 粗圆水獭尾 (19) vs 纤细鞭尾 (9) vs 标准 (14)
    // 炸毛时尾巴瞬时膨大 1.65 倍！
    final double baseTailWidth;
    if (isLonghair) {
      baseTailWidth = 24.0;
    } else if (isOtter) {
      baseTailWidth = 19.0;
    } else if (isSleek) {
      baseTailWidth = 9.0;
    } else {
      baseTailWidth = 14.0;
    }
    final tailWidth = isTailPuffed ? (baseTailWidth * 1.65) : baseTailWidth;

    final tailColor = (skin.id == 'cat_siamese')
        ? Color(skin.secondaryColor)
        : ((skin.id == 'cat_tuxedo') ? const Color(0xFF1E293B) : Color(skin.primaryColor));
    final tailPaint = Paint()
      ..color = tailColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = tailWidth
      ..strokeCap = StrokeCap.round;

    final path = Path();
    if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴：尾巴从屁股甩出来、绕着身体外侧卷向身前，尾尖在身侧摇晃挑逗。
      // 背身时它离镜头最近、画在最上层，所以不能横穿整个后背（那样看着像贴在背上）。
      path.moveTo(25, 42);
      path.cubicTo(54 + tailWag * 0.3, 24, 40 + tailWag, -2, 12 + tailWag * 0.7, 6);
    } else if (state == 'STRETCH_YAWN') {
      // 伸懒腰时尾巴向上翘直
      path.moveTo(25, 45);
      path.cubicTo(45, 10, 48, -35, 40 + tailWag, -65);
    } else {
      path.moveTo(25, 45);
      path.cubicTo(55, 35, 65 + tailWag, -5, 52 + tailWag, -25);
    }
    final tailOutlinePaint = Paint()
      ..color = _storybookInkColor(skin.id, alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = tailWidth + 4.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, tailOutlinePaint);
    canvas.drawPath(path, tailPaint);

    // 炸毛微互动：沿尾巴向外爆出软萌锯齿毛刺 (Spiky Bristles)
    if (isTailPuffed) {
      final bristlePaint = Paint()
        ..color = tailColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      final bristles = [
        (const Offset(30, 42), const Offset(16, 48)),
        (const Offset(38, 34), const Offset(54, 40)),
        (const Offset(44, 24), const Offset(26, 18)),
        (Offset(50 + tailWag * 0.3, 12), Offset(68 + tailWag * 0.3, 18)),
        (Offset(55 + tailWag * 0.5, 0), Offset(38 + tailWag * 0.5, -6)),
        (Offset(56 + tailWag * 0.7, -12), Offset(74 + tailWag * 0.7, -8)),
        (Offset(52 + tailWag * 0.9, -22), Offset(36 + tailWag * 0.9, -30)),
        (Offset(52 + tailWag, -25), Offset(64 + tailWag, -35)),
      ];
      for (final b in bristles) {
        canvas.drawLine(b.$1, b.$2, bristlePaint);
      }
    }

    // 1. 布偶猫 & 临清狮子猫：大蓬松羽毛长毛层次
    if (isLonghair) {
      final fluffPaint = Paint()
        ..color = Color(skin.primaryColor)
        ..style = PaintingStyle.fill;
      // 沿尾巴外侧增加 2 簇蓬松羽毛波浪
      final f1 = Path()
        ..moveTo(48, 22)
        ..quadraticBezierTo(72 + tailWag * 0.4, 20, 62 + tailWag * 0.6, 5)
        ..close();
      canvas.drawPath(f1, fluffPaint);

      final f2 = Path()
        ..moveTo(56 + tailWag * 0.5, 8)
        ..quadraticBezierTo(80 + tailWag * 0.8, -8, 62 + tailWag * 0.9, -20)
        ..close();
      canvas.drawPath(f2, fluffPaint);
    }

    // 2. 中华大橘 & 美短银虎斑：环形条纹尾巴 (4 道深色环形斑纹)
    if (isRinged) {
      final ringPaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(35, 36), const Offset(47, 44), ringPaint);
      canvas.drawLine(const Offset(46, 22), const Offset(58, 28), ringPaint);
      canvas.drawLine(Offset(55 + tailWag * 0.5, 6), Offset(66 + tailWag * 0.5, 11), ringPaint);
      canvas.drawLine(Offset(53 + tailWag * 0.8, -12), Offset(62 + tailWag * 0.8, -8), ringPaint);
    }

    // 尾巴尖端重点色
    final Color tipCol;
    if (skin.id == 'cat_tuxedo') {
      tipCol = Colors.white;
    } else if (skin.id == 'cat_siamese' || skin.id == 'cat_ragdoll' || skin.id == 'cat_calico' || skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded' || skin.id == 'cat_maine_coon') {
      tipCol = Color(skin.secondaryColor);
    } else if (skin.id == 'cat_sakura_peach') {
      tipCol = const Color(0xFFF472B6);
    } else {
      tipCol = Color(skin.primaryColor);
    }
    final tipPaint = Paint()
      ..color = tipCol
      ..style = PaintingStyle.fill;

    final tipOffset = (state == 'HAPPY_SPIN')
        ? Offset(-6 + tailWag * 0.7, -6)
        : ((state == 'STRETCH_YAWN' || state == 'CAT_STRETCH')
            ? Offset(38 + tailWag, -70)
            : ((state == 'DANGLING' || state == 'DRAGGING')
                ? Offset(26 + tailWag, 28)
                : Offset(52 + tailWag, -25)));
    final double tipRadius = isLonghair ? 12.0 : (isOtter ? 9.5 : (isSleek ? 4.5 : 7.0));
    canvas.drawCircle(
      tipOffset,
      tipRadius + 1.8,
      Paint()..color = _storybookInkColor(skin.id, alpha: 0.62),
    );
    canvas.drawCircle(tipOffset, tipRadius, tipPaint);

    canvas.restore(); // 结束尾巴的局部镜像
  }

  void _drawBody(Canvas canvas, SkinConfig skin, {bool isBackView = false}) {
    final cache = _getBodyCache(skin);

    // 3D 体积光影着色 + 边缘柔和轮廓 + 逆光绒毛流光 + 下巴环境遮蔽阴影（按品种缓存复用）
    canvas.drawOval(cache.bodyRect, cache.bodyPaint);
    canvas.drawOval(cache.bodyRect, cache.borderPaint);
    canvas.drawOval(cache.bodyRect, cache.rimPaint);
    canvas.drawOval(cache.chinOcclusionRect, cache.chinOcclusionPaint);

    // 如果处于 3D 旋转后背视角：呈现脊背虎斑/背部花纹，隐藏前腹白毛
    if (isBackView) {
      // 追尾转身：背部花纹从身体另一侧滑入，转到正背时完全展开
      canvas.save();
      canvas.translate(math.sin(_spinOrbit) * 16.0, cache.bodyY);
      canvas.scale(((-math.cos(_spinOrbit) - 0.06) / 0.94).clamp(0.001, 1.0), 1.0);
      canvas.translate(0.0, -cache.bodyY);
      if (skin.id == 'cat_american_tabby' || skin.id == 'cat_orange') {
        final spinePaint = Paint()
          ..color = Color(skin.secondaryColor)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-18, 18), const Offset(18, 18), spinePaint);
        canvas.drawLine(const Offset(-22, 30), const Offset(22, 30), spinePaint);
        canvas.drawLine(const Offset(-18, 42), const Offset(18, 42), spinePaint);
      } else if (skin.id == 'cat_calico') {
        final patchOrange = Paint()..color = Color(skin.secondaryColor);
        canvas.drawOval(Rect.fromCenter(center: const Offset(-18, 28), width: 32, height: 24), patchOrange);
        final patchBlack = Paint()..color = const Color(0xFF1E293B);
        canvas.drawOval(Rect.fromCenter(center: const Offset(16, 38), width: 28, height: 22), patchBlack);
      } else if (skin.id == 'cat_siamese') {
        final backShade = Paint()..color = const Color(0x228D6E63);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 32), width: 50, height: 40), backShade);
      }
      canvas.restore();
      return;
    }

    // 追尾转身：前腹花纹沿身体曲面滑向转头方向，转到侧身时收窄消失
    canvas.save();
    canvas.translate(-math.sin(_spinOrbit) * 16.0, cache.bodyY);
    canvas.scale(((math.cos(_spinOrbit) - 0.06) / 0.94).clamp(0.001, 1.0), 1.0);
    canvas.translate(0.0, -cache.bodyY);

    // 1. 中华大橘：软萌大肚子浅色区域 + 侧腹经典橘红虎斑条纹
    if (skin.id == 'cat_orange') {
      final bellyPaint = Paint()..color = const Color(0xFFFFF7ED);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 44), width: 76, height: 48),
        bellyPaint,
      );
      final flankStripePaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(30, 20), const Offset(50, 28), flankStripePaint);
      canvas.drawLine(const Offset(26, 30), const Offset(48, 38), flankStripePaint);
      canvas.drawLine(const Offset(22, 40), const Offset(44, 48), flankStripePaint);
    }

    // 2. 美短银虎斑：侧身经典大理石回旋涡流条纹
    if (skin.id == 'cat_american_tabby') {
      final tabbyPaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      final swirlPath = Path()
        ..moveTo(26, 20)
        ..cubicTo(48, 22, 52, 42, 34, 46)
        ..cubicTo(20, 50, 18, 32, 30, 32);
      canvas.drawPath(swirlPath, tabbyPaint);
      canvas.drawLine(const Offset(-32, 22), const Offset(-46, 32), tabbyPaint);
      canvas.drawLine(const Offset(-28, 34), const Offset(-42, 44), tabbyPaint);
    }

    // 3. 中华三花：温柔日系软杏 + 暖灰斑
    if (skin.id == 'cat_calico') {
      final orangePatch = Paint()..color = const Color(0xFFFF9E7D);
      canvas.drawOval(Rect.fromCenter(center: const Offset(26, 26), width: 34, height: 26), orangePatch);
      final blackPatch = Paint()..color = const Color(0xFF64748B).withValues(alpha: 0.85);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-24, 34), width: 28, height: 22), blackPatch);
    }

    // 3.1 黑白奶牛猫：笔挺雪白燕尾衬衣胸脯
    if (skin.id == 'cat_tuxedo') {
      final bibPaint = Paint()..color = Colors.white;
      final bibPath = Path()
        ..moveTo(-18, 12)
        ..quadraticBezierTo(-32, 28, -20, 50)
        ..quadraticBezierTo(0, 60, 20, 50)
        ..quadraticBezierTo(32, 28, 18, 12)
        ..close();
      canvas.drawPath(bibPath, bibPaint);
    }

    // 3.2 金渐层 & 银渐层：柔和雪白软萌肚腹
    if (skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded') {
      final bibPaint = Paint()..color = const Color(0xFFFFFDF8);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 42), width: 68, height: 46), bibPaint);
    }

    // 3.3 森林缅因猫：侧身森林野性斑纹
    if (skin.id == 'cat_maine_coon') {
      final stripePaint = Paint()
        ..color = Color(skin.secondaryColor).withValues(alpha: 0.60)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(28, 22), const Offset(48, 30), stripePaint);
      canvas.drawLine(const Offset(24, 34), const Offset(45, 42), stripePaint);
      canvas.drawLine(const Offset(-28, 22), const Offset(-48, 30), stripePaint);
      canvas.drawLine(const Offset(-24, 34), const Offset(-45, 42), stripePaint);
    }

    // 3.4 樱花蜜桃猫：柔粉蜜桃大肚腩
    if (skin.id == 'cat_sakura_peach') {
      final peachPaint = Paint()..color = const Color(0xFFFFEEF4);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 42), width: 64, height: 44), peachPaint);
    }

    // 4. 布偶猫 & 临清狮子猫 & 缅因猫 & 樱花猫：华丽蓬松胸毛领圈 (Lush Fluffy Chest Mane / Bib)
    if (skin.id == 'cat_ragdoll' || skin.id == 'cat_persian_white' || skin.id == 'cat_maine_coon' || skin.id == 'cat_sakura_peach') {
      final manePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final maneShade = Paint()
        ..color = const Color(0x18000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;

      final manePath = Path()
        ..moveTo(-26, 10)
        ..quadraticBezierTo(-42, 24, -34, 36)
        ..quadraticBezierTo(-26, 48, -12, 46)
        ..quadraticBezierTo(0, 56, 12, 46)
        ..quadraticBezierTo(26, 48, 34, 36)
        ..quadraticBezierTo(42, 24, 26, 10)
        ..close();
      canvas.drawPath(manePath, manePaint);
      canvas.drawPath(manePath, maneShade);

      final ruffLine = Paint()
        ..color = const Color(0x22CBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(0, 22), const Offset(0, 48), ruffLine);
      canvas.drawLine(const Offset(-14, 26), const Offset(-10, 40), ruffLine);
      canvas.drawLine(const Offset(14, 26), const Offset(10, 40), ruffLine);
    }

    // 方向三：翻滚露肚皮与开心兔子蹬腿 (柔软棉花糖粉嫩大肚皮)
    if (state == 'ROLL_ON_BACK' || state == 'BUNNY_KICKS') {
      final bellyHighlight = Paint()..color = const Color(0xFFFFFBEB);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 36), width: 72, height: 50),
        bellyHighlight,
      );
      final bellyGlow = Paint()..color = const Color(0xFFFDE2E4).withValues(alpha: 0.7);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 38), width: 44, height: 32),
        bellyGlow,
      );
    }

    canvas.restore(); // 结束前腹花纹转身滑动
  }

  /// 用「按标准头部位置缓存好的着色器」画头部形状。
  ///
  /// 着色器是按标准头部中心 (0,-18) 建好并缓存的。脑袋会随动作挪动，
  /// 如果跟着重建渐变，每帧都要新建原生 ui.Gradient；这里改成平移画布、
  /// 画同一个着色器，画面完全一致，但不再有每帧的原生对象分配。
  void _drawHeadShape(Canvas canvas, Rect rect, Paint paint, Offset headCenter) {
    final shift = Offset(-headCenter.dx, -headCenter.dy - 18.0);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy + 18.0);
    canvas.drawOval(rect.shift(shift), paint);
    canvas.restore();
  }

  void _drawHeadPath(Canvas canvas, Path path, Paint paint, Offset headCenter) {
    final shift = Offset(-headCenter.dx, -headCenter.dy - 18.0);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy + 18.0);
    canvas.drawPath(path.shift(shift), paint);
    canvas.restore();
  }

  void _drawHead(Canvas canvas, SkinConfig skin, {bool isBackView = false, double featureShiftX = 0.0}) {
    canvas.save();

    Offset headCenter = const Offset(0, -18);

    if (isPurring) {
      // 挠下巴呼噜：下巴舒展向上仰，闭眼享受
      headCenter = const Offset(0, -22);
      canvas.rotate(-0.06);
    } else if (state == 'IDLE') {
      // 待机时灵动微倾斜与自然呼吸探视 (好奇微歪头，灵动机敏)
      final subtleTilt = math.sin(animTime * 0.7) * 0.035;
      canvas.rotate(subtleTilt);
      headCenter = Offset(math.sin(animTime * 0.6) * 1.6, -18 + math.cos(animTime * 1.2) * 0.8);
    } else if (state == 'TILT_HEAD') {
      // 歪头卖萌特技 (头部灵巧倾斜 18度)
      canvas.rotate(0.32 * math.sin(animTime * 3.5));
    } else if (state == 'LOOK_AROUND') {
      // 四处巡视时头部左右探视
      headCenter = Offset(math.sin(animTime * 2.5) * 8.0, -18);
    } else if (state == 'DOZE_OFF') {
      // 打瞌睡点头
      final nodAngle = math.max(0.0, math.sin(animTime * 2.0)) * 0.18;
      canvas.rotate(nodAngle);
    } else if (state == 'WALK') {
      // 漫步时头部延迟一拍的跟随点动 (Follow-through Head Bob)，更有活物灵动感
      final headBob = -math.sin(animTime * 10.0 - 0.65).abs() * 2.8;
      canvas.rotate(math.sin(animTime * 10.0 - 0.5) * 0.035);
      headCenter = Offset(1.5, -18 + headBob);
    } else if (state == 'SPRINT') {
      // 冲刺时小脑袋微前探压低，盯紧前方目标
      canvas.rotate(0.06);
      headCenter = Offset(4.0, -15 + math.sin(animTime * 24.0 - 0.6) * 2.0);
    } else if (state == 'DANGLING' || state == 'DRAGGING') {
      // 被拎起时脑袋微微缩起晃动，呆萌可爱
      canvas.rotate(math.sin(animTime * 4.5) * 0.05);
      headCenter = Offset(0, -16 + math.sin(animTime * 4.0) * 1.2);
    } else if (state == 'PLAY_YARN') {
      // 专注盯球：小脑瓜灵巧低头并随爪爪扑球节奏微幅歪头注视
      final yarnHeadTilt = math.sin(animTime * 7.0) * 0.08;
      canvas.rotate(yarnHeadTilt);
      headCenter = Offset(math.sin(animTime * 7.0) * 1.5, -15);
    } else if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴：脑袋始终拧向圆心内侧、压低盯住自己的尾巴尖
      headCenter = Offset(_spinHeadSin * 10.0, -14.0);
      canvas.rotate(_spinHeadSin * 0.12 * _spinChase);
    }

    // 探身朝向家具（猫草 / 猫抓柱）：头往朝向前方偏过去，并随之侧倾。
    // 局部 +X 恒等于朝向前方，所以这一段对"朝左啃草"和"朝右磨爪"同时生效。
    if (focusLean > 0) {
      canvas.rotate(0.13 * focusLean);
      headCenter = Offset(
        headCenter.dx + 17.0 * focusLean,
        headCenter.dy + 9.0 * focusLean,
      );
    }

    // 耳朵绘制：每 5.5 秒自然机敏抖耳，摸头时高频微颤，触摸单耳独立高频弹颤
    final earCycle = animTime % 5.5;
    double earTwitch = 0.0;
    if (twitchEar != null) {
      earTwitch = math.sin(animTime * 35.0) * 6.5;
    } else if (petProgress > 0) {
      earTwitch = math.sin(animTime * 22.0) * 3.5;
    } else if (earCycle > 4.8 && earCycle < 5.15) {
      earTwitch = math.sin(animTime * 30.0) * 4.0;
    }
    final leftTwitch = (twitchEar == 'RIGHT') ? 0.0 : earTwitch;
    final rightTwitch = (twitchEar == 'LEFT') ? 0.0 : earTwitch;

    if (state == 'HAPPY_SPIN') {
      // 转头时脑袋按球面横向压缩：越接近侧脸越窄，配合五官滑动才像真的转过去
      final squash = 1.0 - 0.14 * math.sin(_spinOrbit).abs() * _spinChase;
      canvas.translate(headCenter.dx, headCenter.dy);
      canvas.scale(squash, 1.0);
      canvas.translate(-headCenter.dx, -headCenter.dy);
    }

    _drawEars(canvas, skin, headCenter, leftTwitch, rightTwitch, isBackView: isBackView);

    // 脑袋轮廓：不同品种差异化骨骼形态 (包子脸发腮 / 东方楔形V脸 / 长毛侧脸爆毛 / 橘猫大圆脸)
    final headBounds = Rect.fromCenter(center: headCenter, width: 136, height: 110);
    final headCache = _getHeadCache(skin);
    final headPaint = headCache.headPaint;
    final headOutlinePaint = Paint()
      ..color = _storybookInkColor(skin.id)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeJoin = StrokeJoin.round;

    if (skin.id == 'cat_british_blue' || skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded') {
      // 英短蓝猫/金渐层/银渐层经典“包子脸”大发腮！
      final chubbyRect = Rect.fromCenter(center: headCenter, width: 128, height: 92);
      final leftJowl = Rect.fromCenter(center: Offset(headCenter.dx - 48, headCenter.dy + 14), width: 38, height: 38);
      final rightJowl = Rect.fromCenter(center: Offset(headCenter.dx + 48, headCenter.dy + 14), width: 38, height: 38);
      final chinRect = Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy + 34), width: 52, height: 20);
      canvas.drawOval(leftJowl, headOutlinePaint);
      canvas.drawOval(rightJowl, headOutlinePaint);
      canvas.drawOval(chinRect, headOutlinePaint);
      canvas.drawOval(chubbyRect, headOutlinePaint);
      _drawHeadShape(canvas, chubbyRect, headPaint, headCenter);
      _drawHeadShape(canvas, leftJowl, headPaint, headCenter);
      _drawHeadShape(canvas, rightJowl, headPaint, headCenter);
      _drawHeadShape(canvas, chinRect, headPaint, headCenter);
    } else if (skin.id == 'cat_siamese') {
      // 暹罗猫东方楔形 V 脸 (Sleek Wedge Head - 尖锐贵气小下巴，无发腮)
      final wedgeHead = Path()
        ..moveTo(headCenter.dx - 48, headCenter.dy - 32)
        ..quadraticBezierTo(headCenter.dx, headCenter.dy - 36, headCenter.dx + 48, headCenter.dy - 32)
        ..cubicTo(headCenter.dx + 48, headCenter.dy - 10, headCenter.dx + 38, headCenter.dy + 18, headCenter.dx + 12, headCenter.dy + 38)
        ..quadraticBezierTo(headCenter.dx, headCenter.dy + 42, headCenter.dx - 12, headCenter.dy + 38)
        ..cubicTo(headCenter.dx - 38, headCenter.dy + 18, headCenter.dx - 48, headCenter.dy - 10, headCenter.dx - 48, headCenter.dy - 32)
        ..close();
      _drawHeadPath(canvas, wedgeHead, headPaint, headCenter);
      canvas.drawPath(wedgeHead, headOutlinePaint);
    } else if (skin.id == 'cat_ragdoll' || skin.id == 'cat_persian_white' || skin.id == 'cat_maine_coon' || skin.id == 'cat_sakura_peach') {
      // 布偶/临清狮子/缅因/樱花：仙气长毛侧脸飞毛 (Fluffy Cheek Tufts)
      final fluffyRect = Rect.fromCenter(center: headCenter, width: 114, height: 94);
      // 左侧脸颊 3 层飘逸向外爆出的长毛尖
      final leftTufts = Path()
        ..moveTo(headCenter.dx - 42, headCenter.dy - 8)
        ..quadraticBezierTo(headCenter.dx - 56, headCenter.dy - 7, headCenter.dx - 64, headCenter.dy - 1)
        ..quadraticBezierTo(headCenter.dx - 54, headCenter.dy + 4, headCenter.dx - 48, headCenter.dy + 8)
        ..quadraticBezierTo(headCenter.dx - 60, headCenter.dy + 11, headCenter.dx - 66, headCenter.dy + 16)
        ..quadraticBezierTo(headCenter.dx - 54, headCenter.dy + 21, headCenter.dx - 46, headCenter.dy + 24)
        ..quadraticBezierTo(headCenter.dx - 54, headCenter.dy + 28, headCenter.dx - 58, headCenter.dy + 30)
        ..quadraticBezierTo(headCenter.dx - 44, headCenter.dy + 36, headCenter.dx - 30, headCenter.dy + 38)
        ..close();
      final rightTufts = Path()
        ..moveTo(headCenter.dx + 42, headCenter.dy - 8)
        ..quadraticBezierTo(headCenter.dx + 56, headCenter.dy - 7, headCenter.dx + 64, headCenter.dy - 1)
        ..quadraticBezierTo(headCenter.dx + 54, headCenter.dy + 4, headCenter.dx + 48, headCenter.dy + 8)
        ..quadraticBezierTo(headCenter.dx + 60, headCenter.dy + 11, headCenter.dx + 66, headCenter.dy + 16)
        ..quadraticBezierTo(headCenter.dx + 54, headCenter.dy + 21, headCenter.dx + 46, headCenter.dy + 24)
        ..quadraticBezierTo(headCenter.dx + 54, headCenter.dy + 28, headCenter.dx + 58, headCenter.dy + 30)
        ..quadraticBezierTo(headCenter.dx + 44, headCenter.dy + 36, headCenter.dx + 30, headCenter.dy + 38)
        ..close();
      canvas.drawPath(leftTufts, headOutlinePaint);
      canvas.drawPath(rightTufts, headOutlinePaint);
      canvas.drawOval(fluffyRect, headOutlinePaint);
      _drawHeadShape(canvas, fluffyRect, headPaint, headCenter);
      _drawHeadPath(canvas, leftTufts, headPaint, headCenter);
      _drawHeadPath(canvas, rightTufts, headPaint, headCenter);
    } else if (skin.id == 'cat_orange') {
      // 中华大橘：暖融融大圆头
      final orangeRect = Rect.fromCenter(center: headCenter, width: 122, height: 98);
      _drawHeadShape(canvas, orangeRect, headPaint, headCenter);
      canvas.drawOval(orangeRect, headOutlinePaint);
    } else {
      // 标准圆润大脑袋
      final stdRect = Rect.fromCenter(center: headCenter, width: 116, height: 96);
      _drawHeadShape(canvas, stdRect, headPaint, headCenter);
      canvas.drawOval(stdRect, headOutlinePaint);
    }

    // 额头缎面微光 (Forehead Silk Sheen - 模拟光线在额穹的柔润高光)
    final foreheadGlowRect = Rect.fromCenter(
      center: Offset(headCenter.dx - 6, headCenter.dy - 18),
      width: 52,
      height: 24,
    );
    _drawHeadShape(canvas, foreheadGlowRect, headCache.foreheadGlowPaint, headCenter);

    // 头部轮廓柔和微绒光 (Head Silhouette Rim Glow - 逼真绒毛微光层)
    _drawHeadShape(canvas, headBounds, headCache.headRimPaint, headCenter);

    // 脑袋斑纹与皮肤特色 (三花/橘猫/暹罗/布偶/美短/奶牛/金渐层/银渐层/缅因/樱花)
    if (skin.id == 'cat_tuxedo') {
      final blazePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      // 洁白开脸八字鼻梁与白胡须口套 (White Blaze & Muzzle)
      final blazePath = Path()
        ..moveTo(headCenter.dx, headCenter.dy - 22)
        ..lineTo(headCenter.dx - 12, headCenter.dy + 8)
        ..quadraticBezierTo(headCenter.dx - 28, headCenter.dy + 18, headCenter.dx - 24, headCenter.dy + 38)
        ..quadraticBezierTo(headCenter.dx, headCenter.dy + 42, headCenter.dx + 24, headCenter.dy + 38)
        ..quadraticBezierTo(headCenter.dx + 28, headCenter.dy + 18, headCenter.dx + 12, headCenter.dy + 8)
        ..close();
      canvas.drawPath(blazePath, blazePaint);
    } else if (skin.id == 'cat_golden_shaded') {
      final goldShader = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE68A).withValues(alpha: 0.45),
            const Color(0xFFD97706).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy - 16), width: 64, height: 36));
      canvas.drawOval(Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy - 16), width: 64, height: 36), goldShader);
    } else if (skin.id == 'cat_silver_shaded') {
      final silverShader = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.65),
            const Color(0xFF94A3B8).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy - 16), width: 64, height: 36));
      canvas.drawOval(Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy - 16), width: 64, height: 36), silverShader);
    } else if (skin.id == 'cat_maine_coon') {
      final tabbyPaint = Paint()
        ..color = Color(skin.secondaryColor).withValues(alpha: 0.70)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      final mPath = Path()
        ..moveTo(headCenter.dx - 14, headCenter.dy - 34)
        ..lineTo(headCenter.dx - 7, headCenter.dy - 42)
        ..lineTo(headCenter.dx, headCenter.dy - 36)
        ..lineTo(headCenter.dx + 7, headCenter.dy - 42)
        ..lineTo(headCenter.dx + 14, headCenter.dy - 34);
      canvas.drawPath(mPath, tabbyPaint);
    } else if (skin.id == 'cat_sakura_peach') {
      final petalPaint = Paint()
        ..color = const Color(0xFFF472B6).withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(headCenter.dx + 28, headCenter.dy - 24), 5.5, petalPaint);
      canvas.drawCircle(Offset(headCenter.dx + 35, headCenter.dy - 18), 4.0, petalPaint);
    } else if (skin.id == 'cat_calico') {
      final patchPaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.fill;
      final patchPath = Path()
        ..moveTo(headCenter.dx + 10, headCenter.dy - 48)
        ..quadraticBezierTo(headCenter.dx + 48, headCenter.dy - 35, headCenter.dx + 45, headCenter.dy - 5)
        ..quadraticBezierTo(headCenter.dx + 25, headCenter.dy - 20, headCenter.dx + 10, headCenter.dy - 48);
      canvas.drawPath(patchPath, patchPaint);
    } else if (skin.id == 'cat_orange') {
      // 橘猫额头活力虎斑 M 纹
      final stripePaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(headCenter.dx - 12, headCenter.dy - 42), Offset(headCenter.dx - 4, headCenter.dy - 26), stripePaint);
      canvas.drawLine(Offset(headCenter.dx, headCenter.dy - 45), Offset(headCenter.dx, headCenter.dy - 25), stripePaint);
      canvas.drawLine(Offset(headCenter.dx + 12, headCenter.dy - 42), Offset(headCenter.dx + 4, headCenter.dy - 26), stripePaint);
    } else if (skin.id == 'cat_siamese') {
      // 暹罗猫经典重点色渐变面罩
      final maskPaint = Paint()
        ..color = Color(skin.secondaryColor).withValues(alpha: 0.90)
        ..style = PaintingStyle.fill;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(headCenter.dx, headCenter.dy + 8), width: 56, height: 44),
        maskPaint,
      );
    } else if (skin.id == 'cat_ragdoll') {
      // 布偶猫经典海豹双色八字开脸面罩
      final maskPaint = Paint()
        ..color = Color(skin.secondaryColor).withValues(alpha: 0.88)
        ..style = PaintingStyle.fill;
      // 左侧面罩 (围绕左眼与左脸颊)
      final leftMask = Path()
        ..moveTo(headCenter.dx - 6, headCenter.dy - 42)
        ..lineTo(headCenter.dx - 46, headCenter.dy - 24)
        ..quadraticBezierTo(headCenter.dx - 54, headCenter.dy + 12, headCenter.dx - 32, headCenter.dy + 32)
        ..quadraticBezierTo(headCenter.dx - 20, headCenter.dy + 16, headCenter.dx - 14, headCenter.dy - 8)
        ..close();
      canvas.drawPath(leftMask, maskPaint);
      // 右侧面罩 (对称围绕右眼与右脸颊)
      final rightMask = Path()
        ..moveTo(headCenter.dx + 6, headCenter.dy - 42)
        ..lineTo(headCenter.dx + 46, headCenter.dy - 24)
        ..quadraticBezierTo(headCenter.dx + 54, headCenter.dy + 12, headCenter.dx + 32, headCenter.dy + 32)
        ..quadraticBezierTo(headCenter.dx + 20, headCenter.dy + 16, headCenter.dx + 14, headCenter.dy - 8)
        ..close();
      canvas.drawPath(rightMask, maskPaint);
    } else if (skin.id == 'cat_american_tabby') {
      // 美短银虎斑额头经典 M 纹与脸颊鱼骨纹
      final tabbyPaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final mPath = Path()
        ..moveTo(headCenter.dx - 15, headCenter.dy - 36)
        ..lineTo(headCenter.dx - 8, headCenter.dy - 44)
        ..lineTo(headCenter.dx, headCenter.dy - 37)
        ..lineTo(headCenter.dx + 8, headCenter.dy - 44)
        ..lineTo(headCenter.dx + 15, headCenter.dy - 36);
      canvas.drawPath(mPath, tabbyPaint);

      // 脸颊两道帅气鱼骨斑纹
      canvas.drawLine(Offset(headCenter.dx - 30, headCenter.dy + 2), Offset(headCenter.dx - 48, headCenter.dy - 1), tabbyPaint);
      canvas.drawLine(Offset(headCenter.dx - 28, headCenter.dy + 9), Offset(headCenter.dx - 45, headCenter.dy + 8), tabbyPaint);
      canvas.drawLine(Offset(headCenter.dx + 30, headCenter.dy + 2), Offset(headCenter.dx + 48, headCenter.dy - 1), tabbyPaint);
      canvas.drawLine(Offset(headCenter.dx + 28, headCenter.dy + 9), Offset(headCenter.dx + 45, headCenter.dy + 8), tabbyPaint);
    }

    // 如果处于 3D 旋转后背视角：呈现后脑勺斑纹与帽子，隐去面部五官！
    if (isBackView) {
      if (skin.id == 'cat_american_tabby' || skin.id == 'cat_orange') {
        final stripePaint = Paint()
          ..color = Color(skin.secondaryColor).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(headCenter.dx - 14, headCenter.dy - 22), Offset(headCenter.dx + 14, headCenter.dy - 22), stripePaint);
        canvas.drawLine(Offset(headCenter.dx - 18, headCenter.dy - 12), Offset(headCenter.dx + 18, headCenter.dy - 12), stripePaint);
        canvas.drawLine(Offset(headCenter.dx - 12, headCenter.dy - 2), Offset(headCenter.dx + 12, headCenter.dy - 2), stripePaint);
      } else if (skin.id == 'cat_calico') {
        final patchPaint = Paint()..color = Color(skin.secondaryColor);
        canvas.drawOval(Rect.fromCenter(center: Offset(headCenter.dx - 16, headCenter.dy - 10), width: 26, height: 18), patchPaint);
      }
      _drawHeadDecorations(canvas, headCenter);
      canvas.restore();
      return;
    }

    // 正面视角：五官沿 3D 球形头面轻柔滑动
    final faceCenter = Offset(headCenter.dx + featureShiftX, headCenter.dy);

    // 追尾转身：五官整体横向收窄，转到侧脸时收成一条线并滑出视野，
    // 之后由后脑勺接管 —— 正背面之间不再有硬切换
    final double faceYawScale = (state == 'HAPPY_SPIN')
        ? ((_spinHeadCos - 0.06) / 0.94).clamp(0.0, 1.0)
        : 1.0;
    canvas.save();
    canvas.translate(faceCenter.dx, faceCenter.dy);
    canvas.scale(faceYawScale < 0.001 ? 0.001 : faceYawScale, 1.0);
    canvas.translate(-faceCenter.dx, -faceCenter.dy);

    // 腮红 (日系手绘柔雾桃粉腮红：慢眨眼/抚摸/开心时红晕更饱满)
    final blushOpacity = (isSlowBlink || petProgress > 0 || state == 'HAPPY_SPIN' || state == 'KNEADING_BISCUITS') ? 0.52 : 0.28;
    for (final side in const [-1.0, 1.0]) {
      final blushRect = Rect.fromCenter(
        center: Offset(faceCenter.dx + side * 35, faceCenter.dy + 14),
        width: 22,
        height: 13,
      );
      final blushPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF8FA3).withValues(alpha: blushOpacity),
            const Color(0xFFFF8FA3).withValues(alpha: 0.0),
          ],
        ).createShader(blushRect);
      canvas.drawOval(blushRect, blushPaint);
    }

    // 眼睛与瞳孔
    _drawEyes(canvas, skin, faceCenter);

    // 鼻子与小嘴
    _drawNoseAndMouth(canvas, faceCenter);

    // 胡须
    _drawWhiskers(canvas, skin, faceCenter);

    // 面部配饰 (黑框眼镜、酷炫墨镜、极客全息战术目镜)
    _drawFaceDecorations(canvas, faceCenter);

    canvas.restore(); // 结束五官转身压缩

    // 头部帽子配饰 (随头部呼吸与歪头动态联动)
    _drawHeadDecorations(canvas, headCenter);

    canvas.restore();
  }

  void _drawEars(Canvas canvas, SkinConfig skin, Offset headCenter, double leftTwitch, double rightTwitch, {bool isBackView = false}) {
    final isPointCat = skin.id == 'cat_ragdoll' || skin.id == 'cat_siamese';

    void drawLeft(void Function() drawBlock) {
      canvas.save();
      if (isAirplaneEars) {
        final pivot = Offset(headCenter.dx - 32, headCenter.dy - 20);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(-0.46);
        canvas.scale(1.16, 0.64);
        canvas.translate(-pivot.dx, -pivot.dy);
      }
      drawBlock();
      canvas.restore();
    }

    void drawRight(void Function() drawBlock) {
      canvas.save();
      if (isAirplaneEars) {
        final pivot = Offset(headCenter.dx + 32, headCenter.dy - 20);
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(0.46);
        canvas.scale(1.16, 0.64);
        canvas.translate(-pivot.dx, -pivot.dy);
      }
      drawBlock();
      canvas.restore();
    }

    // 辅助创建耳内透光血色渐变
    Paint createInnerEarPaint(Rect bounds, {bool isSiamese = false}) {
      if (isSiamese) {
        return Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFF3E2723), Color(0xFF5D4037), Color(0xFF795548)],
          ).createShader(bounds);
      }
      return Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Color(0xFFFB7185), // 耳根深处微血管血色
            Color(0xFFF472B6), // 耳廓饱满嫩粉
            Color(0xFFFFD5DC), // 耳尖薄软骨透光暖桃粉
          ],
          stops: [0.0, 0.5, 1.0],
        ).createShader(bounds);
    }

    // 1. 暹罗猫：超大尖立耳 (Giant Tall Bat Ears，耳根极宽，高耸挺立)
    if (skin.id == 'cat_siamese') {
      final earPaint = Paint()..color = Color(skin.secondaryColor);

      // 左耳：高耸尖锐
      drawLeft(() {
        final leftEar = Path()
          ..moveTo(headCenter.dx - 50, headCenter.dy - 22)
          ..lineTo(headCenter.dx - 54 + leftTwitch, headCenter.dy - 84)
          ..lineTo(headCenter.dx - 8, headCenter.dy - 36)
          ..close();
        canvas.drawPath(leftEar, earPaint);

        if (!isBackView) {
          final leftBounds = Rect.fromLTRB(headCenter.dx - 48, headCenter.dy - 72, headCenter.dx - 14, headCenter.dy - 24);
          final leftInner = Path()
            ..moveTo(headCenter.dx - 44, headCenter.dy - 24)
            ..lineTo(headCenter.dx - 48 + leftTwitch, headCenter.dy - 72)
            ..lineTo(headCenter.dx - 14, headCenter.dy - 36)
            ..close();
          canvas.drawPath(leftInner, createInnerEarPaint(leftBounds, isSiamese: true));

          // 亨利小囊折痕 (Henry's Pocket)
          final notchPaint = Paint()
            ..color = const Color(0x35000000)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx - 50, headCenter.dy - 28), Offset(headCenter.dx - 53, headCenter.dy - 33), notchPaint);
        }
      });

      // 右耳：高耸尖锐
      drawRight(() {
        final rightEar = Path()
          ..moveTo(headCenter.dx + 50, headCenter.dy - 22)
          ..lineTo(headCenter.dx + 54 - rightTwitch, headCenter.dy - 84)
          ..lineTo(headCenter.dx + 8, headCenter.dy - 36)
          ..close();
        canvas.drawPath(rightEar, earPaint);

        if (!isBackView) {
          final rightBounds = Rect.fromLTRB(headCenter.dx + 14, headCenter.dy - 72, headCenter.dx + 48, headCenter.dy - 24);
          final rightInner = Path()
            ..moveTo(headCenter.dx + 44, headCenter.dy - 24)
            ..lineTo(headCenter.dx + 48 - rightTwitch, headCenter.dy - 72)
            ..lineTo(headCenter.dx + 14, headCenter.dy - 36)
            ..close();
          canvas.drawPath(rightInner, createInnerEarPaint(rightBounds, isSiamese: true));

          // 亨利小囊折痕 (Henry's Pocket)
          final notchPaint = Paint()
            ..color = const Color(0x35000000)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx + 50, headCenter.dy - 28), Offset(headCenter.dx + 53, headCenter.dy - 33), notchPaint);
        }
      });
      return;
    }

    // 2. 英短蓝猫：圆头小短耳 (宽间距，耳尖圆润温厚)
    if (skin.id == 'cat_british_blue') {
      final earPaint = Paint()..color = Color(skin.primaryColor);

      // 左耳：小巧圆润
      drawLeft(() {
        final leftEar = Path()
          ..moveTo(headCenter.dx - 48, headCenter.dy - 20)
          ..quadraticBezierTo(headCenter.dx - 44 + leftTwitch, headCenter.dy - 56, headCenter.dx - 38 + leftTwitch, headCenter.dy - 54)
          ..lineTo(headCenter.dx - 16, headCenter.dy - 38)
          ..close();
        canvas.drawPath(leftEar, earPaint);

        if (!isBackView) {
          final leftBounds = Rect.fromLTRB(headCenter.dx - 42, headCenter.dy - 48, headCenter.dx - 22, headCenter.dy - 24);
          final leftInner = Path()
            ..moveTo(headCenter.dx - 42, headCenter.dy - 24)
            ..lineTo(headCenter.dx - 36 + leftTwitch, headCenter.dy - 48)
            ..lineTo(headCenter.dx - 22, headCenter.dy - 36)
            ..close();
          canvas.drawPath(leftInner, createInnerEarPaint(leftBounds));

          // 亨利小囊折痕 (Henry's Pocket)
          final notchPaint = Paint()
            ..color = const Color(0x30000000)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx - 47, headCenter.dy - 24), Offset(headCenter.dx - 50, headCenter.dy - 28), notchPaint);

          // 耳窝轻柔小微毛
          final microTuftPaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx - 32, headCenter.dy - 26), Offset(headCenter.dx - 38, headCenter.dy - 32), microTuftPaint);
          canvas.drawLine(Offset(headCenter.dx - 28, headCenter.dy - 28), Offset(headCenter.dx - 34, headCenter.dy - 36), microTuftPaint);
        }
      });

      // 右耳：小巧圆润
      drawRight(() {
        final rightEar = Path()
          ..moveTo(headCenter.dx + 48, headCenter.dy - 20)
          ..quadraticBezierTo(headCenter.dx + 44 - rightTwitch, headCenter.dy - 56, headCenter.dx + 38 - rightTwitch, headCenter.dy - 54)
          ..lineTo(headCenter.dx + 16, headCenter.dy - 38)
          ..close();
        canvas.drawPath(rightEar, earPaint);

        if (!isBackView) {
          final rightBounds = Rect.fromLTRB(headCenter.dx + 22, headCenter.dy - 48, headCenter.dx + 42, headCenter.dy - 24);
          final rightInner = Path()
            ..moveTo(headCenter.dx + 42, headCenter.dy - 24)
            ..lineTo(headCenter.dx + 36 - rightTwitch, headCenter.dy - 48)
            ..lineTo(headCenter.dx + 22, headCenter.dy - 36)
            ..close();
          canvas.drawPath(rightInner, createInnerEarPaint(rightBounds));

          // 亨利小囊折痕 (Henry's Pocket)
          final notchPaint = Paint()
            ..color = const Color(0x30000000)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx + 47, headCenter.dy - 24), Offset(headCenter.dx + 50, headCenter.dy - 28), notchPaint);

          // 耳窝轻柔小微毛
          final microTuftPaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(headCenter.dx + 32, headCenter.dy - 26), Offset(headCenter.dx + 38, headCenter.dy - 32), microTuftPaint);
          canvas.drawLine(Offset(headCenter.dx + 28, headCenter.dy - 28), Offset(headCenter.dx + 34, headCenter.dy - 36), microTuftPaint);
        }
      });
      return;
    }

    // 3. 中华三花 / 橘猫 / 美短 / 布偶 / 黑猫 / 临清狮子（圆润柔和日系手绘猫耳 + 暖棕描边）
    final leftEarBaseColor = (skin.id == 'cat_calico')
        ? const Color(0xFFE28743)
        : (isPointCat ? Color(skin.secondaryColor) : Color(skin.primaryColor));
    final rightEarBaseColor = (skin.id == 'cat_calico')
        ? const Color(0xFF1E293B)
        : (isPointCat ? Color(skin.secondaryColor) : Color(skin.primaryColor));
    final earOutlinePaint = Paint()
      ..color = _storybookInkColor(skin.id)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;

    // 左耳
    drawLeft(() {
      final leftEar = Path()
        ..moveTo(headCenter.dx - 46, headCenter.dy - 24)
        ..quadraticBezierTo(headCenter.dx - 49 + leftTwitch * 0.6, headCenter.dy - 58, headCenter.dx - 40 + leftTwitch, headCenter.dy - 63)
        ..quadraticBezierTo(headCenter.dx - 26 + leftTwitch * 0.4, headCenter.dy - 59, headCenter.dx - 12, headCenter.dy - 43)
        ..close();
      canvas.drawPath(leftEar, Paint()..color = leftEarBaseColor);
      canvas.drawPath(leftEar, earOutlinePaint);

      if (!isBackView) {
        final leftBounds = Rect.fromLTRB(headCenter.dx - 39, headCenter.dy - 55, headCenter.dx - 18, headCenter.dy - 28);
        final leftEarInner = Path()
          ..moveTo(headCenter.dx - 39, headCenter.dy - 28)
          ..quadraticBezierTo(headCenter.dx - 41 + leftTwitch * 0.7, headCenter.dy - 50, headCenter.dx - 35 + leftTwitch, headCenter.dy - 54)
          ..quadraticBezierTo(headCenter.dx - 26 + leftTwitch * 0.4, headCenter.dy - 51, headCenter.dx - 18, headCenter.dy - 41)
          ..close();
        canvas.drawPath(leftEarInner, createInnerEarPaint(leftBounds));

        // 基础耳窝微毛 (Base Ear Tufts)
        final microTuftPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.62)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(headCenter.dx - 30, headCenter.dy - 30), Offset(headCenter.dx - 36, headCenter.dy - 38), microTuftPaint);
        canvas.drawLine(Offset(headCenter.dx - 26, headCenter.dy - 32), Offset(headCenter.dx - 32, headCenter.dy - 42), microTuftPaint);
      }
    });

    // 右耳
    drawRight(() {
      final rightEar = Path()
        ..moveTo(headCenter.dx + 46, headCenter.dy - 24)
        ..quadraticBezierTo(headCenter.dx + 49 - rightTwitch * 0.6, headCenter.dy - 58, headCenter.dx + 40 - rightTwitch, headCenter.dy - 63)
        ..quadraticBezierTo(headCenter.dx + 26 - rightTwitch * 0.4, headCenter.dy - 59, headCenter.dx + 12, headCenter.dy - 43)
        ..close();
      canvas.drawPath(rightEar, Paint()..color = rightEarBaseColor);
      canvas.drawPath(rightEar, earOutlinePaint);

      if (!isBackView) {
        final rightBounds = Rect.fromLTRB(headCenter.dx + 18, headCenter.dy - 55, headCenter.dx + 39, headCenter.dy - 28);
        final rightEarInner = Path()
          ..moveTo(headCenter.dx + 39, headCenter.dy - 28)
          ..quadraticBezierTo(headCenter.dx + 41 - rightTwitch * 0.7, headCenter.dy - 50, headCenter.dx + 35 - rightTwitch, headCenter.dy - 54)
          ..quadraticBezierTo(headCenter.dx + 26 - rightTwitch * 0.4, headCenter.dy - 51, headCenter.dx + 18, headCenter.dy - 41)
          ..close();
        canvas.drawPath(rightEarInner, createInnerEarPaint(rightBounds));

        // 基础耳窝微毛 (Base Ear Tufts)
        final microTuftPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.62)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(headCenter.dx + 30, headCenter.dy - 30), Offset(headCenter.dx + 36, headCenter.dy - 38), microTuftPaint);
        canvas.drawLine(Offset(headCenter.dx + 26, headCenter.dy - 32), Offset(headCenter.dx + 32, headCenter.dy - 42), microTuftPaint);
      }
    });

    // 4. 布偶猫 & 临清狮子猫 & 樱花猫：耳内长长的仙气饰毛 (Wispy Ear Furnishings)
    if (skin.id == 'cat_ragdoll' || skin.id == 'cat_persian_white' || skin.id == 'cat_sakura_peach') {
      final furnishPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;

      // 左耳飘逸饰毛
      drawLeft(() {
        canvas.drawLine(
          Offset(headCenter.dx - 32, headCenter.dy - 34),
          Offset(headCenter.dx - 54 + leftTwitch * 0.4, headCenter.dy - 44),
          furnishPaint,
        );
        canvas.drawLine(
          Offset(headCenter.dx - 28, headCenter.dy - 30),
          Offset(headCenter.dx - 58 + leftTwitch * 0.4, headCenter.dy - 36),
          furnishPaint,
        );
        canvas.drawLine(
          Offset(headCenter.dx - 24, headCenter.dy - 26),
          Offset(headCenter.dx - 50 + leftTwitch * 0.4, headCenter.dy - 26),
          furnishPaint,
        );
      });

      // 右耳飘逸饰毛
      drawRight(() {
        canvas.drawLine(
          Offset(headCenter.dx + 32, headCenter.dy - 34),
          Offset(headCenter.dx + 54 - rightTwitch * 0.4, headCenter.dy - 44),
          furnishPaint,
        );
        canvas.drawLine(
          Offset(headCenter.dx + 28, headCenter.dy - 30),
          Offset(headCenter.dx + 58 - rightTwitch * 0.4, headCenter.dy - 36),
          furnishPaint,
        );
        canvas.drawLine(
          Offset(headCenter.dx + 24, headCenter.dy - 26),
          Offset(headCenter.dx + 50 - rightTwitch * 0.4, headCenter.dy - 26),
          furnishPaint,
        );
      });
    }

    // 5. 森林缅因猫：威风凛凛的猞猁耳尖羽 (Lynx Ear Tips)
    if (skin.id == 'cat_maine_coon') {
      final tuftPaint = Paint()
        ..color = Color(skin.secondaryColor)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;

      drawLeft(() {
        canvas.drawLine(Offset(headCenter.dx - 42 + leftTwitch, headCenter.dy - 64), Offset(headCenter.dx - 49 + leftTwitch, headCenter.dy - 78), tuftPaint);
        canvas.drawLine(Offset(headCenter.dx - 42 + leftTwitch, headCenter.dy - 64), Offset(headCenter.dx - 45 + leftTwitch, headCenter.dy - 82), tuftPaint);
        canvas.drawLine(Offset(headCenter.dx - 42 + leftTwitch, headCenter.dy - 64), Offset(headCenter.dx - 40 + leftTwitch, headCenter.dy - 77), tuftPaint);
      });

      drawRight(() {
        canvas.drawLine(Offset(headCenter.dx + 42 - rightTwitch, headCenter.dy - 64), Offset(headCenter.dx + 49 - rightTwitch, headCenter.dy - 78), tuftPaint);
        canvas.drawLine(Offset(headCenter.dx + 42 - rightTwitch, headCenter.dy - 64), Offset(headCenter.dx + 45 - rightTwitch, headCenter.dy - 82), tuftPaint);
        canvas.drawLine(Offset(headCenter.dx + 42 - rightTwitch, headCenter.dy - 64), Offset(headCenter.dx + 40 - rightTwitch, headCenter.dy - 77), tuftPaint);
      });
    }
  }

  void _drawEyes(Canvas canvas, SkinConfig skin, Offset headCenter) {
    final leftEyeCenter = Offset(headCenter.dx - 22, headCenter.dy - 2);
    final rightEyeCenter = Offset(headCenter.dx + 22, headCenter.dy - 2);

    // 1. 眩晕螺旋眼 (@_@)
    if (state == 'DIZZY') {
      final swirlPaint = Paint()
        ..color = const Color(0xFF4338CA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (final ec in [leftEyeCenter, rightEyeCenter]) {
        final path = Path();
        for (double a = 0; a < 4 * math.pi; a += 0.2) {
          final r = a * 1.5;
          final x = ec.dx + math.cos(a + animTime * 8.0) * r;
          final y = ec.dy + math.sin(a + animTime * 8.0) * r;
          if (a == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(path, swirlPaint);
      }
      return;
    }

    // 2. 犯困瞌睡眯缝眼 (-.-)
    if (state == 'DOZE_OFF') {
      final sleepyPaint = Paint()
        ..color = const Color(0xFF334155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(leftEyeCenter.dx - 10, leftEyeCenter.dy), Offset(leftEyeCenter.dx + 10, leftEyeCenter.dy), sleepyPaint);
      canvas.drawLine(Offset(rightEyeCenter.dx - 10, rightEyeCenter.dy), Offset(rightEyeCenter.dx + 10, rightEyeCenter.dy), sleepyPaint);
      return;
    }

    // 2.5 慢眨眼“猫咪之吻” (Slow Blink - 极度深情的弯弯细眯笑眼与轻微睫毛，表达爱意与绝对信任)
    if (isSlowBlink) {
      final slowBlinkPaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;

      for (final ec in [leftEyeCenter, rightEyeCenter]) {
        final p = Path()
          ..moveTo(ec.dx - 12, ec.dy + 1)
          ..quadraticBezierTo(ec.dx, ec.dy - 6, ec.dx + 12, ec.dy + 1);
        canvas.drawPath(p, slowBlinkPaint);
        // 上挑俏皮小睫毛
        final lashDir = (ec == leftEyeCenter) ? -1.0 : 1.0;
        canvas.drawLine(
          Offset(ec.dx + lashDir * 9, ec.dy - 1),
          Offset(ec.dx + lashDir * 13, ec.dy - 4),
          Paint()
            ..color = const Color(0xFF1E293B)
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    // 3. 闭眼/开心笑眼判断 (睡觉、洗脸理毛、伸懒腰、转圈欢喜、抚摸、双眨眼、挠下巴呼噜)
    final blinkCycle = animTime % 3.8;
    final isBlinking = model.isSleeping ||
        isPurring ||
        state == 'PEEK_A_BOO' ||
        state == 'WASH_FACE' ||
        state == 'STRETCH_YAWN' ||
        state == 'CAT_STRETCH' ||
        state == 'SIT_WAG_TAIL' ||
        state == 'KNEADING_BISCUITS' ||
        state == 'ROLL_ON_BACK' ||
        state == 'BUNNY_KICKS' ||
        state == 'DRINK_WATER' ||
        (blinkCycle > 3.55 && blinkCycle < 3.75) ||
        (petProgress > 0.35);

    if (isBlinking) {
      final closedEyePaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;

      final pLeft = Path()
        ..moveTo(leftEyeCenter.dx - 12, leftEyeCenter.dy)
        ..quadraticBezierTo(leftEyeCenter.dx, leftEyeCenter.dy - 8, leftEyeCenter.dx + 12, leftEyeCenter.dy);
      canvas.drawPath(pLeft, closedEyePaint);

      final pRight = Path()
        ..moveTo(rightEyeCenter.dx - 12, rightEyeCenter.dy)
        ..quadraticBezierTo(rightEyeCenter.dx, rightEyeCenter.dy - 8, rightEyeCenter.dx + 12, rightEyeCenter.dy);
      canvas.drawPath(pRight, closedEyePaint);
      return;
    }

    // 4. 正常水灵大眼与动态视线追踪
    double gazeX = 0.0;
    double gazeY = 0.0;

    if (touchPos != null) {
      // 眼神实时追随触碰点/移动毛线球道具
      final dx = (touchPos!.dx / 18.0).clamp(-4.5, 4.5);
      final dy = (touchPos!.dy / 18.0).clamp(-3.5, 3.5);
      gazeX = dx;
      gazeY = dy;
    } else if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴：眼神跟着尾巴尖走（尾巴在屁股朝外的那一侧）
      gazeX = (_spinHeadSin * 3.4 + math.sin(animTime * 14.0) * 0.8).clamp(-4.5, 4.5);
      gazeY = 2.8;
    } else if (state == 'IDLE') {
      // 待机眼神流转：四处好奇瞄看，手机倾斜时随重力感应偏转
      gazeX = (math.sin(animTime * 0.85) * 2.8 + tiltX * 2.5).clamp(-4.5, 4.5);
      gazeY = (math.cos(animTime * 0.45) * 1.4).clamp(-1.2, 1.8);
    } else if (state == 'LOOK_AROUND') {
      // 四处巡视眼神移动
      gazeX = (math.sin(animTime * 2.5) * 4.5 + tiltX * 2.0).clamp(-5.0, 5.0);
    } else if (state == 'CHASE_BUTTERFLY') {
      // 抬头盯蝴蝶
      gazeX = math.sin(animTime * 3.2) * 3.0;
      gazeY = -4.0;
    } else if (state == 'CATCH_MOUSE') {
      // 俯视盯小老鼠
      gazeX = math.sin(animTime * 4.5) * 4.0;
      gazeY = 3.5;
    } else if (state == 'WALK') {
      // 漫步时头部延迟一拍的跟随点动 (Follow-through Head Bob)，更有活物灵动感
      final headBob = -math.sin(animTime * 10.0 - 0.65).abs() * 2.8;
      canvas.rotate(math.sin(animTime * 10.0 - 0.5) * 0.035);
      headCenter = Offset(1.5, -18 + headBob);
    } else if (state == 'SPRINT') {
      // 冲刺时小脑袋微前探压低，盯紧前方目标
      canvas.rotate(0.06);
      headCenter = Offset(4.0, -15 + math.sin(animTime * 24.0 - 0.6) * 2.0);
    } else if (state == 'DANGLING' || state == 'DRAGGING') {
      // 被拎起时脑袋微微缩起晃动，呆萌可爱
      canvas.rotate(math.sin(animTime * 4.5) * 0.05);
      headCenter = Offset(0, -16 + math.sin(animTime * 4.0) * 1.2);
    } else if (state == 'PLAY_YARN') {
      // 玩毛线球：专注低头盯球，瞳孔随球在双爪间快速晃动
      gazeX = math.sin(animTime * 7.0) * 3.5;
      gazeY = 4.2;
    }

    if (touchPos == null && focusLean > 0) {
      // 探身啃草 / 磨爪时，瞳孔要锁定那件家具，别再直勾勾盯着主人看。
      // gazeX 正向 = 看向朝向前方（局部 +X），gazeY 正向 = 视线下移。
      gazeX = (gazeX + 4.2 * focusLean).clamp(-5.0, 5.0);
      gazeY = (gazeY + 2.6 * focusLean).clamp(-4.0, 4.5);
    }

    final eyeList = [
      (leftEyeCenter, skin.id == 'cat_persian_white' ? const Color(0xFFF59E0B) : Color(skin.eyeColor)),
      (rightEyeCenter, skin.id == 'cat_persian_white' ? const Color(0xFF0284C7) : Color(skin.eyeColor)),
    ];

    final isDilated = isHunting ||
        isNight ||
        touchPos != null ||
        petProgress > 0 ||
        state == 'DANGLING' ||
        state == 'DRAGGING' ||
        state == 'CATCH_MOUSE' ||
        state == 'PLAY_YARN' ||
        state == 'HAPPY_SPIN';

    for (final eye in eyeList) {
      final eyeCenter = eye.$1;
      final irisColor = eye.$2;

      // 俏皮单眼眨眼放电 (Wink)
      final isThisEyeWinking = (eyeCenter == leftEyeCenter && winkEye == 'LEFT') ||
          (eyeCenter == rightEyeCenter && winkEye == 'RIGHT');
      if (isThisEyeWinking) {
        final winkPaint = Paint()
          ..color = const Color(0xFF1E293B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;
        final winkPath = Path()
          ..moveTo(eyeCenter.dx - 11, eyeCenter.dy)
          ..quadraticBezierTo(eyeCenter.dx, eyeCenter.dy - 7, eyeCenter.dx + 11, eyeCenter.dy);
        canvas.drawPath(winkPath, winkPaint);
        // 翘起的小睫毛
        canvas.drawLine(Offset(eyeCenter.dx + 10, eyeCenter.dy), Offset(eyeCenter.dx + 14, eyeCenter.dy - 4), winkPaint);
        continue;
      }

      // 眼白（柔和温润奶白）
      final eyeRect = Rect.fromCenter(center: eyeCenter, width: 22.5, height: 25.5);
      final eyeWhitePaint = Paint()..color = const Color(0xFFFFFBF7);
      canvas.drawOval(eyeRect, eyeWhitePaint);

      final irisCenter = Offset(eyeCenter.dx + gazeX, eyeCenter.dy + gazeY);
      final irisRect = Rect.fromCenter(center: irisCenter, width: 18.0, height: 21.0);

      // 1. 柔和绘本暗环 (Soft Limbal Rim)
      final limbalPaint = Paint()
        ..color = _darken(irisColor, 0.42).withValues(alpha: 0.55);
      canvas.drawOval(Rect.fromCenter(center: irisCenter, width: 19.0, height: 22.0), limbalPaint);

      // 2. 虹膜清透宝石渐变 (Clean Anime Gemstone Gradient)
      final irisShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _darken(irisColor, 0.28),
          irisColor,
          _lighten(irisColor, 0.36),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(irisRect);
      canvas.drawOval(irisRect, Paint()..shader = irisShader);

      // 3. 下缘琉璃透光弧 (Bottom Caustic Crescent Glow)
      final causticPaint = Paint()
        ..color = _lighten(irisColor, 0.72).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final causticPath = Path()
        ..moveTo(irisCenter.dx - 4.8, irisCenter.dy + 5.8)
        ..quadraticBezierTo(irisCenter.dx, irisCenter.dy + 8.4, irisCenter.dx + 4.8, irisCenter.dy + 5.8);
      canvas.drawPath(causticPath, causticPaint);

      // 4. 瞳孔绘制（圆润灵动卡通猫瞳 + 璀璨双星芒高光）
      if (isDilated) {
        // 捕猎/追光/黑夜/兴奋：黑曜石巨瞳
        final huntPulse = isHunting ? (math.sin(animTime * 14.0) * 0.5) : 0.0;
        final pupilW = 14.6 + huntPulse;
        final pupilH = 16.8 + huntPulse;

        final pupilPaint = Paint()..color = const Color(0xFF231815);
        canvas.drawOval(
          Rect.fromCenter(center: irisCenter, width: pupilW, height: pupilH),
          pupilPaint,
        );

        final starPaint = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(irisCenter.dx - 3.4, irisCenter.dy - 4.2), 3.7, starPaint);
        canvas.drawCircle(Offset(irisCenter.dx + 3.4, irisCenter.dy + 3.0), 2.0, starPaint);
        canvas.drawCircle(Offset(irisCenter.dx - 0.5, irisCenter.dy - 6.2), 1.2, starPaint);
      } else {
        // 日常/白昼：圆润清透大眼瞳（告别锐利冷感竖缝，更加软萌治愈）
        final pupilPaint = Paint()..color = const Color(0xFF231815);
        canvas.drawOval(
          Rect.fromCenter(center: irisCenter, width: 9.6, height: 13.2),
          pupilPaint,
        );

        final starPaint = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(irisCenter.dx - 2.8, irisCenter.dy - 4.0), 3.1, starPaint);
        canvas.drawCircle(Offset(irisCenter.dx + 2.4, irisCenter.dy + 2.8), 1.6, starPaint);
      }

      // 5. 柔和上眼睑阴影与暖棕上睫毛弧线（绘本感点睛之笔）
      final eyelidShadowShader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x283B2820),
          Color(0x003B2820),
        ],
        stops: [0.0, 1.0],
      ).createShader(Rect.fromLTWH(eyeCenter.dx - 11, eyeCenter.dy - 13, 22, 8));
      canvas.drawOval(Rect.fromLTWH(eyeCenter.dx - 11, eyeCenter.dy - 13, 22, 8), Paint()..shader = eyelidShadowShader);

      final upperLashPaint = Paint()
        ..color = const Color(0xFF3B2820)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded') ? 2.4 : 2.0
        ..strokeCap = StrokeCap.round;
      final lashPath = Path()
        ..moveTo(eyeCenter.dx - 11.0, eyeCenter.dy - 3.5)
        ..quadraticBezierTo(eyeCenter.dx, eyeCenter.dy - 15.0, eyeCenter.dx + 11.0, eyeCenter.dy - 3.5);
      canvas.drawPath(lashPath, upperLashPaint);
    }
  }

  void _drawNoseAndMouth(Canvas canvas, Offset headCenter) {
    final noseCenter = Offset(headCenter.dx, headCenter.dy + 11);

    // 1. 软萌饱满的双侧胡须肉垫 (Puffy Muzzle Whisker Pads / 绘本包子嘴)
    final padHighlight = Colors.white.withValues(alpha: 0.28);
    final leftPadCenter = Offset(noseCenter.dx - 8.2, noseCenter.dy + 4.5);
    final leftPadRect = Rect.fromCenter(center: leftPadCenter, width: 16.5, height: 12.0);
    canvas.drawOval(leftPadRect, Paint()..color = padHighlight);

    final rightPadCenter = Offset(noseCenter.dx + 8.2, noseCenter.dy + 4.5);
    final rightPadRect = Rect.fromCenter(center: rightPadCenter, width: 16.5, height: 12.0);
    canvas.drawOval(rightPadRect, Paint()..color = padHighlight);

    // 2. 软萌暖粉心形小肉鼻 (Storybook Cute Pink Nose)
    final noseRect = Rect.fromCenter(center: noseCenter, width: 8.6, height: 6.4);
    final noseShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFFFB3C1),
        Color(0xFFFB7185),
      ],
    ).createShader(noseRect);

    final nosePath = Path()
      ..moveTo(noseCenter.dx - 4.2, noseCenter.dy - 2.0)
      ..quadraticBezierTo(noseCenter.dx, noseCenter.dy - 3.2, noseCenter.dx + 4.2, noseCenter.dy - 2.0)
      ..quadraticBezierTo(noseCenter.dx + 3.8, noseCenter.dy + 1.2, noseCenter.dx, noseCenter.dy + 3.2)
      ..quadraticBezierTo(noseCenter.dx - 3.8, noseCenter.dy + 1.2, noseCenter.dx - 4.2, noseCenter.dy - 2.0)
      ..close();
    canvas.drawPath(nosePath, Paint()..shader = noseShader);

    // 小鼻头圆润高光
    canvas.drawOval(
      Rect.fromCenter(center: Offset(noseCenter.dx - 0.8, noseCenter.dy - 1.1), width: 2.8, height: 1.2),
      Paint()..color = Colors.white.withValues(alpha: 0.82),
    );

    // 人中短竖线（暖棕手绘线）
    final philtrumPaint = Paint()
      ..color = const Color(0xFF4A3528)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(noseCenter.dx, noseCenter.dy + 3.0), Offset(noseCenter.dx, noseCenter.dy + 5.2), philtrumPaint);

    // 嘴巴绘制
    if (state == 'STRETCH_YAWN' || state == 'CAT_STRETCH') {
      // 伸懒腰打大哈欠 (张大的圆嘴巴 + 粉红小舌头)
      final yawnPaint = Paint()..color = const Color(0xFF451A03);
      canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 8), width: 14, height: 18), yawnPaint);
      final tonguePaint = Paint()..color = const Color(0xFFFB7185);
      canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 12), width: 10, height: 9), tonguePaint);
      return;
    }

    if (state == 'DRINK_WATER') {
      // 小口舔水吧唧动画 (粉嫩小舌尖规律快速探出)
      final lapCycle = math.sin(animTime * 16.0);
      final openMouth = Paint()..color = const Color(0xFF451A03);
      canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 5), width: 8, height: 5), openMouth);
      if (lapCycle > 0) {
        final tongue = Paint()..color = const Color(0xFFFB7185);
        canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 7 + lapCycle * 2.5), width: 6, height: 5), tongue);
      }
      return;
    }

    if (state == 'EATING') {
      // 投喂进食咀嚼动画 (嘴巴一开一合 嚼嚼嚼)
      final chewCycle = math.sin(animTime * 14.0);
      if (chewCycle > 0) {
        final openMouth = Paint()..color = const Color(0xFF451A03);
        canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 6), width: 10, height: 8), openMouth);
        final tongue = Paint()..color = const Color(0xFFFB7185);
        canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 8), width: 7, height: 5), tongue);
      } else {
        final happyMouth = Paint()
          ..color = const Color(0xFF334155)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        final p = Path()
          ..moveTo(noseCenter.dx - 8, noseCenter.dy + 5)
          ..quadraticBezierTo(noseCenter.dx, noseCenter.dy + 10, noseCenter.dx + 8, noseCenter.dy + 5);
        canvas.drawPath(p, happyMouth);
      }
      return;
    }

    if (state == 'GLASS_BOOP') {
      final happyMouth = Paint()
        ..color = const Color(0xFF334155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      final p = Path()
        ..moveTo(noseCenter.dx - 8, noseCenter.dy + 5)
        ..quadraticBezierTo(noseCenter.dx, noseCenter.dy + 12, noseCenter.dx + 8, noseCenter.dy + 5);
      canvas.drawPath(p, happyMouth);
      return;
    }

    if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴：兴奋开心地张开小圆嘴，吐出粉嫩小舌头快速喘气
      final happyMouth = Paint()..color = const Color(0xFF451A03);
      canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 7), width: 9, height: 7.5), happyMouth);
      final tongue = Paint()..color = const Color(0xFFFB7185);
      canvas.drawOval(Rect.fromCenter(center: Offset(noseCenter.dx + 0.4, noseCenter.dy + 8.5), width: 6.5, height: 5.0), tongue);
      return;
    }

    // 治愈 ω 微笑猫嘴（暖棕绘本线条）
    final mouthPaint = Paint()
      ..color = const Color(0xFF4A3528)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;

    final mouthLeft = Path()
      ..moveTo(noseCenter.dx, noseCenter.dy + 5.2)
      ..quadraticBezierTo(noseCenter.dx - 6, noseCenter.dy + 10.5, noseCenter.dx - 12, noseCenter.dy + 6.5);
    canvas.drawPath(mouthLeft, mouthPaint);

    final mouthRight = Path()
      ..moveTo(noseCenter.dx, noseCenter.dy + 5.2)
      ..quadraticBezierTo(noseCenter.dx + 6, noseCenter.dy + 10.5, noseCenter.dx + 12, noseCenter.dy + 6.5);
    canvas.drawPath(mouthRight, mouthPaint);

    // 下唇/小下巴自然环境凹影 (Lower Lip / Chin Crease Shadow)
    final chinShadowPaint = Paint()..color = const Color(0x18000000);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(noseCenter.dx, noseCenter.dy + 11.8), width: 12, height: 5),
      chinShadowPaint,
    );

    // 呆萌吐小舌头 (Blep)
    if (isBlep) {
      final blepPaint = Paint()..color = const Color(0xFFFB7185);
      final blepBorder = Paint()
        ..color = const Color(0xFFF43F5E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      final blepPath = Path()
        ..moveTo(noseCenter.dx - 3.8, noseCenter.dy + 5.8)
        ..lineTo(noseCenter.dx + 3.8, noseCenter.dy + 5.8)
        ..quadraticBezierTo(noseCenter.dx + 3.8, noseCenter.dy + 11.2, noseCenter.dx, noseCenter.dy + 11.8)
        ..quadraticBezierTo(noseCenter.dx - 3.8, noseCenter.dy + 11.2, noseCenter.dx - 3.8, noseCenter.dy + 5.8)
        ..close();
      canvas.drawPath(blepPath, blepPaint);
      canvas.drawPath(blepPath, blepBorder);
      // 舌头中间微浅小中缝
      final groovePaint = Paint()
        ..color = const Color(0xFFF43F5E).withValues(alpha: 0.6)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(noseCenter.dx, noseCenter.dy + 6.0), Offset(noseCenter.dx, noseCenter.dy + 10.2), groovePaint);
    }
  }

  void _drawWhiskers(Canvas canvas, SkinConfig skin, Offset headCenter) {
    final whiskerColor = (skin.id == 'cat_black' || skin.id == 'cat_tuxedo') ? const Color(0xFFF1F5F9) : const Color(0x7594A3B8);
    final whiskerPaint = Paint()
      ..color = whiskerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    // 1. 左侧自然重力悬垂 3 根胡须 (符合物理悬链线下垂弧度)
    // 上胡须：先微扬后舒缓外垂
    final leftTop = Path()
      ..moveTo(headCenter.dx - 18, headCenter.dy + 11)
      ..quadraticBezierTo(headCenter.dx - 38, headCenter.dy + 6, headCenter.dx - 58, headCenter.dy + 9);
    canvas.drawPath(leftTop, whiskerPaint);

    // 中胡须：优雅平舒主须
    final leftMid = Path()
      ..moveTo(headCenter.dx - 19, headCenter.dy + 14)
      ..quadraticBezierTo(headCenter.dx - 40, headCenter.dy + 15, headCenter.dx - 60, headCenter.dy + 18);
    canvas.drawPath(leftMid, whiskerPaint);

    // 下胡须：自然受重力下弧垂
    final leftBot = Path()
      ..moveTo(headCenter.dx - 18, headCenter.dy + 17)
      ..quadraticBezierTo(headCenter.dx - 38, headCenter.dy + 22, headCenter.dx - 55, headCenter.dy + 26);
    canvas.drawPath(leftBot, whiskerPaint);

    // 2. 右侧自然重力悬垂 3 根胡须
    // 上胡须
    final rightTop = Path()
      ..moveTo(headCenter.dx + 18, headCenter.dy + 11)
      ..quadraticBezierTo(headCenter.dx + 38, headCenter.dy + 6, headCenter.dx + 58, headCenter.dy + 9);
    canvas.drawPath(rightTop, whiskerPaint);

    // 中胡须
    final rightMid = Path()
      ..moveTo(headCenter.dx + 19, headCenter.dy + 14)
      ..quadraticBezierTo(headCenter.dx + 40, headCenter.dy + 15, headCenter.dx + 60, headCenter.dy + 18);
    canvas.drawPath(rightMid, whiskerPaint);

    // 下胡须
    final rightBot = Path()
      ..moveTo(headCenter.dx + 18, headCenter.dy + 17)
      ..quadraticBezierTo(headCenter.dx + 38, headCenter.dy + 22, headCenter.dx + 55, headCenter.dy + 26);
    canvas.drawPath(rightBot, whiskerPaint);
  }

  void _drawPlumpSegmentedPaw(
    Canvas canvas,
    Offset center,
    double width,
    double height,
    Color pawColor, {
    bool hasWhiteSock = false,
  }) {
    // 1. 掌心主基底轮廓 (3D 体积光照)
    final baseRect = Rect.fromCenter(center: center, width: width, height: height);
    final baseShader = RadialGradient(
      center: const Alignment(-0.20, -0.35),
      radius: 0.85,
      colors: [
        _lighten(pawColor, 0.16),
        pawColor,
        _darken(pawColor, 0.14),
      ],
      stops: const [0.0, 0.65, 1.0],
    ).createShader(baseRect);

    final basePaint = Paint()
      ..shader = baseShader
      ..style = PaintingStyle.fill;
    canvas.drawOval(baseRect, basePaint);

    // 2. 前方 3 瓣肉嘟嘟小脚趾 (山竹分瓣小爪：外趾、中趾、内趾)
    final toeRadius = height * 0.38;
    final toeY = center.dy + height * 0.22;
    final toeDx1 = center.dx - width * 0.26;
    final toeDx2 = center.dx;
    final toeDx3 = center.dx + width * 0.26;

    final toeHighlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (final tdx in [toeDx1, toeDx2, toeDx3]) {
      final toeCenter = Offset(tdx, toeY);
      canvas.drawCircle(toeCenter, toeRadius, basePaint);
      // 趾背立体缎面微光
      canvas.drawOval(
        Rect.fromCenter(center: Offset(tdx - 0.4, toeY - 1.2), width: toeRadius * 1.1, height: toeRadius * 0.8),
        toeHighlightPaint,
      );
    }

    // 3. 趾缝间微细自然阴影线 (Interdigital Creases)
    final creasePaint = Paint()
      ..color = _darken(pawColor, 0.32).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final cleft1X = (toeDx1 + toeDx2) / 2;
    final cleft2X = (toeDx2 + toeDx3) / 2;
    canvas.drawLine(Offset(cleft1X, toeY - toeRadius * 0.75), Offset(cleft1X, toeY + toeRadius * 0.85), creasePaint);
    canvas.drawLine(Offset(cleft2X, toeY - toeRadius * 0.75), Offset(cleft2X, toeY + toeRadius * 0.85), creasePaint);

    // 4. 爪边缘暖棕绘本描边
    final borderPaint = Paint()
      ..color = const Color(0xFF4A3528).withValues(alpha: 0.68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9;
    canvas.drawOval(baseRect, borderPaint);

    // 4.5 爪尖微隐晶莹半透明白爪刃 (Retracted Claw Sheaths - 生动逼真微细节)
    final clawPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round;
    for (final tdx in [toeDx1, toeDx2, toeDx3]) {
      canvas.drawLine(
        Offset(tdx, toeY + toeRadius * 0.42),
        Offset(tdx, toeY + toeRadius * 0.86),
        clawPaint,
      );
    }

    // 5. 黑猫/警长踏雪寻梅：纯白小手套雪花爪尖
    if (hasWhiteSock) {
      final whitePaint = Paint()..color = Colors.white;
      for (final tdx in [toeDx1, toeDx2, toeDx3]) {
        canvas.drawCircle(Offset(tdx, toeY + 1.0), toeRadius * 0.85, whitePaint);
      }
    }
  }

  void _drawPaws(Canvas canvas, SkinConfig skin, {bool isBackView = false}) {
    final pawPaint = Paint()..color = Color(skin.primaryColor);
    final pawBorder = Paint()
      ..color = const Color(0x15000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // 背身视角：在身体后方两侧露出可爱后脚爪
    if (isBackView) {
      // 追尾时后爪也要跟着圈数倒腾，不能钉在原地
      final stride = (state == 'HAPPY_SPIN')
          ? math.sin(_spinOrbit * 4.0) * 6.0 * _spinChase
          : 0.0;
      final shift = (state == 'HAPPY_SPIN') ? _spinHeadSin * 10.0 : 0.0;
      for (final side in const [-1.0, 1.0]) {
        final c = Offset(side * 24.0 + shift, 60.0 - side * stride);
        canvas.drawOval(Rect.fromCenter(center: c, width: 22, height: 16), pawPaint);
        canvas.drawOval(Rect.fromCenter(center: c, width: 22, height: 16), pawBorder);
      }
      return;
    }

    // 贴贴屏幕：两只粉白小爪平贴在前方玻璃上，露出粉嫩肉垫
    if (state == 'GLASS_BOOP') {
      for (final px in [-38.0, 38.0]) {
        final pawCenter = Offset(px, 16);
        final pawRect = Rect.fromCenter(center: pawCenter, width: 28, height: 26);
        canvas.drawOval(pawRect, pawPaint);
        canvas.drawOval(pawRect, pawBorder);

        // 肉垫中心掌印 (3D 渐变心形肉垫)
        final padRect = Rect.fromCenter(center: pawCenter, width: 14, height: 11);
        final padShader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDA4AF), Color(0xFFFB7185), Color(0xFFE11D48)],
        ).createShader(padRect);
        canvas.drawOval(padRect, Paint()..shader = padShader);
        // 掌心肉垫高光
        canvas.drawOval(
          Rect.fromCenter(center: Offset(pawCenter.dx - 1.0, pawCenter.dy - 1.5), width: 5.5, height: 2.8),
          Paint()..color = Colors.white.withValues(alpha: 0.55),
        );

        // 四个可爱小脚趾肉球 (Toe Beans)
        final beanPaint = Paint()..color = const Color(0xFFFB7185);
        final beanGlint = Paint()..color = Colors.white.withValues(alpha: 0.65);
        final toeBeans = [
          Offset(pawCenter.dx - 9, pawCenter.dy - 8),
          Offset(pawCenter.dx - 3.5, pawCenter.dy - 12),
          Offset(pawCenter.dx + 3.5, pawCenter.dy - 12),
          Offset(pawCenter.dx + 9, pawCenter.dy - 8),
        ];
        for (final tb in toeBeans) {
          canvas.drawCircle(tb, 3.2, beanPaint);
          canvas.drawCircle(Offset(tb.dx - 0.7, tb.dy - 0.7), 1.0, beanGlint);
        }
      }
      return;
    }

    // 遮眼躲猫猫：两只前爪抬起到眼睛前捂住脸颊
    if (state == 'PEEK_A_BOO') {
      canvas.save();
      canvas.translate(-16, -2);
      canvas.rotate(0.2);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 20), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 20), pawBorder);
      canvas.restore();

      canvas.save();
      canvas.translate(16, -2);
      canvas.rotate(-0.2);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 20), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 20), pawBorder);
      canvas.restore();
      return;
    }

    // 洗脸理毛绝活特技：一只爪子抬起在脸庞画圈理毛
    if (state == 'WASH_FACE') {
      final washX = 26.0 + math.cos(animTime * 9.0) * 8.0;
      final washY = -8.0 + math.sin(animTime * 9.0) * 8.0;
      canvas.drawOval(Rect.fromCenter(center: const Offset(-22, 60), width: 22, height: 16), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-22, 60), width: 22, height: 16), pawBorder);

      canvas.drawOval(Rect.fromCenter(center: Offset(washX, washY), width: 20, height: 20), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(washX, washY), width: 20, height: 20), pawBorder);
      return;
    }

    // 扑老鼠或玩毛线特技：双爪前探捕抓
    if (state == 'CATCH_MOUSE' || state == 'PLAY_YARN') {
      final reachX = math.sin(animTime * 6.0) * 8.0;
      canvas.drawOval(Rect.fromCenter(center: Offset(-18 + reachX, 50), width: 22, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(-18 + reachX, 50), width: 22, height: 18), pawBorder);

      canvas.drawOval(Rect.fromCenter(center: Offset(22 + reachX, 50), width: 22, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(22 + reachX, 50), width: 22, height: 18), pawBorder);
      return;
    }

    // 治愈踩奶特技 (Making Biscuits)：双前爪在松软窝垫中富有节奏地轮流深浅下踩，粉嫩肉垫张合
    if (state == 'KNEADING_BISCUITS') {
      final kneadCycle = animTime * 6.5;
      final leftPush = math.sin(kneadCycle) * 6.0;
      final rightPush = -math.sin(kneadCycle) * 6.0;

      final leftCenter = Offset(-24, 52 + leftPush);
      final rightCenter = Offset(24, 52 + rightPush);
      final leftSpread = leftPush > 1.2 ? 3.0 : 0.0;
      final rightSpread = rightPush > 1.2 ? 3.0 : 0.0;

      // 左爪与爪边
      canvas.drawOval(Rect.fromCenter(center: leftCenter, width: 24 + leftSpread, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: leftCenter, width: 24 + leftSpread, height: 18), pawBorder);
      // 右爪与爪边
      canvas.drawOval(Rect.fromCenter(center: rightCenter, width: 24 + rightSpread, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: rightCenter, width: 24 + rightSpread, height: 18), pawBorder);

      // 踩在垫子上受力时显现的粉嫩肉垫
      final padPaint = Paint()..color = const Color(0xFFFB7185).withValues(alpha: 0.9);
      if (leftPush > 0.8) {
        canvas.drawOval(Rect.fromCenter(center: Offset(leftCenter.dx, leftCenter.dy + 1), width: 10, height: 8), padPaint);
      }
      if (rightPush > 0.8) {
        canvas.drawOval(Rect.fromCenter(center: Offset(rightCenter.dx, rightCenter.dy + 1), width: 10, height: 8), padPaint);
      }
      return;
    }

    // 方向二：指尖击掌：左前爪稳稳撑地，右前爪向前高高抬起展示粉嫩肉垫
    final hasWhiteSock = (skin.id == 'cat_black' || skin.id == 'cat_tuxedo' || skin.id == 'cat_ragdoll' || skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded');
    final double pawW;
    final double pawH;
    if (skin.id == 'cat_orange' || skin.id == 'cat_maine_coon') {
      pawW = 26.0;
      pawH = 18.0;
    } else if (skin.id == 'cat_british_blue' || skin.id == 'cat_golden_shaded' || skin.id == 'cat_silver_shaded') {
      pawW = 24.0;
      pawH = 17.0;
    } else if (skin.id == 'cat_siamese') {
      pawW = 19.0;
      pawH = 14.0;
    } else {
      pawW = 22.0;
      pawH = 16.0;
    }

    // 方向一：悬空拎起体态：分瓣山竹肉爪向中收拢悬垂并呆萌交替扑腾乱蹬
    if (state == 'DANGLING' || state == 'DRAGGING') {
      final dangleKickL = math.sin(animTime * 9.5) * 4.0;
      final dangleKickR = -math.sin(animTime * 9.5) * 4.0;
      // 前爪向中收拢悬垂扑腾
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(-14, 48 + dangleKickL),
        pawW * 0.92,
        pawH * 0.95,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(14, 48 + dangleKickR),
        pawW * 0.92,
        pawH * 0.95,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      // 后爪悬挂向下微摆
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(-20, 68 + dangleKickR * 0.7),
        pawW * 0.84,
        pawH * 0.86,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(20, 68 + dangleKickL * 0.7),
        pawW * 0.84,
        pawH * 0.86,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      return;
    }

    if (state == 'HAPPY_SPIN') {
      // 🐱 追尾巴：双前爪按圈数交替迈步，步频和身体位移绑定（转慢脚就慢）
      final stride = math.sin(_spinOrbit * 4.0) * 7.0 * _spinChase;
      final shift = _spinHeadSin * 14.0;
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(-20 + shift, 52 - stride),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(20 + shift, 52 + stride),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      return;
    }

    if (state == 'HIGH_FIVE') {
      // 左前爪着地 (分瓣立体萌爪)
      _drawPlumpSegmentedPaw(canvas, const Offset(-22, 60), pawW, pawH, Color(skin.primaryColor), hasWhiteSock: hasWhiteSock);

      // 右前爪抬起迎合击掌 (露出粉嫩 3D 肉垫与 4 颗外低内高脚趾)
      final highPawCenter = Offset(32, 16 + math.sin(animTime * 6.0) * 2.5);
      final highPawRect = Rect.fromCenter(center: highPawCenter, width: 26, height: 24);
      canvas.drawOval(highPawRect, pawPaint);
      canvas.drawOval(highPawRect, pawBorder);

      // 饱满掌心肉垫
      final padRect = Rect.fromCenter(center: highPawCenter, width: 13, height: 10);
      final padShader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFDA4AF), Color(0xFFFB7185), Color(0xFFE11D48)],
      ).createShader(padRect);
      canvas.drawOval(padRect, Paint()..shader = padShader);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(highPawCenter.dx - 0.8, highPawCenter.dy - 1.2), width: 5.0, height: 2.5),
        Paint()..color = Colors.white.withValues(alpha: 0.55),
      );

      // 4 颗圆润粉嫩小肉球 (Toe Beans)
      final beanPaint = Paint()..color = const Color(0xFFFB7185);
      final beanGlint = Paint()..color = Colors.white.withValues(alpha: 0.65);
      final toeBeans = [
        Offset(highPawCenter.dx - 8, highPawCenter.dy - 7),
        Offset(highPawCenter.dx - 3, highPawCenter.dy - 11),
        Offset(highPawCenter.dx + 3, highPawCenter.dy - 11),
        Offset(highPawCenter.dx + 8, highPawCenter.dy - 7),
      ];
      for (final tb in toeBeans) {
        canvas.drawCircle(tb, 3.0, beanPaint);
        canvas.drawCircle(Offset(tb.dx - 0.6, tb.dy - 0.6), 0.9, beanGlint);
      }
      return;
    }

    // 方向三：翻滚露肚皮与开心兔子蹬腿
    if (state == 'ROLL_ON_BACK' || state == 'BUNNY_KICKS') {
      // 前爪向胸口蜷起
      canvas.drawOval(Rect.fromCenter(center: const Offset(-20, 22), width: 20, height: 16), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-20, 22), width: 20, height: 16), pawBorder);
      canvas.drawOval(Rect.fromCenter(center: const Offset(20, 22), width: 20, height: 16), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(20, 22), width: 20, height: 16), pawBorder);
      // 后爪在空中欢快踢踏 (兔子蹬腿则高频双向踩单车)
      final kickAmp = state == 'BUNNY_KICKS' ? 14.0 : 4.0;
      final kickSpeed = state == 'BUNNY_KICKS' ? 24.0 : 6.0;
      final kickL = math.sin(animTime * kickSpeed) * kickAmp;
      final kickR = -math.sin(animTime * kickSpeed) * kickAmp;
      final hindLPaw = Offset(-30, 52 + kickL);
      final hindRPaw = Offset(30, 52 + kickR);
      canvas.drawOval(Rect.fromCenter(center: hindLPaw, width: 22, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: hindLPaw, width: 22, height: 18), pawBorder);
      canvas.drawOval(Rect.fromCenter(center: hindRPaw, width: 22, height: 18), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: hindRPaw, width: 22, height: 18), pawBorder);
      // 露出的后脚粉嫩小肉垫
      final padPaint = Paint()..color = const Color(0xFFFB7185);
      canvas.drawOval(Rect.fromCenter(center: hindLPaw, width: 9, height: 7), padPaint);
      canvas.drawOval(Rect.fromCenter(center: hindRPaw, width: 9, height: 7), padPaint);
      return;
    }

    // 方向四：就餐角小口饮水
    if (state == 'DRINK_WATER') {
      canvas.drawOval(Rect.fromCenter(center: const Offset(-18, 56), width: 22, height: 16), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-18, 56), width: 22, height: 16), pawBorder);
      canvas.drawOval(Rect.fromCenter(center: const Offset(18, 56), width: 22, height: 16), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(18, 56), width: 22, height: 16), pawBorder);
      return;
    }

    // 方向五：全速冲刺狂奔 (罐头召唤：山竹肉爪带弧度交替腾空大步奔跑)
    if (state == 'SPRINT') {
      final runCycle = animTime * 24.0;
      final leftStride = math.sin(runCycle) * 11.0;
      final rightStride = -math.sin(runCycle) * 11.0;
      final leftLift = math.cos(runCycle).clamp(0.0, 1.0) * 9.0;
      final rightLift = (-math.cos(runCycle)).clamp(0.0, 1.0) * 9.0;
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(-20 + leftStride, 59 - leftLift),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(20 + rightStride, 59 - rightLift),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      return;
    }

    // 方向六：正宗猫式伸展拉伸 (双前爪前伸贴地)
    if (state == 'CAT_STRETCH') {
      canvas.drawOval(Rect.fromCenter(center: const Offset(-36, 68), width: 28, height: 14), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-36, 68), width: 28, height: 14), pawBorder);
      canvas.drawOval(Rect.fromCenter(center: const Offset(36, 68), width: 28, height: 14), pawPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(36, 68), width: 28, height: 14), pawBorder);
      return;
    }

    // 玩毛线球：两只圆润山竹肉爪真实交替拍打拨弄 (Alternating Swat & Bat)
    if (state == 'PLAY_YARN') {
      final playCycle = animTime * 7.0;

      // 左爪与右爪交替抬起下拍 (反相拍击)
      final leftSlap = math.sin(playCycle).clamp(0.0, 1.0) * 12.0;
      final rightSlap = (-math.sin(playCycle)).clamp(0.0, 1.0) * 12.0;
      final leftNudgeX = math.cos(playCycle) * 4.0;
      final rightNudgeX = -math.cos(playCycle) * 4.0;

      // 左爪
      canvas.save();
      final leftPawPos = Offset(-18.0 + leftNudgeX, 54.0 - leftSlap);
      canvas.translate(leftPawPos.dx, leftPawPos.dy);
      canvas.rotate(0.12 - leftSlap * 0.015);
      _drawPlumpSegmentedPaw(
        canvas,
        Offset.zero,
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      canvas.restore();

      // 右爪
      canvas.save();
      final rightPawPos = Offset(18.0 + rightNudgeX, 54.0 - rightSlap);
      canvas.translate(rightPawPos.dx, rightPawPos.dy);
      canvas.rotate(-0.12 + rightSlap * 0.015);
      _drawPlumpSegmentedPaw(
        canvas,
        Offset.zero,
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      canvas.restore();
      return;
    }

    // 漫步小碎步踱步：双前爪交替抬落起伏 (分瓣萌态小肉爪)
    if (state == 'WALK') {
      final stepCycle = animTime * 10.0;
      final leftLift = math.sin(stepCycle).clamp(0.0, 1.0) * 8.0;
      final rightLift = (-math.sin(stepCycle)).clamp(0.0, 1.0) * 8.0;
      final leftShift = math.cos(stepCycle) * 3.5;
      final rightShift = -math.cos(stepCycle) * 3.5;

      _drawPlumpSegmentedPaw(
        canvas,
        Offset(-22 + leftShift, 60 - leftLift),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      _drawPlumpSegmentedPaw(
        canvas,
        Offset(22 + rightShift, 60 - rightLift),
        pawW,
        pawH,
        Color(skin.primaryColor),
        hasWhiteSock: hasWhiteSock,
      );
      return;
    }

    // 普通静止前爪：不同品种爪爪肥瘦差异 (大橘厚爪 vs 暹罗细爪 vs 踏雪白手套)
    // 升级为肉嘟嘟 3 瓣分瓣山竹小爪 (立体缎面光泽 + 趾缝微阴影)
    _drawPlumpSegmentedPaw(
      canvas,
      const Offset(-22, 60),
      pawW,
      pawH,
      Color(skin.primaryColor),
      hasWhiteSock: hasWhiteSock,
    );
    _drawPlumpSegmentedPaw(
      canvas,
      const Offset(22, 60),
      pawW,
      pawH,
      Color(skin.primaryColor),
      hasWhiteSock: hasWhiteSock,
    );
  }

  void _drawDecorations(Canvas canvas, {bool isBackView = false}) {
    final neckDeco = model.decorations['neck'];
    if (neckDeco == 'bell') {
      // 红色小项圈
      final collarPaint = Paint()
        ..color = const Color(0xFFEF4444)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round;
      final collarPath = Path()
        ..moveTo(-20, 20)
        ..quadraticBezierTo(0, isBackView ? 16 : 26, 20, 20);
      canvas.drawPath(collarPath, collarPaint);

      if (isBackView) return; // 背面不画正面的铃铛

      // 金色小铃铛
      final bellPaint = Paint()..color = const Color(0xFFFBBF24);
      canvas.drawCircle(const Offset(0, 25), 6.5, bellPaint);
      final bellHolePaint = Paint()..color = const Color(0xFF78350F);
      canvas.drawCircle(const Offset(0, 26), 1.8, bellHolePaint);
    } else if (neckDeco == 'ribbon') {
      if (isBackView) {
        final ribbonBand = Paint()
          ..color = const Color(0xFFF43F5E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6;
        canvas.drawLine(const Offset(-18, 20), const Offset(18, 20), ribbonBand);
        return;
      }
      // 俏皮粉红蝴蝶结
      final bowPaint = Paint()..color = const Color(0xFFF43F5E);
      // 左蝴蝶翼
      final leftWing = Path()
        ..moveTo(0, 24)
        ..lineTo(-15, 17)
        ..quadraticBezierTo(-18, 24, -15, 31)
        ..close();
      canvas.drawPath(leftWing, bowPaint);
      // 右蝴蝶翼
      final rightWing = Path()
        ..moveTo(0, 24)
        ..lineTo(15, 17)
        ..quadraticBezierTo(18, 24, 15, 31)
        ..close();
      canvas.drawPath(rightWing, bowPaint);
      // 蝴蝶结中心结
      canvas.drawCircle(const Offset(0, 24), 4.5, Paint()..color = const Color(0xFFBE123C));
      // 飘带
      final ribbonPaint = Paint()
        ..color = const Color(0xFFF43F5E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-3, 27), const Offset(-7, 36), ribbonPaint);
      canvas.drawLine(const Offset(3, 27), const Offset(7, 36), ribbonPaint);
    } else if (neckDeco == 'bowtie') {
      // 英伦绅士深蓝小领结
      final bowPaint = Paint()..color = const Color(0xFF1E293B);
      final leftWing = Path()
        ..moveTo(0, 24)
        ..lineTo(-16, 18)
        ..lineTo(-16, 30)
        ..close();
      canvas.drawPath(leftWing, bowPaint);
      final rightWing = Path()
        ..moveTo(0, 24)
        ..lineTo(16, 18)
        ..lineTo(16, 30)
        ..close();
      canvas.drawPath(rightWing, bowPaint);
      // 中心金扣
      canvas.drawCircle(const Offset(0, 24), 4.0, Paint()..color = const Color(0xFFEAB308));
    } else if (neckDeco == 'scarf') {
      // 暖冬红围巾
      final scarfPaint = Paint()
        ..color = const Color(0xFFE11D48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round;
      final scarfNeck = Path()
        ..moveTo(-22, 21)
        ..quadraticBezierTo(0, 27, 22, 21);
      canvas.drawPath(scarfNeck, scarfPaint);

      // 下垂围巾下摆
      final tailPaint = Paint()
        ..color = const Color(0xFFBE123C)
        ..style = PaintingStyle.fill;
      final tailPath = Path()
        ..moveTo(5, 23)
        ..lineTo(15, 23)
        ..lineTo(16, 44)
        ..lineTo(4, 44)
        ..close();
      canvas.drawPath(tailPath, tailPaint);

      // 流苏白线
      final fringePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (int i = 6; i <= 14; i += 3) {
        canvas.drawLine(Offset(i.toDouble(), 44), Offset(i.toDouble(), 48), fringePaint);
      }
    } else if (neckDeco == 'royal_cape') {
      // 🦸‍♂️ 皇家丝绒披风前饰 (正面视角：纯金领扣、肩部丝绒搭扣与星辉宝扣；背面视角：披风主体覆盖后背展示金纹刺绣)
      if (isBackView) {
        // 背面视角：披风覆盖后背，展示威武金纹与丝绒褶皱
        final capePaint = Paint()
          ..shader = _kCapeBackShader; // 常量渐变 -> 复用缓存的 shader
        final goldTrim = Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6;

        final capePath = Path()
          ..moveTo(-24, 16)
          ..quadraticBezierTo(-44, 42, -34, 70)
          ..quadraticBezierTo(0, 76, 34, 70)
          ..quadraticBezierTo(44, 42, 24, 16)
          ..close();
        canvas.drawPath(capePath, capePaint);
        canvas.drawPath(capePath, goldTrim);

        // 背部皇家金徽刺绣 (Royal Crest Sunburst)
        final emblemPaint = Paint()
          ..color = const Color(0xFFFBBF24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawCircle(const Offset(0, 42), 8.5, emblemPaint);
        canvas.drawCircle(const Offset(0, 42), 4.5, Paint()..color = const Color(0xFFFDE047));
        for (int i = 0; i < 8; i++) {
          final rad = i * math.pi / 4;
          canvas.drawLine(
            Offset(9.5 * math.cos(rad), 42 + 9.5 * math.sin(rad)),
            Offset(14.0 * math.cos(rad), 42 + 14.0 * math.sin(rad)),
            emblemPaint,
          );
        }
      } else {
        // 正面视角：精致纯金领链与星辉红宝石胸扣，披风主体在身后飘逸
        final chainPaint = Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round;
        final chainPath = Path()
          ..moveTo(-20, 20)
          ..quadraticBezierTo(0, 26, 20, 20);
        canvas.drawPath(chainPath, chainPaint);

        // 两侧纯金肩扣
        final goldBuckle = Paint()..color = const Color(0xFFF59E0B);
        canvas.drawCircle(const Offset(-19, 20), 3.2, goldBuckle);
        canvas.drawCircle(const Offset(19, 20), 3.2, goldBuckle);

        // 领口中央星辉皇家宝扣 (纯金底托配深红宝石与高光)
        canvas.drawCircle(const Offset(0, 24), 5.5, goldBuckle);
        final rubyPaint = Paint()..color = const Color(0xFFE11D48);
        canvas.drawCircle(const Offset(0, 24), 3.2, rubyPaint);
        canvas.drawCircle(const Offset(-1, 23), 1.0, Paint()..color = Colors.white);
      }
    }

    // --- 背部配饰的前胸构件 (皮质双肩背带/赛博肩甲) 与背身视角覆盖 (3D 浮雕龟壳/赛博披风后背) ---
    final backDeco = model.decorations['back'];
    if (backDeco == 'shell_turtle') {
      if (isBackView) {
        // 🐢 背面视角：完整 3D 浮雕六边形翡翠乌龟壳背包
        const shellCenter = Offset(0, 38);
        const shellW = 98.0;
        const shellH = 80.0;

        // 1. 软萌龟爪与小尾巴 (Tiny cute flippers & tail)
        final limbPaint = Paint()..color = const Color(0xFF22C55E);
        // 小尾巴
        final tailPath = Path()
          ..moveTo(-4, 76)
          ..quadraticBezierTo(0, 84, 0, 85)
          ..quadraticBezierTo(0, 84, 4, 76)
          ..close();
        canvas.drawPath(tailPath, limbPaint);
        canvas.drawPath(tailPath, Paint()
          ..color = const Color(0xFF166534)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

        // 四个小龟爪 (从龟壳下伸出)
        canvas.drawCircle(const Offset(-42, 24), 6.0, limbPaint);
        canvas.drawCircle(const Offset(42, 24), 6.0, limbPaint);
        canvas.drawCircle(const Offset(-38, 62), 6.0, limbPaint);
        canvas.drawCircle(const Offset(38, 62), 6.0, limbPaint);

        // 2. 龟壳底层阴影
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 41), width: shellW + 2, height: shellH + 2),
          Paint()..color = const Color(0x44000000),
        );

        // 3. 3D 金绿波浪卷边 (Scalloped Bevel Rim)
        final rimPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFEF08A), Color(0xFF84CC16), Color(0xFF15803D)],
          ).createShader(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2;
        canvas.drawOval(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH), rimPaint);

        // 4. 翡翠球体主甲 (Emerald Spherical Dome)
        final domePaint = Paint()
          ..shader = const RadialGradient(
            center: Alignment(0.0, -0.2),
            radius: 0.85,
            colors: [Color(0xFF4ADE80), Color(0xFF22C55E), Color(0xFF15803D), Color(0xFF14532D)],
            stops: [0.0, 0.45, 0.8, 1.0],
          ).createShader(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH));
        canvas.drawOval(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH), domePaint);

        // 5. 立体浮雕六边形背甲蜂窝花纹 (Hexagonal Embossed Scutes)
        void drawHexScute(Offset center, double radius) {
          final path = Path();
          for (int i = 0; i < 6; i++) {
            final angle = (i * 60 + 30) * math.pi / 180;
            final pt = Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
            if (i == 0) {
              path.moveTo(pt.dx, pt.dy);
            } else {
              path.lineTo(pt.dx, pt.dy);
            }
          }
          path.close();

          canvas.drawPath(path, Paint()..color = const Color(0xFF16A34A).withValues(alpha: 0.65));
          canvas.drawPath(path, Paint()
            ..color = const Color(0xFF14532D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
          canvas.drawPath(path, Paint()
            ..color = const Color(0xFF86EFAC).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0);
        }

        drawHexScute(const Offset(0, 22), 10.0);
        drawHexScute(const Offset(0, 38), 11.5);
        drawHexScute(const Offset(0, 54), 10.0);
        drawHexScute(const Offset(-24, 29), 9.0);
        drawHexScute(const Offset(24, 29), 9.0);
        drawHexScute(const Offset(-24, 47), 9.0);
        drawHexScute(const Offset(24, 47), 9.0);

        // 6. 3D 球形玻璃高光
        final shinePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..style = PaintingStyle.fill;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(-16, 24), width: 22, height: 12),
          shinePaint,
        );
      } else {
        // 🐢 正面视角：精致焦糖皮革双肩背带 + 黄铜日字调节扣 + 胸口小乌龟萌趣徽章
        final strapPaint = Paint()
          ..color = const Color(0xFFB45309)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0
          ..strokeCap = StrokeCap.round;
        final strapStitch = Paint()
          ..color = const Color(0xFFFDE68A).withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round;

        // 左肩背带
        final leftStrap = Path()
          ..moveTo(-22, 12)
          ..quadraticBezierTo(-24, 28, -17, 48);
        canvas.drawPath(leftStrap, strapPaint);
        canvas.drawPath(leftStrap, strapStitch);

        // 右肩背带
        final rightStrap = Path()
          ..moveTo(22, 12)
          ..quadraticBezierTo(24, 28, 17, 48);
        canvas.drawPath(rightStrap, strapPaint);
        canvas.drawPath(rightStrap, strapStitch);

        // 胸前防滑横置固定胸带
        final chestStrap = Path()
          ..moveTo(-20, 30)
          ..quadraticBezierTo(0, 33, 20, 30);
        canvas.drawPath(chestStrap, Paint()
          ..color = const Color(0xFF92400E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round);

        // 双肩黄铜日字调节扣
        final brassBuckle = Paint()..color = const Color(0xFFFBBF24);
        final brassHole = Paint()..color = const Color(0xFF78350F);
        for (final bx in [-21.0, 21.0]) {
          final bRect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(bx, 22), width: 7.0, height: 5.5),
            const Radius.circular(1.5),
          );
          canvas.drawRRect(bRect, brassBuckle);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(bx, 22), width: 3.2, height: 2.2),
              const Radius.circular(0.8),
            ),
            brassHole,
          );
        }

        // 胸口中央可爱小乌龟徽章
        canvas.drawCircle(const Offset(0, 32), 6.5, Paint()..color = const Color(0xFFFBBF24));
        canvas.drawCircle(const Offset(0, 32), 5.0, Paint()..color = const Color(0xFF16A34A));
        canvas.drawCircle(const Offset(-1.5, 30.5), 1.2, Paint()..color = Colors.white.withValues(alpha: 0.8));
      }
    } else if (backDeco == 'cape_cyber') {
      if (isBackView) {
        // 🦸‍♂️ 赛博披风背身视角：覆盖后背的战术纳米护甲斗篷与能量脊椎
        final backMantle = Path()
          ..moveTo(-24, 18)
          ..lineTo(-36, 42)
          ..lineTo(-26, 68)
          ..lineTo(0, 74)
          ..lineTo(26, 68)
          ..lineTo(36, 42)
          ..lineTo(24, 18)
          ..close();
        canvas.drawPath(backMantle, Paint()..color = const Color(0xFF0F172A));
        canvas.drawPath(backMantle, Paint()
          ..color = const Color(0xFF00F0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0);

        // 赛博脊椎能量光轨 (Cyber Spine Vertebrae)
        final spinePaint = Paint()
          ..color = const Color(0xFF00F0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round;
        for (int y = 28; y <= 58; y += 8) {
          canvas.drawLine(Offset(-6, y.toDouble()), Offset(6, y.toDouble()), spinePaint);
        }
        canvas.drawLine(const Offset(0, 24), const Offset(0, 64), Paint()
          ..color = const Color(0xFFEC4899)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
      } else {
        // 🦸‍♂️ 赛博披风正面视角：两肩碳纤维高科技肩甲 + 青蓝能量灯 + 领口全息能量核心反应堆
        canvas.drawPath(
          Path()..moveTo(-24, 20)..quadraticBezierTo(0, 26, 24, 20),
          Paint()
            ..color = const Color(0xFF1E293B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.6
            ..strokeCap = StrokeCap.round,
        );

        // 左肩战术碳纤肩甲
        final leftShoulder = Path()
          ..moveTo(-26, 14)
          ..lineTo(-18, 17)
          ..lineTo(-20, 26)
          ..lineTo(-29, 23)
          ..close();
        canvas.drawPath(leftShoulder, Paint()..color = const Color(0xFF0F172A));
        canvas.drawPath(leftShoulder, Paint()
          ..color = const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
        canvas.drawCircle(const Offset(-23, 20), 1.8, Paint()..color = const Color(0xFF00F0FF));

        // 右肩战术碳纤肩甲
        final rightShoulder = Path()
          ..moveTo(26, 14)
          ..lineTo(18, 17)
          ..lineTo(20, 26)
          ..lineTo(29, 23)
          ..close();
        canvas.drawPath(rightShoulder, Paint()..color = const Color(0xFF0F172A));
        canvas.drawPath(rightShoulder, Paint()
          ..color = const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
        canvas.drawCircle(const Offset(23, 20), 1.8, Paint()..color = const Color(0xFF00F0FF));

        // 领口中央全息能量反应堆 (Cyan Arc Core)
        final coreGlow = Paint()
          ..color = const Color(0x6600F0FF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
        canvas.drawCircle(const Offset(0, 23), 5.5, coreGlow);
        canvas.drawCircle(const Offset(0, 23), 4.2, Paint()..color = const Color(0xFF00F0FF));
        canvas.drawCircle(const Offset(0, 23), 2.0, Paint()..color = Colors.white);
      }
    }
  }

  /// 绘制背部配饰 (挂在后背向两侧舒展，正面时在身体后层，绝不遮挡胸腹与猫爪)
  void _drawBackDecorations(Canvas canvas, {bool isBackView = false}) {
    final neckDeco = model.decorations['neck'];
    final backDeco = model.decorations['back'];

    // 1. 皇家丝绒披风后摆 (宽体大摆 132dp，双层丝绒暗褶与纯金麦穗流苏)
    if (neckDeco == 'royal_cape' && !isBackView) {
      final t = animTime;
      final waveL = math.sin(t * 3.2) * 4.5;
      final waveR = math.cos(t * 3.2 + 0.6) * 4.5;
      final waveMid = math.sin(t * 2.2) * 2.8;

      final leftX = -64.0 + waveL;
      final rightX = 64.0 + waveR;
      final bottomY = 76.0 + waveMid;

      // 内层丝绒深暗阴影褶皱 (Ambient Shadow Fold)
      final innerVelvetPath = Path()
        ..moveTo(-20, 20)
        ..cubicTo(-46 + waveL * 0.6, 42, -54 + waveL * 0.8, 58, leftX + 5, bottomY - 3)
        ..quadraticBezierTo(0, bottomY + 5, rightX - 5, bottomY - 3)
        ..cubicTo(54 + waveR * 0.8, 58, 46 + waveR * 0.6, 42, 20, 20)
        ..close();
      canvas.drawPath(innerVelvetPath, Paint()..color = const Color(0xFF2E0854));

      // 外层勃艮第与皇家紫丝绒渐变 (Imperial Velvet Gradient)
      final capePath = Path()
        ..moveTo(-22, 18)
        ..cubicTo(-48 + waveL * 0.7, 40, -58 + waveL * 0.9, 56, leftX, bottomY)
        ..quadraticBezierTo(0, bottomY + 6, rightX, bottomY)
        ..cubicTo(58 + waveR * 0.9, 56, 48 + waveR * 0.7, 40, 22, 18)
        ..close();

      final velvetGradient = _kVelvetCapeShader; // 常量渐变 -> 复用缓存的 shader
      canvas.drawPath(capePath, Paint()..shader = velvetGradient);

      // 纯金双层麦穗流苏滚边 (Gold Bullion Fringe & Trim)
      final goldTrim = Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(capePath, goldTrim);

      // 底边华丽金珠麦穗流苏点缀
      final goldBead = Paint()..color = const Color(0xFFFEF08A);
      for (double step = 0.15; step <= 0.85; step += 0.14) {
        final bx = leftX + (rightX - leftX) * step;
        final by = bottomY + math.sin(step * math.pi) * 6.0;
        canvas.drawCircle(Offset(bx, by), 2.0, goldBead);
        canvas.drawLine(Offset(bx, by), Offset(bx, by + 4), Paint()
          ..color = const Color(0xFFF59E0B)
          ..strokeWidth = 1.4);
      }
    }

    if (backDeco == null || backDeco == 'none') return;

    if (backDeco == 'cape_cyber') {
      // 🦸‍♂️ 赛博霓虹披风 (Cyberpunk Neon Cape)
      // 真实布料多频谐波风浪物理仿真 (Primary wave + High-frequency flutter)
      final t = animTime;
      final waveL = math.sin(t * 3.6) * 5.0 + math.cos(t * 5.2 + 0.4) * 2.5;
      final waveR = math.cos(t * 3.6 + 0.9) * 5.0 + math.sin(t * 5.2 + 1.2) * 2.5;
      final waveMid = math.sin(t * 2.6) * 3.0;

      // 宽体大摆外扩：翼展大幅扩展至 134dp (从 -67 到 +67)，两翼自如外扩翻飞，气势威武
      final leftWingX = -67.0 + waveL;
      final rightWingX = 67.0 + waveR;
      final leftWingY = 74.0 + waveL * 0.4;
      final rightWingY = 74.0 + waveR * 0.4;
      final midTailY = 84.0 + waveMid;

      // --- 第 1 层：环境遮蔽与内衬暗褶 (Deep Ambient Shadow & Inner Cloth Fold) ---
      final innerShadowPath = Path()
        ..moveTo(-20, 18)
        ..cubicTo(-46 + waveL * 0.6, 38, -58 + waveL * 0.8, 56, leftWingX + 6, leftWingY)
        ..lineTo(-28 + waveL * 0.3, 72 + waveMid * 0.5)
        ..lineTo(0, midTailY - 3)
        ..lineTo(28 + waveR * 0.3, 72 + waveMid * 0.5)
        ..lineTo(rightWingX - 6, rightWingY)
        ..cubicTo(58 + waveR * 0.8, 56, 46 + waveR * 0.6, 38, 20, 18)
        ..close();
      canvas.drawPath(innerShadowPath, Paint()..color = const Color(0xFF080C16));

      // --- 第 2 层：外层披风主体 (战术午夜深紫渐变，立体布料质感) ---
      final outerCapePath = Path()
        ..moveTo(-22, 16)
        ..cubicTo(-48 + waveL * 0.7, 36, -62 + waveL * 0.9, 54, leftWingX, leftWingY)
        // 燕尾锯齿战术多边形切割
        ..lineTo(-32 + waveL * 0.4, 73 + waveMid * 0.6)
        ..lineTo(0, midTailY)
        ..lineTo(32 + waveR * 0.4, 73 + waveMid * 0.6)
        ..lineTo(rightWingX, rightWingY)
        ..cubicTo(62 + waveR * 0.9, 54, 48 + waveR * 0.7, 36, 22, 16)
        ..close();

      final capeGradient = _kOuterCapeShader; // 常量渐变 -> 复用缓存的 shader
      canvas.drawPath(outerCapePath, Paint()..shader = capeGradient);

      // --- 第 3 层：立体面料流线光泽折痕 (Volumetric Fabric Highlights) ---
      final creasePaint = Paint()
        ..color = const Color(0xFF6366F1).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-16, 20), Offset(-32 + waveL * 0.4, 73 + waveMid * 0.6), creasePaint);
      canvas.drawLine(const Offset(16, 20), Offset(32 + waveR * 0.4, 73 + waveMid * 0.6), creasePaint);
      canvas.drawLine(const Offset(0, 20), Offset(0, midTailY - 2), creasePaint);

      // --- 第 4 层：青蓝全息激光发光滚边 (Luminous Cyber Cyan Laser Bloom & Core) ---
      final laserGlow = Paint()
        ..color = const Color(0x6600F0FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.8
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      canvas.drawPath(outerCapePath, laserGlow);

      final laserCore = Paint()
        ..color = const Color(0xFF00F0FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(outerCapePath, laserCore);

      // --- 第 5 层：流动赛博回路与荧光脉冲节点 (Pulsing Cyber Circuits) ---
      final pulse = (math.sin(t * 5.0) * 0.5 + 0.5);
      final circuitMagenta = Paint()
        ..color = Color.lerp(const Color(0xFFEC4899), const Color(0xFFF43F5E), pulse)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;

      // 左翼电路流
      final leftCircuit = Path()
        ..moveTo(-26 + waveL * 0.3, 36)
        ..lineTo(-44 + waveL * 0.6, 52)
        ..lineTo(-44 + waveL * 0.6, 62)
        ..lineTo(leftWingX + 8, leftWingY - 6);
      canvas.drawPath(leftCircuit, circuitMagenta);

      // 右翼电路流
      final rightCircuit = Path()
        ..moveTo(26 + waveR * 0.3, 36)
        ..lineTo(44 + waveR * 0.6, 52)
        ..lineTo(44 + waveR * 0.6, 62)
        ..lineTo(rightWingX - 8, rightWingY - 6);
      canvas.drawPath(rightCircuit, circuitMagenta);

      // 脉冲发光能量节点
      final nodeGlow = Paint()..color = const Color(0xFF00F0FF);
      canvas.drawCircle(Offset(-44 + waveL * 0.6, 52), 2.5 + pulse * 1.2, nodeGlow);
      canvas.drawCircle(Offset(44 + waveR * 0.6, 52), 2.5 + pulse * 1.2, nodeGlow);
      canvas.drawCircle(Offset(0, midTailY - 10), 2.8 + pulse * 1.0, Paint()..color = const Color(0xFFEC4899));

    } else if (backDeco == 'wings_angel') {
      // 🪽 天使羽翼 (Radiant Angel Wings)
      final flap = math.sin(animTime * 4.0) * 0.12;
      final wingPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.fill;
      final wingBorder = Paint()
        ..color = const Color(0xFFFDE68A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;

      // 左翼
      canvas.save();
      canvas.translate(-20, 32);
      canvas.rotate(-0.35 + flap);
      final leftWing = Path()
        ..moveTo(0, 0)
        ..cubicTo(-26, -18, -48, -12, -56, 12)
        ..cubicTo(-46, 26, -24, 22, 0, 8)
        ..close();
      canvas.drawPath(leftWing, wingPaint);
      canvas.drawPath(leftWing, wingBorder);
      canvas.restore();

      // 右翼
      canvas.save();
      canvas.translate(20, 32);
      canvas.rotate(0.35 - flap);
      final rightWing = Path()
        ..moveTo(0, 0)
        ..cubicTo(26, -18, 48, -12, 56, 12)
        ..cubicTo(46, 26, 24, 22, 0, 8)
        ..close();
      canvas.drawPath(rightWing, wingPaint);
      canvas.drawPath(rightWing, wingBorder);
      canvas.restore();

    } else if (backDeco == 'shell_turtle') {
      // 🐢 萌趣龟壳背包：身后饱满隆起的翡翠小龟壳 (左右各露出 16dp，两翼圆润饱满，无论正面或侧身均极其醒目)
      if (!isBackView) {
        const shellCenter = Offset(0, 36);
        const shellW = 126.0;
        const shellH = 88.0;

        // 1. 龟壳底层环境阴影 (Soft Ambient Occlusion)
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 40), width: shellW + 4, height: shellH + 4),
          Paint()..color = const Color(0x33000000),
        );

        // 2. 3D 立体金绿边缘裙边 (Golden Lime Bevel Rim)
        final rimPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFDE047), Color(0xFF84CC16), Color(0xFF166534)],
          ).createShader(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8;
        canvas.drawOval(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH), rimPaint);

        // 3. 翡翠天然龟甲球形主甲 (Emerald Dome with Volumetric Gradient)
        final domePaint = Paint()
          ..shader = const RadialGradient(
            center: Alignment(0.0, -0.2),
            radius: 0.85,
            colors: [Color(0xFF4ADE80), Color(0xFF22C55E), Color(0xFF15803D), Color(0xFF14532D)],
            stops: [0.0, 0.45, 0.8, 1.0],
          ).createShader(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH));
        canvas.drawOval(Rect.fromCenter(center: shellCenter, width: shellW, height: shellH), domePaint);

        // 4. 猫咪身侧清晰可见的两侧蜂窝龟甲纹理 (Flank Hexagonal Scutes)
        final flankScuteFill = Paint()..color = const Color(0xFF86EFAC).withValues(alpha: 0.45);
        final flankScuteBorder = Paint()
          ..color = const Color(0xFF14532D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8;

        // 左侧翼露出龟板 (3 块错落蜂窝鳞片)
        final leftScutes = [
          const Offset(-52, 22),
          const Offset(-56, 38),
          const Offset(-50, 54),
        ];
        for (final pos in leftScutes) {
          canvas.drawCircle(pos, 8.5, flankScuteFill);
          canvas.drawCircle(pos, 8.5, flankScuteBorder);
        }

        // 右侧翼露出龟板 (3 块错落蜂窝鳞片)
        final rightScutes = [
          const Offset(52, 22),
          const Offset(56, 38),
          const Offset(50, 54),
        ];
        for (final pos in rightScutes) {
          canvas.drawCircle(pos, 8.5, flankScuteFill);
          canvas.drawCircle(pos, 8.5, flankScuteBorder);
        }

        // 顶部小背包提手挂环 (Backpack Loop peeking over neck)
        final loopPaint = Paint()
          ..color = const Color(0xFFB45309)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round;
        final loopPath = Path()
          ..moveTo(-10, -3)
          ..quadraticBezierTo(0, -11, 10, -3);
        canvas.drawPath(loopPath, loopPaint);
      }
    }
  }

  /// 绘制头部帽子配饰
  void _drawHeadDecorations(Canvas canvas, Offset headCenter) {
    var headDeco = model.decorations['head'];
    // 觉醒特性：元气运动喵未佩戴头饰时，自动觉醒佩戴运动发带
    if ((headDeco == null || headDeco == 'none') && model.personality == 'ATHLETE') {
      headDeco = 'band_sport';
    }
    if (headDeco == null || headDeco == 'none') return;

    final inkColor = _storybookInkColor(model.skinId);
    final inkOutline = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    if (headDeco == 'band_sport') {
      // 🏃 元气运动发带 (贴合波可圆穹额头的弧面织布发带 + 描边徽章 + 双层飘带)
      final cx = headCenter.dx;
      final cy = headCenter.dy;

      final bandPath = Path()
        ..moveTo(cx - 45, cy - 30)
        ..quadraticBezierTo(cx, cy - 37, cx + 45, cy - 30)
        ..quadraticBezierTo(cx + 49, cy - 24, cx + 48, cy - 18)
        ..quadraticBezierTo(cx, cy - 24, cx - 48, cy - 18)
        ..quadraticBezierTo(cx - 49, cy - 24, cx - 45, cy - 30)
        ..close();

      // 额头接触软阴影（让发带贴合在毛发上，而不是漂浮的红条）
      canvas.drawPath(
        bandPath.shift(const Offset(0, 3.0)),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );

      // 3D 圆柱织布横向渐变（左右微暗、中央受光）
      final bandBounds = Rect.fromLTWH(cx - 50, cy - 38, 100, 22);
      canvas.drawPath(
        bandPath,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFFC81E1E),
              Color(0xFFEF4444),
              Color(0xFFF87171),
              Color(0xFFEF4444),
              Color(0xFFC81E1E),
            ],
            stops: [0.0, 0.22, 0.5, 0.78, 1.0],
          ).createShader(bandBounds),
      );

      // 裁切至发带内部绘制弧面高光、双奶油白运动滚边与两侧布褶
      canvas.save();
      canvas.clipPath(bandPath);
      canvas.drawPath(
        Path()
          ..moveTo(cx - 46, cy - 31)
          ..quadraticBezierTo(cx, cy - 38, cx + 46, cy - 31)
          ..lineTo(cx + 46, cy - 26)
          ..quadraticBezierTo(cx, cy - 33, cx - 46, cy - 26)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.24),
      );
      final stripePaint = Paint()
        ..color = const Color(0xFFFFFBEB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(cx - 47, cy - 27.5)
          ..quadraticBezierTo(cx, cy - 34.5, cx + 47, cy - 27.5),
        stripePaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx - 48, cy - 21.0)
          ..quadraticBezierTo(cx, cy - 27.5, cx + 48, cy - 21.0),
        stripePaint,
      );
      // 两侧织布轻微拉伸褶痕
      final creasePaint = Paint()
        ..color = const Color(0xFF991B1B).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(cx - 35, cy - 29)
          ..quadraticBezierTo(cx - 37, cy - 24, cx - 35, cy - 20),
        creasePaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx + 35, cy - 29)
          ..quadraticBezierTo(cx + 37, cy - 24, cx + 35, cy - 20),
        creasePaint,
      );
      canvas.restore();

      // 发带主轮廓描边
      canvas.drawPath(bandPath, inkOutline);

      // 中央立体圆形闪电徽章
      final badgeCenter = Offset(cx, cy - 27.5);
      canvas.drawCircle(
        badgeCenter + const Offset(0, 1.5),
        7.6,
        Paint()..color = Colors.black.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        badgeCenter,
        7.2,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.35),
            colors: [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
          ).createShader(Rect.fromCircle(center: badgeCenter, radius: 7.2)),
      );
      canvas.drawCircle(
        badgeCenter,
        7.2,
        Paint()
          ..color = const Color(0xFFD97706)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        badgeCenter,
        7.8,
        Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      final boltPath = Path()
        ..moveTo(badgeCenter.dx + 1.0, badgeCenter.dy - 4.8)
        ..lineTo(badgeCenter.dx - 3.6, badgeCenter.dy + 0.3)
        ..lineTo(badgeCenter.dx - 0.5, badgeCenter.dy + 0.3)
        ..lineTo(badgeCenter.dx - 1.6, badgeCenter.dy + 4.8)
        ..lineTo(badgeCenter.dx + 3.6, badgeCenter.dy - 0.8)
        ..lineTo(badgeCenter.dx + 0.6, badgeCenter.dy - 0.8)
        ..close();
      canvas.drawPath(boltPath, Paint()..color = const Color(0xFFF59E0B));
      canvas.drawPath(
        boltPath,
        Paint()
          ..color = const Color(0xFF92400E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..strokeJoin = StrokeJoin.round,
      );

      // 左侧太阳穴立体绳结与双层随风飘带
      final knotCenter = Offset(cx - 47, cy - 23);
      final flutter = math.sin(animTime * 5.0) * 3.0;
      final tailOutline = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final tailPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFEF4444), Color(0xFFDC2626), Color(0xFFB91C1C)],
        ).createShader(Rect.fromLTWH(knotCenter.dx - 24, knotCenter.dy - 6, 26, 32));

      // 较长下层飘带
      final longTail = Path()
        ..moveTo(knotCenter.dx - 1, knotCenter.dy + 1)
        ..quadraticBezierTo(
          knotCenter.dx - 12,
          knotCenter.dy + 8 + flutter * 0.6,
          knotCenter.dx - 18,
          knotCenter.dy + 22 + flutter,
        )
        ..lineTo(knotCenter.dx - 11, knotCenter.dy + 20 + flutter * 0.8)
        ..quadraticBezierTo(
          knotCenter.dx - 6,
          knotCenter.dy + 11 + flutter * 0.4,
          knotCenter.dx + 2,
          knotCenter.dy + 3,
        )
        ..close();
      canvas.drawPath(longTail, tailPaint);
      canvas.drawPath(
        Path()
          ..moveTo(knotCenter.dx - 2, knotCenter.dy + 4)
          ..quadraticBezierTo(
            knotCenter.dx - 9,
            knotCenter.dy + 11 + flutter * 0.5,
            knotCenter.dx - 14.5,
            knotCenter.dy + 20 + flutter * 0.9,
          ),
        Paint()
          ..color = const Color(0xFFFFFBEB).withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(longTail, tailOutline);

      // 较短上层俏皮飘带
      final shortTail = Path()
        ..moveTo(knotCenter.dx - 2, knotCenter.dy - 1)
        ..quadraticBezierTo(
          knotCenter.dx - 14,
          knotCenter.dy - 2 + flutter * 0.7,
          knotCenter.dx - 22,
          knotCenter.dy + 7 + flutter * 1.1,
        )
        ..lineTo(knotCenter.dx - 16, knotCenter.dy + 10 + flutter * 0.9)
        ..quadraticBezierTo(
          knotCenter.dx - 9,
          knotCenter.dy + 4 + flutter * 0.5,
          knotCenter.dx,
          knotCenter.dy + 2,
        )
        ..close();
      canvas.drawPath(shortTail, tailPaint);
      canvas.drawPath(shortTail, tailOutline);

      // 圆润打结绳结
      final knotRect = Rect.fromCenter(center: knotCenter, width: 11, height: 9.5);
      canvas.drawOval(
        knotRect,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.3),
            colors: [Color(0xFFF87171), Color(0xFFDC2626)],
          ).createShader(knotRect),
      );
      canvas.drawCircle(
        knotCenter + const Offset(-1.8, -1.6),
        1.5,
        Paint()..color = Colors.white.withValues(alpha: 0.55),
      );
      canvas.drawOval(
        knotRect,
        Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    } else if (headDeco == 'gold_crown_sparkle') {
      // 👑 专属·璀璨星辉皇冠 (羁绊4阶专属装扮：立体金属渐变 + 接触阴影 + 描边宝石)
      final crownCenter = Offset(headCenter.dx, headCenter.dy - 46);
      canvas.drawOval(
        Rect.fromCenter(center: crownCenter + const Offset(0, 2), width: 46, height: 9),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );
      final crownBase = Path()
        ..moveTo(crownCenter.dx - 24, crownCenter.dy)
        ..lineTo(crownCenter.dx - 26, crownCenter.dy - 22)
        ..lineTo(crownCenter.dx - 12, crownCenter.dy - 10)
        ..lineTo(crownCenter.dx, crownCenter.dy - 28)
        ..lineTo(crownCenter.dx + 12, crownCenter.dy - 10)
        ..lineTo(crownCenter.dx + 26, crownCenter.dy - 22)
        ..lineTo(crownCenter.dx + 24, crownCenter.dy)
        ..close();
      canvas.drawPath(
        crownBase,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFD97706), Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)],
          ).createShader(Rect.fromCenter(center: crownCenter + const Offset(0, -14), width: 52, height: 30)),
      );
      canvas.drawPath(crownBase, inkOutline);

      // 底部镶金饰边
      final bandRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(crownCenter.dx, crownCenter.dy - 2), width: 48, height: 6),
        const Radius.circular(3),
      );
      canvas.drawRRect(bandRRect, Paint()..color = const Color(0xFFF59E0B));
      canvas.drawRRect(bandRRect, inkOutline);

      // 顶峰三颗闪耀宝石（带描边与白点高光）
      for (final jewel in [
        (Offset(crownCenter.dx, crownCenter.dy - 28), 3.8, const Color(0xFFEF4444)),
        (Offset(crownCenter.dx - 26, crownCenter.dy - 22), 3.0, const Color(0xFF3B82F6)),
        (Offset(crownCenter.dx + 26, crownCenter.dy - 22), 3.0, const Color(0xFF3B82F6)),
      ]) {
        canvas.drawCircle(jewel.$1, jewel.$2, Paint()..color = jewel.$3);
        canvas.drawCircle(jewel.$1 + const Offset(-0.9, -0.9), jewel.$2 * 0.34, Paint()..color = Colors.white.withValues(alpha: 0.85));
        canvas.drawCircle(
          jewel.$1,
          jewel.$2,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }

      // 皇冠环绕微光星尘
      final starAngle = animTime * 3.5;
      final starX = crownCenter.dx + math.cos(starAngle) * 28.0;
      final starY = crownCenter.dy - 16.0 + math.sin(starAngle) * 7.0;
      canvas.drawCircle(Offset(starX, starY), 2.4, Paint()..color = Colors.white);
    } else if (headDeco == 'crown') {
      // 👑 璀璨金冠
      final crownCenter = Offset(headCenter.dx, headCenter.dy - 45);
      canvas.drawOval(
        Rect.fromCenter(center: crownCenter + const Offset(0, 2), width: 42, height: 8),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );
      final crownBase = Path()
        ..moveTo(crownCenter.dx - 22, crownCenter.dy)
        ..lineTo(crownCenter.dx - 24, crownCenter.dy - 18)
        ..lineTo(crownCenter.dx - 10, crownCenter.dy - 8)
        ..lineTo(crownCenter.dx, crownCenter.dy - 24)
        ..lineTo(crownCenter.dx + 10, crownCenter.dy - 8)
        ..lineTo(crownCenter.dx + 24, crownCenter.dy - 18)
        ..lineTo(crownCenter.dx + 22, crownCenter.dy)
        ..close();
      canvas.drawPath(
        crownBase,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFD97706), Color(0xFFFCD34D), Color(0xFFF59E0B), Color(0xFFB45309)],
          ).createShader(Rect.fromCenter(center: crownCenter + const Offset(0, -12), width: 48, height: 24)),
      );
      canvas.drawPath(crownBase, inkOutline);

      final bandRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(crownCenter.dx, crownCenter.dy - 1), width: 44, height: 5.5),
        const Radius.circular(2.7),
      );
      canvas.drawRRect(bandRRect, Paint()..color = const Color(0xFFB45309));
      canvas.drawRRect(bandRRect, inkOutline);

      for (final jewel in [
        (Offset(crownCenter.dx, crownCenter.dy - 23), 3.3, const Color(0xFFEF4444)),
        (Offset(crownCenter.dx - 23, crownCenter.dy - 17), 2.7, const Color(0xFF10B981)),
        (Offset(crownCenter.dx + 23, crownCenter.dy - 17), 2.7, const Color(0xFF0284C7)),
      ]) {
        canvas.drawCircle(jewel.$1, jewel.$2, Paint()..color = jewel.$3);
        canvas.drawCircle(jewel.$1 + const Offset(-0.8, -0.8), jewel.$2 * 0.34, Paint()..color = Colors.white.withValues(alpha: 0.85));
        canvas.drawCircle(
          jewel.$1,
          jewel.$2,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }
    } else if (headDeco == 'wizard_hat') {
      // 🧙‍♂️ 魔法巫师帽
      final baseCenter = Offset(headCenter.dx, headCenter.dy - 44);
      final hatGrad = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF312E81)],
        ).createShader(Rect.fromCenter(center: baseCenter + const Offset(0, -24), width: 58, height: 64));

      canvas.drawOval(
        Rect.fromCenter(center: baseCenter + const Offset(0, 3), width: 56, height: 12),
        Paint()..color = Colors.black.withValues(alpha: 0.16),
      );
      final brimRect = Rect.fromCenter(center: baseCenter, width: 58, height: 14);
      canvas.drawOval(brimRect, hatGrad);
      canvas.drawOval(brimRect, inkOutline);

      final cone = Path()
        ..moveTo(baseCenter.dx - 18, baseCenter.dy - 2)
        ..cubicTo(
          baseCenter.dx - 10, baseCenter.dy - 25,
          baseCenter.dx - 2, baseCenter.dy - 45,
          baseCenter.dx + 22, baseCenter.dy - 58,
        )
        ..cubicTo(
          baseCenter.dx + 12, baseCenter.dy - 40,
          baseCenter.dx + 8, baseCenter.dy - 25,
          baseCenter.dx + 18, baseCenter.dy - 2,
        )
        ..close();
      canvas.drawPath(cone, hatGrad);
      canvas.drawPath(cone, inkOutline);

      // 弧形金色帽带与星徽
      canvas.drawPath(
        Path()
          ..moveTo(baseCenter.dx - 17, baseCenter.dy - 3)
          ..quadraticBezierTo(baseCenter.dx, baseCenter.dy - 7, baseCenter.dx + 17, baseCenter.dy - 3),
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8
          ..strokeCap = StrokeCap.round,
      );
      final tipCenter = Offset(baseCenter.dx + 22, baseCenter.dy - 58);
      canvas.drawCircle(tipCenter, 3.6, Paint()..color = const Color(0xFFFBBF24));
      canvas.drawCircle(tipCenter, 3.6, inkOutline);
    } else if (headDeco == 'straw_hat') {
      // 👒 田园草帽
      final baseCenter = Offset(headCenter.dx, headCenter.dy - 44);
      canvas.drawOval(
        Rect.fromCenter(center: baseCenter + const Offset(0, 3), width: 62, height: 14),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );
      final strawGrad = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFEF08A), Color(0xFFFDE047), Color(0xFFEAB308)],
        ).createShader(Rect.fromCenter(center: baseCenter + const Offset(0, -10), width: 64, height: 34));

      final brimRect = Rect.fromCenter(center: baseCenter, width: 64, height: 16);
      canvas.drawOval(brimRect, strawGrad);
      canvas.drawOval(brimRect, inkOutline);

      final dome = Path()
        ..moveTo(baseCenter.dx - 18, baseCenter.dy)
        ..cubicTo(
          baseCenter.dx - 18, baseCenter.dy - 22,
          baseCenter.dx + 18, baseCenter.dy - 22,
          baseCenter.dx + 18, baseCenter.dy,
        )
        ..close();
      canvas.drawPath(dome, strawGrad);
      canvas.drawPath(dome, inkOutline);

      final ribbonRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(baseCenter.dx, baseCenter.dy - 2), width: 36, height: 5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(ribbonRRect, Paint()..color = const Color(0xFFEF4444));
      canvas.drawRRect(ribbonRRect, Paint()..color = inkColor..style = PaintingStyle.stroke..strokeWidth = 1.4);
      final tail = Path()
        ..moveTo(baseCenter.dx + 18, baseCenter.dy - 1)
        ..quadraticBezierTo(baseCenter.dx + 24, baseCenter.dy + 4, baseCenter.dx + 26, baseCenter.dy + 12);
      canvas.drawPath(tail, Paint()..color = const Color(0xFFEF4444)..style = PaintingStyle.stroke..strokeWidth = 3.2..strokeCap = StrokeCap.round);
    } else if (headDeco == 'sailor_cap') {
      // ⚓ 蔚蓝水手帽（柔和绘本描边 + 立体帽冠 + 金色小锚徽 + 飘动缎带）
      final baseCenter = Offset(headCenter.dx, headCenter.dy - 44);
      canvas.drawOval(
        Rect.fromCenter(center: baseCenter + const Offset(0, 3), width: 48, height: 10),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );

      // 后侧海军蓝飘带
      final flutter = math.sin(animTime * 4.5) * 2.5;
      final ribbonPaint = Paint()..color = const Color(0xFF1E3A8A);
      final rTail = Path()
        ..moveTo(baseCenter.dx - 16, baseCenter.dy - 1)
        ..quadraticBezierTo(baseCenter.dx - 24, baseCenter.dy + 6 + flutter, baseCenter.dx - 28, baseCenter.dy + 15 + flutter)
        ..lineTo(baseCenter.dx - 21, baseCenter.dy + 14 + flutter)
        ..quadraticBezierTo(baseCenter.dx - 18, baseCenter.dy + 6, baseCenter.dx - 12, baseCenter.dy)
        ..close();
      canvas.drawPath(rTail, ribbonPaint);
      canvas.drawPath(rTail, inkOutline);

      final bodyPath = Path()
        ..moveTo(baseCenter.dx - 22, baseCenter.dy)
        ..quadraticBezierTo(baseCenter.dx - 28, baseCenter.dy - 14, baseCenter.dx - 24, baseCenter.dy - 21)
        ..quadraticBezierTo(baseCenter.dx, baseCenter.dy - 26, baseCenter.dx + 24, baseCenter.dy - 21)
        ..quadraticBezierTo(baseCenter.dx + 28, baseCenter.dy - 14, baseCenter.dx + 22, baseCenter.dy)
        ..close();
      canvas.drawPath(
        bodyPath,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFE2E8F0)],
          ).createShader(Rect.fromCenter(center: baseCenter + const Offset(0, -12), width: 56, height: 28)),
      );
      canvas.drawPath(bodyPath, inkOutline);

      // 弧形海军蓝帽箍与双白条纹
      final bandRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(baseCenter.dx, baseCenter.dy - 2), width: 46, height: 7.5),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(
        bandRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF1E3A8A)],
          ).createShader(bandRRect.outerRect),
      );
      canvas.drawLine(
        Offset(baseCenter.dx - 20, baseCenter.dy - 2),
        Offset(baseCenter.dx + 20, baseCenter.dy - 2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.78)
          ..strokeWidth = 1.0,
      );
      canvas.drawRRect(bandRRect, inkOutline);

      // 金色小星徽
      final badgePos = Offset(baseCenter.dx, baseCenter.dy - 13);
      canvas.drawCircle(badgePos, 3.8, Paint()..color = const Color(0xFFFBBF24));
      canvas.drawCircle(badgePos + const Offset(-0.9, -0.9), 1.1, Paint()..color = Colors.white.withValues(alpha: 0.85));
      canvas.drawCircle(
        badgePos,
        3.8,
        Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    }
  }

  /// 绘制面部配饰 (黑框眼镜、飞行员墨镜、曲面战术全息目镜)
  void _drawFaceDecorations(Canvas canvas, Offset faceCenter) {
    var faceDeco = model.decorations['face'];
    // 觉醒特性：极客黑客喵未佩戴面饰时，自动觉醒战术全息目镜
    if ((faceDeco == null || faceDeco == 'none') && model.personality == 'HACKER') {
      faceDeco = 'hacker_viser';
    }
    if (faceDeco == null || faceDeco == 'none') return;

    final inkColor = _storybookInkColor(model.skinId);
    final inkOutline = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    if (faceDeco == 'glasses_black') {
      // 🤓 经典圆润黑框智能平光镜（半透镜片 + 柔和反光 + 弯鼻梁）
      final lensTint = Paint()..color = const Color(0x2AE0F2FE);
      final framePaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6;

      final leftFrame = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(faceCenter.dx - 22, faceCenter.dy - 2), width: 25, height: 19),
        const Radius.circular(7),
      );
      final rightFrame = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(faceCenter.dx + 22, faceCenter.dy - 2), width: 25, height: 19),
        const Radius.circular(7),
      );
      canvas.drawRRect(leftFrame, lensTint);
      canvas.drawRRect(rightFrame, lensTint);
      canvas.drawRRect(leftFrame, framePaint);
      canvas.drawRRect(rightFrame, framePaint);

      // 拱形鼻梁与弯折镜腿
      canvas.drawPath(
        Path()
          ..moveTo(faceCenter.dx - 9.5, faceCenter.dy - 2)
          ..quadraticBezierTo(faceCenter.dx, faceCenter.dy - 7, faceCenter.dx + 9.5, faceCenter.dy - 2),
        framePaint..strokeWidth = 2.2,
      );
      canvas.drawLine(Offset(faceCenter.dx - 34.5, faceCenter.dy - 2), Offset(faceCenter.dx - 44, faceCenter.dy - 5), framePaint);
      canvas.drawLine(Offset(faceCenter.dx + 34.5, faceCenter.dy - 2), Offset(faceCenter.dx + 44, faceCenter.dy - 5), framePaint);

      final glintPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(faceCenter.dx - 29, faceCenter.dy - 6), Offset(faceCenter.dx - 23, faceCenter.dy - 1), glintPaint);
      canvas.drawLine(Offset(faceCenter.dx + 15, faceCenter.dy - 6), Offset(faceCenter.dx + 21, faceCenter.dy - 1), glintPaint);
    } else if (faceDeco == 'sunglasses_cool') {
      // 😎 飞行员金边墨镜（经典水滴弧度镜片 + 立体渐变 + 双梁）
      final goldRim = Paint()
        ..color = const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1;
      for (final side in const <double>[-1, 1]) {
        final cx = faceCenter.dx + side * 22.0;
        final cy = faceCenter.dy - 1.5;
        final lens = Path()
          ..moveTo(cx - side * 12, cy - 8.5)
          ..quadraticBezierTo(cx, cy - 10.5, cx + side * 13, cy - 7.5)
          ..quadraticBezierTo(cx + side * 14, cy + 8.5, cx, cy + 9.5)
          ..quadraticBezierTo(cx - side * 12, cy + 8.5, cx - side * 12, cy - 8.5)
          ..close();
        canvas.drawPath(
          lens,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xEE334155), Color(0xF00F172A)],
            ).createShader(Rect.fromCenter(center: Offset(cx, cy), width: 28, height: 22)),
        );
        canvas.drawPath(
          lens,
          Paint()
            ..color = const Color(0x5538BDF8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.drawLine(
          Offset(cx - 7, cy + 5),
          Offset(cx + 6, cy - 6),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.25)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawPath(lens, goldRim);
      }
      // 双金鼻梁
      canvas.drawPath(
        Path()
          ..moveTo(faceCenter.dx - 16, faceCenter.dy - 9.5)
          ..quadraticBezierTo(faceCenter.dx, faceCenter.dy - 12.5, faceCenter.dx + 16, faceCenter.dy - 9.5),
        goldRim,
      );
      canvas.drawLine(Offset(faceCenter.dx - 10, faceCenter.dy - 2.5), Offset(faceCenter.dx + 10, faceCenter.dy - 2.5), goldRim);
    } else if (faceDeco == 'hacker_viser') {
      // 🕶️ 贴合脸弧的曲面全息战术护目镜（告别生硬蓝方块）
      final cx = faceCenter.dx;
      final cy = faceCenter.dy - 2;
      final visorPath = Path()
        ..moveTo(cx - 42, cy - 8)
        ..quadraticBezierTo(cx, cy - 16, cx + 42, cy - 8)
        ..quadraticBezierTo(cx + 45, cy, cx + 38, cy + 9)
        ..quadraticBezierTo(cx + 18, cy + 13, cx + 7, cy + 8)
        ..quadraticBezierTo(cx, cy + 3.5, cx - 7, cy + 8)
        ..quadraticBezierTo(cx - 18, cy + 13, cx - 38, cy + 9)
        ..quadraticBezierTo(cx - 45, cy, cx - 42, cy - 8)
        ..close();

      // 投影
      canvas.drawPath(
        visorPath.shift(const Offset(0, 2.5)),
        Paint()..color = Colors.black.withValues(alpha: 0.14),
      );

      final visorBounds = Rect.fromCenter(center: Offset(cx, cy), width: 90, height: 28);
      canvas.drawPath(
        visorPath,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xD80EA5E9), Color(0xBB4338CA), Color(0xD806B6D4)],
          ).createShader(visorBounds),
      );

      canvas.save();
      canvas.clipPath(visorPath);
      // 弧面高光带
      canvas.drawPath(
        Path()
          ..moveTo(cx - 40, cy - 6)
          ..quadraticBezierTo(cx, cy - 13, cx + 40, cy - 6)
          ..lineTo(cx + 40, cy - 1)
          ..quadraticBezierTo(cx, cy - 8, cx - 40, cy - 1)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
      // 扫描光束
      final scanY = visorBounds.top + ((animTime * 26.0) % visorBounds.height);
      canvas.drawLine(
        Offset(cx - 44, scanY),
        Offset(cx + 44, scanY),
        Paint()
          ..color = const Color(0xAAFFFFFF)
          ..strokeWidth = 1.4,
      );
      // 右眼全息准星与左眼指示灯
      final hudPaint = Paint()
        ..color = const Color(0xFF86EFAC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3;
      final reticle = Offset(cx + 21, cy + 1);
      canvas.drawCircle(reticle, 4.2, hudPaint);
      canvas.drawLine(reticle + const Offset(-6, 0), reticle + const Offset(6, 0), hudPaint);
      canvas.drawCircle(Offset(cx - 29, cy + 1), 2.1, Paint()..color = const Color(0xFF86EFAC));
      canvas.restore();

      // 双层描边（内青辉 + 外绘本墨线）
      canvas.drawPath(
        visorPath,
        Paint()
          ..color = const Color(0xFF67E8F9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawPath(visorPath, inkOutline..strokeWidth = 1.5);

      // 两侧耳机卡扣
      for (final side in const <double>[-1, 1]) {
        final earRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + side * 42, cy), width: 7, height: 14),
          const Radius.circular(3.5),
        );
        canvas.drawRRect(earRect, Paint()..color = const Color(0xFF1E293B));
        canvas.drawRRect(earRect, Paint()..color = const Color(0xFF38BDF8)..style = PaintingStyle.stroke..strokeWidth = 1.2);
      }
    }
  }

  /// 绘制前爪手持道具（统一绘本描边与立体高光）
  void _drawHandDecorations(Canvas canvas) {
    final handDeco = model.decorations['hand'];
    if (handDeco == null || handDeco == 'none') return;

    final inkColor = _storybookInkColor(model.skinId);
    final inkOutline = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    if (handDeco == 'keyboard_rgb') {
      // ⌨️ 极客 RGB 机械键盘（立体斜台面 + 描边 + 柔和键帽发光）
      final typeBounce = math.sin(animTime * 14.0) * 1.0;
      final kbCenter = Offset(0, 52 + typeBounce);
      final kbRect = Rect.fromCenter(center: kbCenter, width: 58, height: 24);
      final kbRRect = RRect.fromRectAndRadius(kbRect, const Radius.circular(5.5));
      canvas.drawRRect(kbRRect.shift(const Offset(0, 2.5)), Paint()..color = Colors.black.withValues(alpha: 0.16));
      canvas.drawRRect(
        kbRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF334155), Color(0xFF1E293B)],
          ).createShader(kbRect),
      );
      canvas.drawRRect(kbRRect, inkOutline);

      const colors = [
        Color(0xFFF87171),
        Color(0xFFFBBF24),
        Color(0xFF34D399),
        Color(0xFF38BDF8),
        Color(0xFF818CF8),
        Color(0xFFC084FC),
      ];
      const colW = 7.4;
      for (int row = 0; row < 2; row++) {
        for (int col = 0; col < 6; col++) {
          final colorIdx = (col + row + (animTime * 4.0).toInt()) % colors.length;
          final kx = kbCenter.dx - 21.5 + col * colW;
          final ky = kbCenter.dy - 7 + row * 7.0;
          final cap = RRect.fromRectAndRadius(Rect.fromLTWH(kx, ky, 5.8, 5.2), const Radius.circular(1.5));
          canvas.drawRRect(cap, Paint()..color = colors[colorIdx]);
          canvas.drawLine(
            Offset(kx + 1, ky + 1.2),
            Offset(kx + 4.8, ky + 1.2),
            Paint()..color = Colors.white.withValues(alpha: 0.45)..strokeWidth = 0.9,
          );
        }
      }
      // 空格键
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: kbCenter + const Offset(0, 8.2), width: 22, height: 3.6), const Radius.circular(1.6)),
        Paint()..color = const Color(0xFFE2E8F0),
      );
    } else if (handDeco == 'teaser_laser') {
      // 🪄 全息星光逗猫棒
      final stickAngle = -0.65 + math.sin(animTime * 4.0) * 0.15;
      const stickStart = Offset(18, 48);
      final stickEnd = Offset(
        stickStart.dx + math.cos(stickAngle) * 44,
        stickStart.dy + math.sin(stickAngle) * 44,
      );
      canvas.drawLine(stickStart, stickEnd, inkOutline..strokeWidth = 4.6);
      canvas.drawLine(
        stickStart,
        stickEnd,
        Paint()
          ..color = const Color(0xFF7DD3FC)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(stickEnd, 5.8, Paint()..color = const Color(0xFFEC4899));
      canvas.drawCircle(stickEnd, 5.8, inkOutline..strokeWidth = 1.4);
      canvas.drawCircle(stickEnd + const Offset(-1.5, -1.5), 2.0, Paint()..color = Colors.white);
      for (int i = 0; i < 3; i++) {
        final a = animTime * 5.0 + i * 2.1;
        canvas.drawCircle(
          Offset(stickEnd.dx + math.cos(a) * 9.0, stickEnd.dy + math.sin(a) * 9.0),
          1.9,
          Paint()..color = const Color(0xFFF9A8D4).withValues(alpha: 0.9),
        );
      }
    } else if (handDeco == 'coffee_cyber') {
      // ☕ 暖风外带咖啡杯（锥形杯身 + 奶白穹盖 + 蓝杯套 + 热气丝缕）
      const mc = Offset(-19, 51);
      final cup = Path()
        ..moveTo(mc.dx - 9, mc.dy - 9)
        ..lineTo(mc.dx + 9, mc.dy - 9)
        ..lineTo(mc.dx + 6.5, mc.dy + 12)
        ..lineTo(mc.dx - 6.5, mc.dy + 12)
        ..close();
      canvas.drawPath(cup.shift(const Offset(0, 2)), Paint()..color = Colors.black.withValues(alpha: 0.14));
      canvas.drawPath(cup, Paint()..color = const Color(0xFFFFFDF9));
      // 蓝色隔热杯套
      final sleeve = Path()
        ..moveTo(mc.dx - 8.2, mc.dy - 2.5)
        ..lineTo(mc.dx + 8.2, mc.dy - 2.5)
        ..lineTo(mc.dx + 7.2, mc.dy + 6.5)
        ..lineTo(mc.dx - 7.2, mc.dy + 6.5)
        ..close();
      canvas.drawPath(sleeve, Paint()..color = const Color(0xFF0EA5E9));
      canvas.drawCircle(mc + const Offset(0, 2), 2.0, Paint()..color = Colors.white.withValues(alpha: 0.9));
      canvas.drawPath(cup, inkOutline);
      // 圆顶杯盖
      final lid = RRect.fromRectAndRadius(
        Rect.fromCenter(center: mc + const Offset(0, -10.5), width: 21, height: 5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(lid, Paint()..color = Colors.white);
      canvas.drawRRect(lid, inkOutline);
      final steamX = math.sin(animTime * 3.5) * 2.0;
      canvas.drawPath(
        Path()
          ..moveTo(mc.dx - 2, mc.dy - 15)
          ..quadraticBezierTo(mc.dx - 5 + steamX, mc.dy - 20, mc.dx - 1, mc.dy - 24),
        Paint()
          ..color = const Color(0x9938BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    } else if (handDeco == 'gamepad_retro') {
      // 🕹️ 8-bit 复古像素掌机（柔白圆润机身 + 薄荷绿屏幕 + 精致十字键与按键）
      const padCenter = Offset(0, 52);
      final padRect = Rect.fromCenter(center: padCenter, width: 40, height: 28);
      final padRRect = RRect.fromRectAndRadius(padRect, const Radius.circular(6));
      canvas.drawRRect(padRRect.shift(const Offset(0, 2.2)), Paint()..color = Colors.black.withValues(alpha: 0.14));
      canvas.drawRRect(
        padRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF8FAFC), Color(0xFFCBD5E1)],
          ).createShader(padRect),
      );
      canvas.drawRRect(padRRect, inkOutline);

      final screenRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(padCenter.dx, padCenter.dy - 3.5), width: 25, height: 13.5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(screenRect, Paint()..color = const Color(0xFF86EFAC));
      canvas.drawRRect(screenRect, Paint()..color = const Color(0xFF334155)..style = PaintingStyle.stroke..strokeWidth = 1.2);
      canvas.drawRect(Rect.fromLTWH(screenRect.left + 6, screenRect.top + 4, 4, 4), Paint()..color = const Color(0xFF15803D));
      // 十字方向键
      canvas.drawRect(Rect.fromCenter(center: Offset(padCenter.dx - 10, padCenter.dy + 7.5), width: 7.5, height: 2.6), Paint()..color = const Color(0xFF334155));
      canvas.drawRect(Rect.fromCenter(center: Offset(padCenter.dx - 10, padCenter.dy + 7.5), width: 2.6, height: 7.5), Paint()..color = const Color(0xFF334155));
      // 双红圆键
      canvas.drawCircle(Offset(padCenter.dx + 8, padCenter.dy + 8.5), 2.2, Paint()..color = const Color(0xFFEF4444));
      canvas.drawCircle(Offset(padCenter.dx + 13, padCenter.dy + 6.5), 2.2, Paint()..color = const Color(0xFFF43F5E));
    } else if (handDeco == 'dumbbell_power') {
      // 🏋️ 能量哑铃（立体金属杆 + 双层切面配重片 + 绘本描边）
      const dbCenter = Offset(0, 54);
      canvas.drawLine(Offset(dbCenter.dx - 18, dbCenter.dy), Offset(dbCenter.dx + 18, dbCenter.dy), inkOutline..strokeWidth = 6.4);
      canvas.drawLine(
        Offset(dbCenter.dx - 18, dbCenter.dy),
        Offset(dbCenter.dx + 18, dbCenter.dy),
        Paint()
          ..color = const Color(0xFFE2E8F0)
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round,
      );
      for (final side in const <double>[-1, 1]) {
        final cx = dbCenter.dx + side * 15.5;
        final outer = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, dbCenter.dy), width: 9, height: 23), const Radius.circular(3.5));
        canvas.drawRRect(
          outer,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
            ).createShader(outer.outerRect),
        );
        canvas.drawRRect(outer, inkOutline..strokeWidth = 1.6);
        canvas.drawLine(
          Offset(cx - 2.2, dbCenter.dy - 8),
          Offset(cx - 2.2, dbCenter.dy + 8),
          Paint()..color = Colors.white.withValues(alpha: 0.45)..strokeWidth = 1.2,
        );
      }
    }
  }

  /// 绘制禅意蒲团软垫 (佛系大懒喵或榻榻米房专属)
  void _drawZenCushion(Canvas canvas, Offset center) {
    final isZenNeeded = model.personality == 'LAZY' || model.habitat == 'zen_tatami' || model.decorations['back'] == 'cushion_zen';
    if (!isZenNeeded) return;

    final cushionCenter = Offset(center.dx, center.dy + 66);
    final cushionRect = Rect.fromCenter(center: cushionCenter, width: 130, height: 32);

    final matPaint = Paint()..color = const Color(0xFFFDE68A);
    final borderPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    canvas.drawOval(cushionRect, matPaint);
    canvas.drawOval(cushionRect, borderPaint);

    final weavePaint = Paint()
      ..color = const Color(0xFFB45309).withValues(alpha: 0.3)
      ..strokeWidth = 1.0;
    for (double x = cushionRect.left + 16; x < cushionRect.right - 16; x += 12) {
      canvas.drawLine(Offset(x, cushionCenter.dy - 8), Offset(x, cushionCenter.dy + 8), weavePaint);
    }
    canvas.drawCircle(cushionCenter, 4.0, Paint()..color = const Color(0xFFDC2626));
    canvas.drawLine(Offset(cushionRect.right - 4, cushionCenter.dy), Offset(cushionRect.right + 12, cushionCenter.dy + 8), Paint()..color = const Color(0xFFDC2626)..strokeWidth = 2.0);
  }

  /// 绘制家园小窝场景特效 (Habitat Effects)
  void _drawHabitatEffects(Canvas canvas, Size size, Offset center) {
    final habitat = model.habitat;
    if (habitat == 'default' || habitat == 'none') return;

    if (habitat == 'neon_matrix') {
      // 💻 暗夜霓虹极客房：赛博矩阵代码雨与全息地面
      const streamCount = 8;
      for (int i = 0; i < streamCount; i++) {
        final x = (size.width / (streamCount + 1)) * (i + 1);
        final speed = 40.0 + (i * 12.0);
        final yHead = ((animTime * speed) + (i * 35.0)) % (size.height + 60) - 30;

        final streamPath = Path()
          ..moveTo(x, yHead - 45)
          ..lineTo(x, yHead);
        final trailPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x000EA5E9), Color(0x6600F0FF)],
          ).createShader(Rect.fromLTWH(x - 2, yHead - 45, 4, 45))
          ..strokeWidth = 2.0;
        canvas.drawPath(streamPath, trailPaint);
        canvas.drawCircle(Offset(x, yHead), 2.2, Paint()..color = const Color(0xFF38BDF8));
      }

      final gridPaint = Paint()
        ..color = const Color(0x1800F0FF)
        ..strokeWidth = 1.2;
      final groundY = center.dy + 72;
      for (double gy = groundY; gy < size.height; gy += 14) {
        canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
      }
      for (double gx = 0; gx < size.width; gx += 32) {
        canvas.drawLine(Offset(gx, groundY), Offset(center.dx + (gx - center.dx) * 1.5, size.height), gridPaint);
      }

    } else if (habitat == 'retro_arcade') {
      // 🕹️ 复古像素游戏机房：Synthwave 霓虹脉冲与 8-bit 星星
      const starCount = 6;
      for (int i = 0; i < starCount; i++) {
        final sx = (size.width * 0.15) + (i * (size.width * 0.7 / starCount));
        final sy = 30.0 + math.sin(animTime * 2.5 + i) * 14.0;
        final starSize = 3.5 + math.sin(animTime * 4.0 + i) * 1.5;

        final starPaint = Paint()..color = (i % 2 == 0) ? const Color(0xFFF472B6) : const Color(0xFF38BDF8);
        canvas.drawRect(Rect.fromCenter(center: Offset(sx, sy), width: starSize, height: starSize * 2.5), starPaint);
        canvas.drawRect(Rect.fromCenter(center: Offset(sx, sy), width: starSize * 2.5, height: starSize), starPaint);
      }

      final scanY = (animTime * 35.0) % size.height;
      canvas.drawLine(
        Offset(0, scanY),
        Offset(size.width, scanY),
        Paint()..color = const Color(0x15EC4899)..strokeWidth = 3.0,
      );

    } else if (habitat == 'summer_beach') {
      // 🏖️ 夏日海滩：暖阳金晕、动态舒缓海浪
      final sunCenter = Offset(center.dx, center.dy - 40);
      final sunGlow = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x22FBBF24), Color(0x00F59E0B)],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: 90));
      canvas.drawCircle(sunCenter, 90, sunGlow);

      final wavePaint = Paint()
        ..color = const Color(0x2838BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      final wavePath = Path();
      final waveY = center.dy + 62;
      wavePath.moveTo(0, waveY);
      for (double x = 0; x <= size.width; x += 15) {
        final y = waveY + math.sin(animTime * 2.5 + x * 0.04) * 4.5;
        wavePath.lineTo(x, y);
      }
      canvas.drawPath(wavePath, wavePaint);

    } else if (habitat == 'zen_tatami') {
      // 🍵 佛系禅意蒲团室：柔和暖光与樱花花瓣
      final lanternGlow = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x18F59E0B), Color(0x00D97706)],
        ).createShader(Rect.fromCircle(center: center, radius: 100));
      canvas.drawCircle(center, 100, lanternGlow);

      for (int i = 0; i < 5; i++) {
        final px = (size.width * 0.1) + ((animTime * 22.0 + i * 50.0) % (size.width * 0.85));
        final py = 20.0 + ((animTime * 18.0 + i * 40.0) % (size.height * 0.75));
        final petalRot = animTime * 1.5 + i;

        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(petalRot);
        canvas.drawOval(const Rect.fromLTWH(-4, -2, 8, 4), Paint()..color = const Color(0xAAF472B6));
        canvas.restore();
      }
    }
  }

  /// 绘制绝活专属物理道具与视觉特效
  void _drawActionProps(Canvas canvas, SkinConfig skin) {
    // 1. 喵影神捕 (发条机械小老鼠在地上乱窜)
    if (state == 'CATCH_MOUSE') {
      final mouseX = math.sin(animTime * 4.5) * 56.0;
      const mouseY = 64.0;
      final movingLeft = math.cos(animTime * 4.5) < 0;

      canvas.save();
      canvas.translate(mouseX, mouseY);
      if (movingLeft) canvas.scale(-1, 1);

      // 机械鼠身
      final mouseBody = Paint()..color = const Color(0xFF94A3B8);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 14), mouseBody);
      // 小耳朵
      final mouseEar = Paint()..color = const Color(0xFFF472B6);
      canvas.drawCircle(const Offset(-4, -6), 3.5, mouseEar);
      // 黑眼睛
      final mouseEye = Paint()..color = Colors.black;
      canvas.drawCircle(const Offset(8, -2), 1.5, mouseEye);
      // 发条钥匙
      final keyPaint = Paint()
        ..color = const Color(0xFFFACC15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawLine(const Offset(-2, -7), const Offset(-2, -12), keyPaint);
      canvas.drawCircle(const Offset(-2, -13), 3, keyPaint);
      // 尾巴
      final tailPaint = Paint()
        ..color = const Color(0xFFF472B6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawLine(const Offset(-12, 0), const Offset(-20, -4), tailPaint);

      canvas.restore();
    }

    // 2. 玩毛线球 (粉红毛线团在双爪间真实滚动受力反弹，解开拖尾毛线绳蜿蜒于地面)
    else if (state == 'PLAY_YARN') {
      final ballSwayX = math.sin(animTime * 7.0) * 8.5;
      final ballBounceY = 54.0 - math.sin(animTime * 14.0).abs() * 5.0;
      final ballCenter = Offset(ballSwayX, ballBounceY);
      const ballRadius = 13.5;

      // 1. 地面柔和接触阴影
      final shadowPaint = Paint()..color = const Color(0x35000000);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ballSwayX, 64.0), width: 26.0, height: 7.0),
        shadowPaint,
      );

      // 2. 解开蜿蜒于猫咪身前地面的毛线拖尾
      final threadPaint = Paint()
        ..color = const Color(0xFFF43F5E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      final tPath = Path()
        ..moveTo(ballCenter.dx, ballCenter.dy + 8)
        ..cubicTo(ballCenter.dx - 14, ballCenter.dy + 12, ballCenter.dx - 24, 62, ballCenter.dx - 42, 62)
        ..quadraticBezierTo(ballCenter.dx - 52, 62, ballCenter.dx - 56, 56);
      canvas.drawPath(tPath, threadPaint);

      // 3. 毛线球 3D 球体渐变
      final ballRect = Rect.fromCircle(center: ballCenter, radius: ballRadius);
      final sphereShader = const RadialGradient(
        center: Alignment(-0.35, -0.35),
        radius: 0.95,
        colors: [Color(0xFFFFE4E6), Color(0xFFFB7185), Color(0xFFBE123C)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(ballRect);
      canvas.drawCircle(ballCenter, ballRadius, Paint()..shader = sphereShader);

      // 4. 毛线缠绕立体纹理 (随爪爪拨弄节奏高速自转)
      canvas.save();
      canvas.translate(ballCenter.dx, ballCenter.dy);
      canvas.rotate(animTime * 10.0);

      final lineLight = Paint()
        ..color = Colors.white.withValues(alpha: 0.60)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final lineDark = Paint()
        ..color = const Color(0xFF881337).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: ballRadius * 0.70), 0.2, 2.4, false, lineDark);
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: ballRadius * 0.68), 0.2, 2.4, false, lineLight);

      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: ballRadius * 0.85), 3.0, 2.2, false, lineDark);
      canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: ballRadius * 0.83), 3.0, 2.2, false, lineLight);

      canvas.drawArc(Rect.fromCircle(center: const Offset(2, -2), radius: ballRadius * 0.55), 1.6, 2.6, false, lineLight);

      // 散开的羊毛小绒毛
      canvas.drawLine(
        const Offset(ballRadius * 0.7, -ballRadius * 0.3),
        const Offset(ballRadius * 1.2, -ballRadius * 0.55),
        lineLight..strokeWidth = 1.6,
      );

      canvas.restore();

      // 5. 球体高光点
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ballCenter.dx - 4, ballCenter.dy - 4), width: 5.5, height: 3.2),
        Paint()..color = Colors.white.withValues(alpha: 0.70),
      );

      // 6. 爪爪拍球激起的欢快微绒毛粒子 (Playful fluff puffs)
      final fluffPaint = Paint()..color = const Color(0xFFFBCFE8).withValues(alpha: 0.65);
      canvas.drawCircle(Offset(ballCenter.dx - 12 + math.sin(animTime * 12.0) * 3, ballCenter.dy - 10), 1.6, fluffPaint);
      canvas.drawCircle(Offset(ballCenter.dx + 14 + math.cos(animTime * 12.0) * 3, ballCenter.dy - 8), 1.4, fluffPaint);
    }

    // 3. 听歌点头 (戴着酷酷的 DJ 大耳机 + 音符漂浮)
    else if (state == 'HEAD_BOB_MUSIC') {
      const hCenter = Offset(0, -18);

      // 耳机横梁
      final bandPaint = Paint()
        ..color = const Color(0xFF4F46E5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(Rect.fromCenter(center: Offset(hCenter.dx, hCenter.dy - 12), width: 96, height: 80), math.pi, math.pi, false, bandPaint);

      // 左右耳罩
      final cupPaint = Paint()..color = const Color(0xFF6366F1);
      final padPaint = Paint()..color = const Color(0xFF818CF8);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hCenter.dx - 48, hCenter.dy - 10), width: 14, height: 28), const Radius.circular(6)), cupPaint);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hCenter.dx - 44, hCenter.dy - 10), width: 8, height: 24), const Radius.circular(4)), padPaint);

      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hCenter.dx + 48, hCenter.dy - 10), width: 14, height: 28), const Radius.circular(6)), cupPaint);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hCenter.dx + 44, hCenter.dy - 10), width: 8, height: 24), const Radius.circular(4)), padPaint);

      // 飞舞的音符（使用透明度分级复用，避免每帧新建 TextPainter）
      final t = (animTime * 2.0) % 2.0;
      final noteAlpha = (1.0 - t / 2.0).clamp(0.0, 1.0);
      final noteIdx = (noteAlpha * (_kMusicSinglePainters.length - 1)).round().clamp(0, _kMusicSinglePainters.length - 1);
      final notePainter = t > 1.0 ? _kMusicDoublePainters[noteIdx] : _kMusicSinglePainters[noteIdx];
      notePainter.paint(canvas, Offset(28 + t * 12, -50 - t * 20));
    }

    // 4. 扑捉蝴蝶 (彩光蝴蝶在头顶回旋飞舞)
    else if (state == 'CHASE_BUTTERFLY') {
      final bfX = math.sin(animTime * 3.2) * 52.0;
      final bfY = -68.0 + math.sin(animTime * 6.4) * 16.0;
      final flap = math.sin(animTime * 20.0).abs();

      canvas.save();
      canvas.translate(bfX, bfY);

      // 蝴蝶翅膀
      canvas.drawOval(Rect.fromCenter(center: Offset(-6 * flap, -4), width: 12 * flap, height: 16), _kButterflyWingPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(6 * flap, -4), width: 12 * flap, height: 16), _kButterflyWingPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 3, height: 12), _kButterflyBodyPaint);

      canvas.restore();
    }

    // 5. 眩晕星星 (3颗金色五角星环绕头顶旋转)
    else if (state == 'DIZZY') {
      for (int i = 0; i < 3; i++) {
        final angle = animTime * 6.0 + i * (2 * math.pi / 3);
        final sx = math.cos(angle) * 45.0;
        final sy = -40.0 + math.sin(angle) * 14.0;
        _kStar15Painter.paint(canvas, Offset(sx - 7, sy - 7));
      }
    }

    // 6. 欢喜转圈 (星光与金星 3D 环绕光环)
    else if (state == 'HAPPY_SPIN') {
      // 星光只在真正跑起来时出现，并跟着圈数一起绕（预备/收势时收拢消失）
      final intensity = _spinChase;
      if (intensity > 0.03) {
        final k = 0.35 + 0.65 * intensity;
        for (int i = 0; i < 6; i++) {
          final angle = _spinOrbit * 2.0 + i * (math.pi / 3);
          final radius = 62.0 * k;
          final sx = math.cos(angle) * radius;
          final sy = -14.0 + math.sin(angle) * radius * 0.35;
          final depth = math.sin(angle);
          final starSize = depth > 0 ? 17.0 : 12.0;
          final spPainter = (i % 2 == 0)
              ? (depth > 0 ? _kSparkle17Painter : _kSparkle12Painter)
              : (depth > 0 ? _kStar17Painter : _kStar12Painter);
          canvas.save();
          canvas.translate(sx, sy);
          canvas.scale(k, k);
          spPainter.paint(canvas, Offset(-starSize / 2, -starSize / 2));
          canvas.restore();
        }
      }
    }
  }

  void _drawSleepZzz(Canvas canvas) {
    final t = (animTime * 1.5) % 3.0;
    final alpha = (1.0 - (t / 3.0)).clamp(0.0, 1.0);
    final idx = (alpha * (_kZzzPainters.length - 1)).round().clamp(0, _kZzzPainters.length - 1);
    _kZzzPainters[idx].paint(canvas, Offset(25 + t * 6, -55 - t * 14));
  }

  /// 纸箱藏猫猫模式渲染
  void _drawCardboardBoxMode(Canvas canvas, Size size, Offset center, SkinConfig skin) {
    canvas.translate(center.dx, center.dy);

    // 1. 快递箱后盖
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-55, -20, 110, 80), const Radius.circular(8)), _kCardboardBackPaint);

    // 2. 探出的小脑袋与两只大眼睛
    canvas.save();
    canvas.translate(0, -18);
    _drawHead(canvas, skin);
    canvas.restore();

    // 3. 快递箱前挡板 (瓦楞纸色泽)
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-60, 5, 120, 65), const Radius.circular(6)), _kCardboardFrontPaint);

    // 胶带封装
    canvas.drawRect(const Rect.fromLTWH(-16, 5, 32, 65), _kCardboardTapePaint);

    // 箱子印花 "📦 POKO"
    _kBoxLabelPainter.paint(canvas, const Offset(-34, 38));

    // 搭在箱子边沿的两只白色小猫爪
    canvas.drawOval(Rect.fromCenter(center: const Offset(-26, 8), width: 18, height: 13), _kWhitePawPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(26, 8), width: 18, height: 13), _kWhitePawPaint);
  }

  /// 贴边探头偷看模式渲染
  void _drawEdgePeek(Canvas canvas, Size size, Offset center, SkinConfig skin) {
    canvas.translate(center.dx, center.dy);
    final isLeft = (state == 'PEEK_LEFT');

    if (!isLeft) {
      canvas.scale(-1, 1);
    }

    // 侧倾探头
    canvas.rotate(0.18);
    _drawHead(canvas, skin);

    // 单爪扣住边缘
    canvas.drawOval(Rect.fromCenter(center: const Offset(36, 12), width: 20, height: 14), _kWhitePawPaint);
  }

  @override
  bool shouldRepaint(covariant PetPainter oldDelegate) {
    return animTime != oldDelegate.animTime ||
        state != oldDelegate.state ||
        touchPos != oldDelegate.touchPos ||
        facingLeft != oldDelegate.facingLeft ||
        petProgress != oldDelegate.petProgress ||
        isPurring != oldDelegate.isPurring ||
        twitchEar != oldDelegate.twitchEar ||
        isHunting != oldDelegate.isHunting ||
        isTailPuffed != oldDelegate.isTailPuffed ||
        isNight != oldDelegate.isNight ||
        isAirplaneEars != oldDelegate.isAirplaneEars ||
        isBlep != oldDelegate.isBlep ||
        winkEye != oldDelegate.winkEye ||
        isSlowBlink != oldDelegate.isSlowBlink ||
        userScale != oldDelegate.userScale ||
        tiltX != oldDelegate.tiltX ||
        stateElapsed != oldDelegate.stateElapsed ||
        focusLean != oldDelegate.focusLean ||
        _skinId != oldDelegate._skinId ||
        _habitat != oldDelegate._habitat ||
        _isSleeping != oldDelegate._isSleeping ||
        _personality != oldDelegate._personality ||
        _decorationsKey != oldDelegate._decorationsKey ||
        decorationLayer != oldDelegate.decorationLayer;
  }
}

/// 追尾转圈的时间轴编排（单位：秒，总长 5.2 秒，与页面里该动作的时长对齐）。
///
/// 以前这个动作是「匀速抖动」：从第一帧就全速转，5 秒后戛然而止，
/// 既没有起势也没有收势，看起来像一段循环素材而不是一只活猫。
/// 现在拆成五段：预备下蹲 → 加速 → 匀速狂转 → 减速 → 停稳回弹。
class _SpinTimeline {
  /// 动作总长
  static const double total = 5.2;

  /// 预备结束（压低重心、尾巴挑逗，尚未开跑）
  static const double windupEnd = 0.55;

  /// 加速结束（达到全速）
  static const double accelEnd = 1.35;

  /// 开始减速
  static const double decelStart = 3.85;

  /// 完全停稳
  static const double stopAt = 4.65;

  /// 总圈数。必须是整数：停稳时正好转回正面，不会卡在侧脸或后脑勺。
  static const int turns = 3;

  /// 跑动段总长（预备结束 → 完全停稳）
  static const double _span = stopAt - windupEnd;

  /// 加速段 / 减速段各占跑动段的比例
  static const double _rampIn = (accelEnd - windupEnd) / _span;
  static const double _rampOut = (stopAt - decelStart) / _span;

  /// 梯形速度曲线下的总面积（全速段 + 两个斜坡）
  static const double _area = 1.0 - _rampIn * 0.5 - _rampOut * 0.5;

  /// 绕圈进度 0..1（梯形速度曲线的积分，起止速度都是 0）
  static double turnProgress(double t) {
    if (t <= windupEnd) return 0.0;
    if (t >= stopAt) return 1.0;
    final u = (t - windupEnd) / _span;
    double area;
    if (u < _rampIn) {
      final x = u / _rampIn;
      area = _rampIn * (x * x * x - 0.5 * x * x * x * x);
    } else if (u <= 1.0 - _rampOut) {
      area = _rampIn * 0.5 + (u - _rampIn);
    } else {
      final y = (1.0 - u) / _rampOut;
      area = _area - _rampOut * (y * y * y - 0.5 * y * y * y * y);
    }
    return (area / _area).clamp(0.0, 1.0);
  }

  /// 追尾强度 0..1：预备与收势时为 0，全速时为 1
  static double chase(double t) {
    if (t <= windupEnd || t >= stopAt) return 0.0;
    final u = (t - windupEnd) / _span;
    if (u < _rampIn) {
      final x = u / _rampIn;
      return x * x * (3.0 - 2.0 * x);
    }
    if (u <= 1.0 - _rampOut) return 1.0;
    final y = (1.0 - u) / _rampOut;
    return y * y * (3.0 - 2.0 * y);
  }

  /// 预备下蹲量 0..1：先压低蓄力，起跑后迅速释放
  static double crouch(double t) {
    if (t <= 0.0 || t >= accelEnd) return 0.0;
    if (t < windupEnd) {
      return math.sin((t / windupEnd) * math.pi * 0.5);
    }
    final x = (t - windupEnd) / (accelEnd - windupEnd);
    return (1.0 - x) * (1.0 - x);
  }

  /// 收势回弹：停稳后两下递减的余震
  static double settle(double t) {
    if (t <= stopAt) return 0.0;
    final x = ((t - stopAt) / (total - stopAt)).clamp(0.0, 1.0);
    return math.sin(x * math.pi * 3.0) * (1.0 - x) * 0.8;
  }
}

class _HeadPaintCache {
  final Paint headPaint;
  final Paint foreheadGlowPaint;
  final Paint headRimPaint;

  const _HeadPaintCache({
    required this.headPaint,
    required this.foreheadGlowPaint,
    required this.headRimPaint,
  });
}

class _BodyPaintCache {
  final double bodyW;
  final double bodyH;
  final double bodyY;
  final Rect bodyRect;
  final Paint bodyPaint;
  final Paint borderPaint;
  final Paint rimPaint;
  final Rect chinOcclusionRect;
  final Paint chinOcclusionPaint;

  const _BodyPaintCache({
    required this.bodyW,
    required this.bodyH,
    required this.bodyY,
    required this.bodyRect,
    required this.bodyPaint,
    required this.borderPaint,
    required this.rimPaint,
    required this.chinOcclusionRect,
    required this.chinOcclusionPaint,
  });
}
