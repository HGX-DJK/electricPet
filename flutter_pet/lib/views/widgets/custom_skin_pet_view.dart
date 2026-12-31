import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/pet_model.dart';
import '../../renderers/pet_painter.dart';
import '../../services/skin_pack_service.dart';
import '../../theme/poko_theme.dart';
import '../habitat/light_spec.dart';

/// 外置/高精皮肤包渲染视图（支持高帧率预解码零闪烁序列播放 + 分层微动 + 全套 5 槽位装扮夹层）
class CustomSkinPetView extends StatefulWidget {
  final SkinPackManifest pack;
  final PetModel? petModel;
  final String state;
  final double animTime;
  final bool facingLeft;
  final bool isBlinking;
  final bool isPurring;
  final bool isNight;
  final Offset? lookOffset;
  final double userScale;
  final double depthScale;

  /// 天气把室内环境光削弱的程度（0~1）：阴雨雪雾越重，照片皮肤越暗越灰。
  final double weatherDim;

  const CustomSkinPetView({
    super.key,
    required this.pack,
    this.petModel,
    required this.state,
    required this.animTime,
    this.facingLeft = false,
    this.isBlinking = false,
    this.isPurring = false,
    this.isNight = false,
    this.lookOffset,
    this.userScale = 1.0,
    this.depthScale = 1.0,
    this.weatherDim = 0.0,
  });

  @override
  State<CustomSkinPetView> createState() => _CustomSkinPetViewState();
}

