import 'dart:convert';
import 'dart:io' show Directory, File, Platform;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';

enum StorageMode {
  defaultSandbox, // 系统默认 (C: 文档 / Mac沙盒 / 移动端应用沙盒)
  portable,       // 绿色便携模式 (跟随当前软件所在目录，随拷随走，仅桌面端)
  custom,         // 自定义文件夹 (用户选取的特定文件夹，仅桌面端)
}

class VaultStorageException implements Exception {
  final String message;
  final Object? cause;

  const VaultStorageException(this.message, [this.cause]);

  @override
  String toString() => message;
}

class VaultSnapshot {
  final List<FilmRoll> rolls;
  final List<UserCamera> cameras;
  final bool recoveredFromBackup;
  final bool migratedFromPreferences;

  const VaultSnapshot({
    required this.rolls,
    required this.cameras,
    this.recoveredFromBackup = false,
    this.migratedFromPreferences = false,
  });
}

class StorageService {
  static const String metadataFileName = 'vault_metadata.json';
  static const String _storageKey = 'film_vault_rolls_data';
  static const String _camerasStorageKey = 'film_vault_user_cameras';
  static const String _metadataMigratedKey = 'film_vault_metadata_file_migrated_v1';
  static const String _storageModeKey = 'film_vault_storage_mode';
  static const String _customStoragePathKey = 'film_vault_custom_storage_path';
  static const String _rollSortOrderKey = 'film_vault_roll_sort_order';
  static const String _themeModeKey = 'film_vault_theme_mode';

  final String? _overrideDefaultRootDir;
  final String? _overridePortableRootDir;
  final bool? _overrideSupportsDesktopStorage;

  StorageService({
    String? overrideDefaultRootDir,
    String? overridePortableRootDir,
    bool? overrideSupportsDesktopStorage,
  })  : _overrideDefaultRootDir = overrideDefaultRootDir,
        _overridePortableRootDir = overridePortableRootDir,
        _overrideSupportsDesktopStorage = overrideSupportsDesktopStorage;

  /// 全局平台能力判断：仅桌面端（macOS / Windows / Linux）支持便携目录与自定义目录
  static bool get supportsDesktopStorageManagement {
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  }

  /// 实例级平台能力判断（允许单元测试覆盖）
  bool get canManageDesktopStorage =>
      _overrideSupportsDesktopStorage ?? supportsDesktopStorageManagement;

  /// 解析并校验元数据 JSON 文本
  VaultSnapshot _parseMetadataContent(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('档案元数据根节点格式异常');
    }

    final rawRolls = decoded['rolls'] as List<dynamic>? ?? const [];
    final rawCameras = decoded['cameras'] as List<dynamic>? ?? const [];

    final rolls = rawRolls
        .map((item) => FilmRoll.fromJson(item as Map<String, dynamic>))
        .toList();
    _sortRollsDefault(rolls);

