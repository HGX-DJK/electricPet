import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset;
import 'package:flutter/foundation.dart';

/// 皮肤包配饰插槽锚点（与桌面端 pet/custom_skins.py 完全同源）
class SkinPackAnchors {
  final Offset head;
  final Offset face;
  final Offset neck;
  final Offset back;
  final Offset hand;

  const SkinPackAnchors({
    this.head = Offset.zero,
    this.face = Offset.zero,
    this.neck = Offset.zero,
    this.back = Offset.zero,
    this.hand = Offset.zero,
  });

  static Offset _parseOffset(dynamic raw) {
    if (raw is List && raw.length >= 2) {
      final dx = (raw[0] as num?)?.toDouble() ?? 0.0;
      final dy = (raw[1] as num?)?.toDouble() ?? 0.0;
      return Offset(dx.clamp(-80.0, 80.0), dy.clamp(-80.0, 80.0));
    }
    return Offset.zero;
  }

  factory SkinPackAnchors.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SkinPackAnchors();
    return SkinPackAnchors(
      head: _parseOffset(json['head']),
      face: _parseOffset(json['face']),
      neck: _parseOffset(json['neck']),
      back: _parseOffset(json['back']),
      hand: _parseOffset(json['hand']),
    );
  }
}

/// 跨端同构皮肤包清单（支持分层部件 Paper-Doll / 多帧序列 / 单图）
class SkinPackManifest {
  final String id;
  final String name;
  final String icon;
  final String desc;
  final String mode; // 'parts' | 'sequence' | 'single'
  final double fps;
  final SkinPackAnchors anchors;
  final Map<String, List<String>> sequenceFrames; // stateBucket -> [paths]
  final Map<String, String> parts; // partKey -> path
  final Map<String, String> single; // stateBucket -> path
  final bool isAsset;

  const SkinPackManifest({
    required this.id,
    required this.name,
    required this.icon,
    required this.desc,
    required this.mode,
    required this.fps,
    required this.anchors,
    required this.sequenceFrames,
    required this.parts,
    required this.single,
    this.isAsset = false,
  });

  /// 状态映射到皮肤包桶名（与桌面端 _state_bucket 及移动端状态机一致）
  static String stateBucket(String state) {
    if (state == 'SLEEP' ||
        state == 'DOZE_OFF' ||
        state == 'KNEADING_BISCUITS') {
      return 'sleep';
    }
    if (state == 'WALK' ||
        state == 'SPRINT' ||
        state == 'WALK_LEFT' ||
        state == 'WALK_RIGHT') {
      return 'walk';
    }
    if (state == 'ROLL_ON_BACK' || state == 'BUNNY_KICKS') {
      return 'roll';
    }
    if (state == 'PLAY_YARN' ||
        state == 'CATCH_MOUSE' ||
        state == 'CHASE_BUTTERFLY' ||
        state == 'CAT_STRETCH' ||
        state == 'STRETCH_YAWN') {
      return 'play';
    }
    if (state == 'HAPPY_SPIN' ||
        state == 'HIGH_FIVE' ||
        state == 'GLASS_BOOP' ||
        state == 'PEEK_A_BOO') {
      return 'happy';
    }
    return 'idle';
  }

  /// 按状态与动画时间解析当前序列帧或单图路径
  String? resolveFramePath(String state, double animTime) {
    final bucket = stateBucket(state);
    final seq = sequenceFrames[bucket] ??
        ((bucket == 'roll' || bucket == 'play') ? sequenceFrames['happy'] : null) ??
        sequenceFrames['idle'];
    if (seq != null && seq.isNotEmpty) {
      // 睡眠呼吸放慢至 0.45 倍速，更贴近猫咪深缓呼吸节律
      final effFps = bucket == 'sleep' ? math.max(1.0, fps * 0.45) : fps;
      final idx = (math.max(0.0, animTime) * effFps).floor() % seq.length;
      return seq[idx];
    }
    return single[bucket] ??
        ((bucket == 'roll' || bucket == 'play') ? single['happy'] : null) ??
        single['idle'];
  }

