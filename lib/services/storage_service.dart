import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';

class StorageService {
  static const String _storageKey = 'film_vault_rolls_data';
  static const String _camerasStorageKey = 'film_vault_user_cameras';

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
}
