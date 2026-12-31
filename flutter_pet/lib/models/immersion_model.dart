import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 波可此刻的一个轻量小心愿（主画布实时引导下一件事）。
class PokoWish {
  final String id;
  final String actionKey;
  final String emoji;
  final String prompt;
  final int target;
  int progress;
  final int rewardCoins;
  final int rewardExp;
  final int rewardIntimacy;

  PokoWish({
    required this.id,
    required this.actionKey,
    required this.emoji,
    required this.prompt,
    required this.target,
    this.progress = 0,
    this.rewardCoins = 15,
    this.rewardExp = 20,
    this.rewardIntimacy = 4,
  });

  bool get isDone => progress >= target;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'actionKey': actionKey,
        'emoji': emoji,
        'prompt': prompt,
        'target': target,
        'progress': progress,
        'rewardCoins': rewardCoins,
        'rewardExp': rewardExp,
        'rewardIntimacy': rewardIntimacy,
      };

  static PokoWish fromMap(Map<String, dynamic> m) => PokoWish(
        id: (m['id'] ?? 'wish_pet') as String,
        actionKey: (m['actionKey'] ?? 'pet') as String,
        emoji: (m['emoji'] ?? '🤚') as String,
        prompt: (m['prompt'] ?? '摸摸波可的小脑袋') as String,
        target: ((m['target'] as num?)?.toInt() ?? 1).clamp(1, 20),
        progress: ((m['progress'] as num?)?.toInt() ?? 0).clamp(0, 20),
        rewardCoins: (m['rewardCoins'] as num?)?.toInt() ?? 15,
        rewardExp: (m['rewardExp'] as num?)?.toInt() ?? 20,
        rewardIntimacy: (m['rewardIntimacy'] as num?)?.toInt() ?? 4,
      );
}

/// 每日 3 项轻目标之一。
class DailyQuest {
  final String id;
  final String actionKey;
  final String emoji;
  final String title;
  final String subtitle;
  final int target;
  int progress;
  final int rewardCoins;
  final int rewardExp;
  bool claimed;

  DailyQuest({
    required this.id,
    required this.actionKey,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.target,
    this.progress = 0,
    this.rewardCoins = 15,
    this.rewardExp = 15,
    this.claimed = false,
  });

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !claimed;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'actionKey': actionKey,
        'emoji': emoji,
        'title': title,
        'subtitle': subtitle,
        'target': target,
        'progress': progress,
        'rewardCoins': rewardCoins,
        'rewardExp': rewardExp,
        'claimed': claimed,
      };

  static DailyQuest fromMap(Map<String, dynamic> m) => DailyQuest(
        id: (m['id'] ?? '') as String,
        actionKey: (m['actionKey'] ?? 'pet') as String,
        emoji: (m['emoji'] ?? '✨') as String,
        title: (m['title'] ?? '每日互动') as String,
        subtitle: (m['subtitle'] ?? '') as String,
        target: ((m['target'] as num?)?.toInt() ?? 1).clamp(1, 30),
        progress: ((m['progress'] as num?)?.toInt() ?? 0).clamp(0, 30),
        rewardCoins: (m['rewardCoins'] as num?)?.toInt() ?? 15,
        rewardExp: (m['rewardExp'] as num?)?.toInt() ?? 15,
        claimed: (m['claimed'] as bool?) ?? false,
      );
}

/// 探险路线定义。
class ExpeditionRoute {
  final String id;
  final String name;
  final String emoji;
  final int durationSeconds;
  final String subtitle;
  final String accentTag;
  final int rewardCoinsMin;
  final int rewardCoinsMax;
  final int rewardIntimacy;
  final List<String> souvenirIds;
  final List<String> storyTemplates;

  const ExpeditionRoute({
    required this.id,
    required this.name,
    required this.emoji,
    required this.durationSeconds,
    required this.subtitle,
    required this.accentTag,
    required this.rewardCoinsMin,
    required this.rewardCoinsMax,
    required this.rewardIntimacy,
    required this.souvenirIds,
    required this.storyTemplates,
  });

  String get durationLabel {
    if (durationSeconds < 60) return '$durationSeconds 秒';
    return '${durationSeconds ~/ 60} 分钟';
  }
}

/// 行囊物品（零食 / 护身符）。
class ExpeditionItem {
  final String id;
  final String emoji;
  final String name;
  final String bonusHint;
  final int coinBonus;
  final int intimacyBonus;