    final cameras = rawCameras
        .map((item) => UserCamera.fromJson(item as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return VaultSnapshot(rolls: rolls, cameras: cameras);
  }

  void _sortRollsDefault(List<FilmRoll> rolls) {
    rolls.sort((a, b) {
      final cmp = b.startDate.compareTo(a.startDate);
      if (cmp != 0) return cmp;
      return b.createdAt.compareTo(a.createdAt);
    });
  }

  /// 获取默认模式下的档案库根目录（vault_metadata.json 所在目录）
  Future<String> getDefaultVaultRootPath() async {
    if (kIsWeb) return 'FilmVault';
    if (_overrideDefaultRootDir != null && _overrideDefaultRootDir!.trim().isNotEmpty) {
      return _overrideDefaultRootDir!.trim();
    }
    try {
      final docDir = await getApplicationDocumentsDirectory();
      return p.join(docDir.path, 'FilmVault');
    } catch (_) {
      return p.join(Directory.systemTemp.path, 'FilmVaultFallback');
    }
  }

  /// 获取便携模式下的档案库根目录（与可执行文件同级的 FilmVaultData）
  Future<String> getPortableVaultRootPath() async {
    if (kIsWeb) return 'FilmVaultData';
    if (_overridePortableRootDir != null && _overridePortableRootDir!.trim().isNotEmpty) {
      return _overridePortableRootDir!.trim();
    }
    try {
      final exeFile = File(Platform.resolvedExecutable);
      String baseDir = exeFile.parent.path;
      // 在 macOS 下若处于 .app 包内 (如 .../FilmVault.app/Contents/MacOS/film_vault)，
      // 便携目录置于与 FilmVault.app 同级的外部目录
      if (Platform.isMacOS && baseDir.contains('.app/Contents/MacOS')) {
        baseDir = exeFile.parent.parent.parent.parent.path;
      }
      return p.join(baseDir, 'FilmVaultData');
    } catch (_) {
      return p.join(Directory.current.path, 'FilmVaultData');
    }
  }

  /// 由底片存放目录反推对应的元数据根目录
  String getVaultRootForPhotoPath(String photoPath, StorageMode mode) {
    if (mode == StorageMode.custom) {
      return photoPath;
    }
    if (p.basename(photoPath) == 'photos') {
      return p.dirname(photoPath);
    }
    return photoPath;
  }

  /// 获取当前生效的元数据根目录（vault_metadata.json 位置）
  Future<String> getEffectiveVaultRootPath() async {
    final mode = await getStorageMode();
    switch (mode) {
      case StorageMode.portable:
        return getPortableVaultRootPath();
      case StorageMode.custom:
        final custom = await getCustomStoragePath();
        if (custom != null && custom.isNotEmpty) {
          return custom;
        }
        return getDefaultVaultRootPath();
      case StorageMode.defaultSandbox:
        return getDefaultVaultRootPath();
    }
  }

  /// 探测目标目录是否可写，提前拦截只读目录或无权限沙盒路径
  Future<void> verifyDirectoryWritable(String dirPath) async {
    if (kIsWeb) return;
    final trimmed = dirPath.trim();
    if (trimmed.isEmpty) {
      throw const VaultStorageException('存储路径不能为空');
    }
    try {
      final dir = Directory(trimmed);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final probeFile = File(
        p.join(trimmed, '.film_vault_write_probe_${DateTime.now().microsecondsSinceEpoch}'),
      );
      await probeFile.writeAsString('ok', flush: true);
      if (await probeFile.exists()) {
        await probeFile.delete();
      }
    } catch (e) {
      throw VaultStorageException('目标目录没有写入权限，无法保存底片与档案（$trimmed）：$e', e);
    }
  }

  /// 加载完整档案快照（含 .bak 损坏回滚恢复 + 旧 SharedPreferences 一次性迁移）
  Future<VaultSnapshot> loadVaultData({String? targetVaultRoot}) async {
    if (kIsWeb) {
      return _loadLegacyPreferencesData();
    }

    final rootDir = targetVaultRoot ?? await getEffectiveVaultRootPath();
    final metadataFile = File(p.join(rootDir, metadataFileName));
    final backupFile = File(p.join(rootDir, '$metadataFileName.bak'));

    // 1. 主元数据文件存在：优先读取，若损坏则尝试从 .bak 自动恢复
    if (await metadataFile.exists()) {
      try {
        final content = await metadataFile.readAsString();
        return _parseMetadataContent(content);
      } catch (primaryError) {
        debugPrint('Primary vault_metadata.json corrupted: $primaryError');
        if (await backupFile.exists()) {
          try {
            final backupContent = await backupFile.readAsString();
            final recovered = _parseMetadataContent(backupContent);
            await metadataFile.writeAsString(backupContent, flush: true);
            return VaultSnapshot(
              rolls: recovered.rolls,
              cameras: recovered.cameras,
              recoveredFromBackup: true,
            );
          } catch (backupError) {
            throw VaultStorageException(
              '档案元数据文件及其备份均已损坏，为防数据覆盖已中止加载：$primaryError',
              backupError,
            );
          }
        }
        throw VaultStorageException(
          '档案元数据文件已损坏且无可用备份，为防数据清空已中止加载：$primaryError',
          primaryError,
        );
      }
    }

    // 2. 主文件缺失但存在 .bak 备份：尝试自动恢复
    if (await backupFile.exists()) {
      try {
        final backupContent = await backupFile.readAsString();
        final recovered = _parseMetadataContent(backupContent);
        await metadataFile.writeAsString(backupContent, flush: true);
        return VaultSnapshot(
          rolls: recovered.rolls,
          cameras: recovered.cameras,
          recoveredFromBackup: true,
        );
      } catch (backupError) {
        throw VaultStorageException(
          '档案备份文件损坏，无法恢复：$backupError',
          backupError,
        );
      }
    }

    // 3. 首次升级迁移：从旧版 SharedPreferences 一次性迁移至 vault_metadata.json
    final prefs = await SharedPreferences.getInstance();
    final alreadyMigrated = prefs.getBool(_metadataMigratedKey) ?? false;
    final legacyRollsRaw = prefs.getString(_storageKey);
    final legacyCamerasRaw = prefs.getString(_camerasStorageKey);
    final hasLegacyData = (legacyRollsRaw != null && legacyRollsRaw.trim().isNotEmpty) ||
        (legacyCamerasRaw != null && legacyCamerasRaw.trim().isNotEmpty);

    if (!alreadyMigrated && hasLegacyData) {
      final legacy = await _loadLegacyPreferencesData();
      await saveVaultData(
        rolls: legacy.rolls,
        cameras: legacy.cameras,
        targetVaultRoot: rootDir,
      );
      await prefs.setBool(_metadataMigratedKey, true);
      return VaultSnapshot(
        rolls: legacy.rolls,
        cameras: legacy.cameras,
        migratedFromPreferences: true,
      );
    }

    return const VaultSnapshot(rolls: [], cameras: []);
  }

  Future<VaultSnapshot> _loadLegacyPreferencesData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rollsContent = prefs.getString(_storageKey);
      final camerasContent = prefs.getString(_camerasStorageKey);

      final List<FilmRoll> rolls = [];
      if (rollsContent != null && rollsContent.trim().isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rollsContent);
        rolls.addAll(
          decoded.map((item) => FilmRoll.fromJson(item as Map<String, dynamic>)),
        );
        _sortRollsDefault(rolls);
      }

