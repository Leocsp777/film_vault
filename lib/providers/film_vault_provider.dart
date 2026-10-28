import 'dart:io' show Directory, File;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../services/photo_import_service.dart';
import '../services/storage_service.dart';

class CameraPhotoItem {
  final FilmPhoto photo;
  final FilmRoll roll;

  const CameraPhotoItem({
    required this.photo,
    required this.roll,
  });
}

enum RollSortOrder {
  dateDesc,      // 日期从晚到早 (最新拍摄/添加日期在前 · 默认)
  dateAsc,       // 日期从早到晚 (最早拍摄/添加日期在前)
  createdDesc,   // 录入时间从晚到早 (最近添加到软件在前)
  createdAsc,    // 录入时间从早到晚 (最早添加到软件在前)
}

class FilmVaultProvider extends ChangeNotifier {
  final StorageService _storageService;
  final PhotoImportService _importService;
  final Uuid _uuid = const Uuid();

  List<FilmRoll> _rolls = [];
  List<UserCamera> _cameras = [];
  StorageMode _storageMode = StorageMode.defaultSandbox;
  RollSortOrder _rollSortOrder = RollSortOrder.dateDesc;
  ThemeMode _themeMode = ThemeMode.system;
  String? _customStoragePath;
  String _defaultStoragePath = '';
  String _portableStoragePath = '';
  bool _isLoading = true;
  String? _errorMessage;

  FilmVaultProvider({
    StorageService? storageService,
    PhotoImportService? importService,
  })  : _storageService = storageService ?? StorageService(),
        _importService = importService ??
            PhotoImportService(
              storageService: storageService ?? StorageService(),
            );

  List<FilmRoll> get rolls => List.unmodifiable(_rolls);
  List<UserCamera> get cameras => List.unmodifiable(_cameras);
  StorageService get storageService => _storageService;
  StorageMode get storageMode => _storageMode;
  RollSortOrder get rollSortOrder => _rollSortOrder;
  ThemeMode get themeMode => _themeMode;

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

  /// 切换主题模式并持久化保存
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storageService.setThemeMode(mode.name);
    notifyListeners();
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
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// 对胶卷列表应用当前的排序规则
  void _sortRolls() {
    switch (_rollSortOrder) {
      case RollSortOrder.dateDesc:
        _rolls.sort((a, b) {
          final cmp = b.startDate.compareTo(a.startDate);
          if (cmp != 0) return cmp;
          return b.createdAt.compareTo(a.createdAt);
        });
        break;
      case RollSortOrder.dateAsc:
        _rolls.sort((a, b) {
          final cmp = a.startDate.compareTo(b.startDate);
          if (cmp != 0) return cmp;
          return a.createdAt.compareTo(b.createdAt);
        });
        break;
      case RollSortOrder.createdDesc:
        _rolls.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case RollSortOrder.createdAsc:
        _rolls.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
    }
  }

  /// 切换胶卷排序方式并持久化保存偏好
  Future<void> setRollSortOrder(RollSortOrder order) async {
    _rollSortOrder = order;
    await _storageService.setRollSortOrder(order.name);
    _sortRolls();
    notifyListeners();
  }

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _rolls = await _storageService.loadRolls();
      _cameras = await _storageService.loadCameras();
      _storageMode = await _storageService.getStorageMode();
      _portableStoragePath = await _storageService.getPortableStoragePath();
      _customStoragePath = await _storageService.getCustomStoragePath();
      _defaultStoragePath = await _storageService.getDefaultStoragePath();

      final orderStr = await _storageService.getRollSortOrder();
      _rollSortOrder = RollSortOrder.values.firstWhere(
        (e) => e.name == orderStr,
        orElse: () => RollSortOrder.dateDesc,
      );
      _sortRolls();

      final themeStr = await _storageService.getThemeMode();
      _themeMode = ThemeMode.values.firstWhere(
        (e) => e.name == themeStr,
        orElse: () => ThemeMode.system,
      );