  const ExpeditionItem({
    required this.id,
    required this.emoji,
    required this.name,
    required this.bonusHint,
    this.coinBonus = 0,
    this.intimacyBonus = 0,
  });
}

/// 纪念品图鉴项。
class SouvenirDef {
  final String id;
  final String routeId;
  final String emoji;
  final String name;
  final String desc;

  const SouvenirDef({
    required this.id,
    required this.routeId,
    required this.emoji,
    required this.name,
    required this.desc,
  });
}

/// 进行中的外出探险记录。
class ActiveExpedition {
  final String routeId;
  final String snackId;
  final String charmId;
  final int departedAtMs;
  final int durationSeconds;

  const ActiveExpedition({
    required this.routeId,
    required this.snackId,
    required this.charmId,
    required this.departedAtMs,
    required this.durationSeconds,
  });

  int remainingSeconds(int nowMs) {
    final elapsed = ((nowMs - departedAtMs) / 1000).floor();
    return math.max(0, durationSeconds - math.max(0, elapsed));
  }

  double progress(int nowMs) {
    if (durationSeconds <= 0) return 1.0;
    final elapsed = (nowMs - departedAtMs) / 1000.0;
    return (elapsed / durationSeconds).clamp(0.0, 1.0);
  }

  bool isArrived(int nowMs) => remainingSeconds(nowMs) <= 0;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'routeId': routeId,
        'snackId': snackId,
        'charmId': charmId,
        'departedAtMs': departedAtMs,
        'durationSeconds': durationSeconds,
      };

  static ActiveExpedition fromMap(Map<String, dynamic> m) => ActiveExpedition(
        routeId: (m['routeId'] ?? 'sunlit_bakery') as String,
        snackId: (m['snackId'] ?? 'dry_fish') as String,
        charmId: (m['charmId'] ?? 'lucky_bell') as String,
        departedAtMs: (m['departedAtMs'] as num?)?.toInt() ?? 0,
        durationSeconds: (m['durationSeconds'] as num?)?.toInt() ?? 60,
      );
}

/// 波可寄回的明信片。
class ExpeditionPostcard {
  final String id;
  final String routeId;
  final String snackId;
  final String charmId;
  final int timestampMs;
  final String title;
  final String story;
  final String souvenirId;
  final int coinsEarned;
  final int intimacyEarned;
  final bool isNewSouvenir;

  const ExpeditionPostcard({
    required this.id,
    required this.routeId,
    required this.snackId,
    required this.charmId,
    required this.timestampMs,
    required this.title,
    required this.story,
    required this.souvenirId,
    required this.coinsEarned,
    required this.intimacyEarned,
    required this.isNewSouvenir,
  });

  String get dateText {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.'
        '${d.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'routeId': routeId,
        'snackId': snackId,
        'charmId': charmId,
        'timestampMs': timestampMs,
        'title': title,
        'story': story,
        'souvenirId': souvenirId,
        'coinsEarned': coinsEarned,
        'intimacyEarned': intimacyEarned,
        'isNewSouvenir': isNewSouvenir,
      };

  static ExpeditionPostcard fromMap(Map<String, dynamic> m) =>
      ExpeditionPostcard(
        id: (m['id'] ?? '') as String,
        routeId: (m['routeId'] ?? 'sunlit_bakery') as String,
        snackId: (m['snackId'] ?? 'dry_fish') as String,
        charmId: (m['charmId'] ?? 'lucky_bell') as String,
        timestampMs: (m['timestampMs'] as num?)?.toInt() ?? 0,
        title: (m['title'] ?? '旅途明信片') as String,
        story: (m['story'] ?? '') as String,
        souvenirId: (m['souvenirId'] ?? 'croissant_badge') as String,
        coinsEarned: (m['coinsEarned'] as num?)?.toInt() ?? 15,
        intimacyEarned: (m['intimacyEarned'] as num?)?.toInt() ?? 4,
        isNewSouvenir: (m['isNewSouvenir'] as bool?) ?? false,
      );
}

/// 一次互动推进后的结果（供主界面即时弹奖励反馈）。
class ImmersionActionOutcome {
  final PokoWish? completedWish;
  final List<DailyQuest> newlyReadyQuests;

  const ImmersionActionOutcome({
    this.completedWish,
    this.newlyReadyQuests = const <DailyQuest>[],
  });
}

