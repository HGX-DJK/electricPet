import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/skin_pack_service.dart';
import '../../theme/poko_theme.dart';

/// 外置/高精皮肤包渲染视图（支持分层 Paper-Doll 程序化摆动 + 多帧序列 + 单图）
class CustomSkinPetView extends StatelessWidget {
  final SkinPackManifest pack;
  final String state;
  final double animTime;
  final bool facingLeft;
  final bool isBlinking;
  final double userScale;

  const CustomSkinPetView({
    super.key,
    required this.pack,
    required this.state,
    required this.animTime,
    this.facingLeft = false,
    this.isBlinking = false,
    this.userScale = 1.0,
  });

  Widget _buildImage(String path, {double size = 176}) {
    if (pack.isAsset) {
      return Image.asset(
        path,
        key: ValueKey(path),
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      );
    }
    return Image.file(
      File(path),
      key: ValueKey(path),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
  }

  Widget _buildGroundShadow({double hopOffset = 0.0}) {
    final shadowScale = (1.0 - hopOffset * 0.022).clamp(0.75, 1.0);
    final shadowAlpha = (0.26 - hopOffset * 0.012).clamp(0.12, 0.26);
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
                  Colors.black.withValues(alpha: shadowAlpha),
                  Colors.black.withValues(alpha: shadowAlpha * 0.38),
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

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (pack.mode == 'parts' && pack.parts.isNotEmpty) {
      final parts = pack.parts;
      final tailRot = math.sin(animTime * 3.2) * 0.14;
      final headRot = math.sin(animTime * 1.8) * 0.045;
      final headDy = math.sin(animTime * 2.4) * 1.5;
      final earRot = math.sin(animTime * 4.5) * 0.07;

      String eyeKey = 'eyes_open';
      if ((state == 'SLEEP' || state == 'DOZE_OFF') && parts.containsKey('eyes_sleep')) {
        eyeKey = 'eyes_sleep';
      } else if (isBlinking && parts.containsKey('eyes_blink')) {
        eyeKey = 'eyes_blink';
      } else if ((state == 'HAPPY_SPIN' || state == 'CHASE_BUTTERFLY' || state == 'PLAY_YARN') &&
          parts.containsKey('eyes_happy')) {
        eyeKey = 'eyes_happy';
      }

      body = SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (parts['tail'] != null)
              Transform.rotate(angle: tailRot, child: _buildImage(parts['tail']!)),
            if (parts['body'] != null) _buildImage(parts['body']!),
            if (parts['ear_l'] != null)
              Transform.translate(
                offset: Offset(0, headDy),
                child: Transform.rotate(angle: headRot - earRot, child: _buildImage(parts['ear_l']!)),
              ),
            if (parts['ear_r'] != null)
              Transform.translate(
                offset: Offset(0, headDy),
                child: Transform.rotate(angle: headRot + earRot, child: _buildImage(parts['ear_r']!)),
              ),
            if (parts['head'] != null)
              Transform.translate(
                offset: Offset(0, headDy),
                child: Transform.rotate(angle: headRot, child: _buildImage(parts['head']!)),
              ),
            if (parts[eyeKey] != null)
              Transform.translate(
                offset: Offset(0, headDy),
                child: Transform.rotate(angle: headRot, child: _buildImage(parts[eyeKey]!)),
              ),
          ],
        ),
      );
    } else {
      final path = pack.resolveFramePath(state, animTime);
      final isWalk = state == 'WALK_LEFT' || state == 'WALK_RIGHT';
      final isSleep = state == 'SLEEP' || state == 'DOZE_OFF';
      final isHappy = state == 'HAPPY_SPIN' ||
          state == 'CHASE_BUTTERFLY' ||
          state == 'PLAY_YARN' ||
          state == 'CATCH_MOUSE';

      // 按状态匹配自然律动：走路轻快垫步、开心轻跳、睡觉深缓呼吸、待机微摇
      final double hopOffset;
      final double rockAngle;
      final double breathWave;
      if (isSleep) {
        hopOffset = 0.0;
        rockAngle = 0.0;
        breathWave = math.sin(animTime * 1.35) * 0.022;
      } else if (isWalk) {
        hopOffset = math.sin(animTime * 7.5).abs() * 5.0;
        rockAngle = math.sin(animTime * 7.5) * 0.036;
        breathWave = math.sin(animTime * 7.5) * 0.012;
      } else if (isHappy) {
        hopOffset = math.sin(animTime * 6.2).abs() * 7.0;
        rockAngle = math.sin(animTime * 4.8) * 0.048;
        breathWave = math.sin(animTime * 6.2) * 0.016;
      } else {
        hopOffset = 0.0;
        rockAngle = math.sin(animTime * 0.95) * 0.012;
        breathWave = math.sin(animTime * 2.0) * 0.015;
      }

      final breathScaleY = 1.0 + breathWave;
      final breathScaleX = 1.0 - breathWave * 0.5;
      body = SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            _buildGroundShadow(hopOffset: hopOffset),
            Padding(
              padding: EdgeInsets.only(bottom: 10.0 + hopOffset),
              child: Transform.rotate(
                alignment: Alignment.bottomCenter,
                angle: rockAngle,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(breathScaleX, breathScaleY, 1.0),
                  child: AnimatedSwitcher(
                    duration: PokoDuration.settle,
                    switchInCurve: PokoCurves.enter,
                    switchOutCurve: PokoCurves.exit,
                    child: path != null ? _buildImage(path) : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 平滑转向插值，避免左右转身时生硬跳变
    return TweenAnimationBuilder<double>(
      duration: PokoDuration.fast,
      curve: PokoCurves.standard,
      tween: Tween<double>(end: facingLeft ? -1.0 : 1.0),
      builder: (context, dirScale, child) {
        final safeDir = dirScale.abs() < 0.05 ? (dirScale >= 0 ? 0.05 : -0.05) : dirScale;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(
            safeDir * userScale,
            userScale,
            1.0,
          ),
          child: child,
        );
      },
      child: body,
    );
  }
}
