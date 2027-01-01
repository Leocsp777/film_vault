import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../services/storage_service.dart';
import '../theme/theme_style.dart';

enum RollSortOrder {
  dateDesc,      // 日期从晚到早 (最新拍摄/添加日期在前 · 默认)
  dateAsc,       // 日期从早到晚 (最早拍摄/添加日期在前)
  createdDesc,   // 录入时间从晚到早 (最近添加到软件在前)
  createdAsc,    // 录入时间从早到晚 (最早添加到软件在前)
}

/// 负责应用外观主题、排序偏好与底片存储模式/路径配置的独立 Provider
class SettingsProvider extends ChangeNotifier {
  final StorageService _storageService;

  StorageMode _storageMode = StorageMode.defaultSandbox;
  RollSortOrder _rollSortOrder = RollSortOrder.dateDesc;
  ThemeMode _themeMode = ThemeMode.system;
  ThemeStyle _themeStyle = ThemeStyle.opticalGallery;
  String? _customStoragePath;
  String _defaultStoragePath = '';
  String _portableStoragePath = '';
  bool _isInitialized = false;

  SettingsProvider({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  StorageService get storageService => _storageService;
  StorageMode get storageMode => _storageMode;
  RollSortOrder get rollSortOrder => _rollSortOrder;
  ThemeMode get themeMode => _themeMode;
  ThemeStyle get themeStyle => _themeStyle;
  bool get isInitialized => _isInitialized;

  String get themeModeName {
    switch (_themeMode) {
      case ThemeMode.dark:
        return '深色模式';
      case ThemeMode.light:
        return '浅色模式';
      case ThemeMode.system:
        return '跟随系统';
    }
  }

  String get rollSortOrderLabel {
    switch (_rollSortOrder) {
      case RollSortOrder.dateDesc:
        return '日期从晚到早';
      case RollSortOrder.dateAsc:
        return '日期从早到晚';
      case RollSortOrder.createdDesc:
        return '添加从晚到早';
      case RollSortOrder.createdAsc:
        return '添加从早到晚';
    }
  }

  bool get isPortableMode => _storageMode == StorageMode.portable;
  bool get isCustomMode => _storageMode == StorageMode.custom;
  bool get isDefaultMode => _storageMode == StorageMode.defaultSandbox;
  String? get customStoragePath => _customStoragePath;
  String get defaultStoragePath => _defaultStoragePath;
  String get portableStoragePath => _portableStoragePath;

  String get effectiveStoragePath {
    switch (_storageMode) {
      case StorageMode.portable:
        return _portableStoragePath;
      case StorageMode.custom:
        return (_customStoragePath != null && _customStoragePath!.isNotEmpty)
            ? _customStoragePath!
            : _defaultStoragePath;
      case StorageMode.defaultSandbox:
        return _defaultStoragePath;
    }
  }

  bool get hasCustomStoragePath =>
      _storageMode == StorageMode.custom &&
      _customStoragePath != null &&
      _customStoragePath!.isNotEmpty;

  /// 所有由应用托管的底片目录根路径（用于物理删除安全校验）
  List<String> get managedPhotoRoots {
    return <String>[
      _defaultStoragePath,
      _portableStoragePath,
      if (_customStoragePath != null && _customStoragePath!.isNotEmpty)
        _customStoragePath!,
    ].where((r) => r.trim().isNotEmpty).map(p.normalize).toSet().toList();
  }

  /// 加载主题、排序与存储路径配置
  Future<void> initialize() async {
    _storageMode = await _storageService.getStorageMode();
    _portableStoragePath = await _storageService.getPortableStoragePath();
    _customStoragePath = await _storageService.getCustomStoragePath();
    _defaultStoragePath = await _storageService.getDefaultStoragePath();

    final orderStr = await _storageService.getRollSortOrder();
    _rollSortOrder = RollSortOrder.values.firstWhere(
      (e) => e.name == orderStr,
      orElse: () => RollSortOrder.dateDesc,
    );

    final themeStr = await _storageService.getThemeMode();
    _themeMode = ThemeMode.values.firstWhere(
      (e) => e.name == themeStr,
      orElse: () => ThemeMode.system,
    );

    _themeStyle = await _storageService.getThemeStyle();

    _isInitialized = true;
    notifyListeners();
  }

  /// 切换主题模式并持久化保存（仅触发监听主题的节点重建）
  Future<void> setThemeMode(ThemeMode mode) async {
    final previous = _themeMode;
    _themeMode = mode;
    notifyListeners();
    try {
      await _storageService.setThemeMode(mode.name);
    } catch (_) {
      _themeMode = previous;
      notifyListeners();
      rethrow;
    }
  }

  /// 切换界面风格并持久化保存（乐观更新，写入失败回滚并恢复通知）
  Future<void> setThemeStyle(ThemeStyle style) async {
    final previous = _themeStyle;
    _themeStyle = style;
    notifyListeners();
    try {
      await _storageService.setThemeStyle(style);
    } catch (_) {
      _themeStyle = previous;
      notifyListeners();
      rethrow;
    }
  }

  /// 切换胶卷排序方式并持久化保存
  Future<void> setRollSortOrder(RollSortOrder order) async {
    final previous = _rollSortOrder;
    _rollSortOrder = order;
    notifyListeners();
    try {
      await _storageService.setRollSortOrder(order.name);
    } catch (_) {
      _rollSortOrder = previous;
      notifyListeners();
      rethrow;
    }
  }

  /// 一键开启绿色便携模式（仅桌面端）
  Future<int> enablePortableMode({
    bool migrateExisting = true,
    Future<int> Function(String targetPhotosPath, String targetVaultRoot, bool migrateExisting)?
        onMigrateVault,
  }) async {
    if (!_storageService.canManageDesktopStorage) {
      throw const VaultStorageException('当前平台不支持绿色便携模式，照片将自动安全保存在应用沙盒中');
    }

    final portableRoot = await _storageService.getPortableVaultRootPath();
    final portablePhotosPath = await _storageService.getPortableStoragePath();
    await _storageService.verifyDirectoryWritable(portableRoot);
    await _storageService.verifyDirectoryWritable(portablePhotosPath);

    final previousMode = _storageMode;
    try {
      final migratedCount = onMigrateVault != null
          ? await onMigrateVault(portablePhotosPath, portableRoot, migrateExisting)
          : 0;

      await _storageService.setStorageMode(StorageMode.portable);
      _portableStoragePath = portablePhotosPath;
      _storageMode = StorageMode.portable;
      notifyListeners();
      return migratedCount;
    } catch (_) {
      _storageMode = previousMode;
      rethrow;
    }
  }

  /// 更新自定义底片存储路径（仅桌面端）
  Future<int> updateStoragePath(
    String newPath, {
    bool migrateExisting = true,
    Future<int> Function(String targetPhotosPath, String targetVaultRoot, bool migrateExisting)?
        onMigrateVault,
  }) async {
    if (!_storageService.canManageDesktopStorage) {
      throw const VaultStorageException('当前平台不支持自定义外部存储目录');
    }

    final trimmedPath = newPath.trim();
    if (trimmedPath.isEmpty) return 0;

    await _storageService.verifyDirectoryWritable(trimmedPath);

    final previousMode = _storageMode;
    final previousCustomPath = _customStoragePath;
    try {
      final migratedCount = onMigrateVault != null
          ? await onMigrateVault(trimmedPath, trimmedPath, migrateExisting)
          : 0;

      await _storageService.setCustomStoragePath(trimmedPath);
      await _storageService.setStorageMode(StorageMode.custom);

      _customStoragePath = trimmedPath;
      _storageMode = StorageMode.custom;
      notifyListeners();
      return migratedCount;
    } catch (_) {
      _storageMode = previousMode;
      _customStoragePath = previousCustomPath;
      rethrow;
    }
  }

  /// 恢复系统默认存储路径
  Future<void> resetStoragePath({
    Future<void> Function(String defaultVaultRoot)? onPersistToDefault,
  }) async {
    final defaultRoot = await _storageService.getDefaultVaultRootPath();
    if (onPersistToDefault != null) {
      await onPersistToDefault(defaultRoot);
    }
    await _storageService.setCustomStoragePath(null);
    await _storageService.setStorageMode(StorageMode.defaultSandbox);
    _customStoragePath = null;
    _storageMode = StorageMode.defaultSandbox;
    notifyListeners();
  }
}
