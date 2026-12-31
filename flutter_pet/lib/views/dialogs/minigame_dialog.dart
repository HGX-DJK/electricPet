import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/pet_model.dart';
import '../../services/haptic_service.dart';
import '../../services/sound_service.dart';
import '../../theme/poko_theme.dart';
import '../../widgets/bouncy_touch_feedback.dart';

/// 小游戏：猜拳 & 掷骰子（移植桌面端 pet/model.py 的 play_minigame 胜负结算）。
///
/// 此前移动端只有毛线球 / 激光笔这类「无胜负」互动，才艺点播也只播动画。
/// 这里补上带胜负与奖励闭环的两个小游戏，并把奖励接进经验 / 金币 / 心情。
class MinigameDialog extends StatefulWidget {
  final PetModel model;
  final bool isNight;

  const MinigameDialog({
    super.key,
    required this.model,
    this.isNight = false,
  });

  @override
  State<MinigameDialog> createState() => _MinigameDialogState();
}

class _MinigameDialogState extends State<MinigameDialog> {
  static const List<Map<String, String>> _rpsChoices = <Map<String, String>>[
    {'id': 'rock', 'icon': '✊', 'name': '石头'},
    {'id': 'scissors', 'icon': '✌️', 'name': '剪刀'},
    {'id': 'paper', 'icon': '✋', 'name': '布'},
  ];

  String _tab = 'rps';
  String? _playerPick;
  String? _petPick;
  String? _result;
  Map<String, num>? _reward;
  int _playerDie = 0;
  int _petDie = 0;

  int get _remainingRewards {
    final left = PetModel.dailyMinigameRewardCap - widget.model.minigameRewardsToday;
    return left < 0 ? 0 : left;
  }

  void _playRps(String pick) {
    final rnd = math.Random();
    final petPick = _rpsChoices[rnd.nextInt(_rpsChoices.length)]['id']!;
    String result;
    if (pick == petPick) {
      result = 'draw';
    } else if ((pick == 'rock' && petPick == 'scissors') ||
        (pick == 'scissors' && petPick == 'paper') ||
        (pick == 'paper' && petPick == 'rock')) {
      result = 'win';
    } else {
      result = 'lose';
    }
    _settle(result, playerPick: pick, petPick: petPick);
  }

  void _rollDice() {
    final rnd = math.Random();
    final mine = 1 + rnd.nextInt(6);
    final theirs = 1 + rnd.nextInt(6);
    final result = mine > theirs ? 'win' : (mine == theirs ? 'draw' : 'lose');
    _settle(result, playerDie: mine, petDie: theirs);
  }

  void _settle(
    String result, {
    String? playerPick,
    String? petPick,
    int playerDie = 0,
    int petDie = 0,
  }) {
    final reward = widget.model.settleMinigame(result);
    if (result == 'win') {
      HapticService.medium();
    } else {
      HapticService.light();
    }
    SoundService.playPop();
    setState(() {
      _tab = playerPick != null ? 'rps' : 'dice';
      _result = result;
      _reward = reward;
      _playerPick = playerPick;
      _petPick = petPick;
      _playerDie = playerDie;
      _petDie = petDie;
    });
  }

  String get _resultText {
    switch (_result) {
      case 'win':
        return '🎉 你赢啦！波可甘拜下风~';
      case 'draw':
        return '🤝 平局！心有灵犀一点通~';
      case 'lose':
        return '😿 这次被波可赢走啦，再来一局！';
      default:
        return '';
    }
  }

  String get _rewardText {
    final r = _reward;
    if (r == null) return '';
    if (r['rewarded'] == 0) {
      return '今日奖励次数已用完，本局只娱乐不加数值~';
    }
    final parts = <String>[];
    if ((r['coins'] as num) > 0) parts.add('金币 +${(r['coins'] as num).toInt()}');
    if ((r['exp'] as num) > 0) parts.add('经验 +${(r['exp'] as num).toInt()}');
    final mood = (r['mood'] as num).toDouble();
    if (mood > 0) parts.add('心情 +${mood.toInt()}');
    if (mood < 0) parts.add('心情 ${mood.toInt()}');
    return parts.isEmpty ? '' : parts.join(' · ');
  }