class _CustomSkinPetViewState extends State<CustomSkinPetView> {
  String? _precachedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheActiveBucketIfNeeded();
  }

  @override
  void didUpdateWidget(covariant CustomSkinPetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldBucket = _effectiveBucket(oldWidget.state, oldWidget.isPurring);
    final newBucket = _effectiveBucket(widget.state, widget.isPurring);
    if (oldWidget.pack.id != widget.pack.id || oldBucket != newBucket) {
      _precacheActiveBucketIfNeeded();
    }
  }

  String _effectiveBucket(String state, bool isPurring) {
    final base = SkinPackManifest.stateBucket(state);
    if (isPurring && base == 'idle' && (widget.pack.sequenceFrames['happy']?.isNotEmpty ?? false)) {
      return 'happy';
    }
    return base;
  }

  /// 按当前动作桶按需预解码，既确保 10~12fps 零闪烁，又避免一次性撑爆手机图片缓存
  void _precacheActiveBucketIfNeeded() {
    final bucket = _effectiveBucket(widget.state, widget.isPurring);
    final cacheKey = '${widget.pack.id}#$bucket';
    if (_precachedKey == cacheKey) return;
    _precachedKey = cacheKey;
    final activeSeq = widget.pack.sequenceFrames[bucket] ??
        widget.pack.sequenceFrames['idle'] ??
        const <String>[];
    final paths = <String>{
      ...activeSeq,
      ...widget.pack.parts.values,
      if (widget.pack.single[bucket] != null) widget.pack.single[bucket]!,
      if (widget.pack.single['idle'] != null) widget.pack.single['idle']!,
    };
    for (final p in paths) {
      final provider = widget.pack.isAsset
          ? AssetImage(p) as ImageProvider
          : FileImage(File(p));
      precacheImage(provider, context).catchError((_) {});
    }
  }

  Widget _buildImage(String path, {double size = 188, bool stableKey = false}) {
    final imgKey = stableKey ? null : ValueKey(path);
    if (widget.pack.isAsset) {
      return Image.asset(
        path,
        key: imgKey,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      );
    }
    return Image.file(
      File(path),
      key: imgKey,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
  }

  Widget _buildGroundShadow({double hopOffset = 0.0}) {
    final shadowScale = (1.0 - hopOffset * 0.022).clamp(0.75, 1.0);
    // 与矢量猫、家具共用同一套投影规格：暖棕色、夜晚与阴雨天更浓
    final ambient = PokoLight.ambient(
      isNight: widget.isNight,
      weatherDim: widget.weatherDim,
    );
    final shadowAlpha =
        ((0.26 - hopOffset * 0.012).clamp(0.12, 0.26) * ambient).clamp(0.10, 0.5);
    return Positioned(
      bottom: 8,
      child: IgnorePointer(
        child: Transform.scale(
          scaleX: shadowScale,
          scaleY: shadowScale,
          child: Container(
            width: 122,
            height: 22,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PokoRadius.pill),
              gradient: RadialGradient(
                colors: [
                  PokoLight.umbra.withValues(alpha: shadowAlpha),
                  PokoLight.penumbra.withValues(alpha: shadowAlpha * 0.38),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 场景光统一滤镜：让照片皮肤跟随昼夜与天气调色。
  ///
  /// 此前照片皮肤不套任何 ColorFilter，白天偏亮、夜里和雨天却依旧"贴纸白"，
  /// 和矢量猫 / 插画房间不是一个光。这里按夜晚偏冷偏暗、阴雨降饱和降亮处理。
  ColorFilter? _sceneFilter() {
    final dim = widget.weatherDim.clamp(0.0, 1.0);
    if (!widget.isNight && dim <= 0.01) return null;

    final brightness = widget.isNight ? 0.80 : 1.0 - 0.20 * dim;
    final saturation = widget.isNight ? 0.86 : 1.0 - 0.25 * dim;
    final tint = widget.isNight
        ? const <double>[0.92, 0.95, 1.06]
        : const <double>[0.96, 0.99, 1.04];

    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final sr = (1 - saturation) * lr;
    final sg = (1 - saturation) * lg;
    final sb = (1 - saturation) * lb;

    return ColorFilter.matrix(<double>[
      (sr + saturation) * brightness * tint[0],
      sg * brightness * tint[0],
      sb * brightness * tint[0],
      0,
      0,
      sr * brightness * tint[1],
      (sg + saturation) * brightness * tint[1],
      sb * brightness * tint[1],
      0,
      0,
      sr * brightness * tint[2],
      sg * brightness * tint[2],
      (sb + saturation) * brightness * tint[2],
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final pack = widget.pack;
    final state = widget.state;
    final animTime = widget.animTime;
    final facingLeft = widget.facingLeft;
    final isBlinking = widget.isBlinking;
    final isPurring = widget.isPurring;
    final lookOffset = widget.lookOffset;
    final userScale = widget.userScale;
    final depthScale = widget.depthScale;

    final bucket = _effectiveBucket(state, isPurring);
    final effectiveState = (bucket == 'happy' && SkinPackManifest.stateBucket(state) == 'idle')
        ? 'HAPPY_SPIN'
        : state;
    final isWalk = bucket == 'walk';
    final isSleep = bucket == 'sleep';
    final isHappy = bucket == 'happy' || bucket == 'roll' || bucket == 'play';

    final double hopOffset;
    final double rockAngle;
    final double breathWave;
    if (isSleep) {
      hopOffset = 0.0;
      rockAngle = 0.0;
      breathWave = math.sin(animTime * 1.35) * 0.020;
    } else if (isWalk) {
      hopOffset = math.sin(animTime * 6.5).abs() * 1.5;
      rockAngle = math.sin(animTime * 6.5) * 0.018;
      breathWave = math.sin(animTime * 6.5) * 0.008;
    } else if (isHappy) {
      hopOffset = math.sin(animTime * 5.0).abs() * 2.5;
      rockAngle = math.sin(animTime * 3.8) * 0.028;
      breathWave = math.sin(animTime * 5.0) * 0.012;
    } else {
      hopOffset = 0.0;
      rockAngle = math.sin(animTime * 0.85) * 0.006;
      breathWave = math.sin(animTime * 1.9) * 0.012;
    }

    // 视线/交互探头微倾：跟随手指、食物或毛线球方向微微偏头，打破死盯镜头的呆板感
    final rawLook = lookOffset == null
        ? 0.0
        : (lookOffset.dx / 240.0).clamp(-1.0, 1.0) * 0.042;
    final lookTilt = (facingLeft ? -rawLook : rawLook) +
        (isPurring ? math.sin(animTime * 5.2) * 0.022 : 0.0);

    // 若分层皮肤包为当前非待机动作配有专属局部微动序列帧（走路/睡觉/挥爪/打滚/玩球），优先播放真实动作序列
    final activeActionSeq = bucket != 'idle' ? pack.sequenceFrames[bucket] : null;
    final hasActionSeq = activeActionSeq != null && activeActionSeq.isNotEmpty;
    final String? postureOverride = hasActionSeq
        ? pack.resolveFramePath(effectiveState, animTime)
        : (isWalk && pack.single['walk'] != null)
            ? pack.single['walk']
            : (isSleep && pack.single['sleep'] != null)
                ? pack.single['sleep']
                : null;

    Widget body;
    if (pack.mode == 'parts' && pack.parts.isNotEmpty && postureOverride == null) {
      final parts = pack.parts;
      final tailSpeed = isPurring ? 4.2 : 2.8;
      final tailAmp = (isHappy || isPurring) ? 0.12 : 0.075;
      final tailRot = math.sin(animTime * tailSpeed) * tailAmp;
      final headRot = parts.containsKey('head') ? math.sin(animTime * 1.8) * 0.045 : 0.0;
      final headDy = parts.containsKey('head') ? math.sin(animTime * 2.4) * 1.5 : 0.0;
      final earRot = math.sin(animTime * 4.5) * 0.07;

      // 每 3.6 秒自然眨眼一次（约 0.16 秒闭合）
      final blinkPhase = animTime % 3.6;
      final autoBlink = isBlinking || (blinkPhase > 3.44);

      String eyeKey = 'eyes_open';
      if (isSleep && parts.containsKey('eyes_sleep')) {
        eyeKey = 'eyes_sleep';
      } else if ((isHappy || isPurring) && parts.containsKey('eyes_happy')) {
        eyeKey = 'eyes_happy';
      } else if (autoBlink && parts.containsKey('eyes_blink')) {
        eyeKey = 'eyes_blink';
      }

      final breathScaleY = 1.0 + breathWave;
      final breathScaleX = 1.0 - breathWave * 0.45;
      body = SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            _buildGroundShadow(hopOffset: hopOffset),
            if (widget.petModel != null)
              IgnorePointer(
                child: CustomPaint(
                  size: const Size(200, 200),
                  painter: PetPainter(
                    model: widget.petModel!,
                    animTime: animTime,
                    state: effectiveState,
                    facingLeft: false,
                    isPurring: isPurring,
                    isNight: widget.isNight,
                    decorationLayer: PetDecorationLayer.backOnly,
                    decorationAnchors: pack.anchors,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: 10.0 + hopOffset),
              child: Transform.rotate(
                alignment: Alignment.bottomCenter,
                angle: rockAngle + lookTilt,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(breathScaleX, breathScaleY, 1.0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (parts['tail'] != null)
                        Transform.rotate(
                          alignment: const Alignment(0.46, 0.58),
                          angle: tailRot,
                          child: _buildImage(parts['tail']!, stableKey: true),
                        ),
                      if (parts['body'] != null)
                        _buildImage(parts['body']!, stableKey: true),
                      if (parts['ear_l'] != null)
                        Transform.translate(
                          offset: Offset(0, headDy),
                          child: Transform.rotate(
                            angle: headRot - earRot,
                            child: _buildImage(parts['ear_l']!, stableKey: true),
                          ),
                        ),
                      if (parts['ear_r'] != null)
                        Transform.translate(
                          offset: Offset(0, headDy),
                          child: Transform.rotate(
                            angle: headRot + earRot,
                            child: _buildImage(parts['ear_r']!, stableKey: true),
                          ),
                        ),
                      if (parts['head'] != null)
                        Transform.translate(
                          offset: Offset(0, headDy),
                          child: Transform.rotate(
                            angle: headRot,
                            child: _buildImage(parts['head']!, stableKey: true),
                          ),
                        ),
                      if (parts[eyeKey] != null)
                        Transform.translate(
                          offset: Offset(0, headDy),
                          child: Transform.rotate(
                            angle: headRot,
                            child: _buildImage(parts[eyeKey]!, stableKey: true),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.petModel != null)
              IgnorePointer(
                child: CustomPaint(
                  size: const Size(200, 200),
                  painter: PetPainter(
                    model: widget.petModel!,
                    animTime: animTime,
                    state: effectiveState,
                    facingLeft: false,
                    isPurring: isPurring,
                    isNight: widget.isNight,
                    decorationLayer: PetDecorationLayer.frontOnly,
                    decorationAnchors: pack.anchors,
                  ),
                ),
              ),
          ],
        ),
      );
    } else {
      final path = postureOverride ?? pack.resolveFramePath(effectiveState, animTime);
      final isMultiFrameAction = hasActionSeq && activeActionSeq.length > 1;
      final isHighFps = isMultiFrameAction || (postureOverride == null && pack.fps >= 6.0);
      // 实拍高帧率视频自带真实呼吸、迈步与肢体动作，彻底关闭人工叠加的缩放与摇晃
      final effHop = isHighFps ? 0.0 : hopOffset;
      final effRock = isHighFps ? 0.0 : rockAngle;
      final effBreath = isHighFps ? 0.0 : breathWave;

      final breathScaleY = 1.0 + effBreath;
      final breathScaleX = 1.0 - effBreath * 0.45;
      final frameWidget = path != null
          ? (isHighFps
              ? _buildImage(path, stableKey: true)
              : AnimatedSwitcher(
                  duration: PokoDuration.settle,
                  switchInCurve: PokoCurves.enter,
                  switchOutCurve: PokoCurves.exit,
                  child: _buildImage(path),
                ))
          : const SizedBox.shrink();
      body = SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            _buildGroundShadow(hopOffset: effHop),
            if (widget.petModel != null)
              IgnorePointer(
                child: CustomPaint(
                  size: const Size(200, 200),
                  painter: PetPainter(
                    model: widget.petModel!,
                    animTime: animTime,
                    state: effectiveState,
                    facingLeft: false,
                    isPurring: isPurring,
                    isNight: widget.isNight,
                    decorationLayer: PetDecorationLayer.backOnly,
                    decorationAnchors: pack.anchors,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: 10.0 + effHop),
              child: Transform.rotate(
                alignment: Alignment.bottomCenter,
                angle: effRock + (isSleep ? 0.0 : lookTilt),
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(breathScaleX, breathScaleY, 1.0),
                  child: frameWidget,
                ),
              ),
            ),
            if (widget.petModel != null)
              IgnorePointer(
                child: CustomPaint(
                  size: const Size(200, 200),
                  painter: PetPainter(
                    model: widget.petModel!,
                    animTime: animTime,
                    state: effectiveState,
                    facingLeft: false,
                    isPurring: isPurring,
                    isNight: widget.isNight,
                    decorationLayer: PetDecorationLayer.frontOnly,
                    decorationAnchors: pack.anchors,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final totalScale = userScale * depthScale;
    final filter = _sceneFilter();
    final litBody = filter == null
        ? body
        : ColorFiltered(colorFilter: filter, child: body);
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.diagonal3Values(
        (facingLeft ? -1.0 : 1.0) * totalScale,
        totalScale,
        1.0,
      ),
      child: litBody,
    );
  }
}