      // 同步当前已有胶卷的画幅规格：确保历史胶卷中的画幅标识规范化
      bool formatMigrated = false;
      final List<FilmRoll> formatCheckedRolls = [];
      for (final roll in _rolls) {
        String normalizedId = roll.formatId;
        if (normalizedId == '135_half' || normalizedId == '135 半格' || normalizedId.contains('半格') || normalizedId.contains('72')) {
          normalizedId = '135_half';
        } else if (normalizedId == '135_full' || normalizedId == '135 全画幅' || normalizedId.contains('全画幅') || normalizedId.contains('36')) {
          normalizedId = '135_full';
        }
        if (normalizedId != roll.formatId) {
          formatCheckedRolls.add(roll.copyWith(formatId: normalizedId));
          formatMigrated = true;
        } else {
          formatCheckedRolls.add(roll);
        }
      }
      if (formatMigrated) {
        _rolls = formatCheckedRolls;
        await _storageService.saveRolls(_rolls);
      }

      // 便携模式自愈：若软件移动了目录或盘符发生变动，自动修复底片路径
      if (!kIsWeb && _storageMode == StorageMode.portable && _portableStoragePath.isNotEmpty) {
        bool autoHealed = false;
        final List<FilmRoll> healedRolls = [];
        for (final roll in _rolls) {
          final List<FilmPhoto> healedPhotos = [];
          String? healedCover = roll.coverPhotoPath;
          for (final photo in roll.photos) {
            final curFile = File(photo.filePath);
            if (!curFile.existsSync()) {
              final fileName = p.basename(photo.filePath);
              final candidatePath = p.join(_portableStoragePath, roll.id, fileName);
              if (File(candidatePath).existsSync()) {
                healedPhotos.add(photo.copyWith(filePath: candidatePath));
                if (roll.coverPhotoPath == photo.filePath) {
                  healedCover = candidatePath;
                }
                autoHealed = true;
                continue;
              }
            }
            healedPhotos.add(photo);
          }
          healedRolls.add(roll.copyWith(
            photos: healedPhotos,
            coverPhotoPath: healedCover,
          ));
        }
        if (autoHealed) {
          _rolls = healedRolls;
          await _storageService.saveRolls(_rolls);
        }
      }