  /// 从磁盘目录加载 manifest.json 与资源清单
  static Future<SkinPackManifest?> loadFromDirectory(String skinId, Directory dir) async {
    if (!await dir.exists()) return null;
    if (skinId.contains('..') || skinId.contains('/') || skinId.contains('\\')) {
      return null;
    }

    Map<String, dynamic> meta = {};
    final manifestFile = File('${dir.path}/manifest.json');
    if (await manifestFile.exists()) {
      try {
        final parsed = jsonDecode(await manifestFile.readAsString());
        if (parsed is Map<String, dynamic>) {
          meta = parsed;
        }
      } catch (_) {}
    }

    // 扫描分层部件 parts/
    final parts = <String, String>{};
    final partsDir = Directory('${dir.path}/parts');
    if (await partsDir.exists()) {
      for (final key in const [
        'tail',
        'body',
        'head',
        'ear_l',
        'ear_r',
        'eyes_open',
        'eyes_blink',
        'eyes_happy',
        'eyes_sleep',
      ]) {
        final f = File('${partsDir.path}/$key.png');
        if (await f.exists()) {
          parts[key] = f.path;
        }
      }
    }

    // 扫描多帧序列 <state>_<idx>.png
    final frameReg = RegExp(r'^([a-z]+)_(\d+)\.png$', caseSensitive: false);
    final grouped = <String, List<MapEntry<int, String>>>{};
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final fname = entity.uri.pathSegments.last;
      final m = frameReg.firstMatch(fname);
      if (m != null) {
        final bucket = m.group(1)!.toLowerCase();
        final idx = int.tryParse(m.group(2)!) ?? 0;
        grouped.putIfAbsent(bucket, () => []).add(MapEntry(idx, entity.path));
      }
    }
    final sequenceFrames = <String, List<String>>{};
    for (final entry in grouped.entries) {
      entry.value.sort((a, b) => a.key.compareTo(b.key));
      sequenceFrames[entry.key] = entry.value.map((e) => e.value).toList();
    }

    // 扫描单帧兜底
    final single = <String, String>{};
    for (final bucket in const ['idle', 'walk', 'sleep', 'happy']) {
      final f = File('${dir.path}/$bucket.png');
      if (await f.exists()) {
        single[bucket] = f.path;
      }
    }

    if (parts.isEmpty && sequenceFrames.isEmpty && !single.containsKey('idle')) {
      return null;
    }

    final rawMode = (meta['mode'] as String? ?? '').toLowerCase();
    final String mode;
    if (rawMode == 'parts' || rawMode == 'sequence' || rawMode == 'single') {
      mode = rawMode;
    } else if (parts.containsKey('body') && parts.containsKey('head')) {
      mode = 'parts';
    } else if (sequenceFrames.isNotEmpty) {
      mode = 'sequence';
    } else {
      mode = 'single';
    }

    final fps = ((meta['fps'] as num?)?.toDouble() ?? 8.0).clamp(1.0, 30.0);

    return SkinPackManifest(
      id: skinId,
      name: (meta['name'] as String?)?.trim().isNotEmpty == true
          ? meta['name'] as String
          : dir.uri.pathSegments.where((s) => s.isNotEmpty).last,
      icon: (meta['icon'] as String?) ?? '🎨',
      desc: (meta['desc'] as String?) ?? '用户自定义外置皮肤包',
      mode: mode,
      fps: fps,
      anchors: SkinPackAnchors.fromJson(meta['anchors'] as Map<String, dynamic>?),
      sequenceFrames: sequenceFrames,
      parts: parts,
      single: single,
      isAsset: false,
    );
  }
}

/// 全局皮肤包缓存服务
class SkinPackService {
  static final Map<String, SkinPackManifest> _cache = {};
  static bool _builtinsRegistered = false;

