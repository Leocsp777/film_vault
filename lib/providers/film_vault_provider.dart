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

class FilmVaultProvider extends ChangeNotifier {
  final StorageService _storageService;
  final PhotoImportService _importService;
  final Uuid _uuid = const Uuid();

  List<FilmRoll> _rolls = [];
  List<UserCamera> _cameras = [];
  String? _customStoragePath;
  String _defaultStoragePath = '';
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
  String? get customStoragePath => _customStoragePath;
  String get defaultStoragePath => _defaultStoragePath;
  String get effectiveStoragePath =>
      (_customStoragePath != null && _customStoragePath!.isNotEmpty)
          ? _customStoragePath!
          : _defaultStoragePath;
  bool get hasCustomStoragePath =>
      _customStoragePath != null && _customStoragePath!.isNotEmpty;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _rolls = await _storageService.loadRolls();
      _cameras = await _storageService.loadCameras();
      _customStoragePath = await _storageService.getCustomStoragePath();
      _defaultStoragePath = await _storageService.getDefaultStoragePath();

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
      notes: notes.trim(),
      status: RollStatus.shooting,
      createdAt: now,
      updatedAt: now,
      photos: [],
    );

    _rolls.insert(0, newRoll);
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

  /// 获取某台相机拍摄过的所有胶卷（兼容型号名与品牌+型号全名）
  List<FilmRoll> getRollsByCamera(String cameraName, {String? fullName}) {
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    if (target1.isEmpty && (target2 == null || target2.isEmpty)) return [];
    return _rolls.where((r) {
      final model = r.cameraModel.trim().toLowerCase();
      return (target1.isNotEmpty && model == target1) ||
             (target2 != null && target2.isNotEmpty && model == target2);
    }).toList();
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

  /// 更新底片存储路径，可选择是否自动同步迁移已有的底片文件
  Future<int> updateStoragePath(String newPath, {bool migrateExisting = true}) async {
    final trimmedPath = newPath.trim();
    if (trimmedPath.isEmpty) return 0;

    int migratedCount = 0;

    if (!kIsWeb && migrateExisting) {
      final List<FilmRoll> updatedRolls = [];

      for (final roll in _rolls) {
        final targetRollDir = Directory(p.join(trimmedPath, roll.id));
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
            updatedPhotos.add(photo);
          }
        }

        updatedRolls.add(roll.copyWith(
          photos: updatedPhotos,
          coverPhotoPath: newCoverPath,
        ));
      }

      _rolls = updatedRolls;
      await _storageService.saveRolls(_rolls);
    }

    _customStoragePath = trimmedPath;
    await _storageService.setCustomStoragePath(trimmedPath);
    notifyListeners();

    return migratedCount;
  }

  /// 恢复系统默认存储路径
  Future<void> resetStoragePath() async {
    _customStoragePath = null;
    await _storageService.setCustomStoragePath(null);
    notifyListeners();
  }
}
