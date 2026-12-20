import 'dart:async';

import 'package:flutter/foundation.dart';

/// 专注计时器。
///
/// 用「结束时刻」而不是「每秒减一」来算剩余时间：系统计时器会被推迟，
/// 逐秒递减会越走越慢；按结束时刻算，中途卡顿也不会让 25 分钟变成 27 分钟。
class FocusTimer extends ChangeNotifier {
  FocusTimer({this.onCompleted});

  /// 计时完成时回调（参数是这次专注的分钟数）
  void Function(int minutes)? onCompleted;

  Timer? _ticker;
  DateTime? _endAt;
  int _plannedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _running = false;
  bool _completed = false;

  int get plannedMinutes => _plannedMinutes;
  int get remainingSeconds => _remainingSeconds;
  bool get isRunning => _running;
  bool get isCompleted => _completed;

  /// 还没开始（或已重置）
  bool get isIdle => !_running && !_completed && _remainingSeconds == _plannedMinutes * 60;

  /// 已完成的进度 0..1
  double get progress {
    final total = _plannedMinutes * 60;
    if (total <= 0) return 0;
    return (1 - _remainingSeconds / total).clamp(0.0, 1.0);
  }

  String get clockText {
    final m = _remainingSeconds ~/ 60;
    final s = _remainingSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void start(int minutes) {
    _plannedMinutes = minutes;
    _remainingSeconds = minutes * 60;
    _completed = false;
    _endAt = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _running = true;
    _startTicker();
    notifyListeners();
  }

  void pause() {
    if (!_running) return;
    _running = false;
    _ticker?.cancel();
    _remainingSeconds = _leftSeconds();
    notifyListeners();
  }

  void resume() {
    if (_running || _completed || _remainingSeconds <= 0) return;
    _endAt = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _running = true;
    _startTicker();
    notifyListeners();
  }

  void reset() {
    _ticker?.cancel();
    _running = false;
    _completed = false;
    _remainingSeconds = _plannedMinutes * 60;
    _endAt = null;
    notifyListeners();
  }

  int _leftSeconds() {
    final end = _endAt;
    if (end == null) return _remainingSeconds;
    final left = end.difference(DateTime.now()).inSeconds;
    return left < 0 ? 0 : left;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  void _tick() {
    final left = _leftSeconds();
    if (left <= 0) {
      _ticker?.cancel();
      _ticker = null;
      _running = false;
      _completed = true;
      _remainingSeconds = 0;
      notifyListeners();
      onCompleted?.call(_plannedMinutes);
      return;
    }
    if (left != _remainingSeconds) {
      _remainingSeconds = left;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
