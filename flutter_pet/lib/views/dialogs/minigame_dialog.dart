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
  final VoidCallback? onLaunchFishGame;
  final VoidCallback? onLaunchWand;

  const MinigameDialog({
    super.key,
    required this.model,
    this.isNight = false,
    this.onLaunchFishGame,
    this.onLaunchWand,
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

  int get _remainingRewards => widget.model.minigameRewardsLeft;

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

            if (widget.onLaunchFishGame != null || widget.onLaunchWand != null) ...[
              Container(
                padding: const EdgeInsets.all(PokoSpacing.sm),
                decoration: BoxDecoration(
                  color: widget.isNight ? t.surfaceAlt : PokoPalette.amber_50,
                  borderRadius: BorderRadius.circular(PokoRadius.md),
                  border: Border.all(
                    color: widget.isNight
                        ? PokoPalette.amber_500.withValues(alpha: 0.4)
                        : PokoPalette.amber_200,
                  ),
                ),
                child: Row(
                  children: [
                    if (widget.onLaunchFishGame != null)
                      Expanded(
                        child: BouncyTouchFeedback(
                          scaleDown: 0.95,
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onLaunchFishGame!();
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [PokoPalette.amber_400, PokoPalette.orange_500],
                              ),
                              borderRadius: BorderRadius.circular(PokoRadius.pill),
                            ),
                            child: const Text(
                              '🐟 画布接鱼干',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.onLaunchFishGame != null &&
                        widget.onLaunchWand != null)
                      const SizedBox(width: PokoSpacing.sm),
                    if (widget.onLaunchWand != null)
                      Expanded(
                        child: BouncyTouchFeedback(
                          scaleDown: 0.95,
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onLaunchWand!();
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [PokoPalette.pink_400, PokoPalette.pink_600],
                              ),
                              borderRadius: BorderRadius.circular(PokoRadius.pill),
                            ),
                            child: const Text(
                              '🪶 物理逗猫棒',
                              style: TextStyle(
                                fontSize: PokoFont.caption,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: PokoSpacing.md),
            ],

            // 玩法切换（统一暖色分段托盘）
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: widget.isNight ? t.surfaceAlt : PokoPalette.amber_50,
                borderRadius: BorderRadius.circular(PokoRadius.pill),
                border: Border.all(
                  color: widget.isNight
                      ? t.border
                      : PokoPalette.amber_200.withValues(alpha: 0.78),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Expanded(child: _tabPill('rps', '✊ 猜拳', t)),
                  const SizedBox(width: PokoSpacing.xs),
                  Expanded(child: _tabPill('dice', '🎲 掷骰子', t)),
                ],
              ),
            ),
            const SizedBox(height: PokoSpacing.md),

            if (_tab == 'rps') _buildRps(t) else _buildDice(t),

            if (_result != null) ...[
              const SizedBox(height: PokoSpacing.md),
              Builder(
                builder: (context) {
                  final accent = _result == 'win'
                      ? PokoPalette.emerald_500
                      : (_result == 'draw' ? PokoPalette.amber_500 : PokoPalette.rose_500);
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: PokoSpacing.md,
                      vertical: PokoSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: widget.isNight ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                        width: 1.0,
                      ),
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
                  );
                },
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
        padding: const EdgeInsets.symmetric(vertical: PokoSpacing.xs + 1),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: PokoPalette.brandGradient)
              : null,
          color: selected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(PokoRadius.pill),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: PokoPalette.indigo_500.withValues(alpha: 0.24),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: PokoFont.small,
              fontWeight: FontWeight.bold,
              color: selected
                  ? Colors.white
                  : (widget.isNight ? t.textSecondary : PokoPalette.amber_900),
            ),
          ),
        ),
      ),
    );
  }

  /// 对决擂台卡片：左右双圆章 + 中间渐变 VS 徽标
  Widget _buildArena(String playerEmoji, String petEmoji, PokoTokens t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: PokoSpacing.lg,
        vertical: PokoSpacing.md,
      ),
      decoration: BoxDecoration(
        color: widget.isNight
            ? t.surfaceAlt.withValues(alpha: 0.72)
            : PokoPalette.amber_50.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(PokoRadius.lg),
        border: Border.all(
          color: widget.isNight
              ? t.border
              : PokoPalette.amber_200.withValues(alpha: 0.85),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _contender('你', playerEmoji, t),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: PokoPalette.brandGradient),
              borderRadius: BorderRadius.circular(PokoRadius.pill),
              boxShadow: [
                BoxShadow(
                  color: PokoPalette.indigo_500.withValues(alpha: 0.28),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Text(
              'VS',
              style: TextStyle(
                fontSize: PokoFont.caption,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.8,
              ),
            ),
          ),
          _contender('波可', petEmoji, t),
        ],
      ),
    );
  }

  Widget _contender(String label, String display, PokoTokens t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.isNight ? t.surface : Colors.white,
            border: Border.all(
              color: widget.isNight ? t.borderStrong : PokoPalette.amber_200,
              width: 1.2,
            ),
            boxShadow: PokoShadow.soft(
              widget.isNight ? t.shadow : PokoPalette.amber_900,
            ),
          ),
          child: Text(display, style: const TextStyle(fontSize: PokoFont.huge)),
        ),
        const SizedBox(height: PokoSpacing.xs),
        Text(
          label,
          style: TextStyle(
            fontSize: PokoFont.caption,
            fontWeight: FontWeight.w700,
            color: t.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildRps(PokoTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildArena(_iconFor(_playerPick), _iconFor(_petPick), t),
        const SizedBox(height: PokoSpacing.md),
        Row(
          children: [
            for (final choice in _rpsChoices) ...[
              Expanded(
                child: BouncyTouchFeedback(
                  scaleDown: 0.94,
                  onTap: () => _playRps(choice['id']!),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: PokoSpacing.xs),
                    padding: const EdgeInsets.symmetric(vertical: PokoSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: widget.isNight ? t.surfaceAlt : Colors.white,
                      borderRadius: BorderRadius.circular(PokoRadius.md),
                      border: Border.all(
                        color: widget.isNight ? t.border : PokoPalette.amber_200,
                        width: 1.0,
                      ),
                      boxShadow: PokoShadow.soft(
                        widget.isNight ? t.shadow : PokoPalette.amber_900,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(choice['icon']!, style: const TextStyle(fontSize: PokoFont.display)),
                        const SizedBox(height: PokoSpacing.xxs),
                        Text(
                          choice['name']!,
                          style: TextStyle(
                            fontSize: PokoFont.caption,
                            fontWeight: FontWeight.w700,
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
        _buildArena(
          _playerDie == 0 ? '🎲' : '$_playerDie',
          _petDie == 0 ? '🎲' : '$_petDie',
          t,
        ),
        const SizedBox(height: PokoSpacing.md),
        SizedBox(
          width: double.infinity,
          child: BouncyTouchFeedback(
            scaleDown: 0.96,
            onTap: _rollDice,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: PokoSpacing.md),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: PokoPalette.brandGradient),
                borderRadius: BorderRadius.circular(PokoRadius.pill),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.0,
                ),
                boxShadow: PokoShadow.card(PokoPalette.indigo_500),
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