  /// 注册随安装包内置的高精外置皮肤包资源（移动端与桌面端通用）
  static void registerBuiltinPacks() {
    if (_builtinsRegistered) return;
    _builtinsRegistered = true;
    _cache.putIfAbsent(
      'custom:golden_kitten',
      () => SkinPackManifest(
        id: 'custom:golden_kitten',
        name: '金渐层萌猫',
        icon: '🐱',
        desc: '实景主角金渐层（12fps 真猫待机循环 + 多互动状态）',
        mode: 'sequence',
        fps: 12.0,
        anchors: const SkinPackAnchors(
          head: Offset(0, -26),
          face: Offset(0, -14),
          neck: Offset(0, 0),
          back: Offset(6, 8),
          hand: Offset(-8, 22),
        ),
        sequenceFrames: {
          'idle': List<String>.generate(
            60,
            (i) => 'assets/custom_skins/golden_kitten/idle_$i.png',
          ),
          'walk': const [
            'assets/custom_skins/golden_kitten/walk_0.png',
            'assets/custom_skins/golden_kitten/walk_1.png',
            'assets/custom_skins/golden_kitten/walk_2.png',
            'assets/custom_skins/golden_kitten/walk_3.png',
            'assets/custom_skins/golden_kitten/walk_4.png',
            'assets/custom_skins/golden_kitten/walk_5.png',
            'assets/custom_skins/golden_kitten/walk_6.png',
            'assets/custom_skins/golden_kitten/walk_7.png',
          ],
          'sleep': const [
            'assets/custom_skins/golden_kitten/sleep_0.png',
            'assets/custom_skins/golden_kitten/sleep_1.png',
            'assets/custom_skins/golden_kitten/sleep_2.png',
            'assets/custom_skins/golden_kitten/sleep_3.png',
            'assets/custom_skins/golden_kitten/sleep_4.png',
            'assets/custom_skins/golden_kitten/sleep_5.png',
            'assets/custom_skins/golden_kitten/sleep_6.png',
            'assets/custom_skins/golden_kitten/sleep_7.png',
          ],
          'happy': const [
            'assets/custom_skins/golden_kitten/happy_0.png',
            'assets/custom_skins/golden_kitten/happy_1.png',
            'assets/custom_skins/golden_kitten/happy_2.png',
            'assets/custom_skins/golden_kitten/happy_3.png',
            'assets/custom_skins/golden_kitten/happy_4.png',
            'assets/custom_skins/golden_kitten/happy_5.png',
            'assets/custom_skins/golden_kitten/happy_6.png',
            'assets/custom_skins/golden_kitten/happy_7.png',
          ],
          'roll': const [
            'assets/custom_skins/golden_kitten/roll_0.png',
            'assets/custom_skins/golden_kitten/roll_1.png',
            'assets/custom_skins/golden_kitten/roll_2.png',
            'assets/custom_skins/golden_kitten/roll_3.png',
            'assets/custom_skins/golden_kitten/roll_4.png',
            'assets/custom_skins/golden_kitten/roll_5.png',
            'assets/custom_skins/golden_kitten/roll_6.png',
            'assets/custom_skins/golden_kitten/roll_7.png',
          ],
          'play': const [
            'assets/custom_skins/golden_kitten/play_0.png',
            'assets/custom_skins/golden_kitten/play_1.png',
            'assets/custom_skins/golden_kitten/play_2.png',
            'assets/custom_skins/golden_kitten/play_3.png',
            'assets/custom_skins/golden_kitten/play_4.png',
            'assets/custom_skins/golden_kitten/play_5.png',
            'assets/custom_skins/golden_kitten/play_6.png',
            'assets/custom_skins/golden_kitten/play_7.png',
          ],
        },
        parts: const {
          'tail': 'assets/custom_skins/golden_kitten/parts/tail.png',
          'body': 'assets/custom_skins/golden_kitten/parts/body.png',
          'eyes_open': 'assets/custom_skins/golden_kitten/parts/eyes_open.png',
          'eyes_blink': 'assets/custom_skins/golden_kitten/parts/eyes_blink.png',
          'eyes_happy': 'assets/custom_skins/golden_kitten/parts/eyes_happy.png',
          'eyes_sleep': 'assets/custom_skins/golden_kitten/parts/eyes_sleep.png',
        },
        single: const {
          'idle': 'assets/custom_skins/golden_kitten/idle_0.png',
          'walk': 'assets/custom_skins/golden_kitten/walk_0.png',
          'sleep': 'assets/custom_skins/golden_kitten/sleep_0.png',
        },
        isAsset: true,
      ),
    );

    const breedSpecs = <(String, String, String, String, int)>[
      ('real_british_shorthair', '写实英短金渐层', '👑', '写实英国短毛猫多姿态皮肤包', 5),
      ('real_ragdoll', '写实布偶猫', '🌸', '写实海蓝双色布偶猫多姿态皮肤包', 5),
      ('real_maine_coon', '写实缅因猫', '🦁', '写实森林缅因猫多姿态皮肤包', 5),
      ('real_siamese', '写实暹罗猫', '🎭', '写实重点色暹罗猫多姿态皮肤包', 5),
      ('real_persian', '写实波斯猫', '☁️', '写实长毛波斯猫多姿态皮肤包', 5),
      ('real_scottish_fold', '写实折耳猫', '🐾', '写实苏格兰折耳猫多姿态皮肤包', 5),
      ('real_bengal', '写实孟加拉豹猫', '🐆', '写实孟加拉豹猫多姿态皮肤包', 5),
      ('real_turkish_angora', '写实安哥拉白猫', '🕊️', '写实土耳其安哥拉猫多姿态皮肤包', 5),
      ('real_domestic_shorthair', '写实中华田园狸花', '🐱', '写实家猫多姿态皮肤包', 3),
      ('real_orange_tabby', '写实大橘猫', '🍊', '写实橘猫多姿态皮肤包', 2),
      ('real_calico', '写实三花猫', '🎨', '写实三花猫多姿态皮肤包', 3),
      ('real_black_cat', '写实小黑猫', '🐈‍⬛', '写实黑猫多姿态皮肤包', 3),
      ('real_white_cat', '写实小白猫', '🤍', '写实白猫多姿态皮肤包', 3),
      ('real_tuxedo_cat', '写实奶牛猫', '🎩', '写实奶牛猫多姿态皮肤包', 3),
    ];

    for (final (folder, name, icon, desc, poseCount) in breedSpecs) {
      final base = 'assets/custom_skins/$folder';
      final seq = <String, List<String>>{
        'idle': ['$base/idle_0.png'],
        'sleep': ['$base/sleep_0.png'],
      };
      if (poseCount >= 3) {
        seq['walk'] = ['$base/walk_0.png'];
      }
      if (poseCount == 5) {
        seq['happy'] = ['$base/happy_0.png'];
      }
      _cache.putIfAbsent(
        'custom:$folder',
        () => SkinPackManifest(
          id: 'custom:$folder',
          name: name,
          icon: icon,
          desc: desc,
          mode: 'sequence',
          fps: 1.0,
          anchors: const SkinPackAnchors(
            head: Offset(0, -24),
            face: Offset(0, -14),
            neck: Offset(0, -2),
            back: Offset(6, 6),
            hand: Offset(-8, 20),
          ),
          sequenceFrames: seq,
          parts: const {},
          single: {'idle': '$base/idle_0.png'},
          isAsset: true,
        ),
      );
    }
  }

  static void register(SkinPackManifest pack) {
    _cache[pack.id] = pack;
  }

  static SkinPackManifest? getPack(String skinId) {
    registerBuiltinPacks();
    return _cache[skinId];
  }

  @visibleForTesting
  static void clearCache() {
    _cache.clear();
    _builtinsRegistered = false;
  }
}