/// 沉浸玩法总模型：
/// 1. 实时小心愿（下一件事牵引）
/// 2. 每日 3 项轻目标 + 星愿宝箱
/// 3. 外出探险 + 明信片手账 + 12 件纪念品图鉴
/// 4. 接小鱼干最高分记录
class ImmersionModel extends ChangeNotifier {
  static const String storageKey = 'poko_immersion_v1';
  static const int maxPostcards = 30;
  static const int dailyChestCoins = 50;
  static const int dailyChestExp = 40;
  static const int dailyChestIntimacy = 10;

  static const List<ExpeditionItem> snacks = <ExpeditionItem>[
    ExpeditionItem(
      id: 'dry_fish',
      emoji: '🐟',
      name: '香脆小鱼干',
      bonusHint: '金币 +5',
      coinBonus: 5,
    ),
    ExpeditionItem(
      id: 'berry_puff',
      emoji: '🍓',
      name: '草莓奶油泡芙',
      bonusHint: '羁绊 +3',
      intimacyBonus: 3,
    ),
    ExpeditionItem(
      id: 'matcha_treat',
      emoji: '🍵',
      name: '抹茶猫条',
      bonusHint: '金币 +3 · 羁绊 +2',
      coinBonus: 3,
      intimacyBonus: 2,
    ),
  ];

  static const List<ExpeditionItem> charms = <ExpeditionItem>[
    ExpeditionItem(
      id: 'lucky_bell',
      emoji: '🔔',
      name: '招财小金铃',
      bonusHint: '金币 +8',
      coinBonus: 8,
    ),
    ExpeditionItem(
      id: 'teru_doll',
      emoji: '☀️',
      name: '晴天布偶',
      bonusHint: '羁绊 +4',
      intimacyBonus: 4,
    ),
    ExpeditionItem(
      id: 'retro_cam',
      emoji: '📷',
      name: '复古胶片机',
      bonusHint: '金币 +4 · 羁绊 +2',
      coinBonus: 4,
      intimacyBonus: 2,
    ),
  ];

  static const List<ExpeditionRoute> routes = <ExpeditionRoute>[
    ExpeditionRoute(
      id: 'sunlit_bakery',
      name: '街角可颂面包房',
      emoji: '🥐',
      durationSeconds: 60,
      subtitle: '刚出炉的黄油香气飘满整条巷子',
      accentTag: '1 分钟快闪',
      rewardCoinsMin: 18,
      rewardCoinsMax: 28,
      rewardIntimacy: 5,
      souvenirIds: ['croissant_badge', 'butter_sticker', 'warm_lamp_ticket'],
      storyTemplates: [
        '蹲在橱窗前闻了一整分钟可颂香气，老板娘笑眯眯塞给我一份小纪念～',
        '阳光把面包房门口的瓷砖晒得暖暖的，我边吃{snack}边和橘猫店长打了招呼！',
      ],
    ),
    ExpeditionRoute(
      id: 'sakura_alley',
      name: '樱花老街屋檐',
      emoji: '🌸',
      durationSeconds: 300,
      subtitle: '粉白花瓣跟着晚风落满青瓦屋脊',
      accentTag: '5 分钟漫步',
      rewardCoinsMin: 30,
      rewardCoinsMax: 46,
      rewardIntimacy: 8,
      souvenirIds: ['sakura_bookmark', 'tile_windchime', 'lantern_knot'],
      storyTemplates: [
        '顺着老街屋檐一路追着樱花瓣跑，{charm}叮叮当当响了一路，路人都在拍我！',
        '在旧书摊门口打了个小盹，醒来时耳朵上正好落着一朵粉粉的樱花～',
      ],
    ),
    ExpeditionRoute(
      id: 'starry_pier',
      name: '星光海边栈桥',
      emoji: '🌊',
      durationSeconds: 900,
      subtitle: '晚潮拍打木栈桥，海面碎着星光',
      accentTag: '15 分钟远足',
      rewardCoinsMin: 52,
      rewardCoinsMax: 74,
      rewardIntimacy: 12,
      souvenirIds: ['sea_glass_shell', 'blue_tide_bottle', 'ferry_ticket'],
      storyTemplates: [
        '海风把毛吹得蓬蓬的，我踩着浪花捡回了一件亮晶晶的小宝贝带给你～',
        '坐在栈桥尽头分完{snack}，远处的渔船亮着橘灯，海浪像摇篮曲一样温柔！',
      ],
    ),
    ExpeditionRoute(
      id: 'cloud_observatory',
      name: '云端观星天文台',
      emoji: '🔭',
      durationSeconds: 1800,
      subtitle: '穿越薄雾山坡，摸到最亮的星星',
      accentTag: '30 分钟奇旅',
      rewardCoinsMin: 80,
      rewardCoinsMax: 112,
      rewardIntimacy: 18,
      souvenirIds: ['star_pocketwatch', 'meteor_jar', 'galaxy_stamp'],
      storyTemplates: [
        '扒着大望远镜看完了整条银河，还带着{charm}许下了一个“永远陪你”的小愿望！',
        '山顶的晚风清凉又安静，我把最闪的一颗星光装进信封寄回小窝啦～',
      ],
    ),
  ];

