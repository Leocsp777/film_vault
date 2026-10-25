import 'dart:convert';
import 'dart:io' show Directory;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';

class StorageService {
  static const String _storageKey = 'film_vault_rolls_data';
  static const String _camerasStorageKey = 'film_vault_user_cameras';
  static const String _customStoragePathKey = 'film_vault_custom_storage_path';

  /// 加载所有保存的胶卷数据 (支持 Web、Android、iOS、macOS、Windows)
  Future<List<FilmRoll>> loadRolls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final content = prefs.getString(_storageKey);
      if (content == null || content.trim().isEmpty) {
        return [];
      }

      final List<dynamic> decoded = jsonDecode(content);
      return decoded
          .map((item) => FilmRoll.fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      debugPrint('Error loading film rolls: $e');
      return [];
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
    final custom = await getCustomStoragePath();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    return await getDefaultStoragePath();
  }
}
