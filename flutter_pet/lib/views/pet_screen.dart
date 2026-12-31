import 'dart:async';
import '../theme/poko_theme.dart';
import '../widgets/bouncy_touch_feedback.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pet_model.dart';
import '../models/memo_model.dart';
import '../renderers/pet_painter.dart';
import 'backpack_drawer.dart';
import 'dialogs/feeding_dialog.dart';
import 'dialogs/action_dialog.dart';
import 'dialogs/memory_album_dialog.dart';
import 'memo_screen.dart';
import '../services/overlay_service.dart';
import '../services/sound_service.dart';
import '../services/minimax_service.dart';
import '../services/solar_service.dart';
import '../services/skin_pack_service.dart';
import 'widgets/custom_skin_pet_view.dart';
import '../services/sensor_service.dart';
import '../services/haptic_service.dart';
import 'dialogs/gacha_dialog.dart';
import '../models/stats_model.dart';
import '../models/immersion_model.dart';
import '../services/focus_timer.dart';
import '../services/reminder_service.dart';
import 'dialogs/focus_timer_sheet.dart';
import 'dialogs/stats_sheet.dart';
import 'dialogs/reminder_sheet.dart';
import 'dialogs/daily_quest_sheet.dart';
import 'dialogs/expedition_sheet.dart';
import 'habitat/room_event_layer.dart';
import 'play/feather_wand_overlay.dart';
import 'play/bubble_bath_overlay.dart';
import 'play/fish_catch_overlay.dart';
import 'widgets/wish_quest_hud.dart';
import '../widgets/smart_dialogue_bubble.dart';
import '../widgets/poko_tap_target.dart';
import '../widgets/poko_sheet.dart';
import 'physics/floor_footprints.dart';
import 'physics/yarn_ball_widget.dart';
import 'dialogs/weather_city_sheet.dart';
import 'dialogs/gesture_guide_overlay.dart';
import 'dialogs/minigame_dialog.dart';
import 'habitat/room_layout.dart';
import 'habitat/weather_room_tint.dart';
import '../models/weather_model.dart';
import '../services/weather_service.dart';
import 'habitat/habitat_scene.dart';
import 'habitat/atmospheric_lighting_layer.dart';
import 'habitat/ambient_effects.dart';
import 'habitat/interactive_room_orbs.dart';
import 'habitat/touch_light_overlay.dart';
import 'furniture/cat_dining_station.dart';
import 'furniture/cat_room_items.dart';
import 'docks/top_dual_islands.dart';
import 'docks/bottom_floating_bar.dart';
import 'docks/live_wardrobe_dock.dart';
import 'docks/live_action_dock.dart';
import 'docks/live_feeding_dock.dart';
import '../services/backup_service.dart';
import 'dialogs/heritage_backup_dialog.dart';
import 'dialogs/ai_voice_chat_dialog.dart';
import 'dialogs/floating_pet_settings_sheet.dart';

/// 触摸产生的精致矢量微光粒子与极简胶囊飘字（告别塑料感 Emoji 喷射）
class _Particle {
  final Key id = UniqueKey();
  Offset position;
  final String text;
  final String? shape; // 'orb' | 'sparkle' | 'heart' | null(纯文字胶囊)
  final Color? color;
  final double fontSize;
  final double phase;
  double progress = 0.0; // 0.0 -> 1.0

  _Particle({
    required this.position,
    required this.text,
    this.shape,
    this.color,
    this.fontSize = PokoFont.caption,
    double? phase,
  }) : phase = phase ?? math.Random().nextDouble() * math.pi * 2;
}

class _VectorParticlePainter extends CustomPainter {
  final String shape;
  final Color color;

  const _VectorParticlePainter({required this.shape, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    if (shape == 'heart') {
      final s = size.width * 0.42;
      final path = Path()
        ..moveTo(cx, cy + s * 0.35)
        ..cubicTo(cx - s, cy - s * 0.35, cx - s * 1.1, cy + s * 0.45, cx, cy + s)
        ..cubicTo(cx + s * 1.1, cy + s * 0.45, cx + s, cy - s * 0.35, cx, cy + s * 0.35);
      canvas.drawPath(path, paint);
    } else if (shape == 'sparkle') {
      final r = size.width * 0.48;
      final inner = r * 0.22;
      final path = Path()
        ..moveTo(cx, cy - r)
        ..quadraticBezierTo(cx, cy, cx + r, cy)
        ..quadraticBezierTo(cx, cy, cx, cy + r)
        ..quadraticBezierTo(cx, cy, cx - r, cy)
        ..quadraticBezierTo(cx, cy, cx, cy - r)
        ..close();
      canvas.drawPath(path, paint);
      canvas.drawCircle(Offset(cx, cy), inner, paint..color = Colors.white.withValues(alpha: 0.85));
    } else {
      // 'orb' 柔和微光球
      canvas.drawCircle(
        Offset(cx, cy),
        size.width * 0.42,
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(Offset(cx, cy), size.width * 0.24, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VectorParticlePainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}

/// 移动端沉浸式互动乐园主界面
class PetScreen extends StatefulWidget {
  final PetModel petModel;
  final MemoModel memoModel;

  const PetScreen({
    super.key,
    required this.petModel,
    required this.memoModel,
  });

  @override
  State<PetScreen> createState() => _PetScreenState();
}

/// 猫草盆栽相对房间地板起始线的**下沉量**。
///
/// 盆栽原本和猫头齐平，猫头一凑过去就把草整个挡住；
/// 下沉 34px 后，草叶正好落在波可的嘴边高度（猫低头就能啃到），
/// 画面上形成"猫低头对着草叶"的互动关系，而不是"猫站在花盆旁边发呆"。
const double _kPlantTopOffset = 50.0;

/// 波可站到猫草旁边时，与猫草中心的横向距离。
///
/// 猫头宽约 93px，猫草只有 56px 宽：贴太近草会被盖死，
/// 退开 50px 后草基本完整可见，同时低头探身仍能对上草叶。
const double _kPlantStandOffset = 50.0;

/// 波可去磨爪时，与猫抓柱中心的横向站位距离。
///
/// 磨爪时猫会伸展身体，留出 78px 距离避免把柱子完全遮住。
const double _kPostStandOffset = 78.0;

enum _CanvasPlayMode { featherWand, bubbleBath, fishCatch }

class _PetScreenState extends State<PetScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _idleAnimController;
  late AnimationController _squishController; // 点击戳戳 Q 弹形变控制器
  late AnimationController _focusController; // 探身朝向家具（猫草 / 猫抓柱）
  late Animation<double> _squishScaleX;
  late Animation<double> _squishScaleY;

  Timer? _decayTimer;
  Timer? _dialogueTimer;
  Ticker? _motionTicker;
  Duration? _lastMotionElapsed;

  /// 旧的固定步长（24ms）。
  ///
  /// Ticker 帧按真实 dt 推进，所有「每步增量」都乘以 dt / _kMotionStepSeconds，
  /// 这样在 60Hz / 120Hz 屏上的速度都与从前一致，卡顿时也不会整体变慢。
  static const double _kMotionStepSeconds = 0.024;

  /// 高频运动帧信号。
  ///
  /// 背景：本页面的 build() 有 1400+ 行组件树，而物理/粒子定时器每 24ms（约 41fps）
  /// 会 setState 一次 —— 也就是每秒重建 40 次整棵树（背景、家具、顶栏、底栏、
  /// 抽屉……全部重新 build + layout），只有真正在动的少数几个节点需要更新。
  ///
  /// 这里的做法：把「位置/粒子/脚印」这类**纯运动**更新收敛到这一个 notifier，
  /// 由它单独驱动那几棵需要动的子树；只有当**结构态**真的变了（状态机切换、
  /// 某个图层出现/消失等）时才退回整树 setState。
  ///
  /// 萌宠本体画面的呼吸动画本来就已经由 _idleAnimController（无限 repeat）
  /// 通过 AnimatedBuilder 单独驱动，所以这里不会影响它的刷新率。
  final ValueNotifier<int> _motionTick = ValueNotifier<int>(0);

  /// 上一次「影响画面的模型字段」快照。
  ///
  /// 用来判断「这次模型通知到底要不要重建整棵树」——
  /// 单纯的数值衰减（每秒一次）不重建，省掉 25ms 的整树重建。
  /// 详见 [_modelTreeSignature]。
  late String _lastModelTreeSignature;

  /// **单调递增**的动画时钟（秒）。
  ///
  /// ⚠️ 为什么不直接用 `_idleAnimController.value * 10`：
  /// 呼吸控制器每 10 秒回到 0，而画笔里有一百多项正弦都由 animTime 驱动，
  /// 其中 `canvas.rotate(animTime * 10.0)` 在回绕瞬间会从 100 弧度跳回 0 ——
  /// 换算过来差不多是 330° 的突兀猛转，肉眼能看见「每 10 秒抽一下」。
  ///
  /// 这里把控制器每次回绕补回来，得到一条永不回绕的时间轴。
  double _animTime = 0.0;
  double _lastIdleAnimValue = 0.0;

  /// 上一次建树时画笔拿到的状态，以及进入该状态的时刻。
  ///
  /// 有节奏的动作（预备 → 加速 → 减速 → 收势）需要「这个状态已经播了多久」，
  /// 而 animTime 是全局时钟，状态可能在任意时刻切入，不能直接拿来算进度。
  String _lastPaintedState = 'IDLE';
  double _stateStartAnimTime = 0.0;

  /// 呼吸控制器已经走过的整轮数（用来把回绕补成单调时间轴）
  int _animIterations = 0;

  /// 三个动画控制器的合并监听器。
  ///
  /// ⚠️ 必须在 initState 里建一次并复用：
  /// 以前它写在 build() 里，每次重建都会 new 一个新的合并监听器，
  /// AnimatedBuilder 的 didUpdateWidget 随之退订 + 重新订阅三个控制器。
  late final Listenable _petAnimations;

  // 萌宠坐标 (默认在屏幕居中偏上舒适视线区域)
  double _petX = 200.0;
  double _petY = 320.0;
  bool _initializedPos = false;
  bool _isDragging = false;
  String _state = 'IDLE';
  bool _facingLeft = false;
  int _idleSeconds = 0; // 待机计时器，驱动自主小萌点
  Timer? _actionTimer;
  Timer? _idleActionTimer;
  Timer? _boopTimer;
  Timer? _scratcherMeowTimer;

  // 维度一：部位差异化感知 & 打呼噜状态
  bool _isPurring = false;
  Timer? _purrTimer;
  Timer? _purrHapticTimer;
  String? _twitchEar;
  Timer? _earTwitchTimer;

  // 揪尾巴炸毛微互动与高频电波甩尾
  bool _isTailPuffed = false;
  Timer? _tailPuffTimer;

  // 方向一：神态与微表情 (飞机耳 + 吐舌头 Blep + 单眼眨眼放电 Wink)
  bool _isAirplaneEars = false;
  Timer? _airplaneEarsTimer;
  bool _isBlep = false;
  Timer? _blepTimer;
  String? _winkEye;
  Timer? _winkTimer;
  bool _isSlowBlink = false; // 慢眨眼“猫咪之吻”
  Timer? _slowBlinkTimer;
  bool _isWaterRippling = false; // 水碗波光粼粼涟漪
  Timer? _waterRippleTimer;

  // 方向二：沉浸式养宠仪式感 (拖拽投喂 + 睡垫盖小被子)
  // 手势防误触与体验优化：抚摸微动 vs 悬空拖拽解耦
  double _dragTotalDistance = 0.0;
  bool _hasExceededDragThreshold = false;

  /// 统一安全触觉震动反馈 (受设置 enableHaptics 严格约束)
  void _vibrate([String type = 'medium']) {
    if (!widget.petModel.enableHaptics) return;
    switch (type) {
      case 'selection':
        HapticFeedback.selectionClick();
        break;
      case 'light':
        HapticFeedback.lightImpact();
        break;
      case 'heavy':
        HapticFeedback.heavyImpact();
        break;
      case 'medium':
      default:
        HapticFeedback.mediumImpact();
        break;
    }
  }
  bool _showFoodTray = false;
  String? _draggingFoodId;
  String? _draggingFoodName;
  String? _draggingFoodIcon;
  Offset? _draggingFoodPos;
  bool _isCoveredWithBlanket = false;

  // 方向三：空间环境与天象治愈 (法式拱形观景窗 + 阳光光斑晒太阳)
  int _windowWeather = 0; // 0: ☀️ 阳光暖阳, 1: 🌧️ 细雨水滴, 2: 🌸 春日落樱, 3: 🌙 浪漫星空
  int _skyManualMode = -1; // -1: 自然天文自动, 0: 破晓晨曦, 1: 澄澈晴空, 2: 落日晚霞, 3: 静谧星夜

  // 地板粉嫩小猫爪印系统
  final List<Footprint> _footprints = [];
  Offset? _lastFootprintPos;
  bool _footprintLeft = false;

  // 维度二：毛线球物理与小鱼碗弹射
  double _yarnX = 0.0;
  double _yarnY = 0.0;
  double _yarnVx = 0.0;
  double _yarnVy = 0.0;
  double _yarnRollAngle = 0.0;
  int _yarnBatCount = 0;
  bool _isYarnDragging = false;
  bool _isYarnFlying = false;
  bool _isChasingYarn = false;
  bool _yarnInitialized = false;

  bool _fishPopping = false;
  Offset? _poppingFishPos;

  // 维度三：晃动眩晕检测
  int _dragDirectionReversals = 0;
  double _lastDragDirection = 0.0;
  DateTime _lastDragTime = DateTime.now();

  // 维度五：抚摸 Combo 与贴贴屏幕
  int _petCombo = 0;
  Timer? _comboResetTimer;
  bool _hasGlassPawPrints = false;
  List<Offset> _pawPrints = [];

  // 抚摸与手势
  double _strokeDistance = 0.0;
  double _petProgress = 0.0;
  Offset? _touchPos;
  Offset? _lookTargetPos; // 视线追踪目标坐标 (实时注视手指/光标)
  int _lastFloorTapTime = 0; // 地板轻敲双击召唤判定时间戳
  Offset _lastFloorTapPos = Offset.zero;

  // 飘浮爱心粒子列表
  final List<_Particle> _particles = [];
  final List<TouchLightPoint> _touchLights = [];
  bool _isImmersiveMode = false;
  Timer? _beckonTimer;

  // 对话气泡系统
  String _currentDialogue = '喵呜~ 戳戳我或者摸摸我的小脑瓜吧！(ฅ\'ω\'ฅ)';
  bool _showDialogue = true;

  /// 生理需求的「边沿触发」状态：需求键 -> 上一次是否已跌破阈值。
  final Map<String, bool> _needLowState = <String, bool>{};

  /// 生理需求上次提醒的时间戳（用于长时未理时的语气升级）。
  final Map<String, int> _needAskedAt = <String, int>{};

  /// 上次普通自言自语的时间戳。
  int _lastChitchatAt = DateTime.now().millisecondsSinceEpoch;

  /// 生理需求提醒的冷却策略（与桌面端 `pet/dialogue.py` 保持一致）。
  ///
  /// ⚠️ 为什么必须有闸门：`_checkAutoDialogue` 由**每秒**定时器驱动，
  /// 而原来的分支只靠 `Random().nextDouble() < 0.35` 判定 ——
  /// 期望 3 秒就弹一次，气泡又要挂 4 秒，于是形成「几乎一直在说话」的循环。
  /// 状态一旦跌破阈值（饿了 / 困了），用户不理它也会被反复打断。
  ///
  /// 现在改成两级：
  ///   1. **边沿触发** —— 只在状态刚跌破阈值那一刻说一次；
  ///      用户喂了 / 状态回升后再次跌破，才会再说。
  ///   2. **长时未理才升级** —— 持续低迷超过 [_needNagInterval]，
  ///      换成「主人是不是把波可忘了」的语气再说一次 —— 语气递进，而不是复读。
  static const int _needNagInterval = 30 * 60 * 1000; // 30 分钟

  /// 普通自言自语的最小间隔 —— 桌面上 3 分钟一句，手机端同理。
  static const int _chitchatInterval = 3 * 60 * 1000; // 3 分钟

  // 手机端专属硬件感知与多指手势 (陀螺仪重力倾角与双指缩放)
  double _userScale = 1.0;
  double _baseScale = 1.0;
  double _tiltX = 0.0;
  final ValueNotifier<double> _tiltNotifier = ValueNotifier<double>(0.0);

  /// 集中托管一次性延迟定时器，dispose 时统一取消，避免页面销毁后残留悬空回调
  final Set<Timer> _oneShotTimers = <Timer>{};

  Timer _scheduleOneShot(Duration duration, VoidCallback callback) {
    late final Timer timer;
    timer = Timer(duration, () {
      _oneShotTimers.remove(timer);
      if (!mounted) return;
      callback();
    });
    _oneShotTimers.add(timer);
    return timer;
  }

  /// 统一的短促呼噜自动停止定时器（复用 _purrTimer，防止连点时旧定时器提前截断新呼噜）
  void _scheduleStopPurr([Duration duration = const Duration(milliseconds: 1600)]) {
    _purrTimer?.cancel();
    _purrTimer = Timer(duration, () {
      SoundService.stopPurr();
    });
  }

  // 画布级无遮挡换装模式 (免弹窗、零遮挡、实时全景预览)
  bool _isWardrobeMode = false;
  int _wardrobeTab = 0; // 0: 猫咪品种, 1: 头部, 2: 面部, 3: 颈部, 4: 背部, 5: 手持, 6: 小窝
  int _lastCatSlotTab = 0; // 记录最近选中的猫咪装扮部位 (0~5)，切回装扮模式时秒回原位

  // 画布级无遮挡专属绝活模式 (免弹窗、零遮挡、实时全景表演点播)
  bool _isActionMode = false;

  // 趣味交互：神奇激光笔逗猫模式 (指尖红点，小猫疯狂追扑)
  bool _isLaserMode = false;
  Offset? _laserPos;

  // 趣味家具交互状态 (猫草微晃、猫抓板震颤、夜灯开关、相框摇摆)
  bool _isNightLampOn = true;

  /// 真实天气（Open-Meteo）是否接管窗外。
  bool _realWeatherEnabled = false;

  /// 最近一次实况天气。
  CurrentWeather? _currentWeather;

  /// 当前选定的城市。
  WeatherCity? _weatherCity;

  /// 天气请求进行中。
  bool _weatherBusy = false;

  /// 雷暴闪电闪烁强度（走 notifier，不触发整树重建）。
  final ValueNotifier<double> _lightningPulse = ValueNotifier<double>(0);

  /// 用户手动点过小夜灯 —— 之后天气不再自动开关它。
  bool _nightLampManual = false;

  /// 用户手动切过白噪音 —— 之后天气不再自动接管雨声。
  bool _ambientManual = false;
  bool _isLampSwitchDepressed = false;
  double _plantTilt = 0.0;
  double _postWiggle = 0.0;
  double _photoAngle = -0.06;
  Timer? _plantAnimTimer;
  Timer? _postAnimTimer;
  Timer? _photoAnimTimer;

  // 自主生活与房间 2.5D 全向漫步系统 (Autonomous Living & 2.5D Roaming)
  double? _targetWalkX;
  double? _targetWalkY;
  String? _roamTargetName;
  bool _isRoaming = false;
  Timer? _roamTimer;
  Size _lastScreenSize = const Size(360, 640);

  // 细节优化增强状态：触碰果冻阻尼倾角、眼神注视机敏定时器、观景窗弹动缩放
  double _bodyTiltAngle = 0.0;
  Timer? _tiltTimer;
  Timer? _glanceTimer;
  double _windowScale = 1.0;

  // 6大高阶交互演进定时器
  Timer? _highFiveTimer;

  /// 拖拽速度（px/ms，平滑）与松手后的抛掷惯性滑行
  Timer? _throwGlideTimer;
  double _dragVelocityX = 0.0;
  double _dragVelocityY = 0.0;
  Timer? _drinkTimer;
  Timer? _grassNibbleTimer;
  Timer? _sprintTimer;
  Timer? _bunnyKickTimer;

  /// 陪伴统计与成就：每次喂食 / 摸头 / 才艺 / 专注都按天记一笔，
  /// 统计页和成就都从这一份数据读。
  final StatsModel _stats = StatsModel();

  /// 沉浸玩法总模型（心愿 / 每日任务宝箱 / 外出探险 / 接小鱼干纪录）
  final ImmersionModel _immersion = ImmersionModel();

  /// 当前激活的画布直玩模式（羽毛逗猫棒 / 泡泡搓澡 / 接小鱼干）
  _CanvasPlayMode? _canvasPlayMode;

  /// 专注计时器。
  ///
  /// 放在 State 上而不是面板里：面板关掉后计时必须继续走，
  /// 用户才能一边看猫一边专注。
  final FocusTimer _focusTimer = FocusTimer();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HapticService.enabled = widget.petModel.enableHaptics;
    // 升级回调 —— 以前升级**完全静默**：模型里 level += 1、intimacy += 25、
    // coins += 20，还记了一张纪念卡，可界面上什么都没发生，
    // 用户只在相册里某天多出一张「升级啦 · Lv.7」才知道自己升了级。
    widget.petModel.onLevelUp = _celebrateLevelUp;
    widget.petModel.onGrowthStageUp = _celebrateGrowthStage;

    // 真实天气：读取开关 / 城市 / 缓存；开着的话顺手拉一次实况
    _initWeather();

    _userScale = widget.petModel.userScale;

    // 手机专属硬件感知：陀螺仪/加速度计倾角与晃动检测
    SensorService.startListening();
    SensorService.onTilt = (tilt) {
      if (!mounted) return;
      _tiltX = tilt;
      _tiltNotifier.value = tilt;
      // 待机时受倾角微小滑步走动（只走局部刷新，绝不触发整树 setState）
      if (_state == 'IDLE' && !_isDragging && !_isLaserMode && !_isWardrobeMode && !widget.petModel.isSleeping) {
        if (tilt.abs() > 0.45) {
          final moveStep = tilt * 1.8;
          _petX = (_petX + moveStep).clamp(45.0, _lastScreenSize.width - 45.0);
          _facingLeft = (tilt < 0);
          _motionTick.value++;
        }
      }
    };
    SensorService.onShake = () {
      if (!mounted) return;
      if (_state != 'DIZZY') {
        HapticService.heavy();
        _playAction('DIZZY');
        _spawnParticles(Offset(_petX, _petY - 35), emoji: '💫', count: 1);
        _spawnParticles(Offset(_petX, _petY - 45), emoji: '⭐', count: 1);
        _showDialogueBubble('哎呀呀~ 手机晃得波可晕乎乎啦，眼冒金星啦！(◎_◎;)', duration: const Duration(seconds: 4));
      }
    };

    // 呼吸律动主循环
    _idleAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    // 单调动画时钟：控制器每 10 秒回绕一次，这里把回绕补回来，
    // 让画笔拿到的时间轴永远递增（详见 _animTime 的注释）。
    _idleAnimController.addListener(_accumulateAnimTime);

    // 触碰 Q 弹形变动画
    _squishController = AnimationController(
      vsync: this,
      duration: PokoDuration.lazy,
    );
    _squishScaleX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.15).chain(CurveTween(curve: PokoCurves.enter)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.15, end: 0.94).chain(CurveTween(curve: PokoCurves.gentle)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.0).chain(CurveTween(curve: PokoCurves.playful)), weight: 30),
    ]).animate(_squishController);