  static const List<SouvenirDef> souvenirs = <SouvenirDef>[
    SouvenirDef(
      id: 'croissant_badge',
      routeId: 'sunlit_bakery',
      emoji: '🥐',
      name: '焦糖可颂徽章',
      desc: '酥脆金黄的小别针',
    ),
    SouvenirDef(
      id: 'butter_sticker',
      routeId: 'sunlit_bakery',
      emoji: '🧈',
      name: '奶油黄油贴纸',
      desc: '散发淡淡甜香的手账贴',
    ),
    SouvenirDef(
      id: 'warm_lamp_ticket',
      routeId: 'sunlit_bakery',
      emoji: '🎫',
      name: '暖灯排队票根',
      desc: '第一炉出炉的纪念票',
    ),
    SouvenirDef(
      id: 'sakura_bookmark',
      routeId: 'sakura_alley',
      emoji: '🌸',
      name: '樱花干花书签',
      desc: '夹进旧书里的粉色春日',
    ),
    SouvenirDef(
      id: 'tile_windchime',
      routeId: 'sakura_alley',
      emoji: '🎐',
      name: '瓦片风铃吊坠',
      desc: '轻摇就能听见老街风声',
    ),
    SouvenirDef(
      id: 'lantern_knot',
      routeId: 'sakura_alley',
      emoji: '🏮',
      name: '古街红灯笼结',
      desc: '系在行囊上的平安小结',
    ),
    SouvenirDef(
      id: 'sea_glass_shell',
      routeId: 'starry_pier',
      emoji: '🐚',
      name: '海玻璃贝壳',
      desc: '被浪花打磨得温润剔透',
    ),
    SouvenirDef(
      id: 'blue_tide_bottle',
      routeId: 'starry_pier',
      emoji: '🫙',
      name: '蓝眼泪沙瓶',
      desc: '摇一摇会泛起细碎微光',
    ),
    SouvenirDef(
      id: 'ferry_ticket',
      routeId: 'starry_pier',
      emoji: '⛴️',
      name: '码头小船票',
      desc: '印着海鸥图案的旧船票',
    ),
    SouvenirDef(
      id: 'star_pocketwatch',
      routeId: 'cloud_observatory',
      emoji: '🕰️',
      name: '星轨铜怀表',
      desc: '刻着十二星座的微型表壳',
    ),
    SouvenirDef(
      id: 'meteor_jar',
      routeId: 'cloud_observatory',
      emoji: '🌠',
      name: '流星许愿瓶',
      desc: '盛满山顶夜空星尘',
    ),
    SouvenirDef(
      id: 'galaxy_stamp',
      routeId: 'cloud_observatory',
      emoji: '📮',
      name: '银河明信片戳',
      desc: '天文台限定的珍藏邮戳',
    ),
  ];

  static const List<Map<String, dynamic>> _wishTemplates =
      <Map<String, dynamic>>[
    {
      'id': 'wish_pet',
      'actionKey': 'pet',
      'emoji': '🤚',
      'prompt': '想让你摸摸脑袋',
      'target': 2,
    },
    {
      'id': 'wish_wand',
      'actionKey': 'wand',
      'emoji': '🪶',
      'prompt': '挥挥羽毛逗猫棒',
      'target': 1,
    },
    {
      'id': 'wish_bath',
      'actionKey': 'bath',
      'emoji': '🫧',
      'prompt': '搓个香香泡泡澡',
      'target': 1,
    },
    {
      'id': 'wish_fish',
      'actionKey': 'fish_game',
      'emoji': '🐟',
      'prompt': '玩一局接小鱼干',
      'target': 1,
    },
    {
      'id': 'wish_scratch',
      'actionKey': 'scratch',
      'emoji': '🪵',
      'prompt': '去猫抓柱磨磨爪',
      'target': 1,
    },
    {
      'id': 'wish_feed',
      'actionKey': 'feed',
      'emoji': '🍱',
      'prompt': '投喂一点小零食',
      'target': 1,
    },
    {
      'id': 'wish_encounter',
      'actionKey': 'encounter',
      'emoji': '🦋',
      'prompt': '点点房间小奇遇',
      'target': 1,
    },
  ];

