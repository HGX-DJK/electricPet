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
      final bucket = SkinPackManifest.stateBucket(state);
      final isWalk = bucket == 'walk';
      final isSleep = bucket == 'sleep';
      final isHappy = bucket == 'happy';
      final isHighFps = pack.fps >= 6.0;

      // 贴近真实猫咪的柔和重心微动；高帧率实拍序列待机直接由原片驱动呼吸与眨眼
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
        rockAngle = isHighFps ? 0.0 : math.sin(animTime * 0.85) * 0.006;
        breathWave = isHighFps ? 0.0 : math.sin(animTime * 1.9) * 0.012;
      }

      final breathScaleY = 1.0 + breathWave;
      final breathScaleX = 1.0 - breathWave * 0.45;
      final frameWidget = path != null
          ? (isHighFps
              ? _buildImage(path)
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
            _buildGroundShadow(hopOffset: hopOffset),
            Padding(
              padding: EdgeInsets.only(bottom: 10.0 + hopOffset),
              child: Transform.rotate(
                alignment: Alignment.bottomCenter,
                angle: rockAngle,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(breathScaleX, breathScaleY, 1.0),
                  child: frameWidget,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.diagonal3Values(
        (facingLeft ? -1.0 : 1.0) * userScale,
        userScale,
        1.0,
      ),
      child: body,
    );
  }
}