      final List<UserCamera> cameras = [];
      if (camerasContent != null && camerasContent.trim().isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(camerasContent);
        cameras.addAll(
          decoded.map((item) => UserCamera.fromJson(item as Map<String, dynamic>)),
        );
        cameras.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }

      return VaultSnapshot(rolls: rolls, cameras: cameras);
    } catch (e) {
      throw VaultStorageException('读取本地历史档案数据失败：$e', e);
    }
  }

  /// 原子持久化胶卷与相机数据至 vault_metadata.json（.tmp 刷盘 -> .bak 备份 -> 原子替换）
  Future<void> saveVaultData({
    required List<FilmRoll> rolls,
    required List<UserCamera> cameras,
    String? targetVaultRoot,
  }) async {
    if (kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final encodedRolls = jsonEncode(rolls.map((r) => r.toJson()).toList());
        final encodedCameras = jsonEncode(cameras.map((c) => c.toJson()).toList());
        final okRolls = await prefs.setString(_storageKey, encodedRolls);
        final okCameras = await prefs.setString(_camerasStorageKey, encodedCameras);
        if (!okRolls || !okCameras) {
          throw const VaultStorageException('浏览器本地存储写入失败，请检查存储空间配额');
        }
        return;
      } catch (e) {
        if (e is VaultStorageException) rethrow;
        throw VaultStorageException('保存浏览器本地档案失败：$e', e);
      }
    }

    final rootDir = targetVaultRoot ?? await getEffectiveVaultRootPath();
    try {
      final dir = Directory(rootDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final targetFile = File(p.join(rootDir, metadataFileName));
      final tempFile = File(p.join(rootDir, '$metadataFileName.tmp'));
      final backupFile = File(p.join(rootDir, '$metadataFileName.bak'));

      final payload = jsonEncode({
        'schemaVersion': 1,
        'updatedAt': DateTime.now().toIso8601String(),
        'rolls': rolls.map((r) => r.toJson()).toList(),
        'cameras': cameras.map((c) => c.toJson()).toList(),
      });

      // 1. 写入临时文件并强制 flush 落盘，防止写入中断导致主文件截断
      await tempFile.writeAsString(payload, flush: true);

      // 2. 保留上一个完整版本为 .bak
      if (await targetFile.exists()) {
        await targetFile.copy(backupFile.path);
      }

      // 3. 原子替换目标文件（兼容 Windows 目标占用降级）
      try {
        await tempFile.rename(targetFile.path);
      } catch (_) {
        await tempFile.copy(targetFile.path);
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      }
    } catch (e) {
      if (e is VaultStorageException) rethrow;
      throw VaultStorageException('写入档案元数据失败（$rootDir）：$e', e);
    }
  }

  /// 加载所有保存的胶卷数据
  Future<List<FilmRoll>> loadRolls() async {
    final snapshot = await loadVaultData();
    return snapshot.rolls;
  }

  /// 保存完整胶卷列表（保留已有相机列表）
  Future<void> saveRolls(List<FilmRoll> rolls) async {
    List<UserCamera> existingCameras = [];
    try {
      existingCameras = (await loadVaultData()).cameras;
    } catch (_) {
      existingCameras = [];
    }
    await saveVaultData(rolls: rolls, cameras: existingCameras);
  }

  /// 加载所有保存的用户相机
  Future<List<UserCamera>> loadCameras() async {
    final snapshot = await loadVaultData();
    return snapshot.cameras;
  }

  /// 保存用户相机列表（保留已有胶卷列表）
  Future<void> saveCameras(List<UserCamera> cameras) async {
    List<FilmRoll> existingRolls = [];
    try {
      existingRolls = (await loadVaultData()).rolls;
    } catch (_) {
      existingRolls = [];
    }
    await saveVaultData(rolls: existingRolls, cameras: cameras);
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
      final ok = await prefs.setString(_rollSortOrderKey, order);
      if (!ok) {
        throw const VaultStorageException('保存排序偏好失败');
      }
    } catch (e) {
      if (e is VaultStorageException) rethrow;
      throw VaultStorageException('保存排序偏好失败：$e', e);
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
      final ok = await prefs.setString(_themeModeKey, mode);
      if (!ok) {
        throw const VaultStorageException('保存主题偏好失败');
      }
    } catch (e) {
      if (e is VaultStorageException) rethrow;
      throw VaultStorageException('保存主题偏好失败：$e', e);
    }
  }

  /// 获取当前存储模式（移动端/Web 强制使用沙盒默认模式；桌面新机器若检测到同级便携元数据则自动识别为便携模式）
  Future<StorageMode> getStorageMode() async {
    if (!canManageDesktopStorage) {
      return StorageMode.defaultSandbox;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final modeStr = prefs.getString(_storageModeKey);
      if (modeStr == 'portable') return StorageMode.portable;
      if (modeStr == 'custom') return StorageMode.custom;
      if (modeStr == 'default') return StorageMode.defaultSandbox;

      // 未显式配置过存储模式（如 U 盘插到全新电脑运行）：若软件同级存在便携数据库，自动识别为便携模式
      final portableRoot = await getPortableVaultRootPath();
      if (await File(p.join(portableRoot, metadataFileName)).exists()) {
        return StorageMode.portable;
      }
      return StorageMode.defaultSandbox;
    } catch (_) {
      return StorageMode.defaultSandbox;
    }
  }

  /// 保存当前存储模式
  Future<void> setStorageMode(StorageMode mode) async {
    final effectiveMode = canManageDesktopStorage ? mode : StorageMode.defaultSandbox;
    try {
      final prefs = await SharedPreferences.getInstance();
      String val = 'default';
      if (effectiveMode == StorageMode.portable) val = 'portable';
      if (effectiveMode == StorageMode.custom) val = 'custom';
      final ok = await prefs.setString(_storageModeKey, val);
      if (!ok) {
        throw const VaultStorageException('保存存储模式配置失败');
      }
    } catch (e) {
      if (e is VaultStorageException) rethrow;
      throw VaultStorageException('保存存储模式配置失败：$e', e);
    }
  }

  /// 获取绿色便携模式底片存储路径（跟随当前可执行程序所在目录）
  Future<String> getPortableStoragePath() async {
    if (kIsWeb) return 'FilmVaultData/photos';
    final root = await getPortableVaultRootPath();
    return p.join(root, 'photos');
  }

  /// 获取系统默认底片存储路径
  Future<String> getDefaultStoragePath() async {
    if (kIsWeb) return 'FilmVault/photos';
    final root = await getDefaultVaultRootPath();
    return p.join(root, 'photos');
  }

  /// 获取用户自定义底片存储路径（如未自定义则返回 null）
  Future<String?> getCustomStoragePath() async {
    if (!canManageDesktopStorage) return null;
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
      final bool ok;
      if (path == null || path.trim().isEmpty) {
        ok = await prefs.remove(_customStoragePathKey);
      } else {
        ok = await prefs.setString(_customStoragePathKey, path.trim());
      }
      if (!ok) {
        throw const VaultStorageException('保存自定义存储路径失败');
      }
    } catch (e) {
      if (e is VaultStorageException) rethrow;
      throw VaultStorageException('保存自定义存储路径失败：$e', e);
    }
  }

  /// 获取当前生效的底片存储路径
  Future<String> getEffectiveStoragePath() async {
    final mode = await getStorageMode();
    switch (mode) {
      case StorageMode.portable:
        return getPortableStoragePath();
      case StorageMode.custom:
        final custom = await getCustomStoragePath();
        if (custom != null && custom.isNotEmpty) {
          return custom;
        }
        return getDefaultStoragePath();
      case StorageMode.defaultSandbox:
        return getDefaultStoragePath();
    }
  }
}