    _squishScaleY = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.85).chain(CurveTween(curve: PokoCurves.enter)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 1.06).chain(CurveTween(curve: PokoCurves.gentle)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.06, end: 1.0).chain(CurveTween(curve: PokoCurves.playful)), weight: 30),
    ]).animate(_squishController);

    // 探身朝向家具动画（0 = 站直不动，1 = 头与视线完全转过去）
    _focusController = AnimationController(
      vsync: this,
      duration: PokoDuration.deliberate,
    );

    // 三个动画控制器的合并监听器 —— 建一次就够，别在 build() 里反复 new。
    // 以前它写在 build() 里，每次重建都会 new 一个新的合并监听器，
    // AnimatedBuilder 的 didUpdateWidget 随之退订 + 重新订阅三个控制器。
    _petAnimations = Listenable.merge(
      <Listenable>[_idleAnimController, _squishController, _focusController, _tiltNotifier],
    );

    // 监听 PetModel 属性变更
    // ⚠️ 先把基线快照记下来，再挂监听 —— 否则第一次通知会误判成「什么都没变」。
    _lastModelTreeSignature = _modelTreeSignature();
    widget.petModel.addListener(_onModelUpdated);

    // 启动初始对话 (根据当前真实时段问候)
    final circadian = _getCircadianTheme();
    _showDialogueBubble(circadian.greeting, speak: true);

    // 方案 B：首启/重装后历史档案自动感知与一键继承探测，并预热高频小奶音
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkHeritageBackupOnLaunch();
      MinimaxService.instance.prewarmCommonVoices();
    });

    // 粒子飞升与物理帧驱动定时器 (60fps)
    _startParticleTimer();

    // 陪伴统计读盘 + 专注完成回调
    unawaited(_stats.load());
    unawaited(_immersion.load());
    _focusTimer.onCompleted = _onFocusCompleted;
    // 提醒服务：这里只初始化时区与通知插件，**不申请权限** ——
    // 用户打开某条提醒时才申请，没问过就弹通知是最讨人嫌的行为。
    unawaited(ReminderService.instance.init());

    // 状态自然衰减与自言自语及自主微动作定时器
    _startDecayTimer();
  }

  /// 按需确保物理/粒子帧定时器正在运行（仅在有运动或特效时启动，静止时零空转）
  void _ensureParticleTimer() {
    if (_motionTicker == null || !_motionTicker!.isActive) {
      _startParticleTimer();
    }
  }

  /// 启动粒子飞升与物理帧驱动。
  ///
  /// 以前是 24ms 的 Timer.periodic（约 41fps，且不对齐屏幕刷新）：猫本体按屏幕刷新率画，
  /// 粒子/脚印/毛线球却按 41fps 动，两者节奏对不上；Timer 在负载高时还会被推迟，
  /// 而步长是写死的每步增量，一卡动画就整体变慢。
  /// 现在跟随 vsync，并按真实经过时间缩放每帧增量（见 [_kMotionStepSeconds]）。
  void _startParticleTimer() {
    _motionTicker?.dispose();
    _lastMotionElapsed = null;
    _motionTicker = createTicker((elapsed) {
      final last = _lastMotionElapsed;
      _lastMotionElapsed = elapsed;
      if (last == null) return; // 第一帧没有「上一帧」，算不出 dt
      final dt = ((elapsed - last).inMicroseconds / 1e6).clamp(0.0, 0.1);
      // k = 本帧相当于多少个旧的 24ms 步长
      final k = dt / _kMotionStepSeconds;
      if (k <= 0) return;

      bool needRepaint = false;

      // 结构态快照：这些字段的变化会影响**组件树结构**（而不是仅仅位置/粒子）。
      // 快照前后一致 => 本帧只是「动了一下」，走 _motionTick 局部刷新即可，
      // 不必重建整棵树；一旦有结构变化，仍然退回整树 setState（行为与从前完全一致）。
      final structBefore = _structuralSnapshot();

      if (_particles.isNotEmpty) {
        _particles.removeWhere((p) {
          p.progress += 0.035 * k;
          final swayDx = math.sin(p.progress * math.pi * 2.5 + p.phase) * 0.45 * k;
          p.position = Offset(p.position.dx + swayDx, p.position.dy - 1.8 * k);
          return p.progress >= 1.0;
        });
        needRepaint = true;
      }

      if (_touchLights.isNotEmpty) {
        _touchLights.removeWhere((pt) {
          pt.progress += (pt.isRipple ? 0.055 : 0.085) * k;
          return pt.progress >= 1.0;
        });
        needRepaint = true;
      }

      // 地板温润小猫爪印渐隐消退 (左右脚印在约 1.2 秒内如体温散去般优雅淡化消散)
      if (_footprints.isNotEmpty) {
        _footprints.removeWhere((fp) {
          fp.opacity -= 0.022 * k;
          return fp.opacity <= 0.0;
        });
        needRepaint = true;
      }

      // 毛线球物理运动与猫咪追逐飞扑驱动
      if (_isYarnFlying || _isChasingYarn) {
        if (_isYarnFlying) {
          _yarnX += _yarnVx * k;
          _yarnY += _yarnVy * k;
          _yarnRollAngle += (_yarnVx * 0.08 * k); // 旋转滚动物理
          _yarnVx *= math.pow(0.95, k).toDouble();
          _yarnVy = (_yarnVy + 0.42 * k) * math.pow(0.96, k).toDouble();

          const minX = 24.0;
          final maxX = _lastScreenSize.width > 100 ? (_lastScreenSize.width - 24.0) : 340.0;
          final floorTop = _roomLayout(_lastScreenSize).floorTop;
          final minY = floorTop + 20.0;
          final maxY = _lastScreenSize.height > 200 ? (_lastScreenSize.height - 110.0) : 600.0;

          // 左右墙壁弹性反弹
          if (_yarnX <= minX) {
            _yarnX = minX;
            _yarnVx = -_yarnVx * 0.75;
          } else if (_yarnX >= maxX) {
            _yarnX = maxX;
            _yarnVx = -_yarnVx * 0.75;
          }

          // 剑麻猫抓柱实体物理碰撞反弹 (右上角障碍物自然反弹)
          final postCenter = _postCenter(_lastScreenSize);
          final postCenterX = postCenter.dx;
          final postCenterY = postCenter.dy;
          if ((_yarnX - postCenterX).abs() < 28.0 && (_yarnY - postCenterY).abs() < 38.0) {
            _yarnVx = -_yarnVx.abs() * 0.82; // 弹向左侧
            _yarnVy = -_yarnVy * 0.72;
            _spawnParticles(Offset(postCenterX, postCenterY), emoji: '🪵', count: 2);
            SoundService.playClick();
          }

          // 地板与踢脚线弹性反弹
          if (_yarnY >= maxY) {
            _yarnY = maxY;
            _yarnVy = -_yarnVy * 0.65;
          } else if (_yarnY <= minY) {
            _yarnY = minY;
            _yarnVy = -_yarnVy * 0.70;
          }

          if (_yarnVx.abs() < 0.25 && _yarnVy.abs() < 0.25) {
            _isYarnFlying = false;
            _yarnVx = 0.0;
            _yarnVy = 0.0;
          }
        }

        // 猫咪主动飞奔追球、翻转朝向与扑球逻辑
        if (!_isDragging && !_isLaserMode && !_isWardrobeMode && !_isActionMode && !widget.petModel.isSleeping) {
          final catPos = Offset(_petX, _petY);
          final ballPos = Offset(_yarnX, _yarnY);
          final diff = ballPos - catPos;
          final dist = diff.distance;

          // 实时翻转朝向对准毛线球
          if (diff.dx.abs() > 6) {
            _facingLeft = diff.dx < 0;
          }

          if (dist > 48.0) {
            // 未抓住时：猫咪迈动小碎步疾速奔跑追赶！
            if (_state != 'WALK' && _state != 'PLAY_YARN') {
              _state = 'WALK';
            }
            final speed = math.min(dist * (1 - math.pow(1 - 0.16, k)).toDouble(), 9.0 * k);
            final norm = diff / dist;
            _petX += norm.dx * speed;
            _petY += norm.dy * speed;
            final floorTop = _roomLayout(_lastScreenSize).floorTop;
            _petX = _petX.clamp(35.0, _lastScreenSize.width - 35.0);
            _petY = _petY.clamp(floorTop + 25.0, _lastScreenSize.height - 115.0);
            _maybeAddFootprint(Offset(_petX, _petY));
          } else {
            // 追上毛线球瞬间！真实生物天性：前 1~2 次追上时，探爪拍飞 (Bat & Swat)！
            if (_yarnBatCount < 2) {
              _yarnBatCount++;
              SoundService.playPop();
              _vibrate('medium');
              // 爪爪一拍，球球带着初速度向前弹开！
              final forwardDir = _facingLeft ? -1.0 : 1.0;
              final rnd = math.Random();
              _yarnVx = forwardDir * (rnd.nextDouble() * 7.0 + 8.0);
              _yarnVy = -(rnd.nextDouble() * 4.0 + 3.0);
              _isYarnFlying = true;
              _isChasingYarn = true;
              _spawnParticles(ballPos, emoji: '🐾', count: 3);
              _spawnParticles(ballPos, emoji: '💨', count: 2);
              _showDialogueBubble(
                _yarnBatCount == 1 ? '嗷呜！一爪拍飞~ 球球别跑，波可接着追！🐾💨' : '看波可无影快爪，再拍一下！(ฅ>ω<*ฅ)🧶',
                duration: const Duration(seconds: 3),
              );
            } else {
              // 飞扑抱球抓牢成功！(Pounce & Catch & Hug Roll)
              _yarnBatCount = 0;
              _isYarnFlying = false;
              _isChasingYarn = false;
              _yarnVx = 0.0;
              _yarnVy = 0.0;

              _yarnX = _petX + (_facingLeft ? -22.0 : 22.0);
              _yarnY = _petY + 44.0;

              _playAction('PLAY_YARN');
              _vibrate('heavy');

              _squishController.forward(from: 0.0);
              _spawnParticles(ballPos, emoji: '🧶', count: 4);
              _spawnParticles(ballPos, emoji: '✨', count: 3);
              _spawnParticles(Offset(_petX, _petY - 20), emoji: '🐾', count: 3);
              _spawnTextParticle(Offset(_petX - 35, _petY - 55), '抓牢抱球滚滚玩耍！🐾🧶', PokoPalette.rose_500);
              _spawnTextParticle(Offset(_petX + 25, _petY - 75), '+10 经验 ✨', PokoPalette.indigo_500);
              widget.petModel.addExp(10.0);
              widget.petModel.addIntimacy(4);
              _showDialogueBubble('哇！猛虎飞扑抓住毛线球啦！两只小爪爪抱紧紧滚来滚去~ 🧶🐾💕', duration: const Duration(seconds: 4), speak: true);

              _actionTimer?.cancel();
              _actionTimer = Timer(const Duration(milliseconds: 3800), () {
                if (mounted && _state == 'PLAY_YARN') {
                  setState(() => _state = 'SIT_WAG_TAIL');
                }
              });
            }
          }
        }
        needRepaint = true;
      }

      // 小鱼跳跃吃食动画更新
      if (_fishPopping && _poppingFishPos != null) {
        final target = Offset(_petX, _petY - 20);
        final current = _poppingFishPos!;
        final delta = target - current;
        if (delta.distance < 18) {
          _fishPopping = false;
          _poppingFishPos = null;
          if (widget.petModel.feed('fish')) {
            _stats.recordFeed();
            _checkAchievementUnlocks();
          }
          _playAction('EATING');
          _spawnParticles(Offset(_petX, _petY - 20), emoji: '🐟', count: 4);
          _spawnTextParticle(Offset(_petX - 30, _petY - 50), '+12 饱腹 ❤️', PokoPalette.amber_500);
          _showDialogueBubble('嗷呜！波可一口接住了小碗里跳出来的小鲜鱼！(๑´ڡ`๑)🐟');
        } else {
          _poppingFishPos = current + delta * (1 - math.pow(1 - 0.22, k)).toDouble();
        }
        needRepaint = true;
      }

      // 激光笔逗猫物理驱动：猫咪追光飞扑
      if (_isLaserMode && _laserPos != null) {
        final catPos = Offset(_petX, _petY);
        final diff = _laserPos! - catPos;
        final dist = diff.distance;

        // 猫咪朝向随激光点实时左右翻转
        if (diff.dx.abs() > 8) {
          _facingLeft = diff.dx < 0;
        }

        if (dist > 35) {
          // 猫咪迈动爪爪向激光点快速奔跑
          final step = math.min(dist * (1 - math.pow(1 - 0.14, k)).toDouble(), 8.5 * k);
          final norm = diff / dist;
          _petX += norm.dx * step;
          _petY += norm.dy * step;
          _maybeAddFootprint(Offset(_petX, _petY));
          needRepaint = true;
        } else {
          // 扑到激光点瞬间！
          _squishController.forward(from: 0.0);
          _vibrate('medium');
          _spawnParticles(_laserPos!, emoji: '💥', count: 3);
          _spawnTextParticle(Offset(_petX - 25, _petY - 45), '扑到啦！🐾', PokoPalette.red_500);
          // 激光点受惊随机跳向旁边（模拟真实手抖跳跃）
          final randomAngle = math.Random().nextDouble() * 2 * math.pi;
          final jumpDist = 90.0 + math.Random().nextDouble() * 70.0;
          final nextX = (_laserPos!.dx + math.cos(randomAngle) * jumpDist).clamp(40.0, 340.0);
          final nextY = (_laserPos!.dy + math.sin(randomAngle) * jumpDist).clamp(160.0, 520.0);
          _laserPos = Offset(nextX, nextY);
          needRepaint = true;
        }
      }

      // 自主漫步巡视运动驱动 (猫咪 2.5D 全向小碎步有机踱步，自由穿梭于家具之间)
      if (_isRoaming && _state == 'WALK' && _targetWalkX != null && _targetWalkY != null) {
        final dx = _targetWalkX! - _petX;
        final dy = _targetWalkY! - _petY;
        final dist = math.sqrt(dx * dx + dy * dy);

        if (dist > 3.0) {
          // 猫咪有机迈步速度：临近落点平滑减速 + 随迈步节律轻微推进（告别传送带匀速滑行）
          final decel = (dist / 42.0).clamp(0.32, 1.0);
          final stridePulse = 0.80 + 0.38 * math.sin(_animTime * 8.0).abs();
          final step = math.min(dist, 1.65 * decel * stridePulse * k);
          _petX += (dx / dist) * step;
          _petY += (dy / dist) * step;
          _maybeAddFootprint(Offset(_petX, _petY));

          // 转向自然对齐横向运动分量
          if (dx.abs() > 0.8) {
            _facingLeft = (dx < 0);
          }
          needRepaint = true;
        } else {
          _petX = _targetWalkX!;
          _petY = _targetWalkY!;
          _isRoaming = false;
          final target = _roamTargetName;
          _targetWalkX = null;
          _targetWalkY = null;
          _roamTargetName = null;
          _onArrivedAtDestination(target);
          needRepaint = true;
        }
      }

      if (needRepaint && mounted) {
        // 结构态没变 => 本帧只是位置/粒子在动，走局部刷新（只重建会动的子树）。
        // 结构态变了 => 仍然整树重建，保证状态机切换、图层增删等行为与从前完全一致。
        if (_structuralSnapshot() == structBefore) {
          _motionTick.value++;
        } else {
          setState(() {});
        }
      } else if (_particles.isEmpty &&
          _touchLights.isEmpty &&
          _footprints.isEmpty &&
          !_isYarnFlying &&
          !_isChasingYarn &&
          !_fishPopping &&
          !(_isLaserMode && _laserPos != null) &&
          !_isRoaming) {
        // 静止无粒子/物理运动时自动停表，避免空转唤醒事件循环
        _motionTicker?.dispose();
        _motionTicker = null;
        _lastMotionElapsed = null;
      }
    })..start();
  }

  /// 采集「结构态」快照。
  ///
  /// 只包含那些**会改变组件树结构**的字段：状态机、图层增删、关键道具出现/消失。
  /// 纯坐标/粒子/脚印这类不影响树结构的变化不在其中，
  /// 这样运动帧就能走 _motionTick 局部刷新，而不是重建整棵 1400 行的组件树。
  ({String state, bool yarnFlying, bool chasingYarn, bool laserMode, bool fishPopping, bool laserVisible, bool footprintsVisible, bool particlesVisible, bool comboVisible, bool catInFrontOfDining}) _structuralSnapshot() {
    return (
      state: _state,
      yarnFlying: _isYarnFlying,
      chasingYarn: _isChasingYarn,
      laserMode: _isLaserMode,
      fishPopping: _fishPopping,
      laserVisible: _laserPos != null,
      footprintsVisible: _footprints.isNotEmpty,
      particlesVisible: _particles.isNotEmpty,
      comboVisible: _petCombo >= 2,
      catInFrontOfDining: _petY > _roomLayout(_lastScreenSize).dining.top + 12.0,
    );
  }

  /// 启动状态自然衰减与自言自语及自主微动作定时器
  void _startDecayTimer() {
    _decayTimer?.cancel();
    _decayTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      widget.petModel.tickDecay(1.0);
      // 陪伴时长按秒累加 —— 只在 App 真的在前台时算，
      // 退到后台还照记的话，「陪伴时长」就成了挂机时长。
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _stats.recordCompanionSeconds(1);
        _checkAchievementUnlocks();
      }
      _checkAutoDialogue();
      _syncNightModeToOverlay();

      // 自主生活与房间漫步引擎：待机 3~4 秒即刻活跃生活起来！
      if ((_state == 'IDLE' || _state == 'WALK') && !_isDragging && !_isLaserMode && !_isWardrobeMode && !_isActionMode && !widget.petModel.isSleeping) {
        _idleSeconds++;
        if (_idleSeconds >= 4 && !_isRoaming) {
          _idleSeconds = 0;
          _triggerAutonomousLiving(_lastScreenSize);
        }
      } else {
        _idleSeconds = 0;
      }
    });
  }

  /// 上次推送给桌面悬浮宠的昼夜状态（只有变了才推，避免无谓的通道调用）
  bool? _pushedNightMode;

  /// 上次推送给桌面悬浮宠的昼夜边界（当天第几分钟）。
  /// 日出日落每天都在挪，所以边界漂了也要重新推一次。
  int? _pushedDayStartMinute;
  int? _pushedNightStartMinute;

  /// 把昼夜状态同步给桌面悬浮宠。
  ///
  /// App 内部按真实太阳节律（SolarService）算昼夜，比系统深色模式准得多；
  /// 桌面上的波可据此切换夜间配色，深夜亮在深色桌面上不至于刺眼。
  ///
  /// 同时把日出/日落边界也推过去：桌面端拿到边界就能自己按太阳判断昼夜，
  /// 即使 App 被杀掉也不会退回"系统深色模式"那种粗略判定，
  /// 桌面上和 App 里的昼夜就永远一致。
  void _syncNightModeToOverlay() {
    final theme = _getCircadianTheme();
    final isNight = theme.isNight;
    final dayStart = theme.dayStartMinute;
    final nightStart = theme.nightStartMinute;

    // 边界每天都在挪，漂超过 2 分钟就重新推一次
    final boundaryDrifted =
        (dayStart - (_pushedDayStartMinute ?? dayStart)).abs() > 2 ||
        (nightStart - (_pushedNightStartMinute ?? nightStart)).abs() > 2;
    if (_pushedNightMode == isNight && !boundaryDrifted) return;

    _pushedNightMode = isNight;
    _pushedDayStartMinute = dayStart;
    _pushedNightStartMinute = nightStart;
    unawaited(
      OverlayService.updateFloatingPet(
        nightMode: isNight,
        dayStartMinute: dayStart,
        nightStartMinute: nightStart,
      ),
    );
  }

  /// 首启/重装后探测公共存储中的历史档案并呼出继承弹窗 (防卸载丢失)
  Future<void> _checkHeritageBackupOnLaunch() async {
    if (!mounted) return;
    // 等待 PetModel 完成底层载入，杜绝时序竞态
    await widget.petModel.isReady;

    final prefs = await SharedPreferences.getInstance();
    final bool hasDeclined = prefs.getBool('poko_heritage_declined') ?? false;

    // 探测公用目录与原生通道的历史备份
    final backup = await BackupService.checkHistoricalBackup();
    if (backup != null && mounted) {
      final petData = backup['pet'] as Map<String, dynamic>?;
      final backupLevel = (petData?['level'] as num?)?.toInt() ?? 1;
      final backupItems = (petData?['unlockedItems'] as List?)?.length ?? 0;
      final backupCoins = (petData?['coins'] as num?)?.toInt() ?? 200;

      // 智能继承判定：
      // 1. 全新安装 (isFreshInstall == true)
      // 2. 或者当前宠物为初生状态 (level == 1 且解锁装扮 <= 5) 且备份更有价值
      // 3. 或者备份等级明显高于当前本地等级
      final bool isCurrentPristine = widget.petModel.level == 1 && widget.petModel.unlockedItems.length <= 5;
      final bool hasSuperiorBackup = backupLevel > widget.petModel.level ||
          (isCurrentPristine && (backupLevel >= 2 || backupItems > 5 || backupCoins > 200));

      if (hasSuperiorBackup && !hasDeclined) {
        _showHeritageInheritDialog(backup);
        return;
      }
    }

    // 若未读取到备份，且当前处于 Android 初生状态，提示授权以扫描公共下载目录
    if (!kIsWeb && Platform.isAndroid && widget.petModel.level == 1 && !hasDeclined) {
      final hasPerm = await BackupService.isStoragePermissionGranted();
      final hasPromptedPerm = prefs.getBool('poko_storage_perm_prompted') ?? false;
      if (!hasPerm && !hasPromptedPerm && mounted) {
        await prefs.setBool('poko_storage_perm_prompted', true);
        _promptStoragePermissionGuidance();
      }
    }
  }

  /// 呼出历史波可档案继承确认弹窗
  void _showHeritageInheritDialog(Map<String, dynamic> backup) {
    if (!mounted) return;
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => HeritageBackupDialog(
        backupData: backup,
        isNight: _isNightMode,
        // 把「当前档会被顶掉」这件事摆到用户眼前，继承是整体替换操作
        currentLevel: widget.petModel.level,
        currentCoins: widget.petModel.coins,
        currentItemCount: widget.petModel.unlockedItems.length,
        onInherit: () async {
          // ⚠️ 覆盖前先给**当前**存档另存一份安全备份。
          // 继承是整体替换（等级 / 金币 / 装扮 / 回忆相册全被顶掉），
          // 以前没有任何回退手段 —— 继承完才发现不对，原档已经找不回来了。
          await BackupService.writeSafetyBackup(
            widget.petModel.toDataMap(),
            memoData: widget.memoModel.toDataMap(),
          );

          final ok = await BackupService.restoreFromHistoricalBackup(
            backup,
            widget.petModel,
            memo: widget.memoModel,
          );
          if (!mounted) return;
          if (ok) {
            setState(() {});
            _playAction('HAPPY_SPIN');
            _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 6);
            _showDialogueBubble('🎉 哇！成功找回了波可的全部记忆与装扮，欢迎回家主人~ ✨', duration: const Duration(seconds: 5));
          } else {
            // ⚠️ 以前失败分支是空的：弹窗关了、什么都没变、用户也分不清
            // 「成功中」还是「失败了」。现在明确告诉他当前档案**没有**被动过。
            _showDialogueBubble(
              '😿 继承历史档案失败了，当前档案保持原样没有变化。'
              '可以稍后再试一次，或者用备份口令手动找回~ 🐾',
              duration: const Duration(seconds: 6),
            );
          }
        },
        onDecline: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('poko_heritage_declined', true);
          if (mounted) {
            _showDialogueBubble('🐾 好的，新旅程开启！波可会一直陪着您~', duration: const Duration(seconds: 4));
          }
        },
      ),
    );
  }

  /// 首次初生状态引导授权扫描公共下载目录
  void _promptStoragePermissionGuidance() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.lg)),
        backgroundColor: PokoPalette.cream,
        title: const Row(
          children: [
            Text('🐾 ', style: TextStyle(fontSize: PokoFont.displayMd)),
            Text(
              '想要找回历史波可吗？',
              style: TextStyle(
                fontSize: PokoFont.titleSm,
                fontWeight: FontWeight.bold,
                color: PokoPalette.amber_900,
              ),
            ),
          ],
        ),
        content: const Text(
          '检测到您当前波可处于初生状态。若您之前曾安装过波可，授权存储访问后即可自动扫描手机公共下载目录，找回以往的等级、金币与全部装扮！',
          style: TextStyle(
            fontSize: PokoFont.small,
            height: 1.5,
            color: PokoPalette.orange_800,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('从头开始', style: TextStyle(color: PokoPalette.slate_400)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await BackupService.requestStoragePermission();
              Future.delayed(const Duration(milliseconds: 1200), () {
                if (mounted) _checkHeritageBackupOnLaunch();
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: PokoPalette.orange_500,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.sm)),
            ),
            child: const Text('授权并扫描档案 ✨'),
          ),
        ],
      ),
    );
  }

  /// 手动触发扫描历史公共档案
  Future<void> _handleManualBackupScan() async {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('medium');

    // 1. 若为 Android 且无权限，先申请权限
    if (!kIsWeb && Platform.isAndroid) {
      final hasPerm = await BackupService.isStoragePermissionGranted();
      if (!hasPerm) {
        await BackupService.requestStoragePermission();
        _showDialogueBubble('📱 请在设置中开启存储权限，返回后波可将为您重新扫描公共目录~ 🐾', duration: const Duration(seconds: 4));
        return;
      }
    }

    // 2. 执行备份探测
    final backup = await BackupService.checkHistoricalBackup();
    if (backup != null && mounted) {
      _showHeritageInheritDialog(backup);
    } else {
      if (mounted) {
        _showDialogueBubble('🔍 公共目录中暂未找到历史备份文件 (poko_backup.json)。您也可以使用【导入口令恢复】哦~', duration: const Duration(seconds: 4));
      }
    }
  }

  /// 复制防丢口令码到剪贴板
  void _handleCopySaveCode() {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('medium');

    final code = BackupService.exportSaveCode(widget.petModel.toDataMap());
    if (code.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: code));
      _spawnParticles(Offset(_petX, _petY - 20), emoji: '📋', count: 4);
      _showDialogueBubble('📋 防丢存档口令已复制到剪贴板！换机或重装时粘贴即可恢复全部等级与装扮~ ✨', duration: const Duration(seconds: 5));
    }
  }

  /// 粘贴口令码恢复档案弹窗
  void _handlePasteSaveCode() {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('light');

    final textCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.lg)),
        backgroundColor: PokoPalette.cream,
        title: const Row(
          children: [
            Text('📥 ', style: TextStyle(fontSize: PokoFont.displayMd)),
            Text(
              '导入口令码恢复档案',
              style: TextStyle(
                fontSize: PokoFont.titleSm,
                fontWeight: FontWeight.bold,
                color: PokoPalette.amber_900,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '请粘贴之前导出的波可防丢口令码 (以 POKO# 开头)：',
              style: TextStyle(fontSize: PokoFont.small, color: PokoPalette.orange_800, height: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              maxLines: 3,
              style: const TextStyle(fontSize: PokoFont.small),
              decoration: InputDecoration(
                hintText: 'POKO#v2#...',
                hintStyle: const TextStyle(color: PokoPalette.slate_400),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PokoRadius.sm),
                  borderSide: const BorderSide(color: PokoPalette.orange_200),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.paste_rounded, color: PokoPalette.orange_500),
                  tooltip: '读取剪贴板',
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      textCtrl.text = data!.text!.trim();
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消', style: TextStyle(color: PokoPalette.slate_400)),
          ),
          ElevatedButton(
            onPressed: () async {
              final input = textCtrl.text.trim();
              if (input.isEmpty) return;
              final data = BackupService.importSaveCode(input);
              if (data == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('⚠️ 口令格式不正确或解析失败，请检查后重试')),
                );
                return;
              }
              Navigator.of(ctx).pop();
              final backupPayload = {'version': 2, 'savedAt': DateTime.now().toIso8601String(), 'pet': data};
              _showHeritageInheritDialog(backupPayload);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: PokoPalette.orange_500,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.sm)),
            ),
            child: const Text('解析并恢复 🚀'),
          ),
        ],
      ),
    );
  }

  /// 手动强制触发一份最新公共备份
  Future<void> _handleForceBackup() async {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('medium');

    await widget.petModel.saveToDisk();
    await widget.memoModel.saveToDisk();
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '💾', count: 4);
    _showDialogueBubble('💾 已将当前波可状态 (Lv.${widget.petModel.level}) 完整备份至手机公共存储！', duration: const Duration(seconds: 4));
  }

  /// 「会影响这棵组件树」的模型字段快照。
  ///
  /// ⚠️ 为什么需要它：
  /// 模型的数值衰减（饥饿 / 心情 / 精力 / 清洁）**每秒**都会 notifyListeners()，
  /// 而以前 _onModelUpdated 一律 `setState(() {})` —— 等于**每秒把整棵组件树
  /// 重建一遍**（build() 有 1270 行）。
  /// 实测一次整树重建要 **25.4ms**：60Hz 屏上就是每秒掉一帧，
  /// 在中端安卓机上更是一次肉眼可见的卡顿。而这些数值变化，
  /// 画面上根本看不出来。
  ///
  /// 现在只有「真的会改变画面」的那几项变了才重建。
  ///
  /// 关于饥饿值：它在树上只以**阈值**形式出现（饿不饿 <50、<35、>=90、
  /// 吃饱 >=100），精确数值只有喂食托盘打开时才会显示 —— 而托盘是个
  /// 独立小部件，它自己监听模型即可，不必拖着整棵树一起重建。
  String _modelTreeSignature() {
    final m = widget.petModel;
    final d = m.decorations;
    return [
      m.skinId,
      m.level,
      m.totalDays,
      m.intimacy,
      m.isSleeping,
      m.isFull,
      m.hunger < 50, // 饿不饿（isHunting / isHungry）
      m.hunger < 35, // 自发需求提醒阈值
      m.hunger >= 90, // 吃饱了的小表情
      m.energy < 25, // 疲惫提醒阈值
      m.enableFootprints,
      m.enableHaptics,
      m.userScale,
      m.habitat,
      d['head'],
      d['face'],
      d['neck'],
      d['back'],
      d['hand'],
      m.unlockedItems.length,
    ].join('|');
  }

  /// 把呼吸控制器的回绕补成一条**单调递增**的时间轴。
  ///
  /// 控制器每 10 秒从 1 回到 0。直接拿 `value * 10` 当 animTime 的话，
  /// 时间轴会每 10 秒回跳一次 —— 画笔里 `canvas.rotate(animTime * 10.0)`
  /// 在那一帧会从 100 弧度跳回 0（≈330°），肉眼能看见「每 10 秒抽一下」。
  ///
  /// 这里按「轮次 + 本轮进度」算出真实经过的时间，得到永不回绕的时间轴。
  void _accumulateAnimTime() {
    final v = _idleAnimController.value;
    if (v < _lastIdleAnimValue) {
      _animIterations++; // 控制器回绕了 —— 进入下一轮
    }
    _lastIdleAnimValue = v;
    final durationSeconds =
        (_idleAnimController.duration?.inMilliseconds ?? 0) / 1000.0;
    _animTime = _animIterations * durationSeconds + v * durationSeconds;
  }

  void _onModelUpdated() {
    HapticService.enabled = widget.petModel.enableHaptics;
    // 音效开关同样要跟着存档走：模型载入完成后把存档里的值同步过来，
    // 否则静态开关会停在默认的「开」—— 用户明明关了声音，重开又听见喵叫，
    // 只会以为这个开关失灵了。
    if (SoundService.soundEnabled != widget.petModel.enableSound) {
      SoundService.soundEnabled = widget.petModel.enableSound;
    }
    if (!mounted) return;

    // 只有「真的会改变画面」的部分变了才重建整棵树。
    // 单纯的数值衰减（每秒一次）不再触发 25ms 的整树重建。
    final signature = _modelTreeSignature();
    if (signature == _lastModelTreeSignature) return;
    _lastModelTreeSignature = signature;
    setState(() {});
  }

  DateTime? _lastPausedTime;

  /// 移动端节能模式：应用退到后台时深度暂停高频计时器与动效，降低 CPU/GPU 占用与电量消耗
  void _pauseBackgroundProcessing() {
    _idleAnimController.stop();
    // 退到后台时把「本轮进度」归零 —— 否则回来时控制器从 0 重启，
    // 会被误判成一次「回绕」，动画时间轴凭空往前跳一大截。
    _lastIdleAnimValue = 0.0;
    _motionTicker?.dispose();
    _motionTicker = null;
    _lastMotionElapsed = null;
    _decayTimer?.cancel();
    _decayTimer = null;
    _idleActionTimer?.cancel();
    _idleActionTimer = null;
  }

  /// 应用返回前台：无缝唤醒动画与计时器，并精确结算离线时间差
  Future<void> _resumeForegroundProcessing() async {
    await widget.petModel.loadFromDisk();
    if (!mounted) return;
    if (!_idleAnimController.isAnimating) {
      _idleAnimController.repeat();
    }
    if (_particles.isNotEmpty ||
        _footprints.isNotEmpty ||
        _isYarnFlying ||
        _isChasingYarn ||
        _fishPopping ||
        (_isLaserMode && _laserPos != null) ||
        _isRoaming) {
      _ensureParticleTimer();
    }
    _startDecayTimer();

    if (_lastPausedTime != null) {
      final offlineSeconds = DateTime.now().difference(_lastPausedTime!).inSeconds;
      _lastPausedTime = null;
      if (offlineSeconds > 0) {
        final effectiveSeconds = math.min(offlineSeconds, 43200);
        // loadFromDisk() 内部已基于 stateSavedAt 完成过 applyOfflineDecay()，
        // 仅在尚无有效落盘时间戳时由内存态兜底补算，避免双倍扣减
        if (widget.petModel.stateSavedAt <= 0) {
          widget.petModel.tickDecay(effectiveSeconds.toDouble());
        }
        if (effectiveSeconds >= 60 && mounted) {
          final mins = effectiveSeconds ~/ 60;
          _showDialogueBubble('波可刚才打了个小盹，已经过去 $mins 分钟啦~ 🐾', duration: const Duration(seconds: 4));
        }
      }
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _lastPausedTime = DateTime.now();
      widget.petModel.flushSave();
      widget.memoModel.saveToDisk();
      unawaited(_stats.flush());
      unawaited(_immersion.flush());
      SensorService.stopListening();
      _pauseBackgroundProcessing();
    } else if (state == AppLifecycleState.resumed) {
      SensorService.startListening();
      _resumeForegroundProcessing();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.petModel.flushSave();
    widget.memoModel.saveToDisk();
    widget.petModel.removeListener(_onModelUpdated);
    _idleAnimController.dispose();
    _squishController.dispose();
    _focusController.dispose();
    _motionTick.dispose();
    _tiltNotifier.dispose();
    _beckonTimer?.cancel();
    _throwGlideTimer?.cancel();
    for (final timer in _oneShotTimers) {
      timer.cancel();
    }
    _oneShotTimers.clear();
    _decayTimer?.cancel();
    _dialogueTimer?.cancel();
    _motionTicker?.dispose();
    _purrTimer?.cancel();
    _purrHapticTimer?.cancel();
    _earTwitchTimer?.cancel();
    _comboResetTimer?.cancel();
    _tailPuffTimer?.cancel();
    _airplaneEarsTimer?.cancel();
    _blepTimer?.cancel();
    _winkTimer?.cancel();
    _actionTimer?.cancel();
    _idleActionTimer?.cancel();
    _boopTimer?.cancel();
    _scratcherMeowTimer?.cancel();
    _plantAnimTimer?.cancel();
    _postAnimTimer?.cancel();
    _photoAnimTimer?.cancel();
    _roamTimer?.cancel();
    _slowBlinkTimer?.cancel();
    _waterRippleTimer?.cancel();
    _tiltTimer?.cancel();
    _glanceTimer?.cancel();
    _highFiveTimer?.cancel();
    _drinkTimer?.cancel();
    _grassNibbleTimer?.cancel();
    _sprintTimer?.cancel();
    _bunnyKickTimer?.cancel();
    SensorService.onTilt = null;
    SensorService.onShake = null;
    SensorService.stopListening();
    SoundService.dispose();
    unawaited(_stats.flush());
    _stats.dispose();
    unawaited(_immersion.flush());
    _immersion.dispose();
    _focusTimer.dispose();
    super.dispose();
  }

  /// 触发俏皮单眼眨眼放电 (Wink 😉)
  void _triggerWink({String? eye}) {
    if (_winkEye != null) return;
    setState(() {
      _winkEye = eye ?? (math.Random().nextBool() ? 'LEFT' : 'RIGHT');
    });
    _winkTimer?.cancel();
    _winkTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _winkEye = null);
    });
  }

  /// 睡垫盖小被子 / 掀开被子微互动 (Tuck-in Blanket 🛏️)
  void _toggleBlanket() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('medium');
    setState(() {
      _isCoveredWithBlanket = !_isCoveredWithBlanket;
    });
    if (_isCoveredWithBlanket) {
      widget.petModel.addIntimacy(3);
      _spawnParticles(Offset(_petX, _petY - 15), emoji: '🛏️', count: 3);
      _spawnTextParticle(Offset(_petX - 35, _petY - 50), '盖好小被子 💤 +3亲密', PokoPalette.rose_500);
      _showDialogueBubble('盖好暖和的小被子啦~ 呼噜噜好舒服 (ฅ˘ω˘ฅ)🛌💕');
    } else {
      _showDialogueBubble('掀开小被子起床伸个大懒腰啦~ 🥱🐾');
    }
  }

  /// 拖拽小食投喂结算 (Drag-to-Feed Finish 🥣)
  void _finishDragToFeed(int hungerGain, int intimacyGain) {
    if (_draggingFoodPos == null) return;
    final petHeadPos = Offset(_petX, _petY - 20);
    final dist = (_draggingFoodPos! - petHeadPos).distance;
    final foodName = _draggingFoodName ?? '美味零食';
    final foodIcon = _draggingFoodIcon ?? '🐟';

    if (dist < 110.0) {
      if (widget.petModel.isFull) {
        _vibrate('light');
        _squishController.forward(from: 0.0);
        _spawnParticles(petHeadPos, emoji: '😋', count: 3);
        _spawnTextParticle(Offset(_petX - 35, _petY - 55), '肚皮圆滚滚~ (吃饱啦) 🐾', PokoPalette.amber_500);
        final fullQuotes = [
          '嗝~ 肚皮已经圆滚滚啦，实在吃不下啦！留着下一顿再吃好不好呀~',
          '波可的小肚子已经装得满满当当啦，再喂要变成猫猫球啦！',
          '好饱好满足呀！谢谢主人，等肚子消化一下再喂我吧~',
        ];
        _showDialogueBubble(fullQuotes[math.Random().nextInt(fullQuotes.length)], duration: const Duration(seconds: 4), speak: true);
        setState(() {
          _draggingFoodPos = null;
          _lookTargetPos = null;
        });
        return;
      }

      // 投喂成功！嗷呜飞扑吞食
      // ⚠️ 先问 feed() 要结果，再决定要不要放庆祝动画：
      // 睡着的波可 feed() 会返回 false，此时若照旧播「吃掉了」+ 飘饱腹字，
      // 用户会看到它狼吞虎咽、经验也涨了，实际数值一点没动 —— 假反馈。
      final fed = widget.petModel.feed(_draggingFoodId ?? 'dried_fish', allowWhenFull: false);
      if (fed) {
        _stats.recordFeed();
        _recordImmersion('feed');
        _checkAchievementUnlocks();
      }
      if (!fed) {
        _vibrate('light');
        _spawnTextParticle(Offset(_petX - 35, _petY - 55), 'zzz 睡得正香... 🐾', PokoPalette.slate_400);
        _showDialogueBubble('呼噜噜... 波可睡得正香呢，等它醒来再喂好不好~ 💤', duration: const Duration(seconds: 4));
        setState(() {
          _draggingFoodPos = null;
          _lookTargetPos = null;
        });
        return;
      }
      SoundService.playPop();
      _vibrate('heavy');
      _squishController.forward(from: 0.0);
      widget.petModel.addIntimacy(intimacyGain);
      _spawnParticles(petHeadPos, emoji: foodIcon, count: 5);
      _spawnParticles(petHeadPos, emoji: '💖', count: 3);
      _spawnTextParticle(Offset(_petX - 35, _petY - 55), '+$hungerGain 饱腹  +$intimacyGain 亲密 💖', PokoPalette.rose_500);
      _triggerWink();
      if (math.Random().nextBool()) {
        _triggerBlep();
      }
      if (widget.petModel.hunger >= 90) {
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '😋', count: 4);
        _spawnParticles(Offset(_petX, _petY - 35), emoji: '✨', count: 3);
        _showDialogueBubble('嗝~ 肚子吃得鼓囊囊的，好饱好幸福呀！😋💕', duration: const Duration(seconds: 4), speak: true);
        SoundService.startPurr();
        _scheduleStopPurr();
      } else {
        _showDialogueBubble('嗷呜一大口！吃掉了$foodName，最喜欢主人啦~ 😋💕', speak: true);
      }

      // 吃完零食后 40% 概率口渴主动踱步去水碗饮水 (方向四：餐后补水习惯)
      if (math.Random().nextDouble() < 0.40) {
        _scheduleOneShot(const Duration(milliseconds: 1800), () {
          if (!_isDragging && !widget.petModel.isSleeping) {
            final roomLayout = _roomLayout(_lastScreenSize);
            _startWalkingTo(
              roomLayout.waterSpot.dx,
              roomLayout.diningStandY,
              'WATER_BOWL',
              '吃得香喷喷，嘴巴有点干啦~ 踱步去水碗喝口清甜的水水！💧🐾',
            );
          }
        });
      }

      setState(() {
        _draggingFoodPos = null;
        _lookTargetPos = null;
      });
    } else {
      _showDialogueBubble('小零食拿近一点嘛，波可够不着啦~ 🐾');
      setState(() {
        _draggingFoodPos = null;
        _lookTargetPos = null;
      });
    }
  }

  /// 读取真实天气的开关 / 城市 / 缓存。
  ///
  /// 读盘失败（比如插件还没就绪）不能让整个启动流程挂掉，
  /// 所以这里整段兜住 —— 天气只是个锦上添花的功能，绝不能拖垮主界面。
  Future<void> _initWeather() async {
    bool enabled = false;
    WeatherCity? city;
    CurrentWeather? cached;
    try {
      enabled = await WeatherService.loadEnabled();
      city = await WeatherService.loadCity();
      cached = await WeatherService.readCache();
    } catch (_) {
      enabled = false;
    }
    if (!mounted) return;
    setState(() {
      _realWeatherEnabled = enabled;
      _weatherCity = city;
      _currentWeather = cached;
    });
    if (enabled && city != null) {
      await _refreshWeather(silent: true);
    }
  }

  /// 拉取实况天气（拿不到就回落到缓存，窗外不会空着）。
  Future<void> _refreshWeather({bool silent = false}) async {
    final city = _weatherCity;
    if (city == null) {
      await _openWeatherCitySheet();
      return;
    }
    setState(() => _weatherBusy = true);
    final weather = await WeatherService.fetchWeather(city, force: true);
    if (!mounted) return;
    setState(() {
      _weatherBusy = false;
      if (weather != null) _currentWeather = weather;
    });
    if (weather == null) {
      if (!silent) {
        _showDialogueBubble('天气服务暂时联系不上，窗外先保持原样～');
      }
      return;
    }
    _applyWeatherToRoom(weather);
    if (!silent) {
      _showDialogueBubble(_weatherComment(weather), duration: const Duration(seconds: 3));
    }
  }

  /// 天气联动室内：阴雨天自动点亮小夜灯，下雨自动开雨声白噪音。
  ///
  /// 用户手动动过这两样（点过灯 / 切过白噪音）之后，天气就不再插手。
  void _applyWeatherToRoom(CurrentWeather weather) {
    if (!_nightLampManual) {
      final shouldLight = weather.isDay && weather.condition.isDim;
      if (shouldLight != _isNightLampOn) {
        setState(() => _isNightLampOn = shouldLight);
      }
    }
    if (!_ambientManual) {
      final wantRain = weather.condition == WeatherCondition.drizzle ||
          weather.condition == WeatherCondition.rain ||
          weather.condition == WeatherCondition.heavyRain ||
          weather.condition == WeatherCondition.thunderstorm;
      if (wantRain && SoundService.ambientMode != 'rain') {
        SoundService.setAmbientMode('rain');
      } else if (!wantRain && SoundService.ambientMode == 'rain') {
        SoundService.stopAmbient();
      }
    }
  }

  /// 一句符合实况天气的小话。
  String _weatherComment(CurrentWeather weather) {
    final city = weather.city.name;
    if (weather.isStale) {
      return '暂时连不上天气服务，先用上次的数据凑合看～';
    }
    switch (weather.condition) {
      case WeatherCondition.clear:
        return '今天$city天气真好，阳光把地板都晒暖啦～ ☀️';
      case WeatherCondition.partlyCloudy:
        return '$city今天多云，光线刚刚好～ ⛅';
      case WeatherCondition.cloudy:
        return '外面阴阴的，我把小夜灯给你点上啦～ ☁️';
      case WeatherCondition.fog:
        return '$city起雾了，一片朦胧，像仙境一样～ 🌫️';
      case WeatherCondition.drizzle:
        return '$city下着毛毛雨，滴答滴答的～ 🌦️';
      case WeatherCondition.rain:
        return '下雨了！$city的雨声好好听，我陪你一起听～ 🌧️';
      case WeatherCondition.heavyRain:
        return '大雨哗哗的，$city的窗户都模糊啦～ 🌧️';
      case WeatherCondition.sleet:
        return '雨夹雪！$city冷冷的，进来躲雨吧～ 🌨️';
      case WeatherCondition.snow:
        return '下雪了！$city的雪白得像棉花糖～ ❄️';
      case WeatherCondition.thunderstorm:
        return '打雷了！$city好响，我有点怕，但还是陪着你～ ⛈️';
    }
  }

  /// 开启 / 关闭真实天气。
  Future<void> _toggleRealWeather() async {
    SoundService.playClick();
    _vibrate('light');
    final next = !_realWeatherEnabled;
    setState(() => _realWeatherEnabled = next);
    await WeatherService.saveEnabled(next);
    if (!next) {
      if (!_ambientManual && SoundService.ambientMode == 'rain') {
        SoundService.stopAmbient();
      }
      _showDialogueBubble('窗外换回氛围天象啦～ 点窗户可以切晴空 / 细雨 / 落樱 / 星空');
      return;
    }
    if (_weatherCity == null) {
      await _openWeatherCitySheet();
      return;
    }
    await _refreshWeather();
  }

  /// 选城市（城市搜索走 Open-Meteo 地理编码，无需密钥）。
  Future<void> _openWeatherCitySheet() async {
    final city = await showPokoSheet<WeatherCity>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => WeatherCitySheet(
        current: _weatherCity,
        isNight: _isNightMode,
      ),
    );
    if (city == null || !mounted) return;
    setState(() => _weatherCity = city);
    await WeatherService.saveCity(city);
    // 用户都挑城市了，说明就是想看实况天气 —— 直接把真实天气打开
    if (!_realWeatherEnabled) {
      setState(() => _realWeatherEnabled = true);
      await WeatherService.saveEnabled(true);
    }
    await _refreshWeather();
  }

  /// 点窗户：开着真实天气就是刷新实况，否则切氛围天象。
  void _onWindowWeatherTap() {
    if (_realWeatherEnabled) {
      _refreshWeather();
      return;
    }
    _cycleWindowWeather();
  }

  /// 循环切换法式观景窗天象 (Cycle Window Weather 🪟)
  void _cycleWindowWeather() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    setState(() {
      _windowScale = 0.88;
      _windowWeather = (_windowWeather + 1) % 4;
    });
    _scheduleOneShot(PokoDuration.brisk, () {
      setState(() => _windowScale = 1.0);
    });

    // 0: ☀️ 暖阳晴空, 1: 🌧️ 治愈雨季, 2: 🌸 春日落樱, 3: 🌙 浪漫星空
    if (_windowWeather == 1) {
      // 联动开启治愈自然雨声 ASMR 白噪音
      SoundService.setAmbientMode('rain');
    } else {
      // 切换至其他天象时停止雨声
      if (SoundService.ambientMode == 'rain') {
        SoundService.stopAmbient();
      }
    }

    // 春日落樱：全屏拂过一阵粉红花瓣微风
    if (_windowWeather == 2) {
      final sWidth = _lastScreenSize.width;
      _spawnParticles(Offset(sWidth * 0.25, 130), emoji: '🌸', count: 4);
      _spawnParticles(Offset(sWidth * 0.55, 110), emoji: '🌸', count: 5);
      _spawnParticles(Offset(sWidth * 0.80, 140), emoji: '🌸', count: 4);
    }

    final names = ['暖阳晴空 ☀️', '治愈雨季 🌧️', '春日落樱 🌸', '浪漫星空 🌙'];
    final quotes = [
      '推开法式拱形窗~ 窗外是暖洋洋的晴空万里！☀️',
      '窗外下起淅淅沥沥的小雨啦~ 听着雨声好治愈 🌧️',
      '微风吹拂，粉嫩的樱花瓣飘进房间里来啦~ 🌸',
      '星光闪烁，浪漫星空与静谧月牙升起啦~ 🌙✨',
    ];
    _spawnParticles(Offset(MediaQuery.of(context).size.width - 70, 100), emoji: ['☀️', '🌧️', '🌸', '⭐'][_windowWeather], count: 4);
    _spawnTextParticle(Offset(MediaQuery.of(context).size.width - 95, 75), names[_windowWeather], PokoPalette.indigo_500);
    _showDialogueBubble(quotes[_windowWeather]);
  }

  /// 弹出亲密度羁绊详情成就卡片 (Intimacy Bond Modal 💖)
  void _showIntimacyBondModal() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('selection');

    final bondInfo = widget.petModel.intimacyBondInfo;
    final stage = bondInfo['stage'] as int;
    final title = bondInfo['title'] as String;
    final icon = bondInfo['icon'] as String;
    final color = Color(bondInfo['color'] as int);
    final ownerTitle = bondInfo['ownerTitle'] as String;
    final desc = bondInfo['desc'] as String;
    final progress = (bondInfo['progress'] as double).clamp(0.0, 1.0);
    final nextThreshold = bondInfo['nextThreshold'] as int;
    // 距离下一级还差多少经验（模型里的 expProgress 一直没人消费，
    // 玩家攒的经验全沉在黑洞里 —— 这里让它变成看得见的数字）
    final expRemain = (widget.petModel.maxExpForLevel - widget.petModel.exp)
        .clamp(0, 99999)
        .ceil();
    final isNight = _isNightMode;

    showPokoSheet<void>(
      context: context,
      builder: (ctx) {
        final t = ctx.poko(isNight);
        return PokoSheetShell(
          isNight: isNight,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.84,
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                PokoSpacing.lg,
                0,
                PokoSpacing.lg,
                PokoSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              color.withValues(alpha: isNight ? 0.36 : 0.22),
                              color.withValues(alpha: isNight ? 0.14 : 0.08),
                            ],
                          ),
                          border: Border.all(
                            color: color.withValues(alpha: 0.45),
                            width: 1.0,
                          ),
                        ),
                        child: Text(icon, style: const TextStyle(fontSize: PokoFont.headline)),
                      ),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '波可与你的亲密羁绊',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: PokoFont.title,
                                fontWeight: FontWeight.bold,
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              '相伴阶梯 · 每日小目标 · 解锁礼物',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: PokoSpacing.xs),
                      PokoTapTarget(
                        semanticLabel: '关闭亲密羁绊面板',
                        expandHitArea: false,
                        onTap: () => Navigator.pop(ctx),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: t.surfaceAlt,
                            shape: BoxShape.circle,
                            border: Border.all(color: t.border, width: 0.9),
                          ),
                          child: Icon(Icons.close, size: 17, color: t.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PokoSpacing.md),

                  // 核心羁绊名片
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(PokoSpacing.lg),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isNight
                            ? [
                                color.withValues(alpha: 0.24),
                                PokoPalette.night_surface_alt.withValues(alpha: 0.88),
                              ]
                            : [
                                color.withValues(alpha: 0.14),
                                PokoPalette.cream.withValues(alpha: 0.96),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.lg),
                      border: Border.all(
                        color: color.withValues(alpha: isNight ? 0.50 : 0.36),
                        width: 1.2,
                      ),
                      boxShadow: PokoShadow.soft(
                        isNight ? PokoTokens.night.shadow : color,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [color, color.withValues(alpha: 0.82)],
                                ),
                                borderRadius: BorderRadius.circular(PokoRadius.pill),
                              ),
                              child: Text(
                                '第 $stage 阶段 · $title',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: PokoFont.tiny,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: PokoSpacing.xs),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isNight ? t.surface : Colors.white)
                                        .withValues(alpha: isNight ? 0.65 : 0.85),
                                    borderRadius: BorderRadius.circular(PokoRadius.pill),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.30),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    '📅 第${widget.petModel.totalDays}天 · ❤ ${widget.petModel.intimacy}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: PokoFont.tiny,
                                      fontWeight: FontWeight.bold,
                                      color: isNight ? PokoPalette.amber_200 : color,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PokoSpacing.md),
                        Text(
                          '波可对你的专属称谓',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            color: t.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '「$ownerTitle」',
                          style: TextStyle(
                            fontSize: PokoFont.headline,
                            fontWeight: FontWeight.bold,
                            color: isNight ? Colors.white : color,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          desc,
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            color: t.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: PokoSpacing.md),
                        // 短期等级进度
                        Row(
                          children: [
                            Text(
                              '⭐ Lv.${widget.petModel.level}',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                fontWeight: FontWeight.bold,
                                color: isNight ? PokoPalette.amber_300 : PokoPalette.amber_700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: widget.petModel.expProgress,
                                  minHeight: 6,
                                  backgroundColor: isNight
                                      ? PokoPalette.night_border
                                      : PokoPalette.amber_100,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isNight ? PokoPalette.amber_400 : PokoPalette.amber_500,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '还需 $expRemain 经验',
                              style: TextStyle(
                                fontSize: PokoFont.nano,
                                fontWeight: FontWeight.w600,
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PokoSpacing.sm),
                        // 长期亲密进度
                        Row(
                          children: [
                            Text(
                              '💖 羁绊',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                fontWeight: FontWeight.bold,
                                color: isNight ? PokoPalette.pink_300 : color,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: isNight
                                      ? PokoPalette.night_border
                                      : color.withValues(alpha: 0.16),
                                  valueColor: AlwaysStoppedAnimation<Color>(color),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              stage < 5
                                  ? '还需 ${math.max(0, nextThreshold - widget.petModel.intimacy)} 点'
                                  : '已满阶✨',
                              style: TextStyle(
                                fontSize: PokoFont.nano,
                                fontWeight: FontWeight.w600,
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PokoSpacing.md),

                  // 专属特权卡片组
                  Row(
                    children: [
                      const Text('💎', style: TextStyle(fontSize: PokoFont.body)),
                      const SizedBox(width: 6),
                      Text(
                        '羁绊阶段专属特权',
                        style: TextStyle(
                          fontSize: PokoFont.body,
                          fontWeight: FontWeight.bold,
                          color: t.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PokoSpacing.sm),
                  _buildBondPrivilegeItem('🌱 阶段 1 · 陌生萌新', '解锁房间全向 2.5D 自主漫步视察', stage >= 1, isNight),
                  _buildBondPrivilegeItem('🐾 阶段 2 · 熟悉玩伴', '解锁波可主动奔跑贴贴屏幕与击掌', stage >= 2, isNight),
                  _buildBondPrivilegeItem('💖 阶段 3 · 亲密依恋', '解锁专属配饰【皇家丝绒披风】', stage >= 3, isNight),
                  _buildBondPrivilegeItem('⭐ 阶段 4 · 形影不离', '解锁专属帽子【璀璨星辉皇冠】', stage >= 4, isNight),
                  _buildBondPrivilegeItem('👑 阶段 5 · 灵魂羁绊', '解锁终极专属称谓与灵魂心意相通', stage >= 5, isNight),
                  const SizedBox(height: PokoSpacing.sm),

                  // 今日最爱美食 & 每日小目标卡片
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(PokoSpacing.md),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isNight
                            ? [
                                PokoPalette.night_surface_alt.withValues(alpha: 0.82),
                                PokoPalette.night_deep.withValues(alpha: 0.82),
                              ]
                            : [
                                PokoPalette.amber_50,
                                PokoPalette.cream,
                              ],
                      ),
                      borderRadius: BorderRadius.circular(PokoRadius.lg),
                      border: Border.all(
                        color: isNight
                            ? PokoPalette.amber_400.withValues(alpha: 0.30)
                            : PokoPalette.amber_200,
                        width: 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: isNight
                                ? PokoPalette.amber_500.withValues(alpha: 0.20)
                                : PokoPalette.amber_100,
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                          ),
                          child: Text(
                            '🍽️ 今日最爱：${widget.petModel.favoriteFood['name']}（心情 +50% · 亲密 +4）',
                            style: TextStyle(
                              fontSize: PokoFont.tiny,
                              fontWeight: FontWeight.w700,
                              color: isNight ? PokoPalette.amber_200 : PokoPalette.amber_800,
                            ),
                          ),
                        ),
                        const SizedBox(height: PokoSpacing.sm),
                        for (final entry in widget.petModel.dailyQuests.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              children: [
                                Icon(
                                  entry.value['claimed'] == true
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 15,
                                  color: entry.value['claimed'] == true
                                      ? PokoPalette.emerald_500
                                      : (isNight ? PokoPalette.amber_300 : PokoPalette.amber_600),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${entry.value['title']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: PokoFont.caption,
                                      fontWeight: FontWeight.w600,
                                      color: entry.value['claimed'] == true
                                          ? t.textMuted
                                          : t.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (entry.value['claimed'] != true &&
                                    (entry.value['progress'] as num).toInt() >=
                                        (entry.value['target'] as num).toInt())
                                  BouncyTouchFeedback(
                                    scaleDown: 0.92,
                                    onTap: () {
                                      final got = widget.petModel.claimQuest(entry.key);
                                      if (got > 0) {
                                        HapticService.medium();
                                        Navigator.pop(ctx);
                                        _showDialogueBubble('每日小目标达成！获得 +$got 赛博金币 ✨');
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [PokoPalette.amber_400, PokoPalette.orange_500],
                                        ),
                                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                                      ),
                                      child: Text(
                                        '领取 +${entry.value['reward']}',
                                        style: const TextStyle(
                                          fontSize: PokoFont.tiny,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: t.surfaceAlt,
                                      borderRadius: BorderRadius.circular(PokoRadius.pill),
                                    ),
                                    child: Text(
                                      entry.value['claimed'] == true
                                          ? '已领取'
                                          : '${entry.value['progress']}/${entry.value['target']}',
                                      style: TextStyle(
                                        fontSize: PokoFont.nano,
                                        fontWeight: FontWeight.bold,
                                        color: entry.value['claimed'] == true
                                            ? PokoPalette.emerald_500
                                            : t.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (stage >= 3 || stage >= 4) ...[
                    const SizedBox(height: PokoSpacing.md),
                    Row(
                      children: [
                        if (stage >= 3)
                          Expanded(
                            child: BouncyTouchFeedback(
                              scaleDown: 0.95,
                              onTap: () {
                                Navigator.pop(ctx);
                                setState(() {
                                  final cur = widget.petModel.decorations['neck'];
                                  widget.petModel.setDecoration('neck', cur == 'royal_cape' ? 'none' : 'royal_cape');
                                });
                                _spawnParticles(Offset(_petX, _petY - 20), emoji: '🦸‍♂️', count: 4);
                                _showDialogueBubble('披上帅气的皇家丝绒披风啦！威风凛凛~ ✨');
                              },
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [PokoPalette.violet_600, PokoPalette.violet_800],
                                  ),
                                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                                  boxShadow: PokoShadow.soft(PokoPalette.violet_600),
                                ),
                                child: Text(
                                  widget.petModel.decorations['neck'] == 'royal_cape'
                                      ? '🦸 卸下披风'
                                      : '🦸 穿上披风',
                                  style: const TextStyle(
                                    fontSize: PokoFont.body,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (stage >= 3 && stage >= 4) const SizedBox(width: PokoSpacing.sm),
                        if (stage >= 4)
                          Expanded(
                            child: BouncyTouchFeedback(
                              scaleDown: 0.95,
                              onTap: () {
                                Navigator.pop(ctx);
                                widget.petModel.grantItemIfGacha('gold_crown_sparkle');
                                setState(() {
                                  final cur = widget.petModel.decorations['head'];
                                  widget.petModel.setDecoration('head', cur == 'gold_crown_sparkle' ? 'none' : 'gold_crown_sparkle');
                                });
                                _spawnParticles(Offset(_petX, _petY - 20), emoji: '👑', count: 4);
                                _showDialogueBubble('戴上闪闪发光的璀璨星辉皇冠啦！波可是全世界最棒的小猫~ 👑✨');
                              },
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [PokoPalette.amber_400, PokoPalette.orange_500],
                                  ),
                                  borderRadius: BorderRadius.circular(PokoRadius.pill),
                                  boxShadow: PokoShadow.soft(PokoPalette.amber_500),
                                ),
                                child: Text(
                                  widget.petModel.decorations['head'] == 'gold_crown_sparkle'
                                      ? '👑 摘下皇冠'
                                      : '👑 戴上星冠',
                                  style: const TextStyle(
                                    fontSize: PokoFont.body,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBondPrivilegeItem(String title, String desc, bool unlocked, bool isNight) {
    final t = context.poko(isNight);
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: unlocked
            ? (isNight
                ? PokoPalette.emerald_500.withValues(alpha: 0.14)
                : PokoPalette.emerald_50.withValues(alpha: 0.85))
            : (isNight
                ? t.surfaceAlt.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.68)),
        borderRadius: BorderRadius.circular(PokoRadius.md),
        border: Border.all(
          color: unlocked
              ? PokoPalette.emerald_400.withValues(alpha: 0.45)
              : t.border.withValues(alpha: 0.75),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked
                  ? PokoPalette.emerald_500.withValues(alpha: isNight ? 0.28 : 0.16)
                  : t.surfaceAlt,
            ),
            child: Icon(
              unlocked ? Icons.check_rounded : Icons.lock_outline_rounded,
              size: 14,
              color: unlocked ? PokoPalette.emerald_500 : t.textMuted,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: PokoFont.caption,
                    fontWeight: FontWeight.bold,
                    color: unlocked ? t.textPrimary : t.textMuted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: PokoFont.tiny,
                    color: unlocked ? t.textSecondary : t.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (unlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: PokoPalette.emerald_500.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(PokoRadius.pill),
              ),
              child: const Text(
                '已解锁',
                style: TextStyle(
                  fontSize: PokoFont.nano,
                  fontWeight: FontWeight.bold,
                  color: PokoPalette.emerald_600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showDialogueBubble(
    String text, {
    Duration duration = const Duration(seconds: 4),
    bool speak = false,
  }) {
    if (!mounted) return;
    setState(() {
      _currentDialogue = text;
      _showDialogue = true;
    });
    // 当开启有声说话时，通过 MiniMax 萌系小奶音亲口朗读台词
    if (speak && SoundService.soundEnabled && SoundService.voiceSpeechEnabled) {
      MinimaxService.instance.speakPetVoice(text);
    }
    _dialogueTimer?.cancel();
    _dialogueTimer = Timer(duration, () {
      if (mounted) {
        setState(() {
          _showDialogue = false;
        });
      }
    });
  }

  void _checkAutoDialogue() {
    if (_isDragging || widget.petModel.isSleeping || _state != 'IDLE') return;

    // 随机微表情：俏皮单眼放电 (Wink)
    if (_winkEye == null && math.Random().nextDouble() < 0.12) {
      _triggerWink();
    }

    // 随机微表情：呆萌吐小舌头 (Blep)
    if (!_isBlep && math.Random().nextDouble() < 0.14) {
      _triggerBlep();
    }

    if (_showDialogue) return;

    // 自发生理需求提醒 (优先于普通自言自语)
    // ⚠️ 以前这里是 `hunger < 35 && Random().nextDouble() < 0.35` ——
    // 每秒判一次 ⇒ 期望 3 秒就弹一次，气泡又要挂 4 秒，
    // 于是「几乎一直在说话」。改成边沿触发，见 [_pickNeedAlert]。
    final need = _pickNeedAlert();
    if (need != null) {
      _spawnParticles(Offset(_petX + 15, _petY - 35), emoji: need.$2, count: 1);
      _showDialogueBubble(need.$1);
      return;
    }

    // 普通自言自语 —— 也要有冷却闸门。
    // 原来 0.20/秒 ⇒ 每 5 秒一句，桌面端是 3 分钟一句（差 36 倍）。
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastChitchatAt >= _chitchatInterval &&
        math.Random().nextDouble() < 0.20) {
      _lastChitchatAt = nowMs;
      final lines = [
        '主人看屏幕累了吗？眨眨眼睛休息一下吧~ 🐾',
        '咕噜噜... 只要在主人身边就最安心了~ ✨',
        '今天的空气甜甜的，想吃一块草莓小蛋糕！🍰',
        '波可偷偷在草稿纸上画了主人的笑脸！💕',
        '伸个大懒腰~ 准备好和主人一起冲鸭！🚀',
      ];
      _showDialogueBubble(lines[math.Random().nextInt(lines.length)]);
    }
  }

  /// 挑一条「该说的」生理需求提醒；没有该说的返回 null。
  ///
  /// 返回 `(台词, 伴随粒子emoji)`。关键在**边沿触发**：状态刚跌破阈值时说一次，
  /// 之后即使一直不达标也不重复说，直到状态回升后再次跌破
  /// （或者冷却到期后升级语气再说一次）。
  (String, String)? _pickNeedAlert() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final specs = <(String, double, double, String, String, String)>[
      (
        'hunger',
        widget.petModel.hunger,
        35,
        '咕噜噜... (肚子悄悄叫啦) 好想吃香喷喷的小鱼干呀~ 🥣🐟',
        '主人是不是把波可忘啦...小鱼干在碗里等了好久好久了🥺',
        '🐟',
      ),
      (
        'energy',
        widget.petModel.energy,
        25,
        '哈欠~ (揉眼睛) 困意袭来啦，要不要早点盖被被呼呼睡呢~ 🥱💤',
        '波可眼睛都睁不开啦...主人陪波可睡好不好~ 🥱💤',
        '💤',
      ),
    ];

    for (final s in specs) {
      final key = s.$1;
      final value = s.$2;
      final threshold = s.$3;
      if (value >= threshold) {
        // 状态回升 → 下次跌破时还能再提醒
        _needLowState[key] = false;
        continue;
      }
      if (!(_needLowState[key] ?? false)) {
        // 刚跌破阈值：说一次
        _needLowState[key] = true;
        _needAskedAt[key] = now;
        return (s.$4, s.$6);
      }
      // 持续低迷：冷却到了才升级语气再说一次
      final askedAt = _needAskedAt[key] ?? now;
      if (now - askedAt >= _needNagInterval) {
        _needAskedAt[key] = now;
        return (s.$5, s.$6);
      }
    }
    return null;
  }

  /// 释放克制的矢量微光粒子（彻底替代塑料感系统 Emoji 喷射）
  void _spawnParticles(Offset pos, {String? emoji, int count = 1}) {
    final rnd = math.Random();
    final capped = count.clamp(1, 3);
    final shapes = ['sparkle', 'orb', 'heart'];
    final palette = [PokoPalette.pink_400, PokoPalette.sky_400, PokoPalette.amber_400];
    final sizes = [PokoFont.tiny, PokoFont.caption, PokoFont.small];
    for (int i = 0; i < capped; i++) {
      final offsetX = (rnd.nextDouble() - 0.5) * 28;
      final offsetY = (rnd.nextDouble() - 0.5) * 18;
      _particles.add(_Particle(
        position: Offset(pos.dx + offsetX, pos.dy + offsetY),
        text: '',
        shape: shapes[rnd.nextInt(shapes.length)],
        color: palette[rnd.nextInt(palette.length)],
        fontSize: sizes[rnd.nextInt(sizes.length)],
      ));
    }
    _ensureParticleTimer();
  }

  /// 释放克制的极简胶囊文字飘字（自动剥离多余 Emoji，保留清爽数值反馈）
  void _spawnTextParticle(Offset pos, String text, Color color) {
    final clean = text
        .replaceAll(RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    if (clean.isEmpty) return;
    _particles.add(_Particle(
      position: pos,
      text: clean,
      color: color,
      fontSize: PokoFont.caption,
    ));
    _ensureParticleTimer();
  }

  void _stopRoaming() {
    _isRoaming = false;
    _targetWalkX = null;
    _targetWalkY = null;
    _roamTargetName = null;
    _roamTimer?.cancel();
  }

  /// 触碰/戳戳萌宠 (以真实小奶音亲口说话，告别机械重复喵叫)
  void _onPetTap(Offset globalPos) {
    _idleSeconds = 0;
    _stopRoaming();
    _vibrate('medium');
    _squishController.forward(from: 0.0);
    _spawnParticles(Offset(_petX, _petY - 30), emoji: '💕', count: 1);

    final gain = widget.petModel.petHead();
    _stats.recordPet();
    _recordImmersion('pet');
    _checkAchievementUnlocks();

    // ⚠️ 数值回显：摸头是全 App 点击频次最高的动作，
    // 但它是**唯一没有数值回显**的路径——玩家摸了半天，
    // 不知道自己到底拿到了什么。这里补上。
    _spawnTextParticle(
      Offset(_petX - 35, _petY - 55),
      '+${gain['exp']!.round()} 经验  +${gain['intimacy']!.round()} 亲密  💖',
      PokoPalette.rose_500,
    );

    // 连续轻抚摸头连击判定 (连续轻抚 5 次触发贴贴屏幕惊喜，仅在地面非拖拽时触发)
    _petCombo++;
    _comboResetTimer?.cancel();
    _comboResetTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) {
        setState(() => _petCombo = 0);
      }
    });

    if (_petCombo >= 5 && _state != 'GLASS_BOOP' && !_isDragging) {
      _petCombo = 0;
      _triggerGlassBoop(_lastScreenSize);
      return;
    }

    final petLines = [
      '喵呜~ 蹭蹭主人的手心！好喜欢主人~ (ฅ\'ω\'ฅ)',
      '咕噜咕噜... 被主人摸得好舒服呀！💕',
      '波可的小脑袋随时供主人随意揉揉~ ✨',
      '嘿嘿！元气+100，主人今天也是最棒的！🐾',
    ];
    _showDialogueBubble(petLines[math.Random().nextInt(petLines.length)], speak: true);
  }

  /// 双击触发开心旋转绝活
  void _onPetDoubleTap() {
    _cancelBackgroundGestureTimers();
    _idleSeconds = 0;
    _stopRoaming();
    _vibrate('heavy');
    _playAction('HAPPY_SPIN', playerTriggered: true);
    _spawnParticles(Offset(_petX, _petY - 40), emoji: '⭐', count: 1);
    _showDialogueBubble('看波可开心大回旋！主人笑一个嘛~ 🌀✨', speak: true);
  }

  /// 升级庆祝 —— 把「养了很久终于升级」这个时刻做成看得见的仪式。
  ///
  /// 触发源是模型的 [PetModel.onLevelUp] 回调，不是轮询等级 ——
  /// 读档后 level 可能从 1 直接跳到 7，那不是"升级"，不该放烟花。
  void _celebrateLevelUp(int newLevel) {
    if (!mounted) return;
    _playAction('HAPPY_SPIN');
    _vibrate('heavy');
    _spawnParticles(Offset(_petX, _petY - 32), emoji: '⭐', count: 6);
    _spawnTextParticle(
        Offset(_petX - 36, _petY - 58), '升级啦 Lv.$newLevel', PokoPalette.amber_500);
    _spawnTextParticle(Offset(_petX + 20, _petY - 46), '+20 🪙', PokoPalette.amber_400);
    SoundService.playCanChime();
    _showDialogueBubble(
      '🎉 升级啦！波可升到了 Lv.$newLevel，和主人的感情又更深了一层~ ✨',
      duration: const Duration(seconds: 5),
    );
  }

  /// 成长阶段跃迁仪式：体型进化是养成里最重的一个时刻，
  /// 此前移动端完全没有阶段概念（桌面端有「幼崽 → 究极」）。
  void _celebrateGrowthStage(int newStage) {
    if (!mounted) return;
    final info = PetModel.growthStages[newStage];
    final name = info['name'] as String;
    final icon = info['icon'] as String;
    _playAction('HAPPY_SPIN');
    _vibrate('heavy');
    _spawnParticles(Offset(_petX, _petY - 32), emoji: icon, count: 8);
    _spawnTextParticle(
        Offset(_petX - 40, _petY - 62), '蜕变 · $name', PokoPalette.violet_500);
    SoundService.playCanChime();
    _showDialogueBubble(
      '✨ 奇迹蜕变！波可长成了「$name」，体型又大了一圈~ $icon',
      duration: const Duration(seconds: 6),
      speak: true,
    );
  }

  /// 打开小游戏面板（猜拳 / 骰子）
  void _openMinigameSheet() {
    _idleSeconds = 0;
    _vibrate('light');
    SoundService.playPop();
    _showBottomSheetModal(MinigameDialog(
      model: widget.petModel,
      isNight: _isNightMode,
      onLaunchFishGame: _startFishCatchGame,
      onLaunchWand: _startFeatherWand,
    ));
  }

  /// 推进沉浸玩法进度（小心愿 & 每日任务），达成即给奖励反馈。
  void _recordImmersion(String actionKey, {int amount = 1}) {
    final outcome = _immersion.recordAction(actionKey, amount: amount);
    final doneWish = outcome.completedWish;
    if (doneWish != null) {
      widget.petModel.coins += doneWish.rewardCoins;
      widget.petModel.addExp(doneWish.rewardExp.toDouble());
      widget.petModel.addIntimacy(doneWish.rewardIntimacy);
      _spawnParticles(Offset(_petX, _petY - 30), emoji: '💖', count: 5);
      _spawnTextParticle(
        Offset(_petX - 48, _petY - 82),
        '心愿达成 +${doneWish.rewardCoins}🪙',
        PokoPalette.amber_500,
      );
      SoundService.playMeow(tone: MeowTone.sweet);
      HapticService.medium();
    }
    if (outcome.newlyReadyQuests.isNotEmpty) {
      _spawnTextParticle(
        Offset(_petX - 44, _petY - 64),
        '今日心愿可领奖 ✨',
        PokoPalette.emerald_500,
      );
    }
  }

  void _startFeatherWand() {
    if (widget.petModel.isSleeping) {
      _showDialogueBubble('波可睡得正香呢，先叫醒它再挥羽毛逗猫棒吧~ 💤');
      return;
    }
    _stopRoaming();
    _isLaserMode = false;
    _laserPos = null;
    SoundService.playPop();
    HapticService.light();
    setState(() {
      _isWardrobeMode = false;
      _isActionMode = false;
      _showFoodTray = false;
      _canvasPlayMode = _CanvasPlayMode.featherWand;
    });
    _showDialogueBubble('羽毛逗猫棒就绪！快在屏幕上晃动羽毛，看波可扑跃连击~ 🪶', duration: const Duration(seconds: 4));
  }

  void _startBubbleBath() {
    if (widget.petModel.isSleeping) {
      _showDialogueBubble('波可还在甜甜睡梦中，等它醒来再一起搓泡泡澡吧~ 💤');
      return;
    }
    _stopRoaming();
    _isLaserMode = false;
    _laserPos = null;
    SoundService.playWaterDrop();
    HapticService.light();
    setState(() {
      _isWardrobeMode = false;
      _isActionMode = false;
      _showFoodTray = false;
      _canvasPlayMode = _CanvasPlayMode.bubbleBath;
    });
    _showDialogueBubble('三步泡泡澡开始！先在波可身上揉出绵密泡泡吧~ 🫧', duration: const Duration(seconds: 4));
  }

  void _startFishCatchGame() {
    if (widget.petModel.isSleeping) {
      _showDialogueBubble('波可睡着啦，叫醒它再来挑战接小鱼干吧~ 💤');
      return;
    }
    _stopRoaming();
    _isLaserMode = false;
    _laserPos = null;
    SoundService.playPop();
    HapticService.light();
    setState(() {
      _isWardrobeMode = false;
      _isActionMode = false;
      _showFoodTray = false;
      _canvasPlayMode = _CanvasPlayMode.fishCatch;
    });
    _showDialogueBubble('20 秒接小鱼干挑战开始！左右滑动接住美味，躲开红辣椒~ 🐟', duration: const Duration(seconds: 4));
  }

  void _openDailyQuestSheet() {
    _idleSeconds = 0;
    SoundService.playClick();
    HapticService.light();
    showPokoSheet<void>(
      context: context,
      builder: (_) => DailyQuestSheet(
        immersion: _immersion,
        isNight: _isNightMode,
        onGrantReward: (coins, exp, intimacy) {
          if (coins > 0) widget.petModel.coins += coins;
          if (exp > 0) widget.petModel.addExp(exp.toDouble());
          if (intimacy > 0) widget.petModel.addIntimacy(intimacy);
          _spawnParticles(Offset(_petX, _petY - 30), emoji: '🎁', count: 6);
          _spawnTextParticle(
            Offset(_petX - 42, _petY - 72),
            '+$coins🪙 +${exp}EXP',
            PokoPalette.amber_500,
          );
          _showDialogueBubble('收到心愿奖励啦！谢谢主人陪我玩~ ✨', duration: const Duration(seconds: 3));
        },
        onJumpToAction: _jumpToImmersionAction,
      ),
    );
  }

  void _openExpeditionSheet() {
    _idleSeconds = 0;
    SoundService.playClick();
    HapticService.light();
    showPokoSheet<void>(
      context: context,
      builder: (_) => ExpeditionSheet(
        immersion: _immersion,
        isNight: _isNightMode,
        onExpeditionStarted: (route) {
          Navigator.of(context).pop();
          _spawnParticles(Offset(_petX, _petY - 26), emoji: route.emoji, count: 5);
          _showDialogueBubble(
            '波可背上小行囊出发去「${route.name}」啦！记得回来拆明信片哦~ 🎒',
            duration: const Duration(seconds: 4),
          );
        },
        onPostcardClaimed: (card) {
          widget.petModel.coins += card.coinsEarned;
          widget.petModel.addIntimacy(card.intimacyEarned);
          widget.petModel.recordMemory(
            id: card.id,
            title: card.title,
            note: card.story,
            emoji: ImmersionModel.souvenirById(card.souvenirId).emoji,
            badge: '探险明信片',
            timestamp: card.timestampMs,
          );
          _spawnParticles(Offset(_petX, _petY - 28), emoji: '📬', count: 6);
          _spawnTextParticle(
            Offset(_petX - 44, _petY - 72),
            '+${card.coinsEarned}🪙 +${card.intimacyEarned}💖',
            PokoPalette.pink_500,
          );
          _showDialogueBubble(
            card.isNewSouvenir
                ? '哇！带回了全新限定纪念品和明信片~ 快翻看手账吧！'
                : '我回来啦！给你讲讲旅途里的小趣事~ 💌',
            duration: const Duration(seconds: 4),
          );
        },
      ),
    );
  }

  void _jumpToImmersionAction(String actionKey) {
    switch (actionKey) {
      case 'wand':
      case 'play':
        _startFeatherWand();
        break;
      case 'bath':
        _startBubbleBath();
        break;
      case 'fish_game':
        _startFishCatchGame();
        break;
      case 'feed':
        setState(() => _showFoodTray = true);
        break;
      case 'scratch':
      case 'room':
        _onScratcherTap();
        break;
      case 'pet':
        _onPetTap(Offset(_petX, _petY));
        break;
      case 'encounter':
        _showDialogueBubble('留意房间里的蝴蝶、神秘纸箱、献宝礼物和窗台小访客，点一点就有惊喜~ 🦋');
        break;
      default:
        break;
    }
  }

  void _onRoomEncounterAppear(RoomEncounterType type, Offset pos) {
    if (!mounted || widget.petModel.isSleeping || _isDragging) return;
    _facingLeft = pos.dx < _petX;
    _lookTargetPos = pos - Offset(_petX, _petY);
    _motionTick.value++;
    _scheduleOneShot(const Duration(seconds: 4), () {
      if (mounted && _canvasPlayMode == null && !_isLaserMode) {
        _lookTargetPos = null;
        _motionTick.value++;
      }
    });
  }

  void _onRoomEncounterTap(RoomEncounterType type, Offset pos) {
    _idleSeconds = 0;
    SoundService.playPop();
    HapticService.medium();
    _facingLeft = pos.dx < _petX;
    switch (type) {
      case RoomEncounterType.cardboardBox:
        _playAction('CARDBOARD_BOX');
        break;
      case RoomEncounterType.butterfly:
        _playAction('PLAY_YARN');
        break;
      case RoomEncounterType.catGift:
        _playAction('HAPPY_SPIN');
        break;
      case RoomEncounterType.windowVisitor:
        _playAction('HIGH_FIVE');
        break;
    }
    final coins = switch (type) {
      RoomEncounterType.butterfly => 8,
      RoomEncounterType.cardboardBox => 10,
      RoomEncounterType.catGift => 15,
      RoomEncounterType.windowVisitor => 12,
    };
    final exp = switch (type) {
      RoomEncounterType.butterfly => 10.0,
      RoomEncounterType.cardboardBox => 12.0,
      RoomEncounterType.catGift => 15.0,
      RoomEncounterType.windowVisitor => 12.0,
    };
    widget.petModel.coins += coins;
    widget.petModel.addExp(exp);
    widget.petModel.addIntimacy(3);
    _recordImmersion('encounter');
    final msg = switch (type) {
      RoomEncounterType.butterfly => '噗嗒！波可扑到了一只小蝴蝶，开心地原地转圈圈~ 🦋',
      RoomEncounterType.cardboardBox => '钻进神秘快递纸箱探头探脑！没有什么比纸箱更好玩啦~ 📦',
      RoomEncounterType.catGift => '波可叼着丝带小礼物哒哒哒送给你！“主人今天也要开心呀” 🎁',
      RoomEncounterType.windowVisitor =>
        _isNightMode ? '窗台落了一只发光月光蛾，波可好奇地歪着头盯着它~ 🌙' : '胖麻雀停在窗台叽叽喳喳，波可隔着玻璃轻轻挥爪~ 🐦',
    };
    _spawnParticles(pos, emoji: '✨', count: 5);
    _spawnTextParticle(pos + const Offset(-32, -24), '奇遇 +$coins🪙', PokoPalette.amber_500);
    _showDialogueBubble(msg, duration: const Duration(seconds: 4));
  }

  /// 抛掷惯性滑行：按松手速度继续移动并衰减，落地后回到待机。
  ///
  /// 位置更新走 [_motionTick] 局部刷新，不触发整树重建。
  /// 收口抛掷滑行：任何新动作 / 行走 / 入睡都要先停掉它，
  /// 否则滑行会继续改 _petX/_petY，把刚播的动作拖走（dispose 也要取消，避免泄漏）。
  void _cancelThrowGlide() {
    _throwGlideTimer?.cancel();
    _throwGlideTimer = null;
    if (mounted && !_isDragging && _state == 'DANGLING') {
      setState(() => _state = 'IDLE');
    }
  }

  void _startThrowGlide(double vx, double vy, Size screenSize) {
    _throwGlideTimer?.cancel();
    var curVx = vx * 16.0;
    var curVy = vy * 16.0;
    var ticks = 0;
    _throwGlideTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!mounted || _isDragging) {
        timer.cancel();
        return;
      }
      ticks++;
      // 上下边界与拖拽保持一致（minSafeY = 130），否则滑行会把猫塞到顶岛下面。
      final maxGlideY =
          math.max(190.0, screenSize.height - _lastVerticalInset - 140.0);
      _petX = (_petX + curVx).clamp(35.0, screenSize.width - 35.0);
      _petY = (_petY + curVy).clamp(130.0, maxGlideY);
      if (curVx.abs() > 0.5) _facingLeft = curVx < 0;
      _motionTick.value++;
      curVx *= 0.90;
      curVy *= 0.90;
      if (ticks > 55 || (curVx.abs() < 0.4 && curVy.abs() < 0.4)) {
        timer.cancel();
        if (!mounted) return;
        setState(() {
          if (_state == 'DANGLING') _state = 'IDLE';
        });
        _squishController.forward(from: 0.0);
        _vibrate('light');
        _spawnParticles(Offset(_petX, _petY + 28), emoji: '💨', count: 2);
      }
    });
  }

  void _playAction(String actionId, {bool playerTriggered = false}) {
    _cancelThrowGlide();
    _idleSeconds = 0;
    _stopRoaming();
    if (actionId == 'PLAY_YARN') {
      _isChasingYarn = false;
      _isYarnFlying = false;
      _yarnVx = 0.0;
      _yarnVy = 0.0;
      _yarnBatCount = 0;
      _yarnX = _petX + (_facingLeft ? -22.0 : 22.0);
      _yarnY = _petY + 44.0;
    } else {
      _isChasingYarn = false;
    }
    if (actionId == 'DOZE_OFF' || actionId == 'KNEADING_BISCUITS') {
      SoundService.startPurr();
    }
    _vibrate('medium');
    setState(() {
      _state = actionId;
    });

    final actionLines = {
      'CARDBOARD_BOX': '钻进快递纸箱啦！好有安全感，探头偷看~ 📦✨',
      'CATCH_MOUSE': '看我的喵影神捕！敏捷一扑抓住机械小老鼠啦！🐭💨',
      'PLAY_YARN': '粉红毛线球滚呀滚~ 抱紧滚来滚去！🧶🐾',
      'PEEK_EDGE': '悄悄趴在屏幕边上偷看主人写代码~ 👀💕',
      'WASH_FACE': '爪爪沾沾温水，认真洗脸理毛变帅帅~ 🫧✨',
      'STRETCH_YAWN': '哈欠连天~ 伸个大大的懒腰，浑身舒畅！🥱',
      'KNEADING_BISCUITS': '呼噜噜~ 波可正在软软窝垫上幸福踩奶做小面包呢！(ฅ˘ω˘ฅ)🥐💕',
      'TILT_HEAD': '歪头好奇打量~ 主人在看什么有趣的内容呢？❓',
      'LOOK_AROUND': '左瞅瞅右看看，波可认真保卫主人手机！🔍🐾',
      'SIT_WAG_TAIL': '乖乖端坐，蓬松大尾巴兴奋晃来晃去~ 🐈💕',
      'HEAD_BOB_MUSIC': '戴上潮流大耳机！动次打次跟着节拍摇头晃脑~ 🎵🎧',
      'CHASE_BUTTERFLY': '哇！彩光小蝴蝶飞来啦~ 灵巧一扑！🦋✨',
      'HAPPY_SPIN': '看波可原地大漂移！疯狂追自己的小尾巴转圈圈~ 💫(✧ω✧)🐾',
      'CAT_STRETCH': '哈欠~~~ 伸个大大的猫式懒腰，小屁股翘高高，浑身舒展开啦！🥱✨',
      'HIGH_FIVE': '啪嗒！小爪爪和主人击掌啦~ 专属默契+100！(ฅ^ω^ฅ)🐾💕',
      'ROLL_ON_BACK': '呀啊~ 被挠到痒痒肉啦！翻个身把软乎乎的小肚皮露给主人摸~ (ฅ>ω<*ฅ)💕',
      'DOZE_OFF': '小脑瓜一点一点... 困意来袭，打个小瞌睡~ 💤',
      'DIZZY': '小星星在头上转呀转~ 晕乎乎晃悠悠~ ⭐🌀',
    };

    final actionEmojis = {
      'CARDBOARD_BOX': '📦',
      'CATCH_MOUSE': '🐭',
      'PLAY_YARN': '🧶',
      'PEEK_EDGE': '👀',
      'WASH_FACE': '🫧',
      'STRETCH_YAWN': '🥱',
      'KNEADING_BISCUITS': '🥐',
      'TILT_HEAD': '❓',
      'LOOK_AROUND': '🔍',
      'SIT_WAG_TAIL': '🐾',
      'HEAD_BOB_MUSIC': '🎵',
      'CHASE_BUTTERFLY': '🦋',
      'HAPPY_SPIN': '💫',
      'CAT_STRETCH': '🧘',
      'HIGH_FIVE': '✋',
      'ROLL_ON_BACK': '🐰',
      'DOZE_OFF': '💤',
      'DIZZY': '⭐',
    };

    final msg = actionLines[actionId] ?? '波可展现了独家才艺！✨';
    _showDialogueBubble(msg, duration: const Duration(seconds: 5));
    _spawnParticles(Offset(_petX, _petY - 40), emoji: actionEmojis[actionId], count: 1);

    _actionTimer?.cancel();
    _actionTimer = Timer(const Duration(milliseconds: 5200), () {
      if (mounted && _state == actionId) {
        if (actionId == 'DOZE_OFF') {
          SoundService.stopPurr();
        }
        setState(() {
          _state = 'IDLE';
        });
      }
    });

    // 才艺接数值：只有玩家亲手点播才给奖励（自主待机动作不给），每日封顶。
    // ⚠️ 必须放在动作计时器**之后**：奖励里的 addExp 可能触发升级 / 蜕变仪式，
    // 那些回调会重入 _playAction 并覆盖 _actionTimer —— 放在前面会把仪式的收尾计时器取消掉。
    if (playerTriggered) {
      final reward = widget.petModel.rewardTalentPlay();
      final capped = (reward['capped'] ?? 0) != 0;
      final expGain = (reward['exp'] ?? 0).toInt();
      _spawnTextParticle(
        Offset(_petX - 30, _petY - 62),
        capped ? '今日才艺奖励已满' : '+$expGain 经验',
        capped ? PokoPalette.slate_500 : PokoPalette.amber_500,
      );
    }
  }

  /// 自主生活与房间 2.5D 深度漫步系统 (Autonomous Living & 2.5D Roaming)
  /// 猫咪待机 3~4 秒即刻自主决策：45% 概率在房间内全向漫步视察家具，55% 概率做原地萌趣小动作
  void _triggerAutonomousLiving(Size screenSize) {
    if (!mounted || _isDragging || _isLaserMode || _isWardrobeMode || _isActionMode || widget.petModel.isSleeping) return;
    if (_isRoaming) return;

    final roomLayout = _roomLayout(screenSize);
    final nestX = screenSize.width / 2;
    final floorTop = roomLayout.floorTop;
    final nestY = roomLayout.nestY;
    final rnd = math.Random();
    final m = widget.petModel;
    final pers = m.personality;

    // 45% 概率在 2.5D 房间内自由漫步穿梭视察家具
    if (rnd.nextDouble() < 0.45) {
      final targets = <Map<String, dynamic>>[
        // 目标 A: 左上方木地板角落 · 猫草盆栽 (深层空间)
        {
          'x': 82.0,
          'y': floorTop + 42.0,
          'name': 'CAT_GRASS',
          'msg': '迈着轻快小碎步，去左上方视察猫草盆栽~ 🌿',
        },
        // 目标 B: 右上方木地板角落 · 原木剑麻猫抓柱 (深层空间)
        {
          'x': (screenSize.width - 82.0).clamp(nestX + 40.0, screenSize.width - 45.0),
          'y': floorTop + 42.0,
          'name': 'SCRATCHING_POST',
          'msg': '溜达去右上方的剑麻猫抓柱，准备磨磨爪爪~ 🪵',
        },
        // 目标 C: 左下前侧地板 · 精致小猫碗 (前景开阔区)
        {
          'x': roomLayout.hasRoom ? roomLayout.foodSpot.dx : 85.0,
          'y': roomLayout.hasRoom
              ? roomLayout.diningStandY
              : (nestY + 95.0).clamp(floorTop + 60.0, screenSize.height - 120.0),
          'name': 'FOOD_BOWL',
          'msg': '小步溜达到小食碗边，闻闻酥脆小鱼干！🥣',
        },
        // 目标 D: 右下前侧地板 · 温馨小夜灯 (前景开阔区)
        {
          'x': (screenSize.width - 85.0).clamp(nestX + 40.0, screenSize.width - 45.0),
          'y': (nestY + 95.0).clamp(floorTop + 60.0, screenSize.height - 120.0),
          'name': 'NIGHT_LAMP',
          'msg': '溜达去右前方小夜灯下蹭蹭暖光~ 💡',
        },
        // 目标 E: 开阔活动中庭 · 实体粉红毛线球
        {
          'x': _yarnX.clamp(55.0, screenSize.width - 55.0),
          'y': (_yarnY - 22.0).clamp(floorTop + 45.0, screenSize.height - 125.0),
          'name': 'YARN_BALL',
          'msg': '悄悄溜向粉红毛线球，准备扑一下！🧶',
        },
        // 目标 F: 回大猫窝中心暖绒垫 (中央核心)
        {
          'x': nestX,
          'y': nestY,
          'name': 'COZY_NEST',
          'msg': '小碎步踱步回暖暖的大猫窝啦~ ☁️🐾',
        },
        // 目标 G: 阳光光斑 · 暖阳晒肚皮 (晴空出现)
        if (_windowWeather == 0)
          {
            'x': (nestX + 42.0).clamp(50.0, screenSize.width - 50.0),
            'y': (nestY - 18.0).clamp(floorTop + 30.0, screenSize.height - 120.0),
            'name': 'SUNBEAM_PATCH',
            'msg': '小碎步溜去阳光光斑里晒太阳打盹~ ☀️',
          },
      ];

      // 按需求 / 时段 / 性格加权，而不是纯随机 shuffle：
      // 饿了更想去食盆、困了想回窝、运动型更爱追球磨爪、佛系更爱晒太阳。
      // （桌面端 pet/window.py 早已按状态加权，移动端此前是均匀抽。）
      double weightFor(String name) {
        switch (name) {
          case 'FOOD_BOWL':
            return m.hunger < 35 ? 6.0 : (m.hunger < 60 ? 2.2 : 1.0);
          case 'COZY_NEST':
            return m.energy < 35 ? 5.0 : 1.0;
          case 'YARN_BALL':
            return m.mood < 45 ? 3.0 : (pers == 'ATHLETE' ? 2.5 : 1.0);
          case 'SCRATCHING_POST':
            return pers == 'ATHLETE' ? 2.5 : 1.0;
          case 'SUNBEAM_PATCH':
            return pers == 'LAZY' ? 2.5 : 1.2;
          case 'CAT_GRASS':
            return m.cleanliness < 45 ? 2.5 : 1.0;
          case 'NIGHT_LAMP':
            return _isNightMode ? 2.0 : 1.0;
          default:
            return 1.0;
        }
      }

      // 只在「离当前有点距离」的目标里加权挑（避免原地踏步）
      targets.shuffle();
      final farTargets = targets.where((t) {
        final tx = t['x'] as double;
        final ty = t['y'] as double;
        return math.sqrt((tx - _petX) * (tx - _petX) + (ty - _petY) * (ty - _petY)) > 35.0;
      }).toList();
      final pool = farTargets.isEmpty ? targets : farTargets;
      var totalWeight = 0.0;
      for (final t in pool) {
        totalWeight += weightFor(t['name'] as String);
      }
      var roll = rnd.nextDouble() * totalWeight;
      Map<String, dynamic> selectedTarget = pool.first;
      for (final t in pool) {
        roll -= weightFor(t['name'] as String);
        if (roll <= 0) {
          selectedTarget = t;
          break;
        }
      }

      final targetX = selectedTarget['x'] as double;
      final targetY = selectedTarget['y'] as double;
      final targetName = selectedTarget['name'] as String;
      final msg = selectedTarget['msg'] as String;

      _startWalkingTo(targetX, targetY, targetName, msg);
    } else {
      // 55% 概率原地自主萌态微动作
      final idleActions = [
        'WASH_FACE',
        'TILT_HEAD',
        'LOOK_AROUND',
        'SIT_WAG_TAIL',
        'STRETCH_YAWN',
        'DOZE_OFF',
      ];
      // 原地小动作同样按状态加权：脏了更想洗脸，困了 / 夜里更想打盹
      final idleWeights = <String, double>{
        'WASH_FACE': m.cleanliness < 45 ? 4.0 : 1.0,
        'TILT_HEAD': pers == 'HACKER' ? 2.0 : 1.0,
        'LOOK_AROUND': pers == 'HACKER' ? 2.0 : 1.0,
        'SIT_WAG_TAIL': 1.0,
        'STRETCH_YAWN': m.energy < 50 ? 2.5 : 1.0,
        'DOZE_OFF': (m.energy < 40 || _isNightMode) ? 4.0 : 1.0,
      };
      var idleTotal = 0.0;
      for (final a in idleActions) {
        idleTotal += idleWeights[a] ?? 1.0;
      }
      var idleRoll = rnd.nextDouble() * idleTotal;
      String act = idleActions.first;
      for (final a in idleActions) {
        idleRoll -= idleWeights[a] ?? 1.0;
        if (idleRoll <= 0) {
          act = a;
          break;
        }
      }
      setState(() {
        _state = act;
      });

      final actionLines = {
        'WASH_FACE': '爪爪沾沾温水，认真洗脸理毛变帅帅~ 🫧✨',
        'TILT_HEAD': '歪头好奇打量~ 主人在看什么有趣的内容呢？❓',
        'LOOK_AROUND': '左瞅瞅右看看，波可认真保卫主人手机！🔍🐾',
        'SIT_WAG_TAIL': '乖乖端坐，蓬松大尾巴兴奋晃来晃去~ 🐈💕',
        'STRETCH_YAWN': '哈欠连天~ 伸个大大的懒腰，浑身舒畅！🥱',
        'DOZE_OFF': '小脑瓜一点一点... 困意来袭，打个小瞌睡~ 💤',
      };
      if (actionLines.containsKey(act)) {
        _showDialogueBubble(actionLines[act]!, duration: const Duration(seconds: 4));
      }

      if (act == 'DOZE_OFF') {
        SoundService.startPurr();
      }

      _idleActionTimer?.cancel();
      _idleActionTimer = Timer(const Duration(milliseconds: 3800), () {
        if (mounted && _state == act) {
          if (act == 'DOZE_OFF') {
            SoundService.stopPurr();
          }
          setState(() {
            _state = 'IDLE';
          });
        }
      });
    }
  }

  /// 启动 2.5D 小碎步全向漫步巡视（路线 1 实景固定机位下直接在暖绒地毯原地切换对应互动，告别横移漂浮感）
  void _startWalkingTo(double targetX, double targetY, String targetName, String msg) {
    if (!mounted) return;
    _cancelThrowGlide();
    // 此前睡着 / 被拎着时点家具是**静默失败**，玩家点了没有任何反应
    if (_isDragging) {
      _showDialogueBubble('波可正被拎在手里呢，先把它放下来吧~ 🐾');
      return;
    }
    if (widget.petModel.isSleeping) {
      _showDialogueBubble('波可正在被窝里熟睡呢，轻轻摸摸头唤醒它吧~ 💤');
      return;
    }
    if (widget.petModel.preferRealisticSkins) {
      _showDialogueBubble(msg, duration: const Duration(seconds: 3));
      _onArrivedAtDestination(targetName);
      return;
    }
    setState(() {
      _isRoaming = true;
      _isCoveredWithBlanket = false;
      _targetWalkX = targetX;
      _targetWalkY = targetY;
      _roamTargetName = targetName;
      _facingLeft = (targetX < _petX);
      _state = 'WALK';
    });
    _squishController.forward(from: 0.0); // 起步轻微蹬地果冻弹性
    _ensureParticleTimer();
    _showDialogueBubble(msg, duration: const Duration(seconds: 3));

    // 防卡死保护：最多 8 秒结束漫步
    _roamTimer?.cancel();
    _roamTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _isRoaming) {
        setState(() {
          _isRoaming = false;
          _targetWalkX = null;
          _targetWalkY = null;
          _roamTargetName = null;
          _state = 'IDLE';
        });
      }
    });
  }

  /// 漫步到达巡视目的地后的智能有机交互触发
  void _onArrivedAtDestination(String? targetName) {
    _roamTimer?.cancel();
    _squishController.forward(from: 0.0); // 抵达落点轻柔缓冲回弹
    final roomLayout = _roomLayout(_lastScreenSize);
    final nestX = _lastScreenSize.width / 2;
    final floorTop = roomLayout.floorTop;
    final nestY = roomLayout.nestY;

    switch (targetName) {
      case 'finger_beckon':
        _playAction('SIT_WAG_TAIL');
        _vibrate('light');
        widget.petModel.addIntimacy(1);
        _spawnParticles(Offset(_petX, _petY - 38), emoji: '💕', count: 3);
        _showDialogueBubble('蹭蹭主人的指尖~ 随叫随到就是我！💕🐾');
        break;
      case 'CAT_GRASS':
        _startNibblingGrass(floorTop);
        break;
      case 'SCRATCHING_POST':
        // 只触发磨爪：此前紧接着又播 WASH_FACE，会把磨爪状态与台词整个覆盖掉
        _onScratcherTap(false);
        break;
      case 'FOOD_BOWL':
        _popFishFromBowl(nestX, nestY);
        _playAction('LOOK_AROUND');
        _showDialogueBubble('来到小猫碗边啦~ 闻闻还有没有酥脆小鱼干！🥣😋');
        break;
      case 'WATER_BOWL':
        _startDrinkingWater(nestY);
        break;
      case 'NIGHT_LAMP':
        _onNightLampTap();
        _playAction('LOOK_AROUND');
        _showDialogueBubble('来到小夜灯边~ 暖融融的光晕好舒服呀！💡✨');
        break;
      case 'YARN_BALL':
        _playAction('PLAY_YARN');
        SoundService.playPop();
        _showDialogueBubble('追到粉红毛线球啦！两只爪爪抱住滚来滚去~ 🧶🐾');
        break;
      case 'SUNBEAM_PATCH':
        _playAction('DOZE_OFF');
        widget.petModel.addIntimacy(2);
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '☀️', count: 4);
        _spawnTextParticle(Offset(_petX - 35, _petY - 55), '暖洋洋晒肚皮 ☀️', PokoPalette.amber_500);
        _showDialogueBubble('阳光晒得背上暖烘烘的~ 伸直小爪子晒肚皮打个盹！☀️🐾');
        break;
      case 'COZY_NEST':
      default:
        _playAction('SIT_WAG_TAIL');
        _showDialogueBubble('回到蓬松温暖的专属大猫窝啦！舒服趴好摇尾巴~ ☁️🐾');
        break;
    }
  }

  /// 优雅的半屏 BottomSheet 唤起，顶部半屏留空小猫互动演出
  void _showBottomSheetModal(Widget sheet) {
    showPokoSheet<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => sheet,
    );
  }

  /// 打开 MiniMax AI 语音陪伴小电台 (默认呼起麦克风即刻倾诉)
  void _openAiVoiceChatDialog({bool autoListen = true}) {
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    SoundService.playPop();
    _vibrate('light');
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '🎙️', count: 4);

    AiVoiceChatDialog.show(
      context,
      isNight: _isNightMode,
      autoStartListening: autoListen,
      petContext: widget.petModel.buildAiContextSummary(isNight: _isNightMode),
      onActionTriggered: (action, dialogue) {
        _handleAiVoiceAction(action, dialogue);
      },
    );
  }

  /// 执行 MiniMax AI 返回的拟真动作意图
  void _handleAiVoiceAction(String action, String dialogue) {
    _showDialogueBubble(dialogue, duration: const Duration(seconds: 5));
    switch (action.toUpperCase()) {
      case 'FEED':
        // 同理：喂不进去就别演「吃掉了」（睡觉 / 吃饱时 feed() 返回 false）
        if (widget.petModel.feed('dried_fish')) {
          _stats.recordFeed();
          _checkAchievementUnlocks();
          _playAction('EAT_FISH');
          _spawnParticles(Offset(_petX, _petY - 20), emoji: '🐟', count: 5);
        } else {
          _spawnTextParticle(Offset(_petX - 35, _petY - 55), '吃不下啦 🐾', PokoPalette.slate_400);
        }
        break;
      case 'SLEEP':
        if (!widget.petModel.isSleeping) {
          _isRoaming = false;
          _targetWalkX = null;
          widget.petModel.toggleSleep();
          SoundService.startPurr();
          _spawnParticles(Offset(_petX, _petY - 20), emoji: '💤', count: 5);
        }
        break;
      case 'SPIN':
        _playAction('HAPPY_SPIN');
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '🌀', count: 6);
        break;
      case 'YARN':
        _teasePlay();
        break;
      case 'PET':
        _playAction('WASH_FACE');
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '💖', count: 5);
        break;
      case 'BATH':
        widget.petModel.wash();
        _playAction('WASH_FACE');
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '🫧', count: 6);
        break;
      default:
        break;
    }
  }

  /// 打开波可的奇妙背包上拉抽屉
  void _openBackpackDrawer(bool isNight) {
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    SoundService.playClick();
    _vibrate('light');
    _showBottomSheetModal(
      PokoBackpackDrawer(
        model: widget.petModel,
        isNight: isNight,
        memoCount: widget.memoModel.content.trim().isNotEmpty ? 1 : 0,
        onFeedTap: () {
          _showBottomSheetModal(
            FeedingDialog(
              model: widget.petModel,
              isNight: isNight,
              onFeedSelected: (foodId) {
                final food = PetModel.foodMenu.firstWhere(
                  (f) => f['id'] == foodId,
                  orElse: () => PetModel.foodMenu.first,
                );
                final foodIcon = food['icon'] as String;
                final foodName = food['name'] as String;
                final hungerGain = (food['hunger'] as double).toInt();
                final expGain = (food['exp'] as double).toInt();

                if (widget.petModel.isSleeping) {
                  // 睡着的波可吃不下。
                  // ⚠️ 这里必须单独拦一道：feed() 在睡眠时是「返回 false 但什么都不做」的，
                  // 而下面那段会无条件播进食动画、飘「+饱腹/+经验」字 —— 数值纹丝不动，
                  // 用户却看着它吃得香喷喷，属于最伤信任感的假反馈。
                  _vibrate('light');
                  _spawnTextParticle(Offset(_petX - 35, _petY - 55), 'zzz 睡得正香... 🐾', PokoPalette.slate_400);
                  _showDialogueBubble('呼噜噜... 波可睡得正香呢，等它醒来再喂好不好~ 💤', duration: const Duration(seconds: 4));
                  return;
                }

                if (widget.petModel.isFull) {
                  _vibrate('light');
                  _squishController.forward(from: 0.0);
                  _spawnParticles(Offset(_petX, _petY - 25), emoji: '😋', count: 3);
                  _spawnTextParticle(Offset(_petX - 35, _petY - 55), '肚皮圆滚滚~ (吃饱啦) 🐾', PokoPalette.amber_500);
                  final fullQuotes = [
                    '嗝~ 肚皮已经圆滚滚啦，实在吃不下啦！留着下一顿再吃好不好呀~',
                    '波可的小肚子已经装得满满当当啦，再喂要变成猫猫球啦！',
                    '好饱好满足呀！谢谢主人，等肚子消化一下再喂我吧~',
                  ];
                  _showDialogueBubble(fullQuotes[math.Random().nextInt(fullQuotes.length)], duration: const Duration(seconds: 4), speak: true);
                  return;
                }

                // feed() 会返回 false（睡着 / 拒食），只有真的吃下去了才播「吃掉了」的反馈
                final fed = widget.petModel.feed(foodId, allowWhenFull: false);
                if (fed) {
                  _stats.recordFeed();
                  _recordImmersion('feed');
                  _checkAchievementUnlocks();
                }
                if (!fed) {
                  _showDialogueBubble('咦... 波可好像没吃下呢，再试一次好不好~ 🐾', duration: const Duration(seconds: 3));
                  return;
                }
                _vibrate('medium');

                // 触发进食咀嚼动画
                _playAction('EATING');

                // 飞出食物与属性增加飘字
                _spawnParticles(Offset(_petX, _petY - 25), emoji: foodIcon, count: 5);
                _spawnTextParticle(Offset(_petX - 35, _petY - 55), '+$hungerGain 饱腹 ❤️', PokoPalette.amber_500);
                _spawnTextParticle(Offset(_petX + 25, _petY - 75), '+$expGain 经验 ✨', PokoPalette.indigo_500);

                _showDialogueBubble('哇！$foodName 太美味啦~ 肚子饱饱的，好幸福！(๑´ڡ`๑)', duration: const Duration(seconds: 4));
              },
            ),
          );
        },
        onLaserTap: _startLaserChase,
        onTeaseTap: _teasePlay,
        onMemoTap: () {
          _showBottomSheetModal(
            MemoScreen(memoModel: widget.memoModel),
          );
        },
        onBathTap: _startBubbleBath,
        onSleepTap: () {
          _isRoaming = false;
          _targetWalkX = null;
          final isSleep = widget.petModel.toggleSleep();
          if (isSleep) {
            SoundService.startPurr();
            _showDialogueBubble('呼噜呼噜... 进入甜甜的梦乡啦，嘘~ 💤');
          } else {
            SoundService.stopPurr();
            _showDialogueBubble('睡饱醒来啦！元气活力充沛~ ☀️', speak: true);
          }
        },
        onToggleFloating: () {
          _handleFloatingTap();
        },
        onScanBackupTap: _handleManualBackupScan,
        onCopySaveCodeTap: _handleCopySaveCode,
        onPasteSaveCodeTap: _handlePasteSaveCode,
        onForceBackupTap: _handleForceBackup,
        onFocusTap: _openFocusSheet,
        onStatsTap: _openStatsSheet,
        onReminderTap: _openReminderSheet,
        onGachaTap: _openGachaBottomSheet,
        onAlbumTap: _openMemoryAlbum,
        onWandTap: _startFeatherWand,
        onFishGameTap: _startFishCatchGame,
        onDailyQuestTap: _openDailyQuestSheet,
        onExpeditionTap: _openExpeditionSheet,
        soundEnabled: SoundService.soundEnabled,
        ambientMode: SoundService.ambientMode,
        footprintsEnabled: widget.petModel.enableFootprints,
        manualSky: _skyManualMode != -1,
        isNightSky: isNight,
        onSoundToggle: _toggleSound,
        onAmbientToggle: _cycleAmbientSound,
        onFootprintsToggle: _toggleFootprints,
        onSkyToggle: _cycleSkyTheme,
        weatherEnabled: _realWeatherEnabled,
        weatherCityLabel: _weatherBusy ? '更新中' : (_weatherCity?.name ?? '未设置'),
        onWeatherToggle: _toggleRealWeather,
        onWeatherCityTap: _openWeatherCitySheet,
      ),
    );
  }

  /// 音效开关（顶部右岛与背包抽屉共用）
  void _toggleSound() {
    setState(() {
      SoundService.soundEnabled = !SoundService.soundEnabled;
    });
    // 同时写回模型落盘 —— 否则重启 App 后音效会自动恢复成「开」，
    // 用户会以为这个开关失灵了。
    widget.petModel.setSoundEnabled(SoundService.soundEnabled);
    if (SoundService.soundEnabled) {
      _showDialogueBubble('波可的声音已开启啦！🐾', speak: true);
    } else {
      _showDialogueBubble('波可静音啦，安静地陪着你~ 🤫', speak: false);
    }
  }

  /// 肉垫爪印开关（顶部右岛与背包抽屉共用）
  void _toggleFootprints() {
    setState(() {
      widget.petModel.toggleFootprints();
      if (!widget.petModel.enableFootprints) {
        _footprints.clear();
      }
    });
    _vibrate('light');
    _showDialogueBubble(
      widget.petModel.enableFootprints
          ? '已开启温润小猫肉垫爪印~ 🐾'
          : '已收起爪印，保持地板纯净洁白✨',
      duration: const Duration(seconds: 3),
    );
  }

  /// 打开时光纪念相册
  void _openMemoryAlbum() {
    showPokoSheet<void>(
      context: context,
      builder: (ctx) => MemoryAlbumDialog(
        model: widget.petModel,
        isNight: _isNightMode,
      ),
    );
  }

  /// 打开专注计时面板（计时本身在 [_focusTimer] 上，关掉面板也继续走）
  void _openFocusSheet() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    _showBottomSheetModal(
      StatefulBuilder(
        builder: (ctx, setSheetState) => FocusTimerSheet(
          timer: _focusTimer,
          isNight: _isNightMode,
          isRainAmbient: SoundService.ambientMode == 'rain',
          onFocusStarted: () {
            if (!widget.petModel.isSleeping) {
              _playAction('DOZE_OFF');
            }
            _showDialogueBubble('波可乖乖趴在旁边陪你专注！加油哦~ ⏳🐾', duration: const Duration(seconds: 4));
          },
          onToggleRainAmbient: () async {
            final next = SoundService.ambientMode == 'rain' ? 'none' : 'rain';
            await SoundService.setAmbientMode(next);
            if (ctx.mounted) setSheetState(() {});
          },
        ),
      ),
    );
  }

  /// 打开陪伴统计与成就面板
  void _openStatsSheet() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    _showBottomSheetModal(
      StatsSheet(stats: _stats, isNight: _isNightMode),
    );
  }

  /// 打开每日照顾提醒设置
  void _openReminderSheet() {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    _showBottomSheetModal(ReminderSheet(isNight: _isNightMode));
  }

  /// 专注完成：发奖励、记统计，让波可庆祝一下。
  ///
  /// 奖励按分钟数给：专注越久拿得越多，但封顶在 12 点亲密度，
  /// 免得 45 分钟一次就把亲密刷爆。
  void _onFocusCompleted(int minutes) {
    if (!mounted) return;
    _stats.recordFocus(minutes);
    final exp = minutes * 2.0;
    final coins = (minutes * 1.2).round().clamp(10, 60);
    final intimacy = (minutes ~/ 5).clamp(3, 12);
    widget.petModel.coins += coins;
    widget.petModel.addExp(exp);
    widget.petModel.addIntimacy(intimacy);
    _recordImmersion('pet');
    _playAction('HAPPY_SPIN');
    _vibrate('heavy');
    SoundService.playCanChime();
    _spawnTextParticle(
      Offset(_petX - 40, _petY - 60),
      '+$coins🪙 +${exp.round()}EXP',
      PokoPalette.amber_500,
    );
    _showDialogueBubble(
      '⏳ 专注 $minutes 分钟完成！波可一直守在你旁边呢，奖励 +$coins 金币 +${exp.round()} 经验 +$intimacy 亲密~ 🎉',
      duration: const Duration(seconds: 5),
    );
    _checkAchievementUnlocks();
  }

  /// 统计有更新后调用：把刚解锁的成就弹成庆祝气泡。
  ///
  /// 一次只播一条最响的 —— 同一秒解锁多项时，其余的在气泡里报个数，
  /// 免得几个气泡叠在一起谁也看不清。
  void _checkAchievementUnlocks() {
    final newly = _stats.takeNewUnlocks();
    if (newly.isEmpty || !mounted) return;
    final a = newly.first;
    final extra = newly.length > 1 ? '（同时还解锁了 ${newly.length - 1} 项成就）' : '';
    SoundService.playCanChime();
    _vibrate('heavy');
    _spawnParticles(Offset(_petX, _petY - 40), emoji: a.emoji, count: 4);
    _spawnTextParticle(
      Offset(_petX - 40, _petY - 62),
      '成就解锁：${a.title}',
      PokoPalette.amber_500,
    );
    _showDialogueBubble(
      '🏅 解锁成就「${a.title}」—— ${a.desc}！$extra',
      duration: const Duration(seconds: 5),
    );
  }

  /// 打开赛博星愿扭蛋盲盒 (零层级弹窗，带清脆弹跳与震动反馈)
  void _openGachaBottomSheet() {
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    SoundService.playPop();
    _vibrate('light');
    showPokoSheet<void>(
      context: context,
      builder: (_) => GachaDialog(
        model: widget.petModel,
        isNight: _isNightMode,
        onUpdated: () => setState(() {}),
      ),
    );
  }

  /// 趣味交互：开启神奇指尖激光笔
  void _startLaserChase() {
    _idleSeconds = 0;
    _stopRoaming();
    _isChasingYarn = false;
    _isYarnFlying = false;
    SoundService.playPop();
    final screenSize = MediaQuery.of(context).size;
    setState(() {
      _isLaserMode = true;
      _isWardrobeMode = false;
      _isActionMode = false;
      _laserPos = Offset(screenSize.width * 0.35, screenSize.height * 0.44);
      _state = 'IDLE';
    });
    _ensureParticleTimer();
    _vibrate('medium');
    _showDialogueBubble('神奇激光笔启动！在屏幕任意位置滑动指尖，看波可疯狂追扑~ 🔴🐾', duration: const Duration(seconds: 4));
  }

  /// 退出激光笔逗猫模式
  void _stopLaserChase() {
    setState(() {
      _isLaserMode = false;
      _laserPos = null;
    });
    _showDialogueBubble('收好激光笔啦！波可抓得超尽兴~ 🐾✨');
  }

  /// 彩蛋奖励冷却：流星 / 晴空 / 切天象此前点一下就 +10 经验且无冷却，可以无限刷。
  /// 这里统一 60 秒一次，超出后仍然有演出但不加分。
  DateTime? _lastEasterEggReward;

  bool _claimEasterEggReward() {
    final now = DateTime.now();
    final last = _lastEasterEggReward;
    if (last != null && now.difference(last).inSeconds < 60) return false;
    _lastEasterEggReward = now;
    return true;
  }

  /// 天象互动：夜空月亮轻触 (流星许愿)
  void _onMoonTap() {
    _vibrate('light');
    _spawnParticles(Offset(_petX - 30, _petY - 60), emoji: '🌠', count: 2);
    _spawnParticles(Offset(_petX + 30, _petY - 80), emoji: '⭐', count: 4);
    final rewarded = _claimEasterEggReward();
    _spawnTextParticle(
      Offset(_petX - 30, _petY - 95),
      rewarded ? '流星许愿 +10 ⭐' : '流星划过 ✨',
      PokoPalette.yellow_300,
    );
    if (rewarded) widget.petModel.addExp(10.0);
    _showDialogueBubble('哇！流星划过静谧星空啦~ 愿主人的愿望全部实现！⭐✨', duration: const Duration(seconds: 4));
  }

  /// 天象互动：白天晴空轻触 (微风甘露)
  void _onSunTap() {
    _vibrate('light');
    _spawnParticles(Offset(_petX - 60, _petY - 60), emoji: '🌈', count: 3);
    final rewarded = _claimEasterEggReward();
    _spawnTextParticle(
      Offset(_petX - 25, _petY - 95),
      rewarded ? '晴空温煦 +10 ☀️' : '晴空微风 ☀️',
      PokoPalette.amber_500,
    );
    if (rewarded) widget.petModel.addExp(10.0);
    _showDialogueBubble('微风拂过晴空，有波可陪伴的每一天都是大晴天~ ☀️🌈', duration: const Duration(seconds: 4));
  }

  /// 天象罗盘光影模式切换 (在真实自然天文与4大四季时角天光之间平滑循环流转)
  void _cycleSkyTheme() {
    _vibrate('medium');
    setState(() {
      if (_skyManualMode == -1) {
        _skyManualMode = 0; // 破晓晨曦
      } else if (_skyManualMode == 0) {
        _skyManualMode = 1; // 澄澈晴空
      } else if (_skyManualMode == 1) {
        _skyManualMode = 2; // 落日晚霞
      } else if (_skyManualMode == 2) {
        _skyManualMode = 3; // 静谧星夜
      } else {
        _skyManualMode = -1; // 回归真实自然天文
      }
    });

    final currentTheme = SolarService.getSkyTheme(manualMode: _skyManualMode);

    // 手动切换昼夜主题后，立刻把新的昼夜状态推给桌面悬浮宠
    _syncNightModeToOverlay();

    // 飘浮光影粒子与天象经验彩蛋
    _spawnParticles(Offset(_petX, _petY - 60), emoji: currentTheme.icon, count: 4);
    _spawnTextParticle(
      Offset(_petX - 35, _petY - 95),
      currentTheme.isManual ? '光影流转' : '天文流转',
      currentTheme.isNight ? const Color(0xFFC4B5FD) : PokoPalette.amber_500,
    );
    if (_claimEasterEggReward()) {
      _spawnTextParticle(
        Offset(_petX - 20, _petY - 115),
        '天象彩蛋 +10',
        PokoPalette.amber_500,
      );
      widget.petModel.addExp(10.0);
    }

    String tip;
    if (currentTheme.isManual) {
      tip = '【${currentTheme.name}】${currentTheme.greeting}';
    } else {
      final st = currentTheme.solarTimes;
      tip = '已回归「自然天文·自动流转」，今日日出 ${st.sunriseStr}、日落 ${st.sunsetStr}，天空渐变随太阳时角每分钟连续平滑流光~ 🌍✨';
    }
    _showDialogueBubble(tip, duration: const Duration(seconds: 4));
  }

  /// 趣味交互：遮眼躲猫猫 (Peek-a-boo 藏头露尾) 开始
  void _startPeekABoo() {
    _cancelBackgroundGestureTimers();
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    _vibrate('heavy');
    setState(() {
      _state = 'PEEK_A_BOO';
    });
    _spawnParticles(Offset(_petX, _petY - 30), emoji: '🙈', count: 3);
    _showDialogueBubble('看不见啦看不见啦~ 猜猜波可在哪里？(>_<)🙈', duration: const Duration(seconds: 4), speak: true);
  }

  /// 趣味交互：遮眼躲猫猫 抬手惊喜发现
  void _finishPeekABoo() {
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    _vibrate('light');
    _squishController.forward(from: 0.0);
    setState(() {
      _state = 'HAPPY_SPIN';
    });
    _spawnParticles(Offset(_petX, _petY - 30), emoji: '🎉', count: 4);
    _spawnParticles(Offset(_petX, _petY - 30), emoji: '💖', count: 4);
    _spawnTextParticle(Offset(_petX - 35, _petY - 65), '躲猫猫大成功！✨', PokoPalette.pink_500);
    _showDialogueBubble('哈哈！发现主人啦！扑个大满怀~ 喵呜！(✧ω✧)💕', duration: const Duration(seconds: 4), speak: true);
    _actionTimer?.cancel();
    // 与 _playAction 的动作时长保持一致（5.2 秒），否则追尾转圈会在半途被硬切回待机
    _actionTimer = Timer(const Duration(milliseconds: 5200), () {
      if (mounted && _state == 'HAPPY_SPIN') {
        setState(() => _state = 'IDLE');
      }
    });
  }

  /// 家具交互：猫草轻摇 (轻晃散发清香，诱发猫咪好奇小步跑来啃草)
  void _onPlantTap([bool walkIfFar = true]) {
    _idleSeconds = 0;
    SoundService.playGrassRustle();
    _vibrate('light');

    // 弹性轻摆多段物理回弹
    _plantAnimTimer?.cancel();
    setState(() => _plantTilt = 0.16);
    _plantAnimTimer = Timer(PokoDuration.base, () {
      if (mounted) {
        setState(() => _plantTilt = -0.10);
        _plantAnimTimer = Timer(PokoDuration.fast, () {
          if (mounted) {
            setState(() => _plantTilt = 0.05);
            _plantAnimTimer = Timer(PokoDuration.brisk, () {
              if (mounted) setState(() => _plantTilt = 0.0);
            });
          }
        });
      }
    });

    final floorTop = _roomLayout(_lastScreenSize).floorTop;
    const plantCenterX = 24.0 + 24.0;
    // 盆栽下沉后草叶所在的高度（见 _kPlantTopOffset 注释）
    final plantCenterY = floorTop + _kPlantTopOffset + 26.0;
    // 波可站定后的纵坐标：保持不变，才能让猫的嘴边正好对上草叶
    final plantStandY = floorTop + 42.0;

    // 盆栽处飘出鲜嫩草叶与清香微粒子
    _spawnParticles(Offset(plantCenterX, plantCenterY - 10), emoji: '🌿', count: 4);
    _spawnParticles(Offset(plantCenterX + 12, plantCenterY - 15), emoji: '✨', count: 2);
    _spawnTextParticle(Offset(plantCenterX - 15, plantCenterY - 30), '猫草清香 🌿✨', PokoPalette.emerald_500);
    _recordImmersion('grass');

    // 判断猫咪是否已经在猫草旁边
    final isNearPlant =
        (_petX - (plantCenterX + _kPlantStandOffset)).abs() < 60.0 && (_petY - plantStandY).abs() < 60.0;

    if (isNearPlant) {
      _startNibblingGrass(floorTop);
    } else if (walkIfFar && !_isDragging && !widget.petModel.isSleeping) {
      _showDialogueBubble('猫草清香扑鼻~ 迈着小碎步跑过去尝鲜咬一口！🌱🐾', duration: const Duration(seconds: 3), speak: true);
      _startWalkingTo(
        (plantCenterX + _kPlantStandOffset).clamp(35.0, _lastScreenSize.width - 35.0),
        plantStandY,
        'CAT_GRASS',
        '猫草清香扑鼻~ 波可小步跑过去闻闻咬一小口！🌱😋',
      );
    }
  }

  /// 让波可探身去"面对"它正在啃 / 蹭的那件家具。
  ///
  /// 波可是正面朝向的猫，光靠尾巴只能读出朝哪边，读不出它在跟谁互动；
  /// 所以啃猫草、磨猫抓柱时要把脑袋和眼神一起转过去，
  /// 看起来才是"低头对着草叶啃"而不是"站在旁边发呆"。
  void _setFocusLean(bool on) {
    if (!mounted) return;
    if (on) {
      _focusController.animateTo(
        1.0,
        duration: PokoDuration.deliberate,
        curve: PokoCurves.standard,
      );
    } else {
      _focusController.animateTo(
        0.0,
        duration: PokoDuration.lazy,
        curve: PokoCurves.exit,
      );
    }
  }

  /// 萌宠就餐角 · 专属啃猫草与调理肠胃仪式 (Cat Grass Nibbling & Digestion Ritual 🌿🌱)
  void _startNibblingGrass(double floorTop) {
    _stopRoaming();
    _idleSeconds = 0;
    _facingLeft = true;
    // 把脸转向猫草（头往朝向前方探 + 视线锁定草叶）
    _setFocusLean(true);

    // Phase 1: 凑近轻嗅青草芳香
    _playAction('LOOK_AROUND');
    _vibrate('light');
    const plantCenterX = 24.0 + 24.0;
    final plantCenterY = floorTop + _kPlantTopOffset + 26.0;

    _spawnParticles(Offset(plantCenterX, plantCenterY - 10), emoji: '🌿', count: 3);
    _spawnParticles(Offset(plantCenterX + 10, plantCenterY - 15), emoji: '✨', count: 2);
    _showDialogueBubble('凑近深吸一口~ 鲜嫩青草香气真好闻！准备下嘴啃嫩草啦~ (ฅ^ω^ฅ)🌱', duration: const Duration(seconds: 3));

    // Phase 2: 大口咀嚼进食动作 (伴随清脆咀嚼音效与水嫩绿叶微粒子)
    _scheduleOneShot(const Duration(milliseconds: 900), () {
      SoundService.playGrassRustle();
      _vibrate('medium');
      _playAction('EATING');

      // 盆栽微摇
      setState(() => _plantTilt = 0.12);
      _scheduleOneShot(PokoDuration.base, () {
        setState(() => _plantTilt = -0.08);
      });
      _scheduleOneShot(const Duration(milliseconds: 360), () {
        setState(() => _plantTilt = 0.0);
      });

      _spawnParticles(Offset(_petX - 25, _petY - 20), emoji: '🌱', count: 5);
      _spawnParticles(Offset(_petX - 15, _petY - 30), emoji: '🌿', count: 3);

      _grassNibbleTimer?.cancel();
      _grassNibbleTimer = Timer(const Duration(milliseconds: 2400), () {
        if (!mounted) return;
        // Phase 3: 肠胃舒畅满足结算 (调理肠胃，促进毛球排出)
        widget.petModel.addIntimacy(4);
        widget.petModel.addCleanliness(6);
        widget.petModel.addMood(8);
        widget.petModel.addExp(10.0);

        _spawnTextParticle(Offset(_petX - 35, _petY - 55), '排出毛球 · 肠胃舒畅 🌱✨', PokoPalette.emerald_500);
        _spawnTextParticle(Offset(_petX + 25, _petY - 75), '+10 经验  +8 愉悦  +4 亲密 💖', PokoPalette.emerald_600);
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '💖', count: 4);

        _triggerBlep();
        _triggerWink();
        SoundService.startPurr();
        _scheduleStopPurr();

        _playAction('WASH_FACE');
        // 吃完擦嘴时不必再盯着草叶，把脸转回来
        _setFocusLean(false);

        final grassQuotes = [
          '嗷呜咬下鲜嫩的小草尖！清甜脆嫩，肚肚里的毛球都被消化调理啦~ 🌿😋',
          '嚼嚼嚼~ 纯天然无公害有机猫草太棒啦！整只猫都神清气爽！🌱✨',
          '蹭蹭草叶~ 嘴巴里留着淡淡的青草清香，波可好喜欢这个盆栽！💚🐾',
        ];
        _showDialogueBubble(
          grassQuotes[math.Random().nextInt(grassQuotes.length)],
          duration: const Duration(seconds: 4),
          speak: true,
        );

        _scheduleOneShot(const Duration(milliseconds: 1800), () {
          if (_state == 'WASH_FACE') {
            setState(() => _state = 'IDLE');
          }
        });
      });
    });
  }

  /// 家具交互：原木剑麻猫抓柱磨爪 (真实解压利爪抓挠撕扯沙沙声 + 弹性震颤 + 真实木屑火花 + 猫咪惬意跑来磨爪)
  void _onScratcherTap([bool walkIfFar = true]) {
    _idleSeconds = 0;
    SoundService.playScratch();
    if (widget.petModel.enableHaptics) {
      _vibrate('medium');
      _scheduleOneShot(const Duration(milliseconds: 100), () {
        _vibrate('heavy');
        _scheduleOneShot(PokoDuration.quick, () {
          _vibrate('light');
        });
      });
    }

    // 猫抓柱多段高频弹性减震物理反馈 (模拟真实剑麻受力回弹)
    _postAnimTimer?.cancel();
    setState(() => _postWiggle = 6.0);
    _postAnimTimer = Timer(const Duration(milliseconds: 60), () {
      if (mounted) {
        setState(() => _postWiggle = -5.0);
        _postAnimTimer = Timer(const Duration(milliseconds: 70), () {
          if (mounted) {
            setState(() => _postWiggle = 3.5);
            _postAnimTimer = Timer(PokoDuration.instant, () {
              if (mounted) {
                setState(() => _postWiggle = -1.5);
                _postAnimTimer = Timer(PokoDuration.instant, () {
                  if (mounted) setState(() => _postWiggle = 0.0);
                });
              }
            });
          }
        });
      }
    });

    // 精准定位在猫抓柱真实几何中心
    final scratchLayout = _roomLayout(_lastScreenSize);
    final postCenter = _postCenter(_lastScreenSize);
    final postCenterX = postCenter.dx;
    final postCenterY = postCenter.dy;

    // 若猫咪距离猫抓柱较远，迈着欢快小碎步跑过去磨爪
    if (walkIfFar && ((_petX - postCenterX).abs() > 100.0) && !_isDragging && !widget.petModel.isSleeping) {
      final walkX = (postCenterX + (postCenterX < _petX ? _kPostStandOffset : -_kPostStandOffset))
          .clamp(35.0, _lastScreenSize.width - 35.0);
      final walkY = math.max(scratchLayout.floorTop + 26.0, postCenterY + 24.0);
      _startWalkingTo(
        walkX,
        walkY,
        'SCRATCHING_POST',
        '迈着欢快的小碎步，跑去墙边剑麻柱磨爪爪啦！🐾🪵',
      );
    }

    _spawnParticles(Offset(postCenterX, postCenterY - 10), emoji: '🪵', count: 3);
    _spawnParticles(Offset(postCenterX - 10, postCenterY), emoji: '✨', count: 3);
    _spawnParticles(Offset(postCenterX + 5, postCenterY - 15), emoji: '🐾', count: 2);
    _spawnTextParticle(Offset(postCenterX - 50, postCenterY - 35), '磨爪爪解压 +5 🐾', PokoPalette.amber_500);
    widget.petModel.addExp(5.0);
    _recordImmersion('scratch');

    // 猫咪动态响应：面朝猫抓柱方向，伸展利爪微动作，并在磨完后满足地发出软萌耳语喵
    if (!_isDragging) {
      final postIsLeft = postCenterX < _petX;
      setState(() {
        _facingLeft = postIsLeft;
        _twitchEar = postIsLeft ? 'LEFT' : 'RIGHT';
      });
      _earTwitchTimer?.cancel();
      _earTwitchTimer = Timer(PokoDuration.steady, () {
        if (mounted) setState(() => _twitchEar = null);
      });

      // 若处于空闲或坐卧，萌宠伸展腰肢磨爪互动
      _actionTimer?.cancel();
      if (_state == 'IDLE' || _state == 'SIT_WAG_TAIL') {
        setState(() {
          _state = 'STRETCH_YAWN';
        });
        // 把脸转向右侧的猫抓柱（头往朝向前方探 + 视线锁定剑麻柱）
        _setFocusLean(true);
        _actionTimer = Timer(const Duration(milliseconds: 1800), () {
          if (mounted && _state == 'STRETCH_YAWN') {
            setState(() => _state = 'IDLE');
            _setFocusLean(false);
          }
        });
      }
    }

    final scratcherLines = [
      '磨磨爪子~ 抓板真结实，指甲尖尖亮晶晶！(ฅ>ω<*ฅ)🪵',
      '磨磨利爪~ 剑麻柱沙沙响，指甲尖尖超锋利！(ฅ>ω<*ฅ)🪵',
      '抓板太解压啦！伸长腰肢舒舒服服磨个痛快~ 🐾✨',
      '咔嚓咔嚓~ 爪尖磨得亮晶晶，波可浑身充满干劲！(✧ω✧)🪵',
    ];
    final line = scratcherLines[math.Random().nextInt(scratcherLines.length)];
    _showDialogueBubble(line, duration: const Duration(seconds: 4));
  }

  /// 点击对话气泡彩蛋：轻戳气泡翻牌猫咪专属悄悄话心事 (以真实小奶音亲口诉说)
  void _onDialogueBubbleTap() {
    _idleSeconds = 0;
    _vibrate('light');
    _triggerWink();
    _spawnParticles(Offset(_petX, _petY - 35), emoji: '✨', count: 3);
    final secretLines = [
      '喵呜~ 主人戳我悄悄话啦！波可一直都在看着你哦~ (ฅ>ω<*ฅ)💕',
      '今天的主人也在闪闪发光呢！给主人打满分一百分！✨💯',
      '波可的小耳朵一直在听主人的心声，永远都陪着主人~ 👂🐾',
      '小爪子按个章：今天主人是最棒的，不接受反驳！🐾❤️',
      '呼噜噜... 只要主人摸摸头，波可浑身电量就充满啦！⚡🔋',
      '悄悄告诉主人：波可偷偷把最好的小鱼干藏在被窝留给你啦！🐟✨',
    ];
    _showDialogueBubble(secretLines[math.Random().nextInt(secretLines.length)], duration: const Duration(seconds: 4), speak: true);
  }

  /// 家具交互：开关萌猫小夜灯 (温润呼吸暖光与全屋夜眠氛围联动)
  void _onNightLampTap() {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('medium');
    setState(() {
      _isLampSwitchDepressed = true;
      _nightLampManual = true;
      _isNightLampOn = !_isNightLampOn;
    });
    _scheduleOneShot(PokoDuration.brisk, () {
      setState(() => _isLampSwitchDepressed = false);
    });

    if (_isNightLampOn) {
      setState(() => _twitchEar = 'RIGHT');
      _earTwitchTimer?.cancel();
      _earTwitchTimer = Timer(PokoDuration.steady, () {
        if (mounted) setState(() => _twitchEar = null);
      });
      _spawnParticles(Offset(_petX + 50, _petY), emoji: '💡', count: 4);
      _spawnParticles(Offset(_petX + 55, _petY - 20), emoji: '✨', count: 3);
      _spawnTextParticle(Offset(_petX + 35, _petY - 35), '暖光微亮 💡', PokoPalette.amber_400);
      _showDialogueBubble('啪嗒~ 暖光小夜灯点亮啦，守护波可的香甜美梦 💡', duration: const Duration(seconds: 4));
    } else {
      _spawnParticles(Offset(_petX + 50, _petY), emoji: '💤', count: 4);
      _spawnParticles(Offset(_petX + 50, _petY - 20), emoji: '🌙', count: 2);
      _spawnTextParticle(Offset(_petX + 35, _petY - 35), '小夜灯已熄灭 🌙', PokoPalette.slate_400);
      _showDialogueBubble('啪嗒~ 小夜灯熄灭啦，房间暗下来好助眠，晚安好梦~ 💤🌙', duration: const Duration(seconds: 4));
    }
  }

  /// 家具交互：点按标签切换房间治愈 ASMR 白噪音 (雨声 / 猫咪深度打呼噜 / 关闭)
  Future<void> _cycleAmbientSound() async {
    // 用户手动切过白噪音之后，天气就不再自动接管雨声
    _ambientManual = true;
    _idleSeconds = 0;
    _vibrate('heavy');
    final mode = await SoundService.cycleAmbientSound();
    setState(() {});

    if (mode == 'rain') {
      _spawnParticles(Offset(_petX + 50, _petY - 20), emoji: '🌧️', count: 4);
      _spawnParticles(Offset(_petX + 55, _petY), emoji: '💧', count: 3);
      _spawnTextParticle(Offset(_petX + 20, _petY - 45), '已开启窗外细雨 🌧️', PokoPalette.sky_400);
      _showDialogueBubble('🌧️ 窗外细雨沙沙作响，温柔雨声伴您进入深度专注心流~', duration: const Duration(seconds: 4));
    } else if (mode == 'purr') {
      _spawnParticles(Offset(_petX + 50, _petY - 20), emoji: '🐱', count: 4);
      _spawnParticles(Offset(_petX + 55, _petY), emoji: '🫧', count: 3);
      _spawnTextParticle(Offset(_petX + 20, _petY - 45), '已开启深度呼噜 🐱', PokoPalette.violet_500);
      _showDialogueBubble('🐱 咕噜噜~ 波可发出深度解压呼噜声，超安神助眠~ (ฅ>ω<*ฅ)', duration: const Duration(seconds: 4));
    } else {
      _spawnParticles(Offset(_petX + 50, _petY - 20), emoji: '💡', count: 3);
      _spawnTextParticle(Offset(_petX + 20, _petY - 45), '房间回归宁静 💡', PokoPalette.amber_400);
      _showDialogueBubble('💡 已关闭环境白噪音，房间回归温馨安宁~', duration: const Duration(seconds: 3));
    }
  }

  /// 墙面装饰：拍立得照片墙摇晃并展开时光手账与纪念相册
  void _onPhotoTap() {
    _idleSeconds = 0;
    SoundService.playShutter();
    _vibrate('light');
    _photoAnimTimer?.cancel();
    setState(() => _photoAngle = 0.10);
    _photoAnimTimer = Timer(PokoDuration.smooth, () {
      if (mounted) {
        setState(() => _photoAngle = -0.12);
        _photoAnimTimer = Timer(PokoDuration.smooth, () {
          if (mounted) setState(() => _photoAngle = -0.06);
        });
      }
    });

    _spawnParticles(const Offset(45, 135), emoji: '💕', count: 3);
    _spawnParticles(const Offset(40, 115), emoji: '📸', count: 2);
    _spawnTextParticle(const Offset(20, 105), '珍藏回忆 💕', PokoPalette.pink_500);
    _showDialogueBubble('相框里是初遇那天拍的纪念照~ 正在翻开波可的专属时光手账！🥰📷', duration: const Duration(seconds: 4));

    _openMemoryAlbum();
  }

  /// 家具交互：轻触云朵暖暖窝 (波可舒适归窝，享受幸福踩奶特技与呼噜 ASMR)
  void _onBedTap(double nestX, double nestY) {
    _idleSeconds = 0;
    _stopRoaming();
    _isChasingYarn = false;
    _isYarnFlying = false;

    _vibrate('medium');

    // 萌宠回归暖绒圆垫中心位置
    setState(() {
      _petX = nestX;
      _petY = nestY;
      _facingLeft = false;
      _state = 'KNEADING_BISCUITS';
    });

    // 播放连续真实打呼噜声与轻柔耳语
    SoundService.startPurr();
    _spawnParticles(Offset(nestX - 25, nestY - 20), emoji: '🥐', count: 3);
    _spawnParticles(Offset(nestX + 25, nestY - 25), emoji: '🐾', count: 3);
    _spawnParticles(Offset(nestX, nestY - 40), emoji: '💕', count: 4);
    _spawnTextParticle(Offset(nestX - 45, nestY - 60), '幸福踩奶 +10 🥐', PokoPalette.amber_500);
    widget.petModel.addExp(10.0);

    // 踩奶节奏细微触感
    _purrHapticTimer?.cancel();
    int kneadTick = 0;
    if (widget.petModel.enableHaptics) {
      _purrHapticTimer = Timer.periodic(PokoDuration.normal, (t) {
        if (kneadTick++ >= 12 || _state != 'KNEADING_BISCUITS') {
          t.cancel();
        } else {
          _vibrate('selection');
        }
      });
    }

    _actionTimer?.cancel();
    _actionTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted && _state == 'KNEADING_BISCUITS') {
        SoundService.stopPurr();
        setState(() => _state = 'SIT_WAG_TAIL');
      }
    });

    final bedQuotes = [
      '呼噜噜~ 波可正在软软云朵垫上认真踩奶做小面包呢！(ฅ˘ω˘ฅ)🥐💕',
      '暖绒圆垫软乎乎暖洋洋的，肉垫陷在里面踩得好过瘾~ ☁️🐾',
      '小脚丫左一下、右一下~ 踩出全世界最甜的奶香小面包！🥐✨',
    ];
    final quote = bedQuotes[math.Random().nextInt(bedQuotes.length)];
    _showDialogueBubble(quote, duration: const Duration(seconds: 4));
  }

  /// 方向二：指尖对掌与默契击掌 (High-Five & Finger Boop 🐾)
  void _triggerHighFive(Offset touchPos) {
    if (_isDragging || _isLaserMode || widget.petModel.isSleeping) return;
    _stopRoaming();
    _idleSeconds = 0;
    _vibrate('medium');
    setState(() {
      _state = 'HIGH_FIVE';
      _facingLeft = touchPos.dx < _petX;
    });
    _spawnParticles(touchPos, emoji: '✨', count: 1);
    _spawnTextParticle(Offset(touchPos.dx - 35, touchPos.dy - 40), '默契击掌 🐾💖', PokoPalette.rose_500);
    widget.petModel.addIntimacy(3);
    _triggerWink();
    _showDialogueBubble('啪嗒！小爪爪和主人击掌啦~ 专属默契+100！(ฅ^ω^ฅ)🐾💕', duration: const Duration(seconds: 4), speak: true);
    _highFiveTimer?.cancel();
    _highFiveTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _state == 'HIGH_FIVE') {
        setState(() => _state = 'IDLE');
      }
    });
  }

  /// 方向三：翻滚露肚皮与软萌小腹 (Roll on Back 🐾)
  void _triggerRollOnBack() {
    _stopRoaming();
    _idleSeconds = 0;
    _vibrate('light');
    _squishController.forward(from: 0.0);
    setState(() {
      _state = 'ROLL_ON_BACK';
    });
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '💕', count: 1);
    _spawnTextParticle(Offset(_petX - 35, _petY - 50), '袒露软肚皮 💕', PokoPalette.rose_500);
    widget.petModel.addIntimacy(2);
    _showDialogueBubble('呀啊~ 被挠到痒痒肉啦！翻个身把软乎乎的小肚皮露给主人摸~ (ฅ>ω<*ฅ)💕', duration: const Duration(seconds: 4), speak: true);
    _bunnyKickTimer?.cancel();
    _bunnyKickTimer = Timer(const Duration(milliseconds: 3800), () {
      if (mounted && (_state == 'ROLL_ON_BACK' || _state == 'BUNNY_KICKS')) {
        setState(() => _state = 'IDLE');
      }
    });
  }

  /// 方向三：持续揉肚皮触发开心兔子蹬腿 (Bunny Kicks 🐰🐾)
  void _triggerBunnyKicks() {
    _stopRoaming();
    _idleSeconds = 0;
    SoundService.startPurr();
    _vibrate('medium');
    setState(() {
      _state = 'BUNNY_KICKS';
    });
    _spawnParticles(Offset(_petX, _petY - 15), emoji: '💖', count: 1);
    _spawnTextParticle(Offset(_petX - 35, _petY - 55), '兔子蹬腿 🐾🚴', PokoPalette.pink_500);
    widget.petModel.addIntimacy(3);
    _showDialogueBubble('咕噜噜噜~ 别挠肚皮啦，小爪爪在空中踩单车停不下来啦！🐾🚴💕', duration: const Duration(seconds: 4));
    _bunnyKickTimer?.cancel();
    _bunnyKickTimer = Timer(const Duration(milliseconds: 3200), () {
      SoundService.stopPurr();
      if (mounted && (_state == 'ROLL_ON_BACK' || _state == 'BUNNY_KICKS')) {
        setState(() => _state = 'IDLE');
      }
    });
  }

  /// 方向四：就餐角小口饮水仪式 (Water Lapping 🥣💧)
  void _startDrinkingWater(double nestY) {
    _stopRoaming();
    _idleSeconds = 0;
    final water = _roomLayout(_lastScreenSize).waterSpot;
    SoundService.playWaterLap();
    _vibrate('light');
    setState(() {
      _state = 'DRINK_WATER';
      _isWaterRippling = true;
      _facingLeft = true;
    });
    _setFocusLean(true);

    // 饮水过程水花四溅微粒子
    _spawnParticles(Offset(water.dx - 6, water.dy - 8), emoji: '💧', count: 4);
    _spawnParticles(Offset(water.dx + 1, water.dy - 13), emoji: '🫧', count: 2);
    _showDialogueBubble('吧唧吧唧~ 纯净水甘甜清冽，小猫咕嘟咕嘟喝水啦！💧(ฅ^ω^ฅ)', duration: const Duration(seconds: 3));

    _scheduleOneShot(const Duration(milliseconds: 1200), () {
      if (_state == 'DRINK_WATER') {
        _spawnParticles(Offset(water.dx - 6, water.dy - 8), emoji: '💧', count: 3);
      }
    });

    _drinkTimer?.cancel();
    _drinkTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) {
        // 饮水完成结算身心属性并播放治愈呼噜
        widget.petModel.addCleanliness(8);
        widget.petModel.addMood(6);
        widget.petModel.addIntimacy(2);
        _spawnTextParticle(Offset(_petX - 35, _petY - 55), '+8 清洁  +6 愉悦  +2 亲密 💧✨', PokoPalette.sky_600);
        _spawnParticles(Offset(_petX, _petY - 20), emoji: '💖', count: 3);
        _triggerBlep();
        _triggerWink();
        SoundService.startPurr();
        _scheduleStopPurr();

        setState(() {
          _isWaterRippling = false;
          _state = 'WASH_FACE';
        });
        _setFocusLean(false);
        _recordImmersion('feed');

        final drinkQuotes = [
          '咕嘟咕嘟~ 今天的清水甘甜又清凉，波可的小肚肚好舒服呀！(ฅ^ω^ฅ)💧',
          '呼~ 补充了满满的水分！舔舔胡须擦擦嘴，整只猫都神清气爽啦~ 🫧✨',
          '吧唧吧唧好满足！谢谢主人的新鲜清水，波可最喜欢喝水啦~ 💧💕',
        ];
        _showDialogueBubble(
          drinkQuotes[math.Random().nextInt(drinkQuotes.length)],
          duration: const Duration(seconds: 4),
          speak: true,
        );

        _scheduleOneShot(const Duration(milliseconds: 1800), () {
          if (_state == 'WASH_FACE') {
            setState(() => _state = 'IDLE');
          }
        });
      }
    });
  }

  /// 方向五：敲敲罐头瞬间冲刺狂奔召唤 (Can Spoon Tap & Sprint Summon 🥫)
  void _onCanSummonTap(double nestX, double nestY) {
    _stopRoaming();
    _idleSeconds = 0;
    SoundService.playCanChime();
    _vibrate('heavy');
    if (widget.petModel.isSleeping) {
      widget.petModel.wakeUp();
    }
    setState(() {
      _state = 'SPRINT';
      _isCoveredWithBlanket = false;
    });
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '🥫', count: 4);
    _spawnParticles(Offset(_petX, _petY + 20), emoji: '💨', count: 3);
    _showDialogueBubble('罐头？！是开饭敲罐头的声音！！小猫全速飞奔而来啦——！！🥫💨', duration: const Duration(seconds: 4));

    // 全速冲刺位移至餐盘前方
    final summonLayout = _roomLayout(_lastScreenSize);
    _touchLights.add(TouchLightPoint(position: summonLayout.canSpot, isRipple: true));
    _ensureParticleTimer();
    final targetX = summonLayout.hasRoom
        ? (summonLayout.canSpot.dx + 44.0).clamp(56.0, _lastScreenSize.width - 45.0)
        : 85.0;
    final targetY = summonLayout.hasRoom ? summonLayout.diningStandY : nestY + 85.0;
    final startX = _petX;
    final startY = _petY;
    int step = 0;
    const totalSteps = 12;

    _sprintTimer?.cancel();
    _sprintTimer = Timer.periodic(const Duration(milliseconds: 28), (timer) {
      step++;
      final progress = (step / totalSteps).clamp(0.0, 1.0);
      final curve = PokoCurves.balanced.transform(progress);
      if (mounted) {
        setState(() {
          _petX = startX + (targetX - startX) * curve;
          _petY = startY + (targetY - startY) * curve;
          _facingLeft = targetX < startX;
          _maybeAddFootprint(Offset(_petX, _petY));
        });
      }
      if (step >= totalSteps) {
        timer.cancel();
        if (mounted) {
          _squishController.forward(from: 0.0);
          setState(() {
            _state = 'IDLE';
            _facingLeft = true;
            _showFoodTray = true;
          });
          _spawnParticles(Offset(_petX, _petY - 20), emoji: '😋', count: 3);
          _spawnParticles(Offset(_petX, _petY - 35), emoji: '✨', count: 3);
          _showDialogueBubble('报告主人！波可已飞奔就位，小碗空空求加餐！(๑´ڡ`๑)🥫💕', duration: const Duration(seconds: 4), speak: true);
        }
      }
    });
  }

  /// 方向六：睡眠唤醒猫式伸展拉伸瑜伽仪式 (Gentle Wake-up & Cat Stretch Yoga 🧘‍♀️)
  void _wakeUpWithCatYoga() {
    _stopRoaming();
    _idleSeconds = 0;
    SoundService.stopPurr();
    _vibrate('light');
    // 阶段 1：揉揉睡眼洗小脸
    setState(() {
      _state = 'WASH_FACE';
      _isCoveredWithBlanket = false;
    });
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '🫧', count: 3);
    _showDialogueBubble('呼呜... 睡得好香呀，揉揉睡眼惺忪的小脸蛋~ 🫧', duration: const Duration(milliseconds: 1400));

    _scheduleOneShot(const Duration(milliseconds: 1200), () {
      // 阶段 2：正宗猫式大伸展
      _vibrate('medium');
      setState(() {
        _state = 'CAT_STRETCH';
      });
      _spawnParticles(Offset(_petX, _petY - 25), emoji: '🥱', count: 3);
      _spawnParticles(Offset(_petX + 30, _petY - 40), emoji: '✨', count: 3);
      _showDialogueBubble('哈欠~~~ 伸个大大的猫式懒腰，小屁股翘高高，浑身舒展开啦！🥱✨', duration: const Duration(seconds: 3));

      _scheduleOneShot(const Duration(milliseconds: 2200), () {
        // 阶段 3：欢喜抖毛，精神百倍
        _squishController.forward(from: 0.0);
        if (widget.petModel.isSleeping) {
          widget.petModel.toggleSleep();
        }
        setState(() {
          _state = 'IDLE';
        });
        _showDialogueBubble('睡饱伸展完毕！波可元气满满，准备好和主人玩耍啦~ ☀️🐾', speak: true);
      });
    });
  }

  /// 屏幕全域动态视线、手指追踪与极简暖光尾迹
  void _onPointerHoverOrMove(Offset globalPos) {
    if (_isDragging) return;
    if (_touchLights.length < 18) {
      _touchLights.add(TouchLightPoint(position: globalPos));
      _ensureParticleTimer();
    }
    final relX = globalPos.dx - _petX;
    final relY = globalPos.dy - _petY;
    if (relX.abs() < 340 && relY.abs() < 340) {
      if (_lookTargetPos == null || (_lookTargetPos!.dx - relX).abs() > 3 || (_lookTargetPos!.dy - relY).abs() > 3) {
        setState(() {
          _lookTargetPos = Offset(relX, relY);
          if (relX < -50 && !_facingLeft && _state == 'IDLE') {
            _facingLeft = true;
          } else if (relX > 50 && _facingLeft && _state == 'IDLE') {
            _facingLeft = false;
          }
        });
      }
    }
  }

  void _onPointerUpOrExit() {
    _highFiveTimer?.cancel();
    _beckonTimer?.cancel();
    if (_lookTargetPos != null) {
      setState(() => _lookTargetPos = null);
    }
  }

  /// 墙面装饰：温暖小串灯轻触 (一闪一闪亮晶晶)
  void _onFairyLightsTap() {
    _idleSeconds = 0;
    SoundService.playClick();
    _vibrate('light');
    _spawnParticles(Offset(_petX - 40, 85), emoji: '✨', count: 3);
    _spawnParticles(Offset(_petX + 40, 85), emoji: '🌟', count: 3);
    _showDialogueBubble('暖黄小串灯一闪一闪的，小窝变得好温馨呀~ ✨💡', duration: const Duration(seconds: 4));
  }

  /// 当前昼夜状态 (与主界面昼夜节律一致, 供各类弹层统一取用)
  bool get _isNightMode => _getCircadianTheme().isNight;

  /// 真实太阳天文算法与四季时角光影主题 (基于分钟进度 Color.lerp 平滑流光)
  ///
  /// ⚠️ 直接返回 [SolarService.getSkyTheme] 的结果（它自己已经按「日 / 分钟」
  /// 两级缓存好了），**不要**再包一层 Map：
  /// 以前每次调用都要新建一个 10 项的 Map，而它被 build()、
  /// `_isNightMode` getter、昼夜同步等十来处反复调用 —— 纯垃圾。
  SkyTheme _getCircadianTheme() {
    return SolarService.getSkyTheme(manualMode: _skyManualMode);
  }

  /// 踩出地板温润小猫肉垫爪印
  void _maybeAddFootprint(Offset currentPos) {
    if (!widget.petModel.enableFootprints) return;
    if (_lastFootprintPos == null) {
      _lastFootprintPos = currentPos;
      return;
    }
    final diff = currentPos - _lastFootprintPos!;
    final dist = diff.distance;
    // 真实猫咪步幅节奏：间距 34px，告别密集紧凑假印
    if (dist >= 34.0) {
      _lastFootprintPos = currentPos;
      _footprintLeft = !_footprintLeft;

      // 运动朝向角
      final angle = math.atan2(diff.dy, diff.dx) + math.pi / 2;

      // 左右两脚横向交替自然步宽 (±7px)
      final perp = Offset(-diff.dy, diff.dx) / dist;
      final lateral = perp * (_footprintLeft ? -7.0 : 7.0);

      // 脚印精准落点：猫咪双前爪着地接触面 (+58px)
      final footPos = currentPos + const Offset(0, 58.0) + lateral;
      _footprints.add(Footprint(
        position: footPos,
        angle: angle,
        isLeft: _footprintLeft,
        opacity: 0.45,
      ));
      // 保持地板洁净纯粹：最多仅保留最近 8 处轻微爪印
      if (_footprints.length > 8) {
        _footprints.removeAt(0);
      }
      _ensureParticleTimer();
    }
  }

  /// 揪尾巴炸毛微互动：触发触电惊跳、高频电波甩尾与亲口嗔怪台词
  void _triggerTailBoop() {
    _idleSeconds = 0;
    _stopRoaming();
    if (widget.petModel.enableHaptics) {
      _vibrate('heavy');
      _scheduleOneShot(PokoDuration.quick, () {
        _vibrate('light');
      });
    }
    _squishController.forward(from: 0.0);
    setState(() {
      _isTailPuffed = true;
      _isAirplaneEars = true;
    });
    _tailPuffTimer?.cancel();
    _tailPuffTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _isTailPuffed = false);
    });
    _airplaneEarsTimer?.cancel();
    _airplaneEarsTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _isAirplaneEars = false);
    });

    final tailParticleX = _petX + (_facingLeft ? -45.0 : 45.0);
    _spawnParticles(Offset(tailParticleX, _petY), emoji: '💨', count: 1);

    final tailQuotes = [
      '喵呜？！谁在偷抓波可的尾巴！尾巴是敏感禁区喵~ 😾💢',
      '哈！尾巴炸毛啦！不许偷偷拉小猫咪的天线！⚡(>﹏<)',
      '喵呜呜~ 尾巴尖尖被碰到了，浑身电波噼里啪啦！💨⚡',
      '尾巴防御系统启动！波可要哈气啦~ 哼！😾🐾',
    ];
    _showDialogueBubble(tailQuotes[math.Random().nextInt(tailQuotes.length)], duration: const Duration(seconds: 4), speak: true);
  }

  /// 触发猫咪极度满足的呼噜状态 (Purr Haptic Engine + ASMR)
  void _triggerPurringState({String? customDialogue}) {
    setState(() {
      _isPurring = true;
    });
    SoundService.startPurr();
    _purrHapticTimer?.cancel();
    int purrTick = 0;
    if (widget.petModel.enableHaptics) {
      _purrHapticTimer = Timer.periodic(const Duration(milliseconds: 130), (t) {
        if (purrTick++ >= 9 || !_isPurring) {
          t.cancel();
        } else {
          HapticService.purrHaptic();
          _spawnParticles(Offset(_petX + (purrTick.isEven ? -18 : 18), _petY - 24), emoji: '💕', count: 1);
        }
      });
    }
    _purrTimer?.cancel();
    _purrTimer = Timer(const Duration(milliseconds: 2600), () {
      SoundService.stopPurr();
      if (mounted) {
        setState(() => _isPurring = false);
        _triggerSlowBlink();
      }
    });
    widget.petModel.petHead();
    _spawnParticles(Offset(_petX, _petY - 30), emoji: '💕', count: 1);
    _showDialogueBubble(customDialogue ?? '咕噜咕噜... 下巴挠得好舒服，要融化在主人手心啦~ (˘ω˘)💕', duration: const Duration(seconds: 4));
  }

  /// 维度一：部位差异化触感与猫咪打呼噜反应
  void _handleBodyPartTouch(Offset rawLocalPos, Size screenSize) {
    _cancelBackgroundGestureTimers();
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;

    // 成长体型放大后（幼崽 0.88 ~ 究极 1.2），画面按盒心放大，但命中判定仍在
    // 200x200 的原始坐标系里 —— 不还原的话点耳朵会判成点脸。以盒心 (100,100) 为原点换算。
    final growth = widget.petModel.growthScale;
    final localPos = growth == 1.0
        ? rawLocalPos
        : Offset(
            100.0 + (rawLocalPos.dx - 100.0) / growth,
            100.0 + (rawLocalPos.dy - 100.0) / growth,
          );

    // 方向六：触碰睡眠中的猫咪，触发正宗猫式伸展唤醒仪式
    if (widget.petModel.isSleeping || _state == 'DOZE_OFF') {
      _wakeUpWithCatYoga();
      return;
    }

    // 方向三：若已处于翻肚皮态，继续揉按触发高频兔子蹬腿
    if (_state == 'ROLL_ON_BACK' || _state == 'BUNNY_KICKS') {
      _triggerBunnyKicks();
      return;
    }

    // 0. 揪尾巴炸毛微互动 (Tail Boop / Pinch - 尾巴敏感禁区惊跳炸毛与高频电波甩尾)
    // 尾巴永远拖在"身后"（与朝向相反的一侧）：朝右时尾巴在左，朝左时尾巴在右
    final isTailTouch = (!_facingLeft && localPos.dx >= 8 && localPos.dx <= 65 && localPos.dy >= 55 && localPos.dy <= 135) ||
                        (_facingLeft && localPos.dx >= 135 && localPos.dx <= 192 && localPos.dy >= 55 && localPos.dy <= 135);
    if (isTailTouch) {
      _triggerTailBoop();
      return;
    }

    // 0.1 戳呆萌小舌头 (Blep Boop - 戳收回小舌头)
    if (_isBlep && (localPos.dx - 100).abs() < 16 && (localPos.dy - 104).abs() < 14) {
      SoundService.playPop();
      _vibrate('light');
      setState(() => _isBlep = false);
      _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 1);
      _spawnTextParticle(Offset(_petX - 35, _petY - 45), '收回小舌头~ (ฅ^ω^ฅ)', PokoPalette.rose_500);
      _showDialogueBubble('呀！被主人戳到小舌头啦，哧溜缩回来！👅✨');
      return;
    }

    // 1. 点粉嫩小鼻子 (Nose Boop - 触发短促俏皮打喷嚏并亲口说话)
    if ((localPos.dx - 100).abs() < 14 && (localPos.dy - 93).abs() < 10) {
      SoundService.playPop();
      _vibrate('light');
      _squishController.forward(from: 0.0);
      setState(() => _bodyTiltAngle = -0.04);
      _tiltTimer?.cancel();
      _tiltTimer = Timer(PokoDuration.smooth, () {
        if (mounted) setState(() => _bodyTiltAngle = 0.0);
      });
      _spawnParticles(Offset(_petX, _petY - 25), emoji: '✨', count: 1);
      _showDialogueBubble('阿嚏！(>﹏<) 戳到波可敏感的小鼻尖啦~ 🐾', duration: const Duration(seconds: 4), speak: true);
      return;
    }

    // 2. 挠下巴 / 颈窝 (Chin Scratch - 触发猫咪打呼噜连续细密震动与真实ASMR喉音起伏)
    if ((localPos.dx - 100).abs() < 24 && (localPos.dy >= 99 && localPos.dy <= 122)) {
      _triggerPurringState();
      return;
    }

    // 3. 触摸左耳 (俏皮机敏轻抖耳廓)
    if (localPos.dx >= 45 && localPos.dx <= 88 && localPos.dy >= 18 && localPos.dy <= 62) {
      SoundService.playPop();
      _vibrate('light');
      setState(() {
        _twitchEar = 'LEFT';
        _bodyTiltAngle = -0.05;
      });
      _tiltTimer?.cancel();
      _tiltTimer = Timer(PokoDuration.smooth, () {
        if (mounted) setState(() => _bodyTiltAngle = 0.0);
      });
      _earTwitchTimer?.cancel();
      _earTwitchTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _twitchEar = null);
      });
      _spawnParticles(Offset(_petX - 35, _petY - 50), emoji: '✨', count: 1);
      _showDialogueBubble('左耳朵机灵抖抖~ 听到主人的心声啦！👂✨');
      return;
    }

    // 4. 触摸右耳 (俏皮机敏轻抖耳廓)
    if (localPos.dx >= 112 && localPos.dx <= 155 && localPos.dy >= 18 && localPos.dy <= 62) {
      SoundService.playPop();
      _vibrate('light');
      setState(() {
        _twitchEar = 'RIGHT';
        _bodyTiltAngle = 0.05;
      });
      _tiltTimer?.cancel();
      _tiltTimer = Timer(PokoDuration.smooth, () {
        if (mounted) setState(() => _bodyTiltAngle = 0.0);
      });
      _earTwitchTimer?.cancel();
      _earTwitchTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _twitchEar = null);
      });
      _spawnParticles(Offset(_petX + 35, _petY - 50), emoji: '✨', count: 1);
      _showDialogueBubble('右耳朵抖一抖~ 喵呜！右侧雷达收到！👂🐾');
      return;
    }

    // 5. 捏两腮包子脸 (Cheek Pinch - 软糯亲昵物理弹性挤压)
    final isLeftCheek = (localPos.dx >= 52 && localPos.dx <= 84 && localPos.dy >= 70 && localPos.dy <= 104);
    final isRightCheek = (localPos.dx >= 116 && localPos.dx <= 148 && localPos.dy >= 70 && localPos.dy <= 104);
    if (isLeftCheek || isRightCheek) {
      SoundService.playPop();
      _vibrate('light');
      _squishController.forward(from: 0.0);
      setState(() => _bodyTiltAngle = isLeftCheek ? 0.07 : -0.07);
      _tiltTimer?.cancel();
      _tiltTimer = Timer(PokoDuration.swell, () {
        if (mounted) setState(() => _bodyTiltAngle = 0.0);
      });
      _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 1);
      _showDialogueBubble('唔姆~ 脸颊肉肉要被主人捏圆啦！(ฅ\'ω\'ฅ)', duration: const Duration(seconds: 4));
      return;
    }

    // 方向二：摸前爪肉垫触发默契击掌 (High Five 🐾)
    if (localPos.dy >= 142) {
      _triggerHighFive(Offset(_petX + (localPos.dx - 100), _petY + (localPos.dy - 100)));
      return;
    }

    // 方向三：挠软萌小腹肚皮 (Belly Rub -> 翻滚露肚皮)
    if (localPos.dy >= 105 && localPos.dy < 142 && (localPos.dx - 100).abs() < 40) {
      _triggerRollOnBack();
      return;
    }

    // 6. 摸肉垫 / 肚皮其他区域
    if (localPos.dy > 120) {
      final roomLayout = _roomLayout(screenSize);
      final nestX = screenSize.width / 2;
      final nestY = roomLayout.nestY;
      if ((_petX - nestX).abs() < 25 && (_petY - nestY).abs() < 25) {
        _onBedTap(nestX, nestY);
        return;
      }
      _triggerHighFive(Offset(_petX + (localPos.dx - 100), _petY + (localPos.dy - 100)));
      return;
    }

    // 7. 头部一般触碰
    _onPetTap(Offset(_petX, _petY));
  }

  /// 方向一：慢眨眼“猫咪之吻” (Slow Blink - 表达爱意与极致信任)
  void _triggerSlowBlink() {
    if (!mounted || _isSlowBlink || _state != 'IDLE') return;
    setState(() => _isSlowBlink = true);
    _vibrate('light');
    _spawnParticles(Offset(_petX, _petY - 35), emoji: '💖', count: 1);
    _spawnTextParticle(Offset(_petX - 35, _petY - 60), '猫咪之吻 🐾💕', PokoPalette.rose_500);
    widget.petModel.addIntimacy(3);
    _showDialogueBubble('波可正在对主人慢眨眼哦~ 在小猫的世界里，这是表达最深爱意与信任的‘猫咪之吻’呢！(˘ω˘)💕', duration: const Duration(seconds: 4));

    _slowBlinkTimer?.cancel();
    _slowBlinkTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _isSlowBlink = false);
    });
  }

  /// 方向一：呆萌吐小舌头 (Blep)
  void _triggerBlep({Duration duration = const Duration(milliseconds: 2200)}) {
    if (!mounted) return;
    setState(() => _isBlep = true);
    _blepTimer?.cancel();
    _blepTimer = Timer(duration, () {
      if (mounted) setState(() => _isBlep = false);
    });
  }

  /// 维度五：跑过来贴贴屏幕 (Glass Boop)
  void _triggerGlassBoop(Size screenSize) {
    if (!mounted || _state == 'GLASS_BOOP' || _isDragging) return;
    _isRoaming = false;
    _targetWalkX = null;
    setState(() {
      _state = 'GLASS_BOOP';
      _hasGlassPawPrints = true;
      _pawPrints = [
        Offset(_petX - 38, _petY + 22),
        Offset(_petX + 38, _petY + 22),
      ];
    });
    _vibrate('heavy');
    _showDialogueBubble('波可跑来贴贴屏幕啦！主人也在看波可嘛？(ฅ\'ω\'ฅ)💕', duration: const Duration(seconds: 4), speak: true);

    _boopTimer?.cancel();
    _boopTimer = Timer(const Duration(milliseconds: 3800), () {
      if (mounted && _state == 'GLASS_BOOP') {
        setState(() {
          _state = 'IDLE';
        });
      }
    });
  }

  /// 维度二：从小鱼碗弹射小鲜鱼
  void _popFishFromBowl(double nestX, double nestY) {
    if (_fishPopping) return;
    SoundService.playPop();
    setState(() {
      _fishPopping = true;
      _poppingFishPos = _roomLayout(_lastScreenSize).foodSpot;
    });
    _ensureParticleTimer();
    _vibrate('medium');
  }

  /// 逗趣与毛线球主动抛掷
  void _teasePlay() {
    _idleSeconds = 0;
    _isRoaming = false;
    _targetWalkX = null;
    SoundService.playPop();
    setState(() {
      _isYarnFlying = true;
      _yarnVx = (math.Random().nextBool() ? 9.0 : -9.0);
      _yarnVy = -11.0;
    });
    _ensureParticleTimer();
    _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 3);
    _recordImmersion('play');
    _showDialogueBubble('逗猫时间到！毛线球飞起来啦，波可快去追~ 🧶💨', duration: const Duration(seconds: 4));
  }

  /// 轻触空白背景区域：眼神机敏注视追踪与双击轻敲地板呼唤 (Eye Glance & Floor Calling)
  void _onBackgroundPointerDown(Offset globalPos, Size screenSize) {
    // 首启手势引导：第一次触碰（不管点在哪儿）就收起，看完即可开玩
    if (!widget.petModel.hasSeenGestureGuide) {
      widget.petModel.markGestureGuideSeen();
      setState(() {});
    }
    if (_isDragging || _isLaserMode || _showFoodTray || _isWardrobeMode || _isActionMode || widget.petModel.isSleeping) return;

    // 落在宠物本体 / 家具 / 毛线球上的一律交给前景，背景手势整体让路。
    // 否则「长按猫躲猫猫」时 450ms 击掌与 600ms 招手的计时器会并行触发、状态互抢。
    if (_isForegroundHit(globalPos, screenSize)) return;

    // 触碰柔光扩散波纹 + 长按「招手即来」互动
    _touchLights.add(TouchLightPoint(position: globalPos, isRipple: true));
    _ensureParticleTimer();
    _beckonTimer?.cancel();
    final floorTopForBeckon = _roomLayout(screenSize).floorTop;
    if (globalPos.dy >= floorTopForBeckon + 20 && globalPos.dy <= screenSize.height - 90) {
      _beckonTimer = Timer(PokoDuration.steady, () {
        if (!mounted || _isDragging || widget.petModel.isSleeping) return;
        HapticService.purrHaptic();
        _startWalkingTo(
          globalPos.dx.clamp(48.0, screenSize.width - 48.0),
          globalPos.dy.clamp(floorTopForBeckon + 35.0, screenSize.height - 100.0),
          'finger_beckon',
          '来啦来啦！波可小跑过来蹭蹭主人的指尖~',
        );
      });
    }

    final roomLayout = _roomLayout(screenSize);
    final nestX = screenSize.width / 2;
    final floorTop = roomLayout.floorTop;
    final nestY = roomLayout.nestY;
    final relX = globalPos.dx - _petX;
    final relY = globalPos.dy - _petY;
    final dist = math.sqrt(relX * relX + relY * relY);

    // 插画房隐藏趣味彩蛋热区：轻点右侧猫爬架或左侧沙发，触发波可仰望互动
    final currentHabitat = widget.petModel.habitat;
    if (roomLayout.hasRoom && (currentHabitat == 'default' || currentHabitat == 'none')) {
      if (roomLayout.catTreeRect != null && roomLayout.catTreeRect!.contains(globalPos)) {
        _idleSeconds = 0;
        SoundService.playPop();
        _vibrate('light');
        _spawnParticles(globalPos, emoji: '🐾', count: 2);
        _spawnParticles(globalPos, emoji: '✨', count: 2);
        _spawnTextParticle(globalPos + const Offset(-26, -24), '+2 💖 +5 经验', PokoPalette.amber_600);
        widget.petModel.addIntimacy(2);
        widget.petModel.addExp(5.0);
        setState(() {
          _lookTargetPos = Offset(relX, relY);
          _twitchEar = 'RIGHT';
        });
        _showDialogueBubble('哇！想让波可爬到高高的猫爬架上面看风景吗？(✧ω✧)🐾', duration: const Duration(seconds: 3));
        return;
      }
      if (roomLayout.sofaRect != null && roomLayout.sofaRect!.contains(globalPos)) {
        _idleSeconds = 0;
        SoundService.playClick();
        _vibrate('light');
        _triggerWink();
        _spawnParticles(globalPos, emoji: '✨', count: 2);
        _spawnTextParticle(globalPos + const Offset(-20, -24), '软乎乎 +1 💖', PokoPalette.pink_500);
        widget.petModel.addIntimacy(1);
        _showDialogueBubble('沙发靠垫软绵绵的，下午晒太阳打盹最舒服啦~ 🛋️☀️', duration: const Duration(seconds: 3));
        return;
      }
    }

    // 智能双击地板检测 (Floor Double-Tap Calling - 仅限开阔地板空白处，绝不干扰猫咪自身抚摸与家具按钮)
    final isNearCat = dist < 75.0;
    final isNearBed = (globalPos.dx - nestX).abs() < 85 && (globalPos.dy - nestY).abs() < 60;
    final isNearDining = globalPos.dx < 130 && (globalPos.dy - nestY).abs() < 85;
    final isOnFloor = globalPos.dy >= floorTop + 25 && globalPos.dy <= screenSize.height - 85;

    if (isOnFloor && !isNearCat && !isNearBed && !isNearDining) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final isDoubleTap = (now - _lastFloorTapTime < 340) && ((globalPos - _lastFloorTapPos).distance < 48.0);
      _lastFloorTapTime = now;
      _lastFloorTapPos = globalPos;

      if (isDoubleTap) {
        _highFiveTimer?.cancel();
        _onFloorDoubleTap(globalPos, screenSize);
        return;
      }
    }
    // 点击在猫咪外部时，猫咪机敏转动眼珠与耳尖注视指尖落点
    if (dist > 50.0 && dist < 340.0) {
      setState(() {
        _lookTargetPos = Offset(relX, relY);
        _twitchEar = relX < 0 ? 'LEFT' : 'RIGHT';
      });
      _glanceTimer?.cancel();
      _glanceTimer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted && !_isDragging) {
          setState(() {
            _lookTargetPos = null;
            _twitchEar = null;
          });
          _triggerWink();
        }
      });

      // 方向二：在猫咪身前长按手指 (> 450ms) 触发指尖对掌击掌
      _highFiveTimer?.cancel();
      if (dist >= 50.0 && dist <= 165.0 && relY >= -25.0 && relY <= 90.0) {
        _highFiveTimer = Timer(const Duration(milliseconds: 450), () {
          if (mounted && !_isDragging && _state != 'HIGH_FIVE') {
            _triggerHighFive(globalPos);
          }
        });
      }
    }
  }

  /// 这次按下是否落在「前景可交互物」上（宠物本体 / 家具 / 毛线球 / 窝垫）。
  bool _isForegroundHit(Offset globalPos, Size screenSize) {
    // 宠物本体：命中盒随成长体型缩放（幼崽 0.88 → 究极 1.2），
    // 否则究极期最外圈 20px 点不到、幼崽期空白区却能触发部位触摸。
    final half = 100.0 * widget.petModel.growthScale;
    if ((globalPos.dx - _petX).abs() <= half &&
        (globalPos.dy - _petY).abs() <= half) {
      return true;
    }
    final layout = _roomLayout(screenSize);
    // 就餐角托盘
    if (layout.dining.inflate(6.0).contains(globalPos)) return true;
    // 猫草盆栽（左）与猫抓柱（右）
    if (Rect.fromLTWH(18.0, layout.floorTop + _kPlantTopOffset - 6.0, 76.0, 96.0)
        .contains(globalPos)) {
      return true;
    }
    if (Rect.fromLTWH(layout.scratcherPos.dx - 6.0, layout.scratcherPos.dy - 6.0, 62.0, 96.0)
        .contains(globalPos)) {
      return true;
    }
    // 暖绒圆垫（自带轻触踩奶 + 长按入眠）
    if ((globalPos.dx - layout.nestX).abs() < 85.0 &&
        (globalPos.dy - layout.nestY).abs() < 60.0) {
      return true;
    }
    // 毛线球
    if ((globalPos - Offset(_yarnX, _yarnY)).distance <= 26.0) return true;
    return false;
  }

  /// 背景手势计时器统一收口：前景开始响应时调用，避免两套状态机互抢。
  void _cancelBackgroundGestureTimers() {
    _beckonTimer?.cancel();
    _highFiveTimer?.cancel();
    _glanceTimer?.cancel();
  }

  /// 双击地板空白处：轻敲地面呼唤唤回波可 (Floor Double-Tap Calling)
  void _onFloorDoubleTap(Offset targetPos, Size screenSize) {
    if (_isDragging || _isLaserMode || _showFoodTray || _isWardrobeMode || _isActionMode) return;
    if (widget.petModel.isSleeping) {
      _showDialogueBubble('波可正在被窝里熟睡呢，轻轻摸摸头唤醒它吧~ 💤');
      return;
    }

    _vibrate('medium');
    SoundService.playPop();

    // 敲击地板处泛起微光小波纹与爪印
    _spawnParticles(targetPos, emoji: '🐾', count: 1);
    _spawnTextParticle(Offset(targetPos.dx - 22, targetPos.dy - 24), '哒哒！✨', PokoPalette.indigo_500);

    // 唤起波可敏捷小跑靠近指尖落点
    final floorTop = _roomLayout(screenSize).floorTop;
    final targetX = targetPos.dx.clamp(45.0, screenSize.width - 45.0);
    final targetY = targetPos.dy.clamp(floorTop + 20.0, screenSize.height - 85.0);

    _showDialogueBubble('来啦来啦~ 听见主人的呼唤，小跑过来啦！🐾✨', duration: const Duration(seconds: 3));
    _startWalkingTo(targetX, targetY, 'CALL_SUMMON', '来啦来啦~ 听见主人的呼唤，小跑过来啦！🐾✨');
  }

  /// 长按小窝圆垫：自动钻进被窝就寝入眠 (Cozy Nest Long-Press to Sleep)
  void _onBedLongPress(double nestX, double nestY) {
    if (widget.petModel.isSleeping) {
      _toggleBlanket();
      return;
    }
    _vibrate('medium');
    SoundService.startPurr();
    setState(() {
      _petX = nestX;
      _petY = nestY;
      _isCoveredWithBlanket = true;
      _state = 'IDLE';
    });
    widget.petModel.sleep();
    _spawnParticles(Offset(nestX, nestY - 20), emoji: '💤', count: 3);
    _showDialogueBubble('钻进温暖被窝啦~ 晚安主人，做个香甜好梦！🛌✨', duration: const Duration(seconds: 4));
  }

  /// 猫抓柱的几何中心（插画房为后墙踢脚线处立柱）。
  Offset _postCenter(Size size) {
    final roomLayout = _roomLayout(size);
    return roomLayout.scratcherPos +
        Offset(24.0, roomLayout.hasRoom ? 34.0 : 26.0);
  }

  double _lastVerticalInset = 0.0;

  /// 当前屏幕尺寸下的房间锚点（地板线 / 猫窝 / 窗户 / 串灯高度）。
  ///
  /// 有插画或实景底图时按底图换算，家具才能真正"站"在画里的地板上；
  /// 没有底图的场景沿用原来的假地板线。
  RoomLayout _roomLayout(Size size) {
    return RoomLayout.of(
      screen: size,
      habitat: widget.petModel.habitat,
      isNight: _getCircadianTheme().isNight,
      illustratedSkin: !widget.petModel.skinId.startsWith('custom:'),
      verticalInset: _lastVerticalInset,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final rawSize = mediaQuery.size;
    final screenSize = Size(
      rawSize.width > 50 ? rawSize.width : 360.0,
      rawSize.height > 50 ? rawSize.height : 780.0,
    );
    _lastScreenSize = screenSize;
    _lastVerticalInset = mediaQuery.padding.vertical;

    // 房间空间黄金分割：
    // 踢脚线与地板起始位置：在上方约 22%，给宽敞木地板留足 78% 空间
    // 房间锚点：有底图时按底图换算地板线与猫窝，没有底图时沿用假地板线
    final roomLayout = _roomLayout(screenSize);
    // 真实天气：实况接管窗外、房间色调与阳光光斑（关着时走手动氛围天象）
    final realWeather = _realWeatherEnabled ? _currentWeather : null;
    final isRealSunny = realWeather != null &&
        realWeather.isDay &&
        (realWeather.condition == WeatherCondition.clear ||
            realWeather.condition == WeatherCondition.partlyCloudy);
    final floorTop = roomLayout.floorTop;
    // 房间核心重心：萌宠专属暖绒圆垫位于中景焦点黄金位置
    final nestX = screenSize.width / 2;
    final nestY = roomLayout.nestY;

    // 首次进入时，萌宠舒适安卧于暖绒圆垫中心
    if (!_initializedPos && screenSize.width > 0) {
      _petX = nestX;
      _petY = nestY;
      _initializedPos = true;
    }

    // 萌宠允许移动的上下安全边界（扣除 SafeArea 与底部浮动栏高度，防止被底栏遮挡）
    const minSafeY = 130.0;
    final maxSafeY = math.max(minSafeY + 60.0, screenSize.height - _lastVerticalInset - 140.0);

    // 维度四：昼夜光影与氛围主题
    final circadian = _getCircadianTheme();
    final isNight = circadian.isNight;
    final habitat = widget.petModel.habitat;
    List<Color> gradientColors = circadian.colors;
    if (gradientColors.isEmpty) {
      gradientColors = const [Color(0xFF140F2D), Color(0xFF1D1742)];
    }
    if (habitat == 'neon_matrix') {
      gradientColors = const [Color(0xFF0A0F1D), Color(0xFF131D36), Color(0xFF032238)];
    } else if (habitat == 'retro_arcade') {
      gradientColors = const [PokoPalette.night_deep, PokoPalette.indigo_shadow, Color(0xFF831843), PokoPalette.amber_600];
    } else if (habitat == 'summer_beach') {
      gradientColors = isNight
          ? const [PokoPalette.glow_deep, Color(0xFF1C2541), Color(0xFF0F766E)]
          : const [PokoPalette.sky_400, PokoPalette.sky_300, PokoPalette.sky_200, PokoPalette.amber_100];
    } else if (habitat == 'zen_tatami') {
      gradientColors = isNight
          ? const [Color(0xFF1C1917), Color(0xFF292524), Color(0xFF3D3835)]
          : const [Color(0xFFFAF7F2), Color(0xFFF3ECE2), Color(0xFFE5DDD0)];
    }

    // 维度二：毛线球位于前侧宽敞开阔地板上（略偏右，错开左侧食水托盘与猫爪正中）
    if (!_yarnInitialized && screenSize.width > 0) {
      _yarnX = screenSize.width * 0.56;
      _yarnY = math.min(nestY + 135.0, screenSize.height - 120.0);
      _yarnInitialized = true;
    }

    // 2.5D 食水托盘深度排序：猫走到托盘前方时，托盘退到猫身后，避免托盘压住猫脸/耳朵
    final bool catInFrontOfDining = _petY > roomLayout.dining.top + 12.0;

    final bool hasActiveOverlay = _isWardrobeMode || _isActionMode || _showFoodTray || _isLaserMode;

    return PopScope(
      canPop: !hasActiveOverlay,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
      body: Listener(
        // ⚠️ Listener 在 SafeArea 外面，event.position 是全屏坐标，
        // 而 _petX/_petY 与房间锚点都在 SafeArea 内的 Stack 里 —— 有顶部刘海时
        // 命中盒整体上移，长按猫会误判成背景手势。统一换算到 SafeArea 局部坐标。
        onPointerDown: (event) => _onBackgroundPointerDown(
          event.localPosition - Offset(0, MediaQuery.paddingOf(context).top),
          screenSize,
        ),
        onPointerHover: (event) => _onPointerHoverOrMove(
          event.localPosition - Offset(0, MediaQuery.paddingOf(context).top),
        ),
        onPointerMove: (event) => _onPointerHoverOrMove(
          event.localPosition - Offset(0, MediaQuery.paddingOf(context).top),
        ),
        onPointerUp: (_) => _onPointerUpOrExit(),
        child: AnimatedContainer(
          duration: PokoDuration.grand,
          curve: PokoCurves.balanced,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors,
            ),
          ),
          child: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 0. 房间全景底图（卡通模式展示日系手绘插画房，写实皮肤切换实景房）
                if (RealisticRoomBackdrop.hasAssetFor(habitat))
                  Positioned.fill(
                    child: RealisticRoomBackdrop(
                      habitat: habitat,
                      isNight: isNight,
                      tiltX: _tiltX,
                      illustrated: !widget.petModel.skinId.startsWith('custom:'),
                    ),
                  ),
                // 助眠专注氛围：细雨微动粒子 (Rain ASMR Active，包裹 AnimatedBuilder 实现丝滑流动)
                if (SoundService.ambientMode == 'rain')
                  Positioned.fill(
                    child: IgnorePointer(
                      // 画笔自驱动：14 道雨丝每帧只重绘，不再重建 14 个 Container
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: RainStreakPainter(_idleAnimController),
                        ),
                      ),
                    ),
                  ),
                // 电影级房间氛围光影层（白天丁达尔光束+飘尘+柔云 / 夜晚矢量星空+月晕+萤火）
                AtmosphericLightingLayer(
                  isNight: isNight,
                  tiltX: _tiltX,
                  idleAnimation: _idleAnimController,
                  // 光束 / 月晕锚定插画真窗，并落在真实地板线上
                  windowGlass: roomLayout.windowGlass,
                  floorTop: roomLayout.floorTop,
                ),

                // 真实天气给整间屋子蒙的色调：阴雨天变暗、下雪泛冷白、雷暴会闪一下
                if (realWeather != null)
                  Positioned.fill(
                    child: WeatherRoomTint(
                      condition: realWeather.condition,
                      isDay: realWeather.isDay,
                      flashListenable: _lightningPulse,
                    ),
                  ),
                // 雷暴闪电节奏（只在实况是雷暴时启用）
                if (realWeather != null)
                  Positioned.fill(
                    child: LightningPulse(
                      enabled: realWeather.condition.isStorm,
                      onPulse: (value) => _lightningPulse.value = value,
                    ),
                  ),
                // 天象交互隐藏热区（轻点光束/星月区域触发晴空微风或星光彩蛋；双击切换纯净剧场模式）
                Positioned(
                  top: 76,
                  left: 24,
                  right: 24,
                  height: 110,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: isNight ? _onMoonTap : _onSunTap,
                    onDoubleTap: () {
                      HapticService.selection();
                      setState(() => _isImmersiveMode = !_isImmersiveMode);
                    },
                  ),
                ),

              // 0.1 房间立体景深：全景插画/实景房保留窗景天气切换、串灯与纪念拍立得互动
              //
              // 三样都按底图换算出的锚点落位：串灯挂墙顶石膏线（不再横穿插画的窗）、
              // 拍立得贴墙面空白处、窗天气直接蒙在插画自带的窗玻璃上（不再另画一扇窗）。
              if (roomLayout.hasRoom && habitat != 'zen_tatami') ...[
                Positioned(
                  top: roomLayout.ceilingY,
                  left: 18,
                  right: 18,
                  child: AnimatedOpacity(
                    opacity: _isImmersiveMode ? 0.0 : 1.0,
                    duration: PokoDuration.base,
                    child: IgnorePointer(
                      ignoring: _isImmersiveMode,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _tiltNotifier,
                        builder: (_, tilt, child) => Transform.translate(
                          offset: Offset(tilt * -6.0, 0),
                          child: child,
                        ),
                        child: FairyLightsRow(isNight: isNight, onTap: _onFairyLightsTap),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: roomLayout.polaroid.dx,
                  top: roomLayout.polaroid.dy,
                  child: AnimatedOpacity(
                    opacity: _isImmersiveMode ? 0.0 : 1.0,
                    duration: PokoDuration.base,
                    child: IgnorePointer(
                      ignoring: _isImmersiveMode,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _tiltNotifier,
                        builder: (_, tilt, child) => Transform.translate(
                          offset: Offset(tilt * -8.0, 0),
                          child: child,
                        ),
                        child: PolaroidFrame(isNight: isNight, photoAngle: _photoAngle, onTap: _onPhotoTap),
                      ),
                    ),
                  ),
                ),
                if (roomLayout.windowGlass != null)
                  IllustratedWindowWeather(
                    glass: roomLayout.windowGlass!,
                    isNight: isNight,
                    weather: _windowWeather,
                    realWeather: realWeather,
                    animation: _idleAnimController,
                    onTap: _onWindowWeatherTap,
                  ),
              ],
              if (!RealisticRoomBackdrop.hasAssetFor(habitat)) ...[
                Positioned(
                  top: floorTop,
                  left: -18,
                  right: -18,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Transform.translate(
                      offset: Offset(_tiltX * 12.0, 0),
                      child: RepaintBoundary(
                        child: HabitatFlooring(
                          habitat: habitat,
                          isNight: isNight,
                          idleAnimation: _idleAnimController,
                        ),
                      ),
                    ),
                  ),
                ),

                // 0.2~0.4 场景背景软装与家具：根据小窝场景 DIY 体系自适应呈现
                ...HabitatBackdropBuilder.buildBackdrop(
                habitat: habitat,
                isNight: isNight,
                screenSize: screenSize,
                floorTop: floorTop,
                idleAnimation: _idleAnimController,
                defaultDecorations: [
                  Positioned(
                    top: 92,
                    left: 18,
                    right: 18,
                    child: AnimatedOpacity(
                      opacity: _isImmersiveMode ? 0.0 : 1.0,
                      duration: PokoDuration.base,
                      child: IgnorePointer(
                        ignoring: _isImmersiveMode,
                        child: ValueListenableBuilder<double>(
                          valueListenable: _tiltNotifier,
                          builder: (_, tilt, child) => Transform.translate(
                            offset: Offset(tilt * -6.0, 0),
                            child: child,
                          ),
                          child: FairyLightsRow(isNight: isNight, onTap: _onFairyLightsTap),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 138,
                    left: 18,
                    child: AnimatedOpacity(
                      opacity: _isImmersiveMode ? 0.0 : 1.0,
                      duration: PokoDuration.base,
                      child: IgnorePointer(
                        ignoring: _isImmersiveMode,
                        child: ValueListenableBuilder<double>(
                          valueListenable: _tiltNotifier,
                          builder: (_, tilt, child) => Transform.translate(
                            offset: Offset(tilt * -8.0, 0),
                            child: child,
                          ),
                          child: PolaroidFrame(isNight: isNight, photoAngle: _photoAngle, onTap: _onPhotoTap),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 92,
                    left: screenSize.width / 2 - 43,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _tiltNotifier,
                      builder: (_, tilt, child) => Transform.translate(
                        offset: Offset(tilt * -10.0, 0),
                        child: child,
                      ),
                      child: FrenchArchWindow(
                        isNight: isNight,
                        windowWeather: _windowWeather,
                        windowScale: _windowScale,
                        onTap: _cycleWindowWeather,
                      ),
                    ),
                  ),
                  // ⚠️ 猫草盆栽与猫抓柱已挪到**主 Stack 的猫之后**绘制（前景层）。
                  // 原因：波可脑袋宽约 93px，而猫草盆栽只有 56px 宽，
                  // 两者一旦挨太近，猫头会把猫草整个盖住 —— 玩家根本看不见猫在啃什么。
                  // 放到前景层后，猫低头探身去啃时草叶正好搭在它嘴边，"面对猫草"才成立。
                ],
              ),
              ],

              // 维度二：飞跃弹跳的小鱼 (弧线投喂到猫咪嘴边)
              if (_fishPopping && _poppingFishPos != null)
                ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Positioned(
                    left: _poppingFishPos!.dx,
                    top: _poppingFishPos!.dy,
                    child: const IgnorePointer(
                      child: Text('🐟', style: TextStyle(fontSize: PokoFont.displayMd)),
                    ),
                  ),
                ),

              // 软装家具 4：右侧照明角 · 暖光小夜灯大范围呼吸光晕 (开灯时温暖漫反射笼罩就寝区)
              if (_isNightLampOn)
                Positioned(
                  right: -30.0,
                  top: roomLayout.lampTop - 66.0,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 260,
                      height: 260,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: NightLampGlowPainter(
                            animation: _idleAnimController,
                            isNight: isNight,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 关灯夜眠全景光影滤镜 (全屋柔和渐暗，星空与安睡氛围凸显)
              if (!_isNightLampOn)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 1.1,
                          colors: [
                            (isNight ? const Color(0xFF070417) : Colors.black).withValues(alpha: 0.44),
                            (isNight ? const Color(0xFF03010C) : Colors.black).withValues(alpha: 0.54),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // 软装家具 4：右侧照明角 · 床头猫咪小台灯 (置于右侧地板，轻触“啪嗒”拉绳开关台灯)
              Positioned(
                right: 20.0,
                top: roomLayout.lampTop,
                child: AnimatedOpacity(
                  opacity: _isWardrobeMode ? 0.0 : 1.0,
                  duration: PokoDuration.normal,
                  child: IgnorePointer(
                    ignoring: _isWardrobeMode,
                    child: KittenNightLamp(
                      blended: roomLayout.hasRoom,
                      isNight: isNight,
                      isNightLampOn: _isNightLampOn,
                      isLampSwitchDepressed: _isLampSwitchDepressed,
                      onLampTap: _onNightLampTap,
                    ),
                  ),
                ),
              ),

              // 阳光暖阳下木地板柔和光斑
              if ((realWeather != null ? isRealSunny : (_windowWeather == 0 && !isNight)))
                SunbeamPatch(nestX: nestX, nestY: nestY, idleAnimation: _idleAnimController),

              // 漂浮可互动小精灵：白天虹彩泡泡 / 夜晚萤火虫（轻戳掉落金币与亲密度）
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: (_isImmersiveMode || _isWardrobeMode || _isActionMode || _showFoodTray || _isLaserMode)
                      ? 0.0
                      : 1.0,
                  duration: PokoDuration.base,
                  child: IgnorePointer(
                    ignoring: _isImmersiveMode || _isWardrobeMode || _isActionMode || _showFoodTray || _isLaserMode,
                    child: InteractiveRoomOrbs(
                      isNight: isNight,
                      screenSize: screenSize,
                      floorTop: floorTop,
                      idleAnimation: _idleAnimController,
                      onOrbCaught: _onRoomOrbCaught,
                    ),
                  ),
                ),
              ),

              // 房间随机奇遇层（蝴蝶 / 神秘纸箱 / 波可献宝 / 窗台访客）
              RoomEventLayer(
                roomLayout: roomLayout,
                isNight: isNight,
                enabled: !_isImmersiveMode &&
                    !_isWardrobeMode &&
                    !_isActionMode &&
                    !_showFoodTray &&
                    !_isLaserMode &&
                    _canvasPlayMode == null &&
                    !widget.petModel.isSleeping,
                onEncounterAppear: _onRoomEncounterAppear,
                onEncounterTap: _onRoomEncounterTap,
              ),

              // 春日落樱轻盈飘落花瓣 (轻触化作粉红光尘消散)
              if (_windowWeather == 2)
                ...SakuraPetalsBuilder.build(
                  screenSize: screenSize,
                  idleAnimation: _idleAnimController,
                  onPetalTap: (index, x, y) {
                    SoundService.playPop();
                    _vibrate('light');
                    _spawnParticles(Offset(x + 10, y + 10), emoji: '🌸', count: 3);
                    _spawnParticles(Offset(x + 10, y + 10), emoji: '✨', count: 2);
                    _spawnTextParticle(Offset(x - 15, y - 20), '落樱轻抚 🌸+1💖', PokoPalette.rose_500);
                    widget.petModel.addIntimacy(1);
                    _showDialogueBubble('轻触飘落的樱花瓣~ 化作粉红微尘消散在风中啦！(🌸´▽`🌸)', duration: const Duration(seconds: 3));
                  },
                ),

              // 萌宠专属舒睡暖绒圆垫：全景插画/实景房自带手绘地毯，热区由 CatRugHitbox 独立提供
              if (!RealisticRoomBackdrop.hasAssetFor(habitat))
                CatRugBed(
                  nestX: nestX,
                  nestY: nestY,
                  isNight: isNight,
                  onTap: () => _onBedTap(nestX, nestY),
                ),

              // 地板粉嫩小猫爪印层 (2.5D 木地板巡视与冲刺追球时淡隐脚印)
              if (_footprints.isNotEmpty)
                ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: FootprintPainter(
                            _footprints,
                            habitat: widget.petModel.habitat,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 顶部双灵动岛浮空栏 (支持纯净沉浸剧场模式丝滑隐退)
              Positioned(
                top: 10,
                left: 14,
                right: 14,
                child: AnimatedOpacity(
                  opacity: _isImmersiveMode ? 0.0 : 1.0,
                  duration: PokoDuration.base,
                  curve: PokoCurves.standard,
                  child: IgnorePointer(
                    ignoring: _isImmersiveMode,
                    child: RepaintBoundary(
                      child: TopDualIslands(
                    petModel: widget.petModel,
                    screenSize: screenSize,
                    isNight: isNight,
                    circadianTheme: circadian,
                    isManualSky: _skyManualMode != -1,
                    ambientMode: SoundService.ambientMode,
                    onAmbientToggle: _cycleAmbientSound,
                    onIntimacyTap: _showIntimacyBondModal,
                    onSoundToggle: _toggleSound,
                    onFootprintsToggle: _toggleFootprints,
                    onSkyRhythmToggle: _cycleSkyTheme,
                    onStatTap: _onTopStatTap,
                    // 主界面减负：声音 / 白噪音 / 爪印 / 天象四个开关收进背包抽屉
                    showControls: false,
                      ),
                    ),
                  ),
                ),
              ),

              // 2.5D 深度排序：猫站在托盘前方时，托盘在猫后方绘制
              if (catInFrontOfDining)
                _buildDiningStation(roomLayout, isNight, nestX, nestY),

              // 3. 萌宠主窗体 (维度一：部位差异化触感与猫咪打呼噜；维度三：剧烈晃动眩晕；维度五：亲密连击与贴贴)
              ValueListenableBuilder<int>(
                valueListenable: _motionTick,
                builder: (context, _, __) => Positioned(
                  left: _petX - 100,
                  top: _petY - 100,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => _handleBodyPartTouch(details.localPosition, screenSize),
                    onTap: () {},
                    onDoubleTap: _onPetDoubleTap,
                    onLongPressStart: (_) => _startPeekABoo(),
                    onLongPressEnd: (_) => _finishPeekABoo(),
                    onScaleStart: (details) {
                      _baseScale = _userScale;
                      if (details.pointerCount == 1) {
                        _dragTotalDistance = 0.0;
                        _hasExceededDragThreshold = false;
                        _strokeDistance = 0.0;
                        _dragDirectionReversals = 0;
                        _lastDragDirection = 0.0;
                        _lastDragTime = DateTime.now();
                        _touchPos = details.localFocalPoint;
                      }
                    },
                    onScaleUpdate: (details) {
                      // 双指捏合无级缩放 (0.75x ~ 1.45x)
                      if (details.pointerCount >= 2) {
                        final newScale = (_baseScale * details.scale).clamp(0.75, 1.45);
                        if ((newScale - _userScale).abs() > 0.015) {
                          setState(() {
                            _userScale = newScale;
                          });
                          _vibrate('selection');
                        }
                        return;
                      }

                      // 单指拖拽与抚摸 (带位移阈值阻尼防误触)
                      final now = DateTime.now();
                      final dt = now.difference(_lastDragTime).inMilliseconds;
                      _lastDragTime = now;

                      final deltaDist = details.focalPointDelta.distance;
                      _dragTotalDistance += deltaDist;

                      // 移动超过 16 像素阈值才正式认定为悬空拖拽，彻底解决原地顺毛/揉肚子被误抓起的痛点
                      if (!_hasExceededDragThreshold && _dragTotalDistance > 16.0) {
                        _hasExceededDragThreshold = true;
                        _isDragging = true;
                        _stopRoaming();
                        // 主人把猫抓起来了，任何"对着家具"的互动都到此为止
                        _setFocusLean(false);
                        _isChasingYarn = false;
                        _isYarnFlying = false;
                        if (_state != 'DIZZY') {
                          _state = 'DANGLING';
                        }
                      }

                      // 记录拖拽速度（px/ms，平滑），松手后做抛掷惯性
                      if (_hasExceededDragThreshold && dt > 0) {
                        _dragVelocityX = _dragVelocityX * 0.6 +
                            (details.focalPointDelta.dx / dt) * 0.4;
                        _dragVelocityY = _dragVelocityY * 0.6 +
                            (details.focalPointDelta.dy / dt) * 0.4;
                      }

                      setState(() {
                        if (_hasExceededDragThreshold) {
                          _petX += details.focalPointDelta.dx;
                          _petY += details.focalPointDelta.dy;

                          // 限制萌宠不出屏幕
                          _petX = _petX.clamp(35.0, screenSize.width - 35.0);
                          _petY = _petY.clamp(minSafeY, maxSafeY);

                          _facingLeft = (details.focalPointDelta.dx < -0.8);
                          // 拎起拖拽时的物理摆锤惯性倾角（随横向拖动平滑摆动）
                          final targetDragTilt = (details.focalPointDelta.dx * 0.022).clamp(-0.24, 0.24);
                          _bodyTiltAngle = _bodyTiltAngle * 0.65 + targetDragTilt * 0.35;
                        }
                        _touchPos = details.localFocalPoint;

                        // 高频剧烈左右晃动眩晕检测 (仅在真正悬空拖拽中生效)
                        if (_hasExceededDragThreshold) {
                          final curDx = details.focalPointDelta.dx;
                          if (curDx.abs() > 4.5 && dt < 80) {
                            final dir = curDx > 0 ? 1.0 : -1.0;
                            if (_lastDragDirection != 0.0 && dir != _lastDragDirection) {
                              _dragDirectionReversals++;
                              if (_dragDirectionReversals >= 5 && _state != 'DIZZY') {
                                _state = 'DIZZY';
                                _dragDirectionReversals = 0;
                                _vibrate('heavy');
                                _spawnParticles(Offset(_petX, _petY - 45), emoji: '💫', count: 1);
                                _showDialogueBubble('哎呀呀~ 晃得波可晕乎乎啦，头顶都在转圈圈！(@_@)', duration: const Duration(seconds: 4));
                                _scheduleOneShot(const Duration(milliseconds: 3500), () {
                                  if (_state == 'DIZZY') {
                                    setState(() => _state = 'IDLE');
                                  }
                                });
                              }
                            }
                            _lastDragDirection = dir;
                          }
                        }

                        // 抚摸交互：慢速拂过累加抚摸进度，触发呼噜微震与爱心漫溢
                        if (deltaDist > 1.5 && deltaDist < 14.0) {
                          _strokeDistance += deltaDist;
                          if (_strokeDistance > 46.0) {
                            _strokeDistance = 0.0;
                            _petProgress = 1.0;
                            _vibrate('selection');
                            if (!_isPurring) {
                              _triggerPurringState(customDialogue: '呼噜噜... 好舒服呀，最喜欢主人的温柔抚摸啦~ 💕🐾');
                            }
                            final emojis = ['💕', '✨', '🌸', '🐾'];
                            final pickedEmoji = emojis[math.Random().nextInt(emojis.length)];
                            _spawnParticles(
                              Offset(_petX, _petY - 40),
                              emoji: pickedEmoji,
                              count: 1,
                            );
                          }
                        }
                      });
                    },
                    onScaleEnd: (details) {
                      _baseScale = _userScale;
                      widget.petModel.setUserScale(_userScale);
                      widget.petModel.saveToDisk();

                      final wasDragging = _hasExceededDragThreshold;
                      _dragTotalDistance = 0.0;
                      _hasExceededDragThreshold = false;

                      // 抛掷惯性：松手速度够快就先滑行一段再落地（此前松手即原地落下）
                      final throwVx = _dragVelocityX;
                      final throwVy = _dragVelocityY;
                      _dragVelocityX = 0.0;
                      _dragVelocityY = 0.0;
                      if (wasDragging &&
                          math.sqrt(throwVx * throwVx + throwVy * throwVy) > 0.35) {
                        setState(() {
                          _isDragging = false;
                          _touchPos = null;
                          _petProgress = 0.0;
                          _dragDirectionReversals = 0;
                          _bodyTiltAngle = 0.0;
                          if (_state != 'DIZZY') _state = 'DANGLING';
                        });
                        _startThrowGlide(throwVx, throwVy, screenSize);
                        return;
                      }

                      setState(() {
                        _isDragging = false;
                        _touchPos = null;
                        _petProgress = 0.0;
                        _dragDirectionReversals = 0;
                        _bodyTiltAngle = 0.0;

                        if (!wasDragging) {
                          if (_state == 'DANGLING') _state = 'IDLE';
                          return;
                        }

                        // 拖放于暖绒圆垫中心时，直接触发幸福踩奶特技
                        if ((_petX - nestX).abs() < 42.0 && (_petY - nestY).abs() < 42.0) {
                          _onBedTap(nestX, nestY);
                          return;
                        }

                        // 落点交互：把猫拖到食碗 / 水碗 / 罐头上，直接触发对应行为。
                        //
                        // ⚠️ 必须排在「贴边探头」之前：插画房食碗离左边缘只有 40px，
                        // 先判贴边的话，把猫放到食碗上永远只会探头偷看。
                        // 也必须取**最近**的那一个：食碗与水碗中心只隔 47px，
                        // 两个判定半径都给 70px 的话，水碗落点永远被食碗分支抢走。
                        final dropLayout = _roomLayout(screenSize);
                        final dropPos = Offset(_petX, _petY);
                        final foodDist = (dropPos - dropLayout.foodSpot).distance;
                        final waterDist = (dropPos - dropLayout.waterSpot).distance;
                        final canDist = (dropPos - dropLayout.canSpot).distance;
                        final postCenter = _postCenter(screenSize);
                        final postDist = (dropPos - postCenter).distance;
                        final nearest = math.min(math.min(foodDist, waterDist), canDist);

                        if (nearest < 40.0 && nearest <= postDist) {
                          if (nearest == waterDist) {
                            _startDrinkingWater(nestY);
                          } else if (nearest == canDist) {
                            _onCanSummonTap(nestX, nestY);
                          } else {
                            _popFishFromBowl(nestX, nestY);
                            _showDialogueBubble('把小猫放到食碗边~ 弹一条小鲜鱼出来！🐟🥣');
                          }
                          return;
                        }
                        if (postDist < 55.0) {
                          _onScratcherTap(false);
                          return;
                        }

                        // 贴边探头偷看判定 (靠屏幕边缘 < 50px 自动贴边)
                        if (_petX < 55) {
                          _state = 'PEEK_LEFT';
                          _petX = 35;
                          _showDialogueBubble('探头偷看~ 主人在看什么呀？👀');
                          return;
                        } else if (_petX > screenSize.width - 55) {
                          _state = 'PEEK_RIGHT';
                          _petX = screenSize.width - 35;
                          _showDialogueBubble('探头偷看~ 报告主人，屏幕右侧安全！🐾');
                          return;
                        }

                        // 拖拽释放平稳平滑着陆，回归自然待机状态
                        if (_state != 'DIZZY') {
                          _state = 'IDLE';
                          _squishController.forward(from: 0.0);
                          _vibrate('light');
                          _spawnParticles(Offset(_petX, _petY + 28), emoji: '💨', count: 2);
                          _spawnParticles(Offset(_petX, _petY + 28), emoji: '🐾', count: 2);
                        }
                      });
                    },
                    child: AnimatedBuilder(
                      animation: _petAnimations,
                      builder: (context, child) {
                        final customPack = SkinPackService.getPack(widget.petModel.skinId);
                        // 2.5D 房间纵深近大远小透视：走近前景地毯略放大，走向背景沙发/猫爬架自然缩小
                        final depthT = ((_petY - floorTop) /
                                math.max(1.0, screenSize.height - floorTop - 110.0))
                            .clamp(0.0, 1.0);
                        final depthScale = 0.86 + depthT * 0.22;
                        final tilt = customPack != null ? _bodyTiltAngle * 0.55 : _bodyTiltAngle;
                        // 成长阶段体型（幼崽 0.88 → 究极 1.2）
                        final growth = widget.petModel.growthScale;
                        final sx = (customPack != null
                                ? 1.0 + (_squishScaleX.value - 1.0) * 0.5
                                : _squishScaleX.value * depthScale) *
                            growth;
                        final sy = (customPack != null
                                ? 1.0 + (_squishScaleY.value - 1.0) * 0.5
                                : _squishScaleY.value * depthScale) *
                            growth;
                        return Transform.rotate(
                          angle: tilt,
                          child: Transform.scale(
                            scaleX: sx,
                            scaleY: sy,
                            child: RepaintBoundary(
                              child: Builder(
                                builder: (context) {
                                  // 状态一变就重新计时，动作永远从「预备」开始播
                                  if (_state != _lastPaintedState) {
                                    _lastPaintedState = _state;
                                    _stateStartAnimTime = _animTime;
                                  }
                                  if (customPack != null) {
                                    final lookTarget = (_isYarnFlying || _isYarnDragging)
                                        ? Offset(_yarnX - _petX, _yarnY - _petY)
                                        : (_touchPos ?? _lookTargetPos);
                                    return CustomSkinPetView(
                                      pack: customPack,
                                      petModel: widget.petModel,
                                      state: _state,
                                      animTime: _animTime,
                                      facingLeft: _facingLeft,
                                      isPurring: _isPurring,
                                      isNight: isNight,
                                      lookOffset: lookTarget,
                                      // 外层 Transform.scale 已经乘过成长体型了，
                                      // 这里再乘一次会变成 growth²（究极期 1.44 倍）。
                                      userScale: _userScale,
                                      depthScale: depthScale,
                                      // 照片皮肤跟着昼夜与天气调色，不再永远"贴纸白"
                                      weatherDim: realWeather?.condition.lightDim ?? 0.0,
                                    );
                                  }
                                  return CustomPaint(
                                    size: const Size(200, 200),
                                    painter: PetPainter(
                                      model: widget.petModel,
                                      animTime: _animTime,
                                      stateElapsed: _animTime - _stateStartAnimTime,
                                      state: _state,
                                      touchPos: (_isYarnFlying || _isYarnDragging)
                                          ? Offset(_yarnX - _petX, _yarnY - _petY)
                                          : (_touchPos ?? _lookTargetPos),
                                      facingLeft: _facingLeft,
                                      petProgress: _petProgress,
                                      isPurring: _isPurring,
                                      twitchEar: _twitchEar,
                                      isHunting: (_isLaserMode || _isChasingYarn || _state == 'PLAY_YARN' || _state == 'CATCH_MOUSE' || _draggingFoodPos != null || _showFoodTray || (widget.petModel.hunger < 50 && _state == 'IDLE')),
                                      isTailPuffed: _isTailPuffed,
                                      isAirplaneEars: _isAirplaneEars,
                                      isBlep: _isBlep,
                                      isSlowBlink: _isSlowBlink,
                                      winkEye: _winkEye,
                                      isNight: isNight,
                                      userScale: _userScale,
                                      tiltX: _tiltX,
                                      focusLean: _focusController.value,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // 软装家具 1 / 2（前景层）：猫草盆栽与猫抓柱
              //
              // ⚠️ 必须画在**猫之后**。波可脑袋宽约 93px，猫草盆栽只有 56px 宽，
              // 两者挨在一起时，猫头会把猫草整个盖住 —— 玩家根本看不见猫在啃什么，
              // "面对猫草"自然也就无从谈起。放到前景层后，猫低头探身去啃时，
              // 草叶正好搭在它嘴边，互动关系一眼可辨。
              // （与「软装家具 3 食盆」的既有分层约定保持一致：落地家具走前景。）
              Positioned(
                left: 24.0,
                top: floorTop + _kPlantTopOffset,
                child: AnimatedOpacity(
                  opacity: _isWardrobeMode ? 0.0 : 1.0,
                  duration: PokoDuration.normal,
                  child: IgnorePointer(
                    ignoring: _isWardrobeMode,
                    child: CatGrassPlanter(
                      isNight: isNight,
                      plantTilt: _plantTilt,
                      onTap: _onPlantTap,
                      blended: roomLayout.hasRoom,
                      idleAnimation: _idleAnimController,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: roomLayout.scratcherPos.dx,
                top: roomLayout.scratcherPos.dy,
                child: AnimatedOpacity(
                  opacity: _isWardrobeMode ? 0.0 : 1.0,
                  duration: PokoDuration.normal,
                  child: IgnorePointer(
                    ignoring: _isWardrobeMode,
                    child: CatScratchingPost(
                      isNight: isNight,
                      postWiggle: _postWiggle,
                      onTap: _onScratcherTap,
                      blended: roomLayout.hasRoom,
                    ),
                  ),
                ),
              ),

              // 暖绒圆垫前侧轻触响应区 (位于圆垫前缘，零遮挡猫爪，支持轻触圆垫触发幸福踩奶，长按一键入眠)
              CozyCatRug(
                nestX: nestX,
                nestY: nestY,
                onTap: () => _onBedTap(nestX, nestY),
                onLongPress: () => _onBedLongPress(nestX, nestY),
              ),

              // 软装家具 3：左侧就餐角 · 萌宠三联食水一体托盘（猫在托盘后方时绘于前景）
              if (!catInFrontOfDining)
                _buildDiningStation(roomLayout, isNight, nestX, nestY),

              // 暖绒舒睡圆垫小被子 (随呼吸起伏，支持盖被被与掀被被微互动，换装模式自动淡出)
              CoveredBlanket(
                nestX: nestX,
                nestY: nestY,
                petX: _petX,
                petY: _petY,
                screenWidth: screenSize.width,
                isNight: isNight,
                isCoveredWithBlanket: _isCoveredWithBlanket,
                idleAnimation: _idleAnimController,
                isWardrobeMode: _isWardrobeMode,
                onToggleBlanket: _toggleBlanket,
                onBlanketTap: () {
                  SoundService.startPurr();
                  _vibrate('light');
                  _spawnParticles(Offset(_petX, _petY - 20), emoji: '💤', count: 3);
                  final sleepyQuotes = [
                    '呼呜... (梦话) 最喜欢主人了... 💤',
                    '被窝里好暖和好舒服，呼噜噜... (˘ω˘)🛌',
                    '再睡五分钟嘛主人... 翻个身把小爪子缩进被窝~ 🐾',
                  ];
                  _showDialogueBubble(sleepyQuotes[math.Random().nextInt(sleepyQuotes.length)]);
                },
              ),

              // 维度二：开阔活动地板：实体物理毛线球 (在猫咪扑玩期间隐藏外部球，玩耍结束后恢复在猫爪旁)
              if (_state != 'PLAY_YARN')
                ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Positioned(
                    key: const ValueKey('floor_yarn_ball'),
                    left: _yarnX - 22,
                    top: _yarnY - 22,
                    child: YarnBallWidget(
                      rollAngle: _yarnRollAngle,
                      isNight: isNight,
                      isFlying: _isYarnFlying,
                      onTap: () {
                        SoundService.playPop();
                        _vibrate('medium');
                        widget.petModel.recordQuestProgress('play_1');
                        _yarnBatCount = 0; // 重置拍球计数
                        final rnd = math.Random();
                        final vx = (rnd.nextDouble() * 10.0 + 4.0) * (rnd.nextBool() ? 1.0 : -1.0);
                        final vy = -(rnd.nextDouble() * 9.0 + 7.0);
                        setState(() {
                          _isYarnFlying = true;
                          _isChasingYarn = true;
                          _yarnVx = vx;
                          _yarnVy = vy;
                        });
                        _ensureParticleTimer();
                        _spawnParticles(Offset(_yarnX, _yarnY), emoji: '🧶', count: 3);
                      },
                      onPanStart: (details) {
                        setState(() {
                          _isYarnDragging = true;
                          _isYarnFlying = false;
                          _isChasingYarn = false;
                          _yarnVx = 0.0;
                          _yarnVy = 0.0;
                          _yarnBatCount = 0;
                        });
                      },
                      onPanUpdate: (details) {
                        setState(() {
                          _yarnX += details.delta.dx;
                          _yarnY += details.delta.dy;
                          _yarnRollAngle += details.delta.dx * 0.08;
                          _yarnX = _yarnX.clamp(20.0, screenSize.width - 20.0);
                          _yarnY = _yarnY.clamp(80.0, screenSize.height - 100.0);
                        });
                      },
                      onPanEnd: (details) {
                        final rawVx = details.velocity.pixelsPerSecond.dx / 60.0;
                        final rawVy = details.velocity.pixelsPerSecond.dy / 60.0;
                        final vx = rawVx.clamp(-18.0, 18.0);
                        final vy = rawVy.clamp(-22.0, 18.0);
                        setState(() {
                          _isYarnDragging = false;
                          _isYarnFlying = true;
                          _isChasingYarn = true;
                          _yarnVx = vx;
                          _yarnVy = vy;
                        });
                        _ensureParticleTimer();
                      },
                    ),
                  ),
                ),

              // 维度五：亲密连击 Combo 胶囊徽章
              if (_petCombo >= 2)
                ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Positioned(
                    left: _petX - 60,
                    top: _petY - 125,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [PokoPalette.pink_500, PokoPalette.rose_500],
                          ),
                          borderRadius: BorderRadius.circular(PokoRadius.md),
                          boxShadow: [
                            BoxShadow(
                              color: PokoPalette.rose_500.withValues(alpha: 0.32),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          _petCombo >= 5 ? '🔥 MAX COMBO x$_petCombo' : '💖 COMBO x$_petCombo',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: PokoFont.caption,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 维度五：高连击满屏粉嫩微光光晕边框
              if (_petCombo >= 3)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: PokoPalette.rose_500.withValues(alpha: 0.2),
                          width: 4.5,
                        ),
                      ),
                    ),
                  ),
                ),

              // 维度五：屏幕贴贴粉嫩肉垫印 🐾 与点击擦除
              if (_hasGlassPawPrints) ...[
                for (final paw in _pawPrints)
                  Positioned(
                    left: paw.dx - 28,
                    top: paw.dy - 28,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 0.8,
                        child: Transform.rotate(
                          angle: paw.dx < screenSize.width / 2 ? -0.15 : 0.15,
                          child: const Text('🐾', style: TextStyle(fontSize: 46)),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: screenSize.height * 0.38 + 72,
                  child: Center(
                    child: BouncyTouchFeedback(
                      scaleDown: 0.97,
        onTap: () {
                        setState(() {
                          _hasGlassPawPrints = false;
                          _pawPrints = [];
                        });
                        _spawnParticles(
                          Offset(screenSize.width / 2, screenSize.height * 0.38 + 30),
                          emoji: '🫧',
                          count: 6,
                        );
                        _vibrate('light');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(PokoRadius.md),
                          border: Border.all(color: PokoPalette.pink_200, width: 1.2),
                          boxShadow: [
                            BoxShadow(
                              color: PokoPalette.pink_500.withValues(alpha: 0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('🫧', style: TextStyle(fontSize: PokoFont.body)),
                            SizedBox(width: 4),
                            Text(
                              '点击屏幕擦掉小猫肉垫印',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                color: Color(0xFFBE185D),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],

              // 4. 浮空特效粒子层 (温润微光、柔和心芒与文字飘升)
              //
              // 粒子是逐帧飘升的，所以这里由 _motionTick 局部驱动：
              // 粒子层自己重建即可，不必为此重建整棵组件树。
              Positioned.fill(
                child: ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (_touchLights.isNotEmpty)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: TouchLightOverlayPainter(
                                points: _touchLights,
                                isNight: isNight,
                              ),
                            ),
                          ),
                        ),
                      for (final p in _particles)
                        Positioned(
                          key: p.id,
                          left: p.position.dx - (p.fontSize / 2),
                          top: p.position.dy - (p.fontSize / 2),
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: (1.0 - math.pow(p.progress, 1.2)).clamp(0.0, 1.0),
                              child: Transform.scale(
                                scale: p.progress < 0.25
                                    ? (0.7 + p.progress * 1.4)
                                    : (1.05 - (p.progress - 0.25) * 0.25),
                                child: p.shape != null
                                    ? CustomPaint(
                                        size: Size(p.fontSize, p.fontSize),
                                        painter: _VectorParticlePainter(
                                          shape: p.shape!,
                                          color: p.color ?? PokoPalette.pink_400,
                                        ),
                                      )
                                    : Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: PokoPalette.slate_900.withValues(alpha: 0.72),
                                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                                          border: Border.all(
                                            color: (p.color ?? PokoPalette.sky_400).withValues(alpha: 0.55),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Text(
                                          p.text,
                                          style: TextStyle(
                                            fontSize: p.fontSize,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 5. 对话气泡 (层级在萌宠之上，永不遮挡，智能防越界，夜晚自适应柔和星空底色)
              if (_showDialogue)
                SmartDialogueBubble(
                  screenSize: screenSize,
                  isNight: isNight,
                  petX: _petX,
                  petY: _petY,
                  showFoodTray: _showFoodTray,
                  currentDialogue: _currentDialogue,
                  onTap: _onDialogueBubbleTap,
                ),

              // 空白画布轻触自动收起换装/绝活滑轨坞
              if (_isWardrobeMode || _isActionMode)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      setState(() {
                        _isWardrobeMode = false;
                        _isActionMode = false;
                      });
                    },
                  ),
                ),

              // 趣味激光笔追光交互层 (全屏指尖拖拽驱动激光红点与猫咪飞扑)
              if (_isLaserMode) ...[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanDown: (details) {
                      setState(() {
                        _laserPos = details.localPosition;
                      });
                    },
                    onPanUpdate: (details) {
                      setState(() {
                        _laserPos = details.localPosition;
                      });
                    },
                  ),
                ),
                if (_laserPos != null)
                  ValueListenableBuilder<int>(
                    valueListenable: _motionTick,
                    builder: (context, _, __) => Positioned(
                      left: _laserPos!.dx - 18,
                      top: _laserPos!.dy - 18,
                      child: IgnorePointer(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    PokoPalette.red_500.withValues(alpha: 0.55),
                                    PokoPalette.red_500.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              width: 14,
                              height: 14,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF2442),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: PokoPalette.red_500,
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 76,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: PokoTapTarget(
                      semanticLabel: '停止激光笔逗猫',
                      onTap: _stopLaserChase,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF991B1B).withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(PokoRadius.lg),
                          border: Border.all(color: PokoPalette.red_400, width: 1.2),
                          boxShadow: [
                            BoxShadow(
                              color: PokoPalette.red_500.withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('🔴', style: TextStyle(fontSize: PokoFont.small)),
                            SizedBox(width: 6),
                            Text(
                              '激光笔逗猫中 · 点击收起',
                              style: TextStyle(
                                fontSize: PokoFont.small,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.close_rounded, color: Colors.white, size: 14),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              // 浮空拖拽零食渲染层 (跟随手指移动)
              if (_draggingFoodPos != null)
                _buildDraggingFoodOverlay(),

              // 6. 底部交互控制：常态下三灵动胶囊；进入对应模式呈现画布级无遮挡点播坞/换装坞/投喂坞 (固定稳定渲染，杜绝任何跳动)
              if (_canvasPlayMode == _CanvasPlayMode.featherWand)
                FeatherWandOverlay(
                  isNight: isNight,
                  petPosition: Offset(_petX, _petY),
                  screenSize: screenSize,
                  onWandFeatherMove: (featherPos, active) {
                    _lookTargetPos = featherPos - Offset(_petX, _petY);
                    if (active) {
                      final dx = featherPos.dx - _petX;
                      final targetY = (featherPos.dy + 42.0)
                          .clamp(floorTop + 26.0, screenSize.height - 96.0);
                      _facingLeft = dx < 0;
                      if (dx.abs() > 16) {
                        _petX = (_petX + dx.sign * math.min(dx.abs() * 0.08, 4.2))
                            .clamp(42.0, screenSize.width - 42.0);
                      }
                      final dy = targetY - _petY;
                      if (dy.abs() > 10) {
                        _petY = (_petY + dy.sign * math.min(dy.abs() * 0.06, 2.8))
                            .clamp(floorTop + 26.0, screenSize.height - 96.0);
                      }
                      if (_state != 'HAPPY_SPIN' && _state != 'PLAY_YARN') {
                        final desired = dx.abs() > 80 ? 'SPRINT' : (dx.abs() > 14 ? 'WALK' : 'IDLE');
                        if (_state != desired) _state = desired;
                      }
                      _motionTick.value++;
                    } else if (_state == 'WALK' || _state == 'SPRINT') {
                      _state = 'IDLE';
                      _motionTick.value++;
                    }
                  },
                  onPounce: (pos, combo) {
                    _playAction(combo >= 4 ? 'HAPPY_SPIN' : 'PLAY_YARN');
                    _squishController.forward(from: 0.0);
                    _spawnParticles(pos, emoji: '✨', count: 4);
                    if (combo >= 3 && combo % 3 == 0) {
                      SoundService.playMeow(tone: MeowTone.short);
                    }
                    if (combo >= 2) {
                      _spawnTextParticle(
                        Offset(_petX - 30, _petY - 62),
                        '扑跃连击 x$combo!',
                        PokoPalette.pink_500,
                      );
                    }
                  },
                  onClose: (catches, maxCombo) {
                    setState(() {
                      _canvasPlayMode = null;
                      _lookTargetPos = null;
                      _state = 'IDLE';
                    });
                    if (catches > 0) {
                      final coins = math.min(35, 5 + catches * 3 + maxCombo * 2);
                      final exp = (catches * 4 + maxCombo * 3).toDouble();
                      widget.petModel.coins += coins;
                      widget.petModel.addExp(exp);
                      widget.petModel.addIntimacy(math.min(10, 2 + catches));
                      _stats.recordPlay();
                      _recordImmersion('wand');
                      _spawnTextParticle(
                        Offset(_petX - 40, _petY - 66),
                        '+$coins🪙 +${exp.toInt()}EXP',
                        PokoPalette.amber_500,
                      );
                      _showDialogueBubble('哇！一共扑中 $catches 次（最高连击 x$maxCombo），超开心~ 🪶');
                    } else {
                      _showDialogueBubble('收好羽毛逗猫棒啦，下次再陪我玩哦~ 🐾');
                    }
                  },
                )
              else if (_canvasPlayMode == _CanvasPlayMode.bubbleBath)
                BubbleBathOverlay(
                  isNight: isNight,
                  petPosition: Offset(_petX, _petY),
                  onScrubTick: () {
                    _squishController.forward(from: 0.0);
                    if (!_isPurring) {
                      _isPurring = true;
                      SoundService.startPurr();
                      _motionTick.value++;
                    }
                    _scheduleStopPurr(const Duration(milliseconds: 1400));
                  },
                  onStageChanged: (stage) {
                    if (stage == 2) {
                      SoundService.stopPurr();
                      _isPurring = false;
                      _playAction('HAPPY_SPIN');
                    }
                  },
                  onComplete: ({required manualScrub}) {
                    SoundService.stopPurr();
                    _isPurring = false;
                    widget.petModel.wash();
                    final bonusCoins = manualScrub ? 18 : 6;
                    widget.petModel.coins += bonusCoins;
                    if (manualScrub) {
                      widget.petModel.addIntimacy(4);
                    }
                    _recordImmersion('bath');
                    setState(() => _canvasPlayMode = null);
                    _playAction('WASH_FACE');
                    _spawnParticles(Offset(_petX, _petY - 26), emoji: '🫧', count: 8);
                    _spawnTextParticle(
                      Offset(_petX - 38, _petY - 66),
                      '香喷喷 +$bonusCoins🪙',
                      PokoPalette.sky_500,
                    );
                    _showDialogueBubble(
                      manualScrub
                          ? '亲手搓完泡泡澡浑身香喷喷的，毛发都在发光呢~ 🫧✨'
                          : '快速洗香香啦！下次亲手搓泡泡还有额外金币哦~ 🫧',
                    );
                  },
                  onCancel: () {
                    SoundService.stopPurr();
                    _isPurring = false;
                    setState(() {
                      _canvasPlayMode = null;
                      _state = 'IDLE';
                    });
                  },
                )
              else if (_canvasPlayMode == _CanvasPlayMode.fishCatch)
                FishCatchOverlay(
                  isNight: isNight,
                  floorY: _petY,
                  initialPetX: _petX,
                  bestScore: _immersion.bestFishScore,
                  onMovePetX: (x, facingLeft) {
                    if ((x - _petX).abs() > 1.5 &&
                        _state != 'EATING' &&
                        _state != 'DIZZY' &&
                        _state != 'HAPPY_SPIN') {
                      _state = 'WALK';
                    }
                    _petX = x;
                    _facingLeft = facingLeft;
                    _motionTick.value++;
                  },
                  onCatchItem: (pos, emoji, delta, combo) {
                    _squishController.forward(from: 0.0);
                    if (delta < 0) {
                      _playAction('DIZZY');
                    } else if (combo >= 5 && combo % 5 == 0) {
                      _playAction('HAPPY_SPIN');
                    } else {
                      _playAction('EATING');
                    }
                    _spawnTextParticle(
                      pos + const Offset(-18, -22),
                      delta > 0 ? '+$delta $emoji' : '$emoji -1',
                      delta > 0 ? PokoPalette.amber_500 : PokoPalette.red_500,
                    );
                  },
                  onRoundFinish: (score, maxCombo) {
                    _immersion.updateBestFishScore(score);
                    final coins = math.max(5, math.min(45, score * 2 + maxCombo));
                    final exp = math.max(8.0, score * 2.5);
                    widget.petModel.coins += coins;
                    widget.petModel.addExp(exp);
                    widget.petModel.addIntimacy(math.min(10, 2 + score ~/ 3));
                    _stats.recordPlay();
                    _recordImmersion('fish_game');
                    setState(() => _state = 'IDLE');
                  },
                  onClose: () {
                    setState(() {
                      _canvasPlayMode = null;
                      _state = 'IDLE';
                    });
                  },
                )
              else if (_isWardrobeMode)
                LiveWardrobeDock(
                  petModel: widget.petModel,
                  isNight: isNight,
                  wardrobeTab: _wardrobeTab,
                  onTabChanged: (tab) {
                    setState(() {
                      _wardrobeTab = tab;
                      if (tab < 6) _lastCatSlotTab = tab;
                    });
                  },
                  onSkinSelected: (skinId) {
                    if (widget.petModel.enableHaptics) HapticService.light();
                    setState(() {
                      widget.petModel.setSkin(skinId);
                    });
                    _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 3);
                  },
                  onDecorationSelected: (slot, itemId) {
                    setState(() {
                      widget.petModel.setDecoration(slot, itemId);
                    });
                    _spawnParticles(Offset(_petX, _petY - 20), emoji: '🎀', count: 3);
                  },
                  onHabitatSelected: (habitatId, icon) {
                    if (widget.petModel.enableHaptics) HapticService.light();
                    setState(() {
                      widget.petModel.setHabitat(habitatId);
                    });
                    _spawnParticles(Offset(_petX, _petY - 20), emoji: icon, count: 3);
                  },
                  onGachaTap: _openGachaBottomSheet,
                  onClose: () {
                    _vibrate('light');
                    setState(() => _isWardrobeMode = false);
                  },
                  onShowDialogue: (msg) => _showDialogueBubble(msg),
                )
              else if (_isActionMode)
                LiveActionDock(
                  isNight: isNight,
                  currentState: _state,
                  actions: ActionDialog.actions,
                  onActionSelected: (actionId) {
                    // 只有用户在绝活点播台亲手点的才记「才艺」——
                    // 波可自己待机时的小动作不该算进统计里。
                    _playAction(actionId, playerTriggered: true);
                    _stats.recordPlay();
                    _checkAchievementUnlocks();
                  },
                  onMinigameTap: _openMinigameSheet,
                  onClose: () {
                    _vibrate('light');
                    setState(() => _isActionMode = false);
                  },
                )
              else if (_showFoodTray)
                // ⚠️ 喂食托盘是唯一会显示**饥饿精确数值**的地方。
                // 用 ListenableBuilder 让它自己监听模型 —— 这样数值每秒变化时
                // 只重建这一个小部件，而不是拖着上面 1270 行的整棵树一起重建。
                ListenableBuilder(
                  listenable: widget.petModel,
                  builder: (context, _) => LiveFeedingDock(
                    isNight: isNight,
                    currentHunger: widget.petModel.hunger,
                    isFull: widget.petModel.isFull,
                    foodMenu: PetModel.foodMenu,
                    onFoodTap: (id, name, icon, hunger, intimacyGain) {
                      _vibrate('light');
                      _facingLeft = roomLayout.foodSpot.dx < _petX;
                      _draggingFoodId = id;
                      _draggingFoodName = name;
                      _draggingFoodIcon = icon;
                      _draggingFoodPos = Offset(_petX, _petY - 20);
                      _finishDragToFeed(hunger, intimacyGain);
                      if (!widget.petModel.isSleeping && !widget.petModel.isFull) {
                        _playAction('EATING');
                      }
                      _spawnParticles(_draggingFoodPos!, emoji: icon, count: 4);
                    },
                    onFoodPanStart: (id, name, icon, details) {
                      setState(() {
                        _draggingFoodId = id;
                        _draggingFoodName = name;
                        _draggingFoodIcon = icon;
                        _draggingFoodPos = details.globalPosition;
                        _lookTargetPos = _draggingFoodPos! - Offset(_petX, _petY);
                      });
                      _vibrate('selection');
                    },
                    onFoodPanUpdate: (details) {
                      setState(() {
                        _draggingFoodPos = details.globalPosition;
                        _lookTargetPos = _draggingFoodPos! - Offset(_petX, _petY);
                      });
                    },
                  onFoodPanEnd: (hunger, intimacyGain) {
                    _finishDragToFeed(hunger, intimacyGain);
                  },
                  onClose: () {
                    _vibrate('light');
                    setState(() => _showFoodTray = false);
                  },
                  ),
                )
              else if (!_isImmersiveMode && _canvasPlayMode == null)
                BottomFloatingBar(
                  isNight: isNight,
                  onBackpackTap: () => _openBackpackDrawer(isNight),
                  onWardrobeTap: () {
                    _idleSeconds = 0;
                    _isRoaming = false;
                    _targetWalkX = null;
                    SoundService.playClick();
                    _vibrate('light');
                    setState(() {
                      _isWardrobeMode = true;
                      _isActionMode = false;
                      _wardrobeTab = _lastCatSlotTab;
                    });
                    _spawnParticles(Offset(_petX, _petY - 20), emoji: '👗', count: 3);
                    _showDialogueBubble('装扮小窝已就绪！自由搭配猫咪穿戴与 5 大家园主题全屏房间~ ✨', duration: const Duration(seconds: 4));
                  },
                  onActionTap: () {
                    _idleSeconds = 0;
                    _isRoaming = false;
                    _targetWalkX = null;
                    SoundService.playClick();
                    _vibrate('light');
                    setState(() {
                      _isActionMode = true;
                      _isWardrobeMode = false;
                    });
                    _spawnParticles(Offset(_petX, _petY - 20), emoji: '✨', count: 3);
                    _showDialogueBubble('专属绝活点播台已就绪！点选下方任意绝活，看波可大展身手~ 🎭✨', duration: const Duration(seconds: 4));
                  },
                  onVoiceChatTap: _openAiVoiceChatDialog,
                ),

              // 低精力困意提示微胶囊（仅精力 < 25% 且未入睡时轻浮在波可右上方，点击一键哄睡）
              if (widget.petModel.energy < 25 &&
                  !widget.petModel.isSleeping &&
                  _canvasPlayMode == null &&
                  !_isWardrobeMode &&
                  !_isActionMode &&
                  !_showFoodTray &&
                  !_isLaserMode &&
                  !_isImmersiveMode)
                ValueListenableBuilder<int>(
                  valueListenable: _motionTick,
                  builder: (context, _, __) => Positioned(
                    left: (_petX + 36).clamp(16.0, math.max(16.0, screenSize.width - 78)),
                    top: (_petY - 82).clamp(108.0, math.max(108.0, screenSize.height - 160)),
                    child: BouncyTouchFeedback(
                      scaleDown: 0.92,
                      onTap: () => _onTopStatTap('energy'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: (isNight ? PokoPalette.night_surface : PokoPalette.rose_50)
                              .withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(PokoRadius.pill),
                          border: Border.all(
                            color: PokoPalette.rose_300,
                            width: 1.0,
                          ),
                          boxShadow: PokoShadow.soft(PokoPalette.rose_500),
                        ),
                        child: Text(
                          '💤 困困',
                          style: TextStyle(
                            fontSize: PokoFont.tiny,
                            fontWeight: FontWeight.bold,
                            color: isNight ? PokoPalette.rose_200 : PokoPalette.rose_600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 6.8 波可小心愿 & 探险状态轻量悬浮条（专注计时运行时内联至同行左侧）
              if (!_isImmersiveMode &&
                  !_isWardrobeMode &&
                  !_isActionMode &&
                  !_showFoodTray &&
                  !_isLaserMode &&
                  _canvasPlayMode == null)
                AnimatedBuilder(
                  animation: _focusTimer,
                  builder: (context, _) {
                    final showFocus =
                        _focusTimer.isRunning || _focusTimer.isCompleted;
                    return WishQuestHud(
                      immersion: _immersion,
                      isNight: isNight,
                      focusTimerVisible: showFocus,
                      focusClockText: showFocus
                          ? (_focusTimer.isCompleted
                              ? '完成啦'
                              : _focusTimer.clockText)
                          : null,
                      focusCompleted: _focusTimer.isCompleted,
                      onFocusTap: _openFocusSheet,
                      onWishTap: (wish) =>
                          _jumpToImmersionAction(wish.actionKey),
                      onOpenQuests: _openDailyQuestSheet,
                      onOpenExpedition: _openExpeditionSheet,
                    );
                  },
                ),

              // 6.9 专注计时悬浮胶囊：仅在小心愿条隐藏时单独挂在左上角，
              // 避免重复渲染或形成第二行遮挡拍立得。
              if (!(!_isImmersiveMode &&
                  !_isWardrobeMode &&
                  !_isActionMode &&
                  !_showFoodTray &&
                  !_isLaserMode &&
                  _canvasPlayMode == null))
                AnimatedBuilder(
                  animation: _focusTimer,
                  builder: (context, _) {
                    if (!_focusTimer.isRunning && !_focusTimer.isCompleted) {
                      return const SizedBox.shrink();
                    }
                    final t = context.poko(isNight);
                    return Positioned(
                      top: _isImmersiveMode ? 12 : 76,
                      left: 14,
                      child: BouncyTouchFeedback(
                        key: const ValueKey('focus_timer_hud_pill'),
                        scaleDown: 0.92,
                        onTap: _openFocusSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (isNight ? t.surface : PokoPalette.cream)
                                .withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(PokoRadius.pill),
                            border: Border.all(
                              color: (_focusTimer.isCompleted
                                      ? PokoPalette.emerald_400
                                      : PokoPalette.amber_400)
                                  .withValues(alpha: 0.85),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (isNight
                                        ? PokoTokens.night.shadow
                                        : PokoPalette.amber_900)
                                    .withValues(alpha: 0.12),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _focusTimer.isCompleted ? '✨' : '⏳',
                                style: const TextStyle(fontSize: PokoFont.tiny),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                _focusTimer.isCompleted
                                    ? '完成啦'
                                    : _focusTimer.clockText,
                                style: TextStyle(
                                  fontSize: PokoFont.tiny,
                                  fontWeight: FontWeight.bold,
                                  color: isNight
                                      ? PokoPalette.amber_200
                                      : PokoPalette.amber_900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),

              // 8. 纯净沉浸剧场模式微按钮（一键收起/恢复四周控件，把全屏光影小窝还给波可）
              if (!_isWardrobeMode &&
                  !_isActionMode &&
                  !_showFoodTray &&
                  !_isLaserMode &&
                  _canvasPlayMode == null)
                Positioned(
                  right: 16,
                  top: _isImmersiveMode ? 12 : 76,
                  child: BouncyTouchFeedback(
                    key: const ValueKey('immersive_mode_toggle'),
                    scaleDown: 0.90,
                    onTap: () {
                      HapticService.selection();
                      setState(() => _isImmersiveMode = !_isImmersiveMode);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: isNight
                            ? PokoTokens.night.surface.withValues(alpha: _isImmersiveMode ? 0.65 : 0.86)
                            : PokoPalette.cream.withValues(alpha: _isImmersiveMode ? 0.68 : 0.90),
                        borderRadius: BorderRadius.circular(PokoRadius.pill),
                        border: Border.all(
                          color: isNight
                              ? PokoTokens.night.border.withValues(alpha: 0.8)
                              : PokoPalette.amber_200.withValues(alpha: 0.85),
                          width: 0.9,
                        ),
                        boxShadow: PokoShadow.soft(
                          isNight ? PokoTokens.night.shadow : PokoPalette.amber_900,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isImmersiveMode ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                            size: PokoFont.body,
                            color: isNight ? PokoPalette.sky_300 : PokoPalette.amber_800,
                          ),
                          if (_isImmersiveMode) ...[
                            const SizedBox(width: 4),
                            Text(
                              '恢复界面',
                              style: TextStyle(
                                fontSize: PokoFont.tiny,
                                fontWeight: FontWeight.w600,
                                color: isNight ? PokoPalette.slate_200 : PokoPalette.amber_900,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // 9. 首次启动手势引导（只看一次，看完落盘）
              if (!widget.petModel.hasSeenGestureGuide)
                GestureGuideOverlay(
                  isNight: isNight,
                  onDismiss: () {
                    HapticService.medium();
                    widget.petModel.markGestureGuideSeen();
                    setState(() {});
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  /// 构建左侧就餐角食水托盘（供 2.5D 深度排序在猫前后按需挂载）
  Widget _buildDiningStation(
    RoomLayout roomLayout,
    bool isNight,
    double nestX,
    double nestY,
  ) {
    return Positioned(
      left: roomLayout.dining.left,
      top: roomLayout.dining.top,
      child: AnimatedOpacity(
        opacity: _isWardrobeMode ? 0.0 : 1.0,
        duration: PokoDuration.normal,
        child: IgnorePointer(
          ignoring: _isWardrobeMode,
          child: RepaintBoundary(
            child: CatDiningStation(
              blended: roomLayout.hasRoom,
              isNight: isNight,
              isHungry: widget.petModel.hunger < 50,
              isFull: widget.petModel.isFull,
              showFoodTray: _showFoodTray,
              isWaterRippling: _isWaterRippling,
              isDrinking: _state == 'DRINK_WATER',
              onFoodBowlTap: () {
                SoundService.playPop();
                _vibrate('light');
                setState(() {
                  _showFoodTray = !_showFoodTray;
                  if (_showFoodTray) {
                    _isWardrobeMode = false;
                    _isActionMode = false;
                    _facingLeft = roomLayout.foodSpot.dx < _petX;
                    _lookTargetPos = roomLayout.foodSpot - Offset(_petX, _petY);
                  } else {
                    _lookTargetPos = null;
                  }
                });
                if (_showFoodTray) {
                  _squishController.forward(from: 0.0);
                  if (widget.petModel.hunger < 50) {
                    SoundService.playMeow(tone: MeowTone.short);
                  }
                  _showDialogueBubble('喵~ 好吃的！点一下小鱼干就能喂给波可，也可以按住拖过去~ 🥣✨', duration: const Duration(seconds: 3));
                }
              },
              onFoodBowlDoubleTap: () => _popFishFromBowl(nestX, nestY),
              onWaterBowlTap: () {
                SoundService.playWaterDrop();
                _vibrate('light');
                setState(() {
                  _isWaterRippling = true;
                });
                _spawnParticles(Offset(roomLayout.waterSpot.dx - 6, roomLayout.waterSpot.dy - 8), emoji: '💧', count: 5);
                _spawnParticles(Offset(roomLayout.waterSpot.dx, roomLayout.waterSpot.dy - 18), emoji: '✨', count: 3);
                _spawnTextParticle(Offset(roomLayout.waterSpot.dx - 16, roomLayout.waterSpot.dy - 33), '注满清冽甘泉 💧✨', PokoPalette.sky_600);

                if (_state == 'DRINK_WATER') {
                  _showDialogueBubble('添入新鲜甘泉啦！水质格外清冽冰凉~ 咕嘟咕嘟！💧✨', duration: const Duration(seconds: 3), speak: true);
                  return;
                }

                final standX = (roomLayout.waterSpot.dx + 46.0)
                    .clamp(56.0, _lastScreenSize.width - 45.0);
                final isNearBowl = (_petX - standX).abs() < 65 &&
                    (_petY - roomLayout.diningStandY).abs() < 75;

                if (isNearBowl) {
                  _showDialogueBubble('闻到清甜纯净水的气味啦~ 凑近水碗吧唧吧唧喝大口！💧(ฅ^ω^ฅ)', duration: const Duration(seconds: 3), speak: true);
                  _startDrinkingWater(nestY);
                } else {
                  _showDialogueBubble('听到清脆的倒水声啦！踱步过去喝清甜纯净水~ 💧🐾', duration: const Duration(seconds: 3), speak: true);
                  _startWalkingTo(
                    standX,
                    roomLayout.diningStandY,
                    'WATER_BOWL',
                    '添了清澈纯净水~ 踱步去水碗喝口清甜水水！💧🐾',
                  );
                }

                _waterRippleTimer?.cancel();
                _waterRippleTimer = Timer(const Duration(milliseconds: 3000), () {
                  if (mounted && _state != 'DRINK_WATER') {
                    setState(() => _isWaterRippling = false);
                  }
                });
              },
              onCanSummonTap: () => _onCanSummonTap(nestX, nestY),
            ),
          ),
        ),
      ),
    );
  }

  /// 轻戳顶部四维状态格的趣味互动反馈
  void _onTopStatTap(String statKey) {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    final m = widget.petModel;
    switch (statKey) {
      case 'hunger':
        if (m.hunger < 65) {
          setState(() {
            _showFoodTray = true;
            _isWardrobeMode = false;
            _isActionMode = false;
          });
          _showDialogueBubble('肚子有点咕咕叫啦~ 挑一份好吃的小零食喂波可吧！🥣🐟', duration: const Duration(seconds: 3));
        } else {
          _spawnParticles(Offset(_petX, _petY - 22), emoji: '✨', count: 2);
          _showDialogueBubble('当前饱腹度 ${m.hunger.toInt()}%，小肚子圆滚滚哒~ 😋', duration: const Duration(seconds: 3));
        }
        break;
      case 'mood':
        if (m.mood < 45 && !m.isSleeping) {
          _startFeatherWand();
        } else {
          _triggerWink();
          _triggerPurringState(
            customDialogue: '当前心情 ${m.mood.toInt()}%，有主人陪在身边波可超级开心！💕',
          );
        }
        break;
      case 'cleanliness':
        if (m.cleanliness < 45 && !m.isSleeping) {
          _startBubbleBath();
        } else {
          _playAction('WASH_FACE');
          _spawnParticles(Offset(_petX, _petY - 24), emoji: '🫧', count: 3);
          _showDialogueBubble('当前清洁度 ${m.cleanliness.toInt()}%，舔舔爪子洗把小香脸~ 🫧', duration: const Duration(seconds: 3));
        }
        break;
      case 'energy':
        if (m.isSleeping) {
          _showDialogueBubble('呼噜噜... 正在暖被窝里充电中（当前精力 ${m.energy.toInt()}%）💤', duration: const Duration(seconds: 3));
        } else if (m.energy < 30) {
          m.toggleSleep();
          setState(() => _isCoveredWithBlanket = true);
          SoundService.startPurr();
          _showDialogueBubble('精力快见底啦~ 马上给波可盖好被子安睡充能！💤⚡', duration: const Duration(seconds: 4));
        } else {
          _playAction('STRETCH_YAWN');
          _spawnParticles(Offset(_petX, _petY - 24), emoji: '⚡', count: 2);
          _showDialogueBubble('当前精力 ${m.energy.toInt()}%，伸个懒腰元气充能！✨', duration: const Duration(seconds: 3));
        }
        break;
    }
  }

  /// 轻戳房间漂浮小泡泡 / 小萤火虫
  void _onRoomOrbCaught(Offset pos, bool isNight) {
    _idleSeconds = 0;
    SoundService.playPop();
    _vibrate('light');
    _touchLights.add(TouchLightPoint(position: pos, isRipple: true));
    _ensureParticleTimer();
    _spawnParticles(pos, emoji: isNight ? '✨' : '🫧', count: 3);
    _spawnTextParticle(pos + const Offset(-26, -24), '+2 🪙 +1 💖', isNight ? PokoPalette.amber_300 : PokoPalette.sky_600);
    widget.petModel.coins += 2;
    widget.petModel.addIntimacy(1);
    setState(() {
      _lookTargetPos = pos - Offset(_petX, _petY);
      _twitchEar = pos.dx < _petX ? 'LEFT' : 'RIGHT';
    });
    _triggerWink();
    _showDialogueBubble(
      isNight ? '哇~ 抓到一颗亮晶晶的萤火虫！送主人一点小星光！✨🪙' : '啪！泡泡破开啦~ 捡到闪闪能量币和满满好心情！🫧🪙',
      duration: const Duration(seconds: 3),
    );
  }

  /// 响应系统物理返回键或边缘侧滑返回手势 (优先收起前台展开的交互抽屉或托盘，防误退 App)
  void _handleSystemBack() {
    _vibrate('light');
    if (_showFoodTray) {
      setState(() => _showFoodTray = false);
    } else if (_isWardrobeMode) {
      setState(() => _isWardrobeMode = false);
    } else if (_isActionMode) {
      setState(() => _isActionMode = false);
    } else if (_isLaserMode) {
      _stopLaserChase();
    }
  }

  Future<void> _handleFloatingTap() async {
    final hasPermission = await OverlayService.checkPermission();
    final isRunning = await OverlayService.isRunning();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.xl)),
            title: const Row(
              children: [
                Text('📱', style: TextStyle(fontSize: PokoFont.display)),
                SizedBox(width: 8),
                Text('全局桌面悬浮宠', style: TextStyle(fontSize: PokoFont.title, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPermission
                      ? '✅ 系统悬浮窗权限已就绪！\n开启后波可将突破 App 边界，常驻在手机桌面、微信、浏览器等任意应用的最上层，随时随地陪伴您。\n💡 按住波可拖动即可挪到屏幕任意位置，轻戳跟你说话，双击逗它转圈。\n🐾 打开小窝时桌面波可会暂时隐身，回桌面自动出现，不会同时出现两只。'
                      : '⚠️ 尚未开启“显示在其他应用上层”权限。\n请先点击下方按钮前往系统设置开启悬浮窗权限，方可在手机桌面上显示波可。',
                  style: const TextStyle(fontSize: PokoFont.body, color: PokoPalette.slate_600, height: 1.5),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PokoPalette.orange_500,
                    side: const BorderSide(color: PokoPalette.orange_200),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.md)),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('悬浮宠设置'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    FloatingPetSettingsSheet.show(context, isNight: _isNightMode);
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PokoPalette.indigo_600,
                    side: const BorderSide(color: Color(0xFFC7D2FE)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(PokoRadius.md)),
                  ),
                  icon: const Icon(Icons.widgets_rounded, size: 18),
                  label: const Text('添加桌面小组件'),
                  onPressed: () async {
                    // 跳系统的小组件选择器，让用户把「波可桌面萌宠」放到桌面上。
                    // 没有这个入口的话，用户根本不知道有这个小组件。
                    final bool ok = await OverlayService.openWidgetPicker();
                    if (!ctx.mounted) return;
                    if (!ok) {
                      _showDialogueBubble(
                          '请长按手机桌面空白处 → 小组件 → 找到「波可桌面萌宠」添加~ 🧩');
                    }
                  },
                ),
                const SizedBox(height: 14),
                if (hasPermission)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isRunning ? const Color(0xFFECFDF5) : PokoPalette.slate_100,
                      borderRadius: BorderRadius.circular(PokoRadius.sm),
                      border: Border.all(
                        color: isRunning ? PokoPalette.emerald_200 : PokoPalette.slate_200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(isRunning ? '🟢 悬浮萌宠：运行中 (已在屏幕边缘)' : '⚪ 悬浮萌宠：未开启',
                            style: TextStyle(
                              fontSize: PokoFont.small,
                              fontWeight: FontWeight.bold,
                              color: isRunning ? PokoPalette.emerald_700 : PokoPalette.slate_500,
                            )),
                      ],
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('稍后再说', style: TextStyle(color: PokoPalette.slate_400)),
              ),
              if (!hasPermission)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PokoPalette.indigo_600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.md)),
                  ),
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: const Text('前往授权悬浮窗'),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await OverlayService.requestPermission();
                  },
                )
              else
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isRunning ? PokoPalette.rose_600 : PokoPalette.emerald_500,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PokoRadius.md)),
                  ),
                  icon: Icon(isRunning ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded, size: 18),
                  label: Text(isRunning ? '收回悬浮宠' : '立即启动桌面悬浮'),
                  onPressed: () async {
                    if (isRunning) {
                      await OverlayService.stopFloatingPet();
                      _showDialogueBubble('桌面悬浮宠已收回小窝~ 🐾');
                    } else {
                      // Android 13+ 需要通知权限, 否则前台服务通知不显示,
                      // 用户看不到"悬浮宠正在运行"的状态, 点通知回小窝的入口也会失效
                      final notified =
                          await OverlayService.requestNotificationPermission();
                      final ok = await OverlayService.startFloatingPet(
                        skinId: widget.petModel.skinId,
                        petName: widget.petModel.name,
                        nightMode: _isNightMode,
                        dayStartMinute: _getCircadianTheme().dayStartMinute,
                        nightStartMinute: _getCircadianTheme().nightStartMinute,
                      );
                      if (ok) {
                        _showDialogueBubble(
                          notified
                              ? '桌面悬浮宠启动成功！切回手机桌面就能看到波可啦~ ✨'
                              : '桌面悬浮宠启动成功！未授予通知权限，常驻提示可能不显示哦~',
                        );
                      } else {
                        // ⚠️ 以前这个分支是空的 —— 启动失败时界面毫无反应，
                        // 用户点了按钮什么都没发生，只能怀疑 App 坏了。
                        // 现在把真正的原因透出来（OverlayService.lastError）。
                        // 注意：原生侧在「没给悬浮窗权限」时会正常返回 false
                        // （并把用户带到系统设置页），那种情况没有异常信息，
                        // 要单独给一句「去授权」的引导，而不是「未知原因」。
                        final reason = OverlayService.lastError;
                        _showDialogueBubble(
                          reason == null
                              ? '😿 桌面悬浮宠没能启动。请确认已授予悬浮窗权限'
                                  '（系统会跳到设置页，授权后再点一次就好啦）~'
                              : '😿 桌面悬浮宠启动失败（$reason）。'
                                  '请确认已授予悬浮窗权限~',
                          duration: const Duration(seconds: 6),
                        );
                      }
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!isRunning && context.mounted && Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  /// 浮空拖拽零食渲染层 (跟随手指移动)
  Widget _buildDraggingFoodOverlay() {
    if (_draggingFoodPos == null) return const Positioned(child: SizedBox.shrink());
    return Positioned(
      left: _draggingFoodPos!.dx - 24,
      top: _draggingFoodPos!.dy - 24,
      child: IgnorePointer(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: PokoPalette.rose_500.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: PokoPalette.rose_400, width: 2.0),
          ),
          child: Center(
            child: Text(_draggingFoodIcon ?? '🐟', style: const TextStyle(fontSize: PokoFont.display)),
          ),
        ),
      ),
    );
  }

}
