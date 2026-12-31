import 'package:flutter/material.dart';

import '../theme/poko_theme.dart';

/// 统一的底部弹层唤起方式。
///
/// 此前各处直接 `showModalBottomSheet`，走 Material 默认动效，与
/// [PokoDuration] / [PokoCurves] 令牌脱节（进出场曲线、时长各弹层不一致）。
/// 这里统一收口：入场 settle + standard，退场 fast + exit。
Future<T?> showPokoSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  Color? barrierColor,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: isScrollControlled,
    barrierColor: barrierColor,
    sheetAnimationStyle: const AnimationStyle(
      duration: PokoDuration.settle,
      curve: PokoCurves.standard,
      reverseDuration: PokoDuration.fast,
      reverseCurve: PokoCurves.exit,
    ),
    builder: builder,
  );
}
