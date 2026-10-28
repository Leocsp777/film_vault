import 'dart:convert';
import 'dart:io' show Directory, File, Platform;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';

enum StorageMode {
  defaultSandbox, // 系统默认 (C: 文档 / Mac沙盒)
  portable,       // 绿色便携模式 (跟随当前软件所在目录，随拷随走)
  custom,         // 自定义文件夹 (用户选取的特定文件夹)
}

class StorageService {
  static const String _storageKey = 'film_vault_rolls_data';
  static const String _camerasStorageKey = 'film_vault_user_cameras';
  static const String _storageModeKey = 'film_vault_storage_mode';
  static const String _customStoragePathKey = 'film_vault_custom_storage_path';
  static const String _rollSortOrderKey = 'film_vault_roll_sort_order';
  static const String _themeModeKey = 'film_vault_theme_mode';

  /// 加载所有保存的胶卷数据 (支持 Web、Android、iOS、macOS、Windows)
  Future<List<FilmRoll>> loadRolls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final content = prefs.getString(_storageKey);
      if (content == null || content.trim().isEmpty) {
        return [];
      }

      final List<dynamic> decoded = jsonDecode(content);
      final rolls = decoded
          .map((item) => FilmRoll.fromJson(item as Map<String, dynamic>))
          .toList();

      // 默认按日期从晚到早排列（最新在前）；若日期相同，按录入时间倒序
      rolls.sort((a, b) {
        final cmp = b.startDate.compareTo(a.startDate);
        if (cmp != 0) return cmp;
        return b.createdAt.compareTo(a.createdAt);
      });
      return rolls;
    } catch (e) {
      debugPrint('Error loading film rolls: $e');
      return [];
    }
  }

  /// 获取保存的胶卷排序偏好设置
  Future<String> getRollSortOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_rollSortOrderKey) ?? 'dateDesc';
    } catch (_) {
      return 'dateDesc';
    }
  }

  /// 保存胶卷排序偏好设置
  Future<void> setRollSortOrder(String order) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_rollSortOrderKey, order);
    } catch (e) {
      debugPrint('Error saving roll sort order: $e');
    }
  }

  /// 获取保存的主题模式设置 (dark / light / system)
  Future<String> getThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_themeModeKey) ?? 'system';
    } catch (_) {
      return 'system';
    }
  }

  /// 保存主题模式偏好设置
  Future<void> setThemeMode(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeModeKey, mode);
    } catch (e) {
      debugPrint('Error saving theme mode: $e');
    }
  }

  /// 保存完整胶卷列表
  Future<void> saveRolls(List<FilmRoll> rolls) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(rolls.map((r) => r.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('Error saving film rolls: $e');
    }
  }

  /// 加载所有保存的用户相机
  Future<List<UserCamera>> loadCameras() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final content = prefs.getString(_camerasStorageKey);
      if (content == null || content.trim().isEmpty) {
        return [];
      }

      final List<dynamic> decoded = jsonDecode(content);
      return decoded
          .map((item) => UserCamera.fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      debugPrint('Error loading user cameras: $e');
      return [];
    }
  }

  /// 保存用户相机列表
  Future<void> saveCameras(List<UserCamera> cameras) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(cameras.map((c) => c.toJson()).toList());
      await prefs.setString(_camerasStorageKey, encoded);
    } catch (e) {
      debugPrint('Error saving user cameras: $e');
    }
  }

  /// 获取当前存储模式
  Future<StorageMode> getStorageMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final modeStr = prefs.getString(_storageModeKey);
      if (modeStr == 'portable') return StorageMode.portable;
      if (modeStr == 'custom') return StorageMode.custom;
      return StorageMode.defaultSandbox;
    } catch (_) {
      return StorageMode.defaultSandbox;
    }
  }

  /// 保存当前存储模式
  Future<void> setStorageMode(StorageMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String val = 'default';
      if (mode == StorageMode.portable) val = 'portable';
      if (mode == StorageMode.custom) val = 'custom';
      await prefs.setString(_storageModeKey, val);
    } catch (e) {
      debugPrint('Error saving storage mode: $e');
    }
  }

  /// 获取绿色便携模式存储路径（跟随当前可执行程序所在目录）
  Future<String> getPortableStoragePath() async {
    if (kIsWeb) return 'FilmVaultData/photos';
    try {
      final exeFile = File(Platform.resolvedExecutable);
      String baseDir = exeFile.parent.path;
      // 在 macOS 下若处于 .app 包内 (如 .../FilmVault.app/Contents/MacOS/film_vault)，
      // 便携目录置于与 FilmVault.app 同级的外部目录
      if (Platform.isMacOS && baseDir.contains('.app/Contents/MacOS')) {
        baseDir = exeFile.parent.parent.parent.parent.path;
      }
      return p.join(baseDir, 'FilmVaultData', 'photos');
    } catch (_) {
      return p.join(Directory.current.path, 'FilmVaultData', 'photos');
    }
  }

  /// 获取系统默认底片存储路径
  Future<String> getDefaultStoragePath() async {
    if (kIsWeb) return 'FilmVault/photos';
    try {
      final docDir = await getApplicationDocumentsDirectory();
      return p.join(docDir.path, 'FilmVault', 'photos');
    } catch (_) {
      return p.join(Directory.current.path, 'FilmVault', 'photos');
    }
  }

  /// 获取用户自定义底片存储路径（如未自定义则返回 null）
  Future<String?> getCustomStoragePath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final path = prefs.getString(_customStoragePathKey);
      if (path != null && path.trim().isNotEmpty) {
        return path.trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 保存或清除自定义底片存储路径
  Future<void> setCustomStoragePath(String? path) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (path == null || path.trim().isEmpty) {
        await prefs.remove(_customStoragePathKey);
      } else {
        await prefs.setString(_customStoragePathKey, path.trim());
      }
    } catch (e) {
      debugPrint('Error saving custom storage path: $e');
    }
  }

  /// 获取当前生效的底片存储路径
  Future<String> getEffectiveStoragePath() async {
    final mode = await getStorageMode();
    switch (mode) {
      case StorageMode.portable:
        return await getPortableStoragePath();
      case StorageMode.custom:
        final custom = await getCustomStoragePath();
        if (custom != null && custom.isNotEmpty) {
          return custom;
        }
        return await getDefaultStoragePath();
      case StorageMode.defaultSandbox:
        return await getDefaultStoragePath();
    }
  }
}