  static const List<Map<String, dynamic>> _questPoolsA =
      <Map<String, dynamic>>[
    {
      'actionKey': 'pet',
      'emoji': '🤚',
      'title': '贴贴抚摸 3 次',
      'subtitle': '轻抚波可的脑袋或下巴',
      'target': 3,
      'coins': 15,
      'exp': 15,
    },
    {
      'actionKey': 'feed',
      'emoji': '🍱',
      'title': '暖心投喂 2 次',
      'subtitle': '食碗、零食托盘或喝水都可以',
      'target': 2,
      'coins': 18,
      'exp': 18,
    },
  ];

  static const List<Map<String, dynamic>> _questPoolsB =
      <Map<String, dynamic>>[
    {
      'actionKey': 'play',
      'emoji': '🪶',
      'title': '元气玩耍 2 次',
      'subtitle': '逗猫棒、接小鱼干、激光笔或毛线球',
      'target': 2,
      'coins': 20,
      'exp': 20,
    },
    {
      'actionKey': 'fish_game',
      'emoji': '🐟',
      'title': '挑战接小鱼干 1 局',
      'subtitle': '在地板左右滑动接住飘落小鱼',
      'target': 1,
      'coins': 20,
      'exp': 22,
    },
  ];

  static const List<Map<String, dynamic>> _questPoolsC =
      <Map<String, dynamic>>[
    {
      'actionKey': 'bath',
      'emoji': '🫧',
      'title': '泡泡洗香香 1 次',
      'subtitle': '亲手给波可揉泡泡、冲水并吹干',
      'target': 1,
      'coins': 20,
      'exp': 20,
    },
    {
      'actionKey': 'room',
      'emoji': '🪴',
      'title': '探索小窝互动 2 次',
      'subtitle': '猫抓柱、猫草或房间小奇遇',
      'target': 2,
      'coins': 18,
      'exp': 18,
    },
    {
      'actionKey': 'encounter',
      'emoji': '🎁',
      'title': '发现房间奇遇 1 次',
      'subtitle': '留意窗台访客、蝴蝶、纸箱或礼物',
      'target': 1,
      'coins': 20,
      'exp': 20,
    },
  ];

