import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/pet_model.dart';
import '../models/memo_model.dart';
import 'overlay_channel.dart';

/// 跨平台公用目录静默备份服务 (防卸载丢失数据沉淀)
/// 针对 Android (Download / Documents) 与 Windows (用户文档目录) 提供免登录沉淀保障
class BackupService {
  static const MethodChannel _channel = MethodChannel(OverlayChannel.name);

  /// 测试或自定义环境路径重写挂钩
  static String? customBackupDir;

  /// 检查是否具备外部存储访问权限
  static Future<bool> isStoragePermissionGranted() async {
    if (kIsWeb) return true;
    if (!Platform.isAndroid) return true;
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkStoragePermission');
      return granted ?? false;
    } catch (e) {
      return true; // 无法调用原生通道时降级为尝试直接读写
    }
  }

  /// 调起外部存储权限申请（Android 11+ 跳转所有文件管理，旧版弹窗请求）
  static Future<bool> requestStoragePermission() async {
    if (kIsWeb) return true;
    if (!Platform.isAndroid) return true;
    try {
      await _channel.invokeMethod('requestStoragePermission');
      return true;
    } catch (e) {
      debugPrint('请求存储权限异常: $e');
      return false;
    }
  }

  /// 获取候选公用存储目录列表
  static List<String> get candidateBackupDirs {
    if (customBackupDir != null) {
      return [customBackupDir!];
    }

    final dirs = <String>[];
    try {
      if (!kIsWeb) {
        if (Platform.isAndroid) {
          dirs.add('/storage/emulated/0/Download/ElectricPet');
          dirs.add('/sdcard/Download/ElectricPet');
          dirs.add('/storage/emulated/0/Documents/ElectricPet');
          dirs.add('/sdcard/Documents/ElectricPet');
          dirs.add('/storage/emulated/0/Android/data/com.electricpet.poko/files');
          dirs.add('/sdcard/Android/data/com.electricpet.poko/files');
        } else if (Platform.isWindows) {
          final userProfile = Platform.environment['USERPROFILE'];
          if (userProfile != null && userProfile.isNotEmpty) {
            dirs.add('$userProfile\\Documents\\ElectricPet');
          }
          final appData = Platform.environment['APPDATA'];
          if (appData != null && appData.isNotEmpty) {
            dirs.add('$appData\\ElectricPet');
          }
        } else if (Platform.isMacOS || Platform.isLinux) {
          final home = Platform.environment['HOME'];
          if (home != null && home.isNotEmpty) {
            dirs.add('$home/Documents/ElectricPet');
          }
        }
      }
    } catch (e) {
      debugPrint('获取备份目录异常: $e');
    }
    return dirs;
  }

  /// 静默双写备份到外部公共持久化目录
  ///
  /// ⚠️ 内容为 **明文 JSON**，写入用户可见的公共目录（Windows 文档目录 /
  /// Android Download 目录）。这是刻意的取舍：目的是「卸载 App 后档案还在，
  /// 重装能继承」，放在应用私有沙箱里会随卸载一起消失。
  /// 若日后要存放任何敏感字段，请在此处加密后再落盘。
  static Future<void> writeSilentBackup(Map<String, dynamic> petData, {Map<String, dynamic>? memoData}) async {
    try {
      final payload = {
        'version': 2,
        'format': 'POKO_PUBLIC_BACKUP',
        'savedAt': DateTime.now().toIso8601String(),
        'pet': petData,
        if (memoData != null) 'memo': memoData,
      };
      final jsonContent = const JsonEncoder.withIndent('  ').convert(payload);

      // 1. Android 原生通道优先写入 (不受 Scoped Storage 限制)
      if (!kIsWeb && Platform.isAndroid && customBackupDir == null) {
        try {
          final ok = await _channel.invokeMethod<bool>(
            'writePublicBackup',
            {'content': jsonContent},
          );
          if (ok == true) return;
        } catch (_) {}
      }

      // 2. 本地 dart:io 文件系统多路径双写保障 (覆盖测试、桌面端及兼容手机环境)
      final dirs = candidateBackupDirs;
      for (final dirPath in dirs) {
        try {
          final dir = Directory(dirPath);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
          final file = File('${dir.path}/poko_backup.json');
          await file.writeAsString(jsonContent, flush: true);
          return;
        } catch (_) {
          // 继续尝试备用候选目录
        }
      }
    } catch (e) {
      debugPrint('静默外部备份写入失败 (安全忽略): $e');
    }
  }

  /// 覆盖前安全备份：把**当前**存档另存一份（不动历史档本身）。
  ///
  /// ⚠️ 为什么不能直接复用 [writeSilentBackup]：
  /// 静默备份写的是 `poko_backup.json`，而「历史波可档案」恰恰就是从那个文件读出来的。
  /// 拿它当安全备份 = 把正要继承的那份历史档原地覆盖掉 ——
  /// 一旦继承出问题就再也没有回头路。这里另起文件名，两份互不干扰。
  ///
  /// 返回是否写成功。写失败**不阻断**主流程（继承本身才是用户要的），
  /// 但会留一条日志，避免「以为有备份、其实没有」。
  static Future<bool> writeSafetyBackup(
    Map<String, dynamic> petData, {
    Map<String, dynamic>? memoData,
  }) async {
    try {
      final payload = {
        'version': 2,
        'format': 'POKO_SAFETY_BACKUP',
        'savedAt': DateTime.now().toIso8601String(),
        'pet': petData,
        if (memoData != null) 'memo': memoData,
      };
      final jsonContent = const JsonEncoder.withIndent('  ').convert(payload);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final fileName = 'poko_safety_backup_$stamp.json';

      // 1. Android 原生通道优先写入公共目录（覆盖 Android 11+ Scoped Storage 场景）
      if (!kIsWeb && Platform.isAndroid && customBackupDir == null) {
        try {
          final ok = await _channel.invokeMethod<bool>(
            'writePublicBackup',
            {'content': jsonContent, 'fileName': fileName},
          );
          if (ok == true) {
            debugPrint('[BackupService] 覆盖前安全备份已通过原生通道写入: $fileName');
            return true;
          }
        } catch (_) {}
      }

      for (final dirPath in candidateBackupDirs) {
        try {
          final dir = Directory(dirPath);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
          final file = File('${dir.path}/$fileName');
          await file.writeAsString(jsonContent, flush: true);
          debugPrint('[BackupService] 覆盖前安全备份已写入: ${file.path}');
          return true;
        } catch (_) {
          // 继续尝试备用候选目录
        }
      }
      debugPrint('[BackupService] 覆盖前安全备份写入失败（不阻断继承流程）');
      return false;
    } catch (e) {
      debugPrint('安全备份写入异常: $e');
      return false;
    }
  }

  /// 判定备份档案是否具备继承价值 (已升级、抽过盲盒、喂食过、换过皮肤等)
  static bool isBackupValuable(Map<String, dynamic> data) {
    try {
      final pet = data['pet'] as Map<String, dynamic>?;
      if (pet == null) return false;

      final level = (pet['level'] as num?)?.toInt() ?? 1;
      final unlockedItems = (pet['unlockedItems'] as List?)?.cast<String>() ?? [];
      final coins = (pet['coins'] as num?)?.toInt() ?? 200;
      final totalFed = (pet['totalFedCount'] as num?)?.toInt() ?? 0;
      final intimacy = (pet['intimacy'] as num?)?.toInt() ?? 100;
      final skinId = pet['skinId'] as String? ?? 'cat_calico';

      return level >= 2 ||
          unlockedItems.length > 5 ||
          coins != 200 ||
          totalFed > 0 ||
          intimacy > 100 ||
          skinId != 'cat_calico';
    } catch (_) {
      return false;
    }
  }

  /// 检测公用目录是否存在有价值的“历史波可档案”
  static Future<Map<String, dynamic>?> checkHistoricalBackup() async {
    try {
      // 1. Android 原生通道优先读取
      if (!kIsWeb && Platform.isAndroid && customBackupDir == null) {
        try {
          final String? nativeJson = await _channel.invokeMethod<String>('readPublicBackup');
          if (nativeJson != null && nativeJson.trim().isNotEmpty) {
            final data = jsonDecode(nativeJson) as Map<String, dynamic>;
            if (isBackupValuable(data)) {
              return data;
            }
          }
        } catch (e) {
          debugPrint('原生渠道读取备份异常: $e');
        }
      }

      // 2. dart:io 候选目录遍历读取
      final dirs = candidateBackupDirs;
      for (final dirPath in dirs) {
        try {
          final file = File('$dirPath/poko_backup.json');
          if (await file.exists()) {
            final raw = await file.readAsString();
            if (raw.trim().isEmpty) continue;
            final data = jsonDecode(raw) as Map<String, dynamic>;
            if (isBackupValuable(data)) {
              return data;
            }
          }
        } catch (_) {
          continue;
        }
      }
    } catch (e) {
      debugPrint('检测历史备份异常: $e');
    }
    return null;
  }

  /// 一键继承并恢复历史档案
  static Future<bool> restoreFromHistoricalBackup(
    Map<String, dynamic> backupPayload,
    PetModel pet, {
    MemoModel? memo,
  }) async {
    try {
      final petData = backupPayload['pet'] as Map<String, dynamic>?;
      if (petData == null) return false;

      // 1. 恢复宠物数据
      pet.restoreFromData(petData);
      await pet.saveToDisk();

      // 2. 恢复便签数据 (若有)
      final memoData = backupPayload['memo'] as Map<String, dynamic>?;
      if (memoData != null && memo != null) {
        memo.content = memoData['content'] ?? memo.content;
        memo.currentThemeKey = memoData['currentThemeKey'] ?? memo.currentThemeKey;
        memo.isPinned = memoData['isPinned'] ?? memo.isPinned;
        memo.updatedAt = memoData['updatedAt'] ?? memo.updatedAt;
        await memo.saveToDisk();
      }

      return true;
    } catch (e) {
      debugPrint('恢复历史档案失败: $e');
      return false;
    }
  }

  /// 导出防丢文本存档码 (Base64 编码的跨设备迁移口令)
  ///
  /// ⚠️ 安全说明：这是 **编码** 而不是 **加密**。Base64 不提供任何机密性，
  /// 任何拿到这串码的人都能直接解出完整的宠物档案。它只用于「换手机时
  /// 手抄一串文本就能把档案带走」的场景，不适合存放敏感信息。
  /// 落盘备份同样是明文 JSON，见 [writeSilentBackup]。
  static String exportSaveCode(Map<String, dynamic> petData) {
    try {
      final jsonStr = jsonEncode({
        'version': 2,
        'ts': DateTime.now().millisecondsSinceEpoch,
        'data': petData,
      });
      final b64 = base64Encode(utf8.encode(jsonStr));
      return 'POKO#v2#$b64';
    } catch (e) {
      return '';
    }
  }

  /// 导入文本存档码
  static Map<String, dynamic>? importSaveCode(String code) {
    try {
      var cleaned = code.trim();
      if (cleaned.startsWith('POKO#v2#')) {
        cleaned = cleaned.substring('POKO#v2#'.length);
      } else if (cleaned.startsWith('POKO#')) {
        cleaned = cleaned.substring('POKO#'.length);
      }
      final jsonStr = utf8.decode(base64Decode(cleaned));
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      return decoded['data'] as Map<String, dynamic>? ?? decoded;
    } catch (e) {
      return null;
    }
  }
}