      // 如果尚未保存过相机，但已有胶卷记录了相机型号，则自动收录到用户相机库
      if (_cameras.isEmpty && _rolls.isNotEmpty) {
        final existingNames = <String>{};
        for (final r in _rolls) {
          final trimmed = r.cameraModel.trim();
          if (trimmed.isNotEmpty && !existingNames.contains(trimmed.toLowerCase())) {
            existingNames.add(trimmed.toLowerCase());
            _cameras.add(
              UserCamera(
                id: _uuid.v4(),
                name: trimmed,
                createdAt: r.createdAt,
              ),
            );
          }
        }
        if (_cameras.isNotEmpty) {
          await _storageService.saveCameras(_cameras);
        }
      }
    } catch (e) {
      _errorMessage = '加载胶卷数据失败: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 创建并打开一个新胶卷
  Future<FilmRoll> createRoll({
    required String filmStock,
    required String formatId,
    required DateTime startDate,
    required String endLocation,
    required String cameraModel,
    String scanner = '',
    String filmLab = '',
    required String notes,
  }) async {
    final now = DateTime.now();
    final newRoll = FilmRoll(
      id: _uuid.v4(),
      filmStock: filmStock.trim(),
      formatId: formatId,
      startDate: startDate,
      endLocation: endLocation.trim(),
      cameraModel: cameraModel.trim(),
      scanner: scanner.trim(),
      filmLab: filmLab.trim(),
      notes: notes.trim(),
      status: RollStatus.shooting,
      createdAt: now,
      updatedAt: now,
      photos: [],
    );

    _rolls.add(newRoll);
    _sortRolls();
    await _storageService.saveRolls(_rolls);
    notifyListeners();
    return newRoll;
  }

  /// 导入照片（支持相册或文件管理器两种来源）
  Future<int> importPhotos({
    required String rollId,
    required ImportSource source,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return 0;

    final roll = _rolls[rollIndex];
    final startingFrame = roll.photos.length + 1;

    List<FilmPhoto> newPhotos = [];
    if (source == ImportSource.gallery) {
      newPhotos = await _importService.pickFromGallery(
        rollId: rollId,
        startingFrameNumber: startingFrame,
      );
    } else {
      newPhotos = await _importService.pickFromFiles(
        rollId: rollId,
        startingFrameNumber: startingFrame,
      );
    }

    if (newPhotos.isEmpty) return 0;

    final updatedPhotos = List<FilmPhoto>.from(roll.photos)..addAll(newPhotos);
    String? newCover = roll.coverPhotoPath;
    if (newCover == null && updatedPhotos.isNotEmpty) {
      newCover = updatedPhotos.first.filePath;
    }

    final updatedRoll = roll.copyWith(
      photos: updatedPhotos,
      coverPhotoPath: newCover,
      updatedAt: DateTime.now(),
    );

    _rolls[rollIndex] = updatedRoll;
    await _storageService.saveRolls(_rolls);
    notifyListeners();

    return newPhotos.length;
  }

  /// 删除单张照片
  Future<void> deletePhoto({
    required String rollId,
    required String photoId,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return;

    final roll = _rolls[rollIndex];
    final updatedPhotos = roll.photos.where((p) => p.id != photoId).toList();

    String? newCover = roll.coverPhotoPath;
    if (updatedPhotos.isEmpty) {
      newCover = null;
    } else if (!updatedPhotos.any((p) => p.filePath == newCover)) {
      newCover = updatedPhotos.first.filePath;
    }

    final updatedRoll = roll.copyWith(
      photos: updatedPhotos,
      coverPhotoPath: newCover,
      updatedAt: DateTime.now(),
    );

    _rolls[rollIndex] = updatedRoll;
    await _storageService.saveRolls(_rolls);
    notifyListeners();
  }

  /// 设置胶卷封面
  Future<void> setCoverPhoto({
    required String rollId,
    required String photoPath,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return;

    final roll = _rolls[rollIndex];
    final updatedRoll = roll.copyWith(
      coverPhotoPath: photoPath,
      updatedAt: DateTime.now(),
    );

    _rolls[rollIndex] = updatedRoll;
    await _storageService.saveRolls(_rolls);
    notifyListeners();
  }

  /// 更新照片旋转角度 (quarterTurns: 0, 1, 2, 3)
  Future<void> updatePhotoRotation({
    required String rollId,
    required String photoId,
    required int rotation,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return;

    final roll = _rolls[rollIndex];
    final photoIndex = roll.photos.indexWhere((p) => p.id == photoId);
    if (photoIndex == -1) return;

    final updatedPhotos = List<FilmPhoto>.from(roll.photos);
    updatedPhotos[photoIndex] = updatedPhotos[photoIndex].copyWith(
      rotation: rotation % 4,
    );

    final updatedRoll = roll.copyWith(
      photos: updatedPhotos,
      updatedAt: DateTime.now(),
    );

    _rolls[rollIndex] = updatedRoll;
    await _storageService.saveRolls(_rolls);
    notifyListeners();
  }

  /// 更新胶卷元信息
  Future<void> updateRoll(FilmRoll roll) async {
    final index = _rolls.indexWhere((r) => r.id == roll.id);
    if (index == -1) return;

    _rolls[index] = roll.copyWith(updatedAt: DateTime.now());
    _sortRolls();
    await _storageService.saveRolls(_rolls);
    notifyListeners();
  }

  /// 删除一整卷
  Future<void> deleteRoll(String rollId) async {
    _rolls.removeWhere((r) => r.id == rollId);
    await _storageService.saveRolls(_rolls);
    notifyListeners();
  }

  FilmRoll? getRollById(String rollId) {
    try {
      return _rolls.firstWhere((r) => r.id == rollId);
    } catch (_) {
      return null;
    }
  }

  /// 添加用户自定义相机
  Future<UserCamera> addCamera({
    required String name,
    String? brand,
    String? format,
  }) async {
    final trimmedName = name.trim();
    // 检查是否已有同名相机 (忽略大小写)
    final existingIndex = _cameras.indexWhere(
      (c) => c.name.trim().toLowerCase() == trimmedName.toLowerCase(),
    );
    if (existingIndex != -1) {
      final updated = _cameras[existingIndex].copyWith(
        brand: brand?.trim().isNotEmpty == true ? brand!.trim() : _cameras[existingIndex].brand,
        format: format?.trim().isNotEmpty == true ? format!.trim() : _cameras[existingIndex].format,
      );
      _cameras[existingIndex] = updated;
      await _storageService.saveCameras(_cameras);
      notifyListeners();
      return updated;
    }

    final newCamera = UserCamera(
      id: _uuid.v4(),
      name: trimmedName,
      brand: brand?.trim().isNotEmpty == true ? brand!.trim() : null,
      format: format?.trim().isNotEmpty == true ? format!.trim() : null,
      createdAt: DateTime.now(),
    );

    _cameras.insert(0, newCamera);
    await _storageService.saveCameras(_cameras);
    notifyListeners();
    return newCamera;
  }

  /// 更新相机信息
  Future<void> updateCamera(UserCamera camera) async {
    final index = _cameras.indexWhere((c) => c.id == camera.id);
    if (index == -1) return;

    _cameras[index] = camera;
    await _storageService.saveCameras(_cameras);
    notifyListeners();
  }

  /// 删除相机
  Future<void> deleteCamera(String cameraId) async {
    _cameras.removeWhere((c) => c.id == cameraId);
    await _storageService.saveCameras(_cameras);
    notifyListeners();
  }

  /// 获取某台相机拍摄过的所有胶卷（兼容型号名与品牌+型号全名，默认按日期从晚到早排列）
  List<FilmRoll> getRollsByCamera(String cameraName, {String? fullName}) {
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    if (target1.isEmpty && (target2 == null || target2.isEmpty)) return [];
    final rolls = _rolls.where((r) {
      final model = r.cameraModel.trim().toLowerCase();
      return (target1.isNotEmpty && model == target1) ||
             (target2 != null && target2.isNotEmpty && model == target2);
    }).toList();

    // 胶卷按开拍/添加日期从晚到早排列 (最新在前)
    rolls.sort((a, b) {
      final cmp = b.startDate.compareTo(a.startDate);
      if (cmp != 0) return cmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return rolls;
  }

  /// 获取某台相机拍摄过的所有底片列表（携带其所属的 FilmRoll 信息以便支持旋转和预览，兼容型号与全名）
  List<CameraPhotoItem> getPhotosByCamera(String cameraName, {String? fullName}) {
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    if (target1.isEmpty && (target2 == null || target2.isEmpty)) return [];

    final result = <CameraPhotoItem>[];
    final rolls = _rolls.where((r) {
      final model = r.cameraModel.trim().toLowerCase();
      return (target1.isNotEmpty && model == target1) ||
             (target2 != null && target2.isNotEmpty && model == target2);
    }).toList();

    // 胶卷按拍摄时间倒序（最新胶卷在前）
    rolls.sort((a, b) => b.startDate.compareTo(a.startDate));

    for (final roll in rolls) {
      // 每卷内的底片按序号升序从小到大排列 (#01, #02, #03...)
      final sortedRollPhotos = List<FilmPhoto>.from(roll.photos)
        ..sort((a, b) {
          final frameCompare = a.frameNumber.compareTo(b.frameNumber);
          if (frameCompare != 0) return frameCompare;
          final dateA = a.captureDate ?? a.importedAt;
          final dateB = b.captureDate ?? b.importedAt;
          return dateA.compareTo(dateB);
        });

      for (final photo in sortedRollPhotos) {
        result.add(CameraPhotoItem(photo: photo, roll: roll));
      }
    }

    return result;
  }

  /// 底片文件自动安全复制迁移辅助函数
  Future<int> _migratePhotosTo(String targetPath) async {
    if (kIsWeb) return 0;
    int migratedCount = 0;
    final List<FilmRoll> updatedRolls = [];

    for (final roll in _rolls) {
      final targetRollDir = Directory(p.join(targetPath, roll.id));
      if (!await targetRollDir.exists()) {
        await targetRollDir.create(recursive: true);
      }

      final List<FilmPhoto> updatedPhotos = [];
      String? newCoverPath = roll.coverPhotoPath;

      for (final photo in roll.photos) {
        final oldFile = File(photo.filePath);
        if (await oldFile.exists()) {
          final fileName = p.basename(photo.filePath);
          final newFilePath = p.join(targetRollDir.path, fileName);
          try {
            if (oldFile.path != newFilePath) {
              await oldFile.copy(newFilePath);
              migratedCount++;
            }
            updatedPhotos.add(photo.copyWith(filePath: newFilePath));
            if (roll.coverPhotoPath == photo.filePath) {
              newCoverPath = newFilePath;
            }
          } catch (e) {
            debugPrint('Error migrating photo ${photo.id}: $e');
            updatedPhotos.add(photo);
          }
        } else {
          // 若原路径不存在，检查新目标目录是否已有同名文件
          final fileName = p.basename(photo.filePath);
          final candidatePath = p.join(targetRollDir.path, fileName);
          if (await File(candidatePath).exists()) {
            updatedPhotos.add(photo.copyWith(filePath: candidatePath));
            if (roll.coverPhotoPath == photo.filePath) {
              newCoverPath = candidatePath;
            }
          } else {
            updatedPhotos.add(photo);
          }
        }
      }

      updatedRolls.add(roll.copyWith(
        photos: updatedPhotos,
        coverPhotoPath: newCoverPath,
      ));
    }

    _rolls = updatedRolls;
    await _storageService.saveRolls(_rolls);
    return migratedCount;
  }

  /// 一键开启绿色便携模式（底片存储跟随当前软件所在目录）
  Future<int> enablePortableMode({bool migrateExisting = true}) async {
    int migratedCount = 0;
    _portableStoragePath = await _storageService.getPortableStoragePath();

    if (!kIsWeb && migrateExisting && _portableStoragePath.isNotEmpty) {
      migratedCount = await _migratePhotosTo(_portableStoragePath);
    }

    _storageMode = StorageMode.portable;
    await _storageService.setStorageMode(StorageMode.portable);
    notifyListeners();

    return migratedCount;
  }

  /// 更新自定义底片存储路径，可选择是否自动同步迁移已有的底片文件
  Future<int> updateStoragePath(String newPath, {bool migrateExisting = true}) async {
    final trimmedPath = newPath.trim();
    if (trimmedPath.isEmpty) return 0;

    int migratedCount = 0;

    if (!kIsWeb && migrateExisting) {
      migratedCount = await _migratePhotosTo(trimmedPath);
    }

    _customStoragePath = trimmedPath;
    _storageMode = StorageMode.custom;
    await _storageService.setCustomStoragePath(trimmedPath);
    await _storageService.setStorageMode(StorageMode.custom);
    notifyListeners();

    return migratedCount;
  }

  /// 恢复系统默认存储路径
  Future<void> resetStoragePath() async {
    _customStoragePath = null;
    _storageMode = StorageMode.defaultSandbox;
    await _storageService.setCustomStoragePath(null);
    await _storageService.setStorageMode(StorageMode.defaultSandbox);
    notifyListeners();
  }
}
