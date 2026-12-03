import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/skin_pack_service.dart';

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

  Widget _buildImage(String path) {
    if (pack.isAsset) {
      return Image.asset(
        path,
        width: 140,
        height: 140,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
    }
    return Image.file(
      File(path),
      width: 140,
      height: 140,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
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
      body = SizedBox(
        width: 200,
        height: 200,
        child: Center(
          child: path != null ? _buildImage(path) : const SizedBox.shrink(),
        ),
      );
    }

    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(
        (facingLeft ? -1.0 : 1.0) * userScale,
        userScale,
        1.0,
      ),
      child: body,
    );
  }
}