  static String dayKeyOf(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  static ExpeditionRoute routeById(String id) => routes.firstWhere(
        (r) => r.id == id,
        orElse: () => routes.first,
      );

  static ExpeditionItem snackById(String id) => snacks.firstWhere(
        (s) => s.id == id,
        orElse: () => snacks.first,
      );

  static ExpeditionItem charmById(String id) => charms.firstWhere(
        (c) => c.id == id,
        orElse: () => charms.first,
      );

  static SouvenirDef souvenirById(String id) => souvenirs.firstWhere(
        (s) => s.id == id,
        orElse: () => souvenirs.first,
      );

  final math.Random _rng = math.Random();
  String _dayKey = '';
  late PokoWish _activeWish;
  List<DailyQuest> _dailyQuests = <DailyQuest>[];
  bool _dailyChestClaimed = false;
  ActiveExpedition? _activeExpedition;
  final List<ExpeditionPostcard> _postcards = <ExpeditionPostcard>[];
  final Set<String> _collectedSouvenirs = <String>{};
  int _bestFishScore = 0;
  int _unreadPostcards = 0;

  Timer? _saveTimer;
  Timer? _expeditionTicker;
  bool _dirty = false;
  bool _disposed = false;
  bool _loaded = false;

  ImmersionModel() {
    _dayKey = dayKeyOf(DateTime.now());
    _activeWish = _buildWishFromTemplate(_wishTemplates.first);
    _dailyQuests = _generateQuestsForDay(_dayKey);
  }

  bool get isLoaded => _loaded;
  String get dayKey => _dayKey;
  PokoWish get activeWish => _activeWish;
  List<DailyQuest> get dailyQuests => List<DailyQuest>.unmodifiable(_dailyQuests);
  bool get dailyChestClaimed => _dailyChestClaimed;
  ActiveExpedition? get activeExpedition => _activeExpedition;
  List<ExpeditionPostcard> get postcards =>
      List<ExpeditionPostcard>.unmodifiable(_postcards);
  Set<String> get collectedSouvenirs =>
      Set<String>.unmodifiable(_collectedSouvenirs);
  int get bestFishScore => _bestFishScore;
  int get unreadPostcards => _unreadPostcards;

  int get completedQuestCount =>
      _dailyQuests.where((q) => q.isCompleted).length;
  int get unclaimedQuestCount =>
      _dailyQuests.where((q) => q.canClaim).length;
  bool get canClaimDailyChest =>
      _dailyQuests.isNotEmpty &&
      _dailyQuests.every((q) => q.isCompleted) &&
      !_dailyChestClaimed;
  bool get hasAnyDailyReward => unclaimedQuestCount > 0 || canClaimDailyChest;

  bool get isExpeditionActive => _activeExpedition != null;

  bool get isExpeditionArrived {
    final active = _activeExpedition;
    if (active == null) return false;
    return active.isArrived(DateTime.now().millisecondsSinceEpoch);
  }

  String get expeditionRemainingText {
    final active = _activeExpedition;
    if (active == null) return '00:00';
    final rem = active.remainingSeconds(DateTime.now().millisecondsSinceEpoch);
    final mins = (rem ~/ 60).toString().padLeft(2, '0');
    final secs = (rem % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  double get expeditionProgress {
    final active = _activeExpedition;
    if (active == null) return 0.0;
    return active.progress(DateTime.now().millisecondsSinceEpoch);
  }

  /// 确保当前每日任务对应今天；跨天时自动刷新。
  bool ensureToday([DateTime? now]) {
    final today = dayKeyOf(now ?? DateTime.now());
    if (_dayKey == today && _dailyQuests.length == 3) return false;
    _dayKey = today;
    _dailyQuests = _generateQuestsForDay(today);
    _dailyChestClaimed = false;
    _scheduleSave();
    return true;
  }

  PokoWish _buildWishFromTemplate(Map<String, dynamic> tpl) => PokoWish(
        id: tpl['id'] as String,
        actionKey: tpl['actionKey'] as String,
        emoji: tpl['emoji'] as String,
        prompt: tpl['prompt'] as String,
        target: tpl['target'] as int,
      );

  List<DailyQuest> _generateQuestsForDay(String day) {
    final seed = day.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7FFFFFFF);
    final a = _questPoolsA[seed % _questPoolsA.length];
    final b = _questPoolsB[(seed ~/ 3) % _questPoolsB.length];
    final c = _questPoolsC[(seed ~/ 7) % _questPoolsC.length];
    return <DailyQuest>[
      DailyQuest(
        id: '${day}_q0',
        actionKey: a['actionKey'] as String,
        emoji: a['emoji'] as String,
        title: a['title'] as String,
        subtitle: a['subtitle'] as String,
        target: a['target'] as int,
        rewardCoins: a['coins'] as int,
        rewardExp: a['exp'] as int,
      ),
      DailyQuest(
        id: '${day}_q1',
        actionKey: b['actionKey'] as String,
        emoji: b['emoji'] as String,
        title: b['title'] as String,
        subtitle: b['subtitle'] as String,
        target: b['target'] as int,
        rewardCoins: b['coins'] as int,
        rewardExp: b['exp'] as int,
      ),
      DailyQuest(
        id: '${day}_q2',
        actionKey: c['actionKey'] as String,
        emoji: c['emoji'] as String,
        title: c['title'] as String,
        subtitle: c['subtitle'] as String,
        target: c['target'] as int,
        rewardCoins: c['coins'] as int,
        rewardExp: c['exp'] as int,
      ),
    ];
  }

  bool _questMatchesAction(DailyQuest q, String actionKey) {
    if (q.actionKey == actionKey) return true;
    if (q.actionKey == 'play' &&
        (actionKey == 'wand' || actionKey == 'fish_game' || actionKey == 'laser')) {
      return true;
    }
    if (q.actionKey == 'room' &&
        (actionKey == 'scratch' || actionKey == 'grass' || actionKey == 'encounter')) {
      return true;
    }
    return false;
  }

  bool _wishMatchesAction(PokoWish w, String actionKey) {
    if (w.actionKey == actionKey) return true;
    if (w.actionKey == 'wand' && actionKey == 'play') return false;
    return false;
  }

  /// 记录一次玩家互动，同步推进小心愿与每日任务。
  ImmersionActionOutcome recordAction(String actionKey, {int amount = 1}) {
    if (amount <= 0) return const ImmersionActionOutcome();
    ensureToday();
    var changed = false;
    final newlyReady = <DailyQuest>[];

    for (final q in _dailyQuests) {
      if (q.isCompleted) continue;
      if (!_questMatchesAction(q, actionKey)) continue;
      q.progress = math.min(q.target, q.progress + amount);
      changed = true;
      if (q.isCompleted) {
        newlyReady.add(q);
      }
    }

    PokoWish? completedWish;
    if (_wishMatchesAction(_activeWish, actionKey)) {
      _activeWish.progress =
          math.min(_activeWish.target, _activeWish.progress + amount);
      changed = true;
      if (_activeWish.isDone) {
        completedWish = _activeWish;
        _activeWish = _rollNextWish(excludeId: completedWish.id);
      }
    }

    if (changed) {
      _scheduleSave();
      notifyListeners();
    }
    return ImmersionActionOutcome(
      completedWish: completedWish,
      newlyReadyQuests: newlyReady,
    );
  }

  PokoWish _rollNextWish({required String excludeId}) {
    final pool =
        _wishTemplates.where((w) => w['id'] != excludeId).toList(growable: false);
    final chosen = pool[_rng.nextInt(pool.length)];
    return _buildWishFromTemplate(chosen);
  }

  Map<String, int>? claimQuest(String questId) {
    ensureToday();
    final idx = _dailyQuests.indexWhere((q) => q.id == questId);
    if (idx < 0) return null;
    final q = _dailyQuests[idx];
    if (!q.canClaim) return null;
    q.claimed = true;
    _scheduleSave();
    notifyListeners();
    return <String, int>{'coins': q.rewardCoins, 'exp': q.rewardExp};
  }

  Map<String, int>? claimDailyChest() {
    ensureToday();
    if (!canClaimDailyChest) return null;
    _dailyChestClaimed = true;
    _scheduleSave();
    notifyListeners();
    return <String, int>{
      'coins': dailyChestCoins,
      'exp': dailyChestExp,
      'intimacy': dailyChestIntimacy,
    };
  }

  /// 开始一次外出探险。
  bool startExpedition({
    required String routeId,
    required String snackId,
    required String charmId,
    int? nowMs,
  }) {
    if (_activeExpedition != null) return false;
    final route = routeById(routeId);
    _activeExpedition = ActiveExpedition(
      routeId: route.id,
      snackId: snackById(snackId).id,
      charmId: charmById(charmId).id,
      departedAtMs: nowMs ?? DateTime.now().millisecondsSinceEpoch,
      durationSeconds: route.durationSeconds,
    );
    _syncExpeditionTicker();
    _scheduleSave();
    notifyListeners();
    return true;
  }

  /// 结算已抵达（或提前召回）的探险，生成明信片与纪念品。
  ExpeditionPostcard? claimArrivedExpedition({
    bool earlyRecall = false,
    bool markRead = false,
    int? nowMs,
  }) {
    final active = _activeExpedition;
    if (active == null) return null;
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final arrived = active.isArrived(ts);
    if (!arrived && !earlyRecall) return null;

    final route = routeById(active.routeId);
    final snack = snackById(active.snackId);
    final charm = charmById(active.charmId);

    // 选择纪念品：完整归来时优先挑未解锁的
    final uncollected =
        route.souvenirIds.where((id) => !_collectedSouvenirs.contains(id)).toList();
    final souvenirPool = uncollected.isNotEmpty ? uncollected : route.souvenirIds;
    final souvenirId = souvenirPool[_rng.nextInt(souvenirPool.length)];
    final isNew = !earlyRecall && _collectedSouvenirs.add(souvenirId);

    final baseCoins = route.rewardCoinsMin +
        _rng.nextInt(math.max(1, route.rewardCoinsMax - route.rewardCoinsMin + 1));
    final totalCoins = earlyRecall
        ? math.max(5, (baseCoins * 0.35).round())
        : baseCoins + snack.coinBonus + charm.coinBonus;
    final totalIntimacy = earlyRecall
        ? math.max(2, (route.rewardIntimacy * 0.4).round())
        : route.rewardIntimacy + snack.intimacyBonus + charm.intimacyBonus;

    final template =
        route.storyTemplates[_rng.nextInt(route.storyTemplates.length)];
    final story = earlyRecall
        ? '听到主人摇铃唤我，我立刻抱着行李一路小跑回来啦！下次准备好了再去看「${route.name}」～'
        : template
            .replaceAll('{snack}', snack.name)
            .replaceAll('{charm}', charm.name);

    final card = ExpeditionPostcard(
      id: 'pc_$ts',
      routeId: route.id,
      snackId: snack.id,
      charmId: charm.id,
      timestampMs: ts,
      title: earlyRecall ? '${route.name} · 提前归来' : '${route.name} · 奇遇寄信',
      story: story,
      souvenirId: souvenirId,
      coinsEarned: totalCoins,
      intimacyEarned: totalIntimacy,
      isNewSouvenir: isNew,
    );

    _activeExpedition = null;
    _postcards.insert(0, card);
    if (_postcards.length > maxPostcards) {
      _postcards.removeRange(maxPostcards, _postcards.length);
    }
    if (!markRead) {
      _unreadPostcards++;
    }
    _syncExpeditionTicker();
    _scheduleSave();
    notifyListeners();
    return card;
  }

  void markPostcardsRead() {
    if (_unreadPostcards == 0) return;
    _unreadPostcards = 0;
    _scheduleSave();
    notifyListeners();
  }

  /// 更新接小鱼干最高分；返回是否破纪录。
  bool updateBestFishScore(int score) {
    if (score <= _bestFishScore) return false;
    _bestFishScore = score;
    _scheduleSave();
    notifyListeners();
    return true;
  }

  void _syncExpeditionTicker() {
    final active = _activeExpedition;
    if (active == null || active.isArrived(DateTime.now().millisecondsSinceEpoch)) {
      _expeditionTicker?.cancel();
      _expeditionTicker = null;
      return;
    }
    if (_expeditionTicker != null) return;
    _expeditionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      final cur = _activeExpedition;
      if (cur == null) {
        _expeditionTicker?.cancel();
        _expeditionTicker = null;
        return;
      }
      if (cur.isArrived(DateTime.now().millisecondsSinceEpoch)) {
        _expeditionTicker?.cancel();
        _expeditionTicker = null;
      }
      notifyListeners();
    });
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _dayKey = (map['dayKey'] as String?) ?? dayKeyOf(DateTime.now());
        if (map['activeWish'] is Map) {
          _activeWish = PokoWish.fromMap(
            Map<String, dynamic>.from(map['activeWish'] as Map),
          );
        }
        if (map['dailyQuests'] is List) {
          _dailyQuests = (map['dailyQuests'] as List)
              .whereType<Map>()
              .map((m) => DailyQuest.fromMap(Map<String, dynamic>.from(m)))
              .toList();
        }
        _dailyChestClaimed = (map['dailyChestClaimed'] as bool?) ?? false;
        if (map['activeExpedition'] is Map) {
          _activeExpedition = ActiveExpedition.fromMap(
            Map<String, dynamic>.from(map['activeExpedition'] as Map),
          );
        }
        _postcards.clear();
        if (map['postcards'] is List) {
          for (final item in map['postcards'] as List) {
            if (item is Map) {
              _postcards.add(
                ExpeditionPostcard.fromMap(Map<String, dynamic>.from(item)),
              );
            }
          }
        }
        _collectedSouvenirs
          ..clear()
          ..addAll(
            ((map['collectedSouvenirs'] as List?) ?? const <dynamic>[])
                .map((e) => e.toString()),
          );
        _bestFishScore = (map['bestFishScore'] as num?)?.toInt() ?? 0;
        _unreadPostcards = (map['unreadPostcards'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
      // 存档异常不影响养猫主流程
    }
    ensureToday();
    _syncExpeditionTicker();
    _loaded = true;
    if (_disposed) return;
    notifyListeners();
  }

  void _scheduleSave() {
    _dirty = true;
    if (_saveTimer != null) return;
    _saveTimer = Timer(const Duration(seconds: 2), flush);
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_dirty) return;
    _dirty = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        storageKey,
        jsonEncode(<String, dynamic>{
          'dayKey': _dayKey,
          'activeWish': _activeWish.toMap(),
          'dailyQuests': _dailyQuests.map((q) => q.toMap()).toList(),
          'dailyChestClaimed': _dailyChestClaimed,
          'activeExpedition': _activeExpedition?.toMap(),
          'postcards': _postcards.map((p) => p.toMap()).toList(),
          'collectedSouvenirs': _collectedSouvenirs.toList(),
          'bestFishScore': _bestFishScore,
          'unreadPostcards': _unreadPostcards,
        }),
      );
    } catch (_) {
      // 写盘失败不中断交互
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    _expeditionTicker?.cancel();
    super.dispose();
  }
}