  String _iconFor(String? id) {
    if (id == null) return '❔';
    return _rpsChoices.firstWhere((c) => c['id'] == id)['icon']!;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.poko(widget.isNight);
    return PokoSheetShell(
      isNight: widget.isNight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PokoSpacing.xl,
          0,
          PokoSpacing.xl,
          PokoSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('🎲', style: TextStyle(fontSize: PokoFont.displayMd)),
                    const SizedBox(width: PokoSpacing.sm),
                    Text(
                      '和波可玩小游戏',
                      style: TextStyle(
                        fontSize: PokoFont.title,
                        fontWeight: FontWeight.bold,
                        color: t.textPrimary,
                      ),
                    ),
                  ],
                ),
                BouncyTouchFeedback(
                  scaleDown: 0.9,
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(PokoSpacing.xs),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close, size: 18, color: t.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: PokoSpacing.xs),
            Text(
              '今日剩余奖励局数：$_remainingRewards / ${PetModel.dailyMinigameRewardCap}',
              style: TextStyle(
                fontSize: PokoFont.caption,
                color: t.textSecondary,
              ),
            ),
            const SizedBox(height: PokoSpacing.md),

            // 玩法切换
            Row(
              children: [
                Expanded(child: _tabPill('rps', '✊ 猜拳', t)),
                const SizedBox(width: PokoSpacing.sm),
                Expanded(child: _tabPill('dice', '🎲 掷骰子', t)),
              ],
            ),
            const SizedBox(height: PokoSpacing.md),

            if (_tab == 'rps') _buildRps(t) else _buildDice(t),

            if (_result != null) ...[
              const SizedBox(height: PokoSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(PokoSpacing.sm),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(PokoRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _resultText,
                      style: TextStyle(
                        fontSize: PokoFont.body,
                        fontWeight: FontWeight.bold,
                        color: t.textPrimary,
                      ),
                    ),
                    if (_rewardText.isNotEmpty) ...[
                      const SizedBox(height: PokoSpacing.xxs),
                      Text(
                        _rewardText,
                        style: TextStyle(
                          fontSize: PokoFont.caption,
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tabPill(String id, String label, PokoTokens t) {
    final selected = _tab == id;
    return BouncyTouchFeedback(
      scaleDown: 0.96,
      onTap: () => setState(() => _tab = id),
      child: AnimatedContainer(
        duration: PokoDuration.base,
        padding: const EdgeInsets.symmetric(vertical: PokoSpacing.xs),
        decoration: BoxDecoration(
          color: selected ? PokoPalette.violet_500 : t.surfaceAlt,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: PokoFont.small,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : t.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRps(PokoTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('你 ${_iconFor(_playerPick)}', style: const TextStyle(fontSize: PokoFont.headline)),
            const SizedBox(width: PokoSpacing.lg),
            Text('波可 ${_iconFor(_petPick)}', style: const TextStyle(fontSize: PokoFont.headline)),
          ],
        ),
        const SizedBox(height: PokoSpacing.sm),
        Row(
          children: [
            for (final choice in _rpsChoices) ...[
              Expanded(
                child: BouncyTouchFeedback(
                  scaleDown: 0.94,
                  onTap: () => _playRps(choice['id']!),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: PokoSpacing.xxs),
                    padding: const EdgeInsets.symmetric(vertical: PokoSpacing.sm),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      border: Border.all(color: t.border, width: 1.0),
                    ),
                    child: Column(
                      children: [
                        Text(choice['icon']!, style: const TextStyle(fontSize: PokoFont.display)),
                        const SizedBox(height: PokoSpacing.xxs),
                        Text(
                          choice['name']!,
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildDice(PokoTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('你 ${_playerDie == 0 ? '🎲' : _playerDie}', style: const TextStyle(fontSize: PokoFont.headline)),
            const SizedBox(width: PokoSpacing.lg),
            Text('波可 ${_petDie == 0 ? '🎲' : _petDie}', style: const TextStyle(fontSize: PokoFont.headline)),
          ],
        ),
        const SizedBox(height: PokoSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: BouncyTouchFeedback(
            scaleDown: 0.96,
            onTap: _rollDice,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: PokoSpacing.sm),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [PokoPalette.violet_500, PokoPalette.indigo_500],
                ),
                borderRadius: BorderRadius.circular(PokoRadius.pill),
              ),
              child: const Center(
                child: Text(
                  '掷骰子比大小 🎲',
                  style: TextStyle(
                    fontSize: PokoFont.body,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
