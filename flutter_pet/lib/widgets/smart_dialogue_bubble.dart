import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/poko_theme.dart';
import 'bouncy_touch_feedback.dart';

/// 智能对齐气泡：永不被猫挡住，附带指向小尾巴，支持昼夜温润自适应与弹润动效
class SmartDialogueBubble extends StatelessWidget {
  final Size screenSize;
  final bool isNight;
  final double petX;
  final double petY;
  final bool showFoodTray;
  final String currentDialogue;
  final VoidCallback onTap;

  const SmartDialogueBubble({
    super.key,
    required this.screenSize,
    required this.isNight,
    required this.petX,
    required this.petY,
    required this.showFoodTray,
    required this.currentDialogue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.poko(isNight);
    final bubbleWidth = math.min(216.0, screenSize.width - 88.0);
    // 水平居中对齐猫咪；当左侧食碗展开微气泡时，气泡自动靠右避让就餐角
    double bubbleLeft = (petX - bubbleWidth / 2).clamp(46.0, screenSize.width - bubbleWidth - 46.0);
    if (showFoodTray) {
      bubbleLeft = math.max(168.0, bubbleLeft).clamp(16.0, screenSize.width - bubbleWidth - 16.0);
    }

    // 垂直方向：如果猫咪在屏幕上方，气泡放猫咪下方；默认放猫咪头顶上方！
    final showAbove = petY > 210.0;

    // ⚠️ 气泡在猫头顶时必须锚定**底边**，不能锚定顶边。
    // 气泡高度随文案行数变化（1~5 行都可能出现），若顶边固定在 petY-146，
    // 文案一长底边就会往下沉，直接压到猫头和耳朵上（实测 3 行文案即压住头顶 13px）。
    // 锚定底边后，气泡始终向上生长，与猫头保持固定间距。
    //
    // 猫头顶(含耳朵)在 petY - 92 附近，这里留出 10px 呼吸间距。
    const double catHeadTop = 92.0;
    const double bubbleBottomGap = 10.0;
    final double bubbleBottom = petY - catHeadTop - bubbleBottomGap;

    // 计算小尾巴水平位置（对齐猫头中央，限制在气泡左右边距以内）
    final tailX = (petX - bubbleLeft - 7.0).clamp(20.0, bubbleWidth - 34.0);

    // ⚠️ 这里**不能**用 MediaQuery 反推 Stack 高度来算 bottom 锚点。
    // Android 沉浸式下 MediaQuery.viewPadding 并不可靠：实测 padding 能正确上报
    // 状态栏 + 导航栏，而 viewPadding 仍是 0，于是反推出的「Stack 高度」比真实值
    // 大出整整一个系统栏高度 —— 气泡整体上浮 60~80px，直接飘到房间上方的窗户
    // 旁边，离猫十万八千里（实测真机气泡底边离猫耳 91px，本地渲染只有 26px）。
    //
    // 改用 CustomSingleChildLayout：委托拿到的就是 Stack 的**真实尺寸**，
    // 气泡与宠物的相对距离在任何机型、任何系统栏模式下都恒定。
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _BubbleAnchorDelegate(
          bubbleLeft: bubbleLeft,
          bubbleBottom: bubbleBottom,
          showAbove: showAbove,
          petY: petY,
        ),
        child: BouncyTouchFeedback(
          key: const ValueKey('smart_dialogue_bubble'),
          scaleDown: 0.96,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 当气泡位于猫咪下方时，小尾巴朝上指向猫咪
              if (!showAbove)
                Padding(
                  padding: EdgeInsets.only(left: tailX),
                  child: CustomPaint(
                    size: const Size(14, 7),
                    painter: BubbleTailPainter(
                      isNight: isNight,
                      pointingUp: true,
                      fillColor: _bubbleFill(t),
                      borderColor: _bubbleBorder(t),
                    ),
                  ),
                ),

              // 主气泡容器 (附带文本切换弹性弹出动效)
              //
              // 暖奶油半透明纸感 + 细腻 1px 暖描边，小尾巴与边框无缝衔接。
              Container(
                width: bubbleWidth,
                padding: const EdgeInsets.symmetric(
                    horizontal: PokoSpacing.md + 1, vertical: PokoSpacing.sm + 1),
                decoration: BoxDecoration(
                  color: _bubbleFill(t),
                  borderRadius: BorderRadius.circular(PokoRadius.xl),
                  border: Border.all(color: _bubbleBorder(t), width: 1),
                  boxShadow: PokoShadow.card(t.shadow),
                ),
                child: AnimatedSwitcher(
                  duration: PokoDuration.soft,
                  transitionBuilder: (child, anim) {
                    return ScaleTransition(
                      scale: CurvedAnimation(parent: anim, curve: PokoCurves.playful),
                      child: FadeTransition(opacity: anim, child: child),
                    );
                  },
                  child: Row(
                    key: ValueKey(currentDialogue),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.pets_rounded,
                        size: PokoFont.bodyMd,
                        color: isNight ? PokoPalette.indigo_300 : PokoPalette.amber_600,
                      ),
                      const SizedBox(width: PokoSpacing.sm),
                      Expanded(
                        child: Text(
                          currentDialogue,
                          style: TextStyle(
                            fontSize: PokoFont.body,
                            color: t.textPrimary,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                          // 最多 4 行：气泡高度有上限，才不会顶出屏幕顶部
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: PokoFont.tiny,
                          color: (isNight ? PokoPalette.indigo_300 : PokoPalette.amber_500)
                              .withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 当气泡位于头顶上方时，小尾巴朝下指向猫咪
              if (showAbove)
                Padding(
                  padding: EdgeInsets.only(left: tailX),
                  child: CustomPaint(
                    size: const Size(14, 7),
                    painter: BubbleTailPainter(
                      isNight: isNight,
                      pointingUp: false,
                      fillColor: _bubbleFill(t),
                      borderColor: _bubbleBorder(t),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 气泡底色：白天暖奶油（与插画房间同调），夜间走深色 surface。
  Color _bubbleFill(PokoTokens t) => isNight
      ? t.surface.withValues(alpha: 0.94)
      : PokoPalette.cream.withValues(alpha: 0.96);

  /// 气泡细腻描边：增强与明亮窗景的边界分离。
  Color _bubbleBorder(PokoTokens t) => isNight
      ? PokoPalette.indigo_400.withValues(alpha: 0.35)
      : PokoPalette.amber_200.withValues(alpha: 0.78);
}

/// 气泡在房间 Stack 内的锚点委托。
///
/// 用 Stack 的**真实尺寸**定位气泡，而不是靠 MediaQuery 反推高度 ——
/// 后者在 Android 沉浸式下不可靠，会让气泡整体上浮 60~80px 脱离猫咪。
class _BubbleAnchorDelegate extends SingleChildLayoutDelegate {
  /// 气泡左缘。
  final double bubbleLeft;

  /// 气泡整列（含小尾巴）的底边，坐标系与宠物坐标一致（Stack 局部坐标）。
  final double bubbleBottom;

  /// 气泡是否位于猫头顶上方（false 时位于猫下方）。
  final bool showAbove;

  /// 宠物中心纵坐标（Stack 局部坐标）。
  final double petY;

  const _BubbleAnchorDelegate({
    required this.bubbleLeft,
    required this.bubbleBottom,
    required this.showAbove,
    required this.petY,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(constraints.biggest);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (!showAbove) {
      // 气泡在猫下方：列首是小尾巴，列顶落在尾巴根，尾巴朝上指向猫
      return Offset(bubbleLeft, petY + 95.0);
    }
    // 气泡在猫上方：整列底边锚定在 bubbleBottom（小尾巴尖），整列向上生长
    return Offset(bubbleLeft, bubbleBottom - childSize.height);
  }

  @override
  bool shouldRelayout(covariant _BubbleAnchorDelegate oldDelegate) =>
      oldDelegate.bubbleLeft != bubbleLeft ||
      oldDelegate.bubbleBottom != bubbleBottom ||
      oldDelegate.showAbove != showAbove ||
      oldDelegate.petY != petY;
}

/// 对话气泡指向猫咪的自适应小尾巴绘制器 (Comic Bubble Tail)
class BubbleTailPainter extends CustomPainter {
  final bool isNight;
  final bool pointingUp;
  final Color fillColor;
  final Color borderColor;

  const BubbleTailPainter({
    required this.isNight,
    required this.pointingUp,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    if (pointingUp) {
      path.moveTo(0, size.height + 0.5);
      path.lineTo(size.width / 2, 0);
      path.lineTo(size.width, size.height + 0.5);
      canvas.drawPath(path, fillPaint);
      final borderPath = Path()
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height);
      canvas.drawPath(borderPath, borderPaint);
    } else {
      path.moveTo(0, -0.5);
      path.lineTo(size.width / 2, size.height);
      path.lineTo(size.width, -0.5);
      canvas.drawPath(path, fillPaint);
      final borderPath = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0);
      canvas.drawPath(borderPath, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BubbleTailPainter oldDelegate) =>
      oldDelegate.isNight != isNight ||
      oldDelegate.pointingUp != pointingUp ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}
