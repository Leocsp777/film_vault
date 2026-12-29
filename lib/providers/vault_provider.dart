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
import 'settings_provider.dart';

class CameraPhotoItem {
  final FilmPhoto photo;
  final FilmRoll roll;

  const CameraPhotoItem({
    required this.photo,
    required this.roll,
  });
}

/// 专注胶卷与相机核心业务状态、底片导入清理及聚合查询的独立 Provider
class VaultProvider extends ChangeNotifier {
  final StorageService _storageService;
  final PhotoImportService _importService;
  final SettingsProvider? _settingsProvider;
  final Uuid _uuid = const Uuid();

  List<FilmRoll> _rolls = [];
  List<UserCamera> _cameras = [];
  RollSortOrder _rollSortOrder = RollSortOrder.dateDesc;
  bool _isLoading = true;
  String? _errorMessage;

  VaultProvider({
    StorageService? storageService,
    PhotoImportService? importService,
    SettingsProvider? settingsProvider,
  })  : _storageService = storageService ?? StorageService(),
        _importService = importService ??
            PhotoImportService(
              storageService: storageService ?? StorageService(),
            ),
        _settingsProvider = settingsProvider {
    final settings = _settingsProvider;
    if (settings != null) {
      _rollSortOrder = settings.rollSortOrder;
      settings.addListener(_onSettingsChanged);
    }
  }

  @override
  void dispose() {
    _settingsProvider?.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    final settings = _settingsProvider;
    if (settings == null) return;
    if (_rollSortOrder != settings.rollSortOrder) {
      _rollSortOrder = settings.rollSortOrder;
      _sortRolls();
      notifyListeners();
    }
  }

  StorageService get storageService => _storageService;
  List<FilmRoll> get rolls => List.unmodifiable(_rolls);
  List<UserCamera> get cameras => List.unmodifiable(_cameras);
  RollSortOrder get rollSortOrder => _rollSortOrder;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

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
    final settings = _settingsProvider;
    if (settings != null) {
      await settings.setRollSortOrder(order);
      return;
    }
    final previous = _rollSortOrder;
    _rollSortOrder = order;
    _sortRolls();
    notifyListeners();
    try {
      await _storageService.setRollSortOrder(order.name);
    } catch (_) {
      _rollSortOrder = previous;
      _sortRolls();
      notifyListeners();
      rethrow;
    }
  }

  UserCamera? _findCameraByModel(String cameraModel) {
    final target = cameraModel.trim().toLowerCase();
    if (target.isEmpty) return null;
    for (final cam in _cameras) {
      if (cam.name.trim().toLowerCase() == target ||
          cam.fullName.trim().toLowerCase() == target) {
        return cam;
      }
    }
    return null;
  }

  bool _isRollMatchingCamera(
    FilmRoll roll, {
    String? cameraId,
    required String cameraName,
    String? fullName,
  }) {
    if (cameraId != null &&
        cameraId.isNotEmpty &&
        roll.cameraId != null &&
        roll.cameraId!.isNotEmpty) {
      return roll.cameraId == cameraId;
    }
    final model = roll.cameraModel.trim().toLowerCase();
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    return (target1.isNotEmpty && model == target1) ||
        (target2 != null && target2.isNotEmpty && model == target2);
  }

  Future<List<String>> _resolveManagedPhotoRoots() async {
    final settings = _settingsProvider;
    if (settings != null && settings.managedPhotoRoots.isNotEmpty) {
      return settings.managedPhotoRoots;
    }
    final defaultPath = await _storageService.getDefaultStoragePath();
    final portablePath = await _storageService.getPortableStoragePath();
    final customPath = await _storageService.getCustomStoragePath();
    return <String>[
      defaultPath,
      portablePath,
      if (customPath != null && customPath.isNotEmpty) customPath,
    ].where((r) => r.trim().isNotEmpty).map(p.normalize).toSet().toList();
  }

  Future<bool> _isManagedPhotoPath(String filePath) async {
    if (kIsWeb || filePath.trim().isEmpty) return false;
    final normalizedFile = p.normalize(filePath);
    final roots = await _resolveManagedPhotoRoots();
    for (final root in roots) {
      if (p.isWithin(root, normalizedFile)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _deleteManagedPhotoFileIfUnreferenced(String filePath) async {
    if (!await _isManagedPhotoPath(filePath)) return;
    final normalizedTarget = p.normalize(filePath);
    final stillReferenced = _rolls.any(
      (r) => r.photos.any((photo) => p.normalize(photo.filePath) == normalizedTarget),
    );
    if (stillReferenced) return;
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Failed to clean up photo file $filePath: $e');
    }
  }

  Future<void> _deleteManagedRollDirectory(String rollId) async {
    if (kIsWeb || rollId.trim().isEmpty) return;
    final roots = await _resolveManagedPhotoRoots();
    for (final root in roots) {
      final rollDirPath = p.normalize(p.join(root, rollId));
      if (!p.isWithin(root, rollDirPath) || p.basename(rollDirPath) != rollId) {
        continue;
      }
      try {
        final dir = Directory(rollDirPath);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (e) {
        debugPrint('Failed to clean up roll directory $rollDirPath: $e');
      }
    }
  }

  Future<void> _persistVault({String? targetVaultRoot}) async {
    await _storageService.saveVaultData(
      rolls: _rolls,
      cameras: _cameras,
      targetVaultRoot: targetVaultRoot,
    );
  }

  /// 初始化或重新从磁盘加载胶卷与相机数据
  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final settings = _settingsProvider;
      if (settings != null && !settings.isInitialized) {
        await settings.initialize();
      }

      final storageMode = settings?.storageMode ??
          await _storageService.getStorageMode();
      final portableStoragePath = settings != null && settings.portableStoragePath.isNotEmpty
          ? settings.portableStoragePath
          : await _storageService.getPortableStoragePath();

      final snapshot = await _storageService.loadVaultData();
      _rolls = List<FilmRoll>.from(snapshot.rolls);
      _cameras = List<UserCamera>.from(snapshot.cameras);

      if (settings != null) {
        _rollSortOrder = settings.rollSortOrder;
      } else {
        final orderStr = await _storageService.getRollSortOrder();
        _rollSortOrder = RollSortOrder.values.firstWhere(
          (e) => e.name == orderStr,
          orElse: () => RollSortOrder.dateDesc,
        );
      }
      _sortRolls();

      bool needsPersist = false;

      // 同步当前已有胶卷的画幅规格：确保历史胶卷中的画幅标识规范化
      final List<FilmRoll> formatCheckedRolls = [];
      for (final roll in _rolls) {
        String normalizedId = roll.formatId;
        if (normalizedId == '135_half' ||
            normalizedId == '135 半格' ||
            normalizedId.contains('半格') ||
            normalizedId.contains('72')) {
          normalizedId = '135_half';
        } else if (normalizedId == '135_full' ||
            normalizedId == '135 全画幅' ||
            normalizedId.contains('全画幅') ||
            normalizedId.contains('36')) {
          normalizedId = '135_full';
        }
        if (normalizedId != roll.formatId) {
          formatCheckedRolls.add(roll.copyWith(formatId: normalizedId));
          needsPersist = true;
        } else {
          formatCheckedRolls.add(roll);
        }
      }
      _rolls = formatCheckedRolls;

      // 便携模式自愈：若软件移动了目录或盘符发生变动，自动修复底片路径
      if (!kIsWeb && storageMode == StorageMode.portable && portableStoragePath.isNotEmpty) {
        final List<FilmRoll> healedRolls = [];
        for (final roll in _rolls) {
          final List<FilmPhoto> healedPhotos = [];
          String? healedCover = roll.coverPhotoPath;
          for (final photo in roll.photos) {
            final curFile = File(photo.filePath);
            if (!curFile.existsSync()) {
              final fileName = p.basename(photo.filePath);
              final candidatePath = p.join(portableStoragePath, roll.id, fileName);
              if (File(candidatePath).existsSync()) {
                healedPhotos.add(photo.copyWith(filePath: candidatePath));
                if (roll.coverPhotoPath == photo.filePath) {
                  healedCover = candidatePath;
                }
                needsPersist = true;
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
        _rolls = healedRolls;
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
          needsPersist = true;
        }
      }

      // 历史胶卷 cameraId 外键补齐：确保已有胶卷与相机改名后可自动级联
      if (_cameras.isNotEmpty && _rolls.isNotEmpty) {
        final linkedRolls = <FilmRoll>[];
        for (final roll in _rolls) {
          if ((roll.cameraId == null || roll.cameraId!.isEmpty) &&
              roll.cameraModel.trim().isNotEmpty) {
            final matchedCam = _findCameraByModel(roll.cameraModel);
            if (matchedCam != null) {
              linkedRolls.add(roll.copyWith(cameraId: matchedCam.id));
              needsPersist = true;
              continue;
            }
          }
          linkedRolls.add(roll);
        }
        _rolls = linkedRolls;
      }

      if (needsPersist) {
        await _persistVault();
      }
    } catch (e) {
      _errorMessage = '加载胶卷数据失败: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 供备份恢复完成后重载底片库数据
  Future<void> reloadFromStorage() => initialize();

  /// 创建并打开一个新胶卷
  Future<FilmRoll> createRoll({
    required String filmStock,
    required String formatId,
    required DateTime startDate,
    required String endLocation,
    String? cameraId,
    required String cameraModel,
    String scanner = '',
    String filmLab = '',
    RollStatus status = RollStatus.shooting,
    String notes = '',
  }) async {
    final now = DateTime.now();
    final trimmedModel = cameraModel.trim();
    final resolvedCameraId = (cameraId != null && cameraId.isNotEmpty)
        ? cameraId
        : _findCameraByModel(trimmedModel)?.id;

    final newRoll = FilmRoll(
      id: _uuid.v4(),
      filmStock: filmStock.trim(),
      formatId: formatId,
      startDate: startDate,
      endLocation: endLocation.trim(),
      cameraId: resolvedCameraId,
      cameraModel: trimmedModel,
      scanner: scanner.trim(),
      filmLab: filmLab.trim(),
      status: status,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      photos: const [],
    );

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls.insert(0, newRoll);
    _sortRolls();
    try {
      await _persistVault();
      notifyListeners();
      return newRoll;
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }
  }

  Future<void> _appendImportedPhotos(int rollIndex, List<FilmPhoto> newPhotos) async {
    if (newPhotos.isEmpty) return;

    final previousRolls = List<FilmRoll>.from(_rolls);
    final roll = _rolls[rollIndex];
    final updatedPhotos = List<FilmPhoto>.from(roll.photos)..addAll(newPhotos);
    String? newCover = roll.coverPhotoPath;
    if ((newCover == null || newCover.isEmpty) && updatedPhotos.isNotEmpty) {
      newCover = updatedPhotos.first.filePath;
    }

    final nextStatus =
        (roll.status == RollStatus.shooting && updatedPhotos.isNotEmpty)
            ? RollStatus.developed
            : roll.status;

    final updatedRoll = roll.copyWith(
      photos: updatedPhotos,
      coverPhotoPath: newCover,
      status: nextStatus,
      updatedAt: DateTime.now(),
    );

    _rolls[rollIndex] = updatedRoll;
    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _rolls = previousRolls;
      // 元数据保存失败时回收本次新拷贝的物理文件，避免残留孤儿文件
      for (final photo in newPhotos) {
        await _deleteManagedPhotoFileIfUnreferenced(photo.filePath);
      }
      rethrow;
    }
  }

  /// 导入照片（支持相册或文件管理器两种来源）
  Future<int> importPhotos({
    required String rollId,
    required ImportSource source,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return 0;

    final roll = _rolls[rollIndex];
    final maxFrame = roll.photos.fold<int>(
      0,
      (maxVal, photo) => photo.frameNumber > maxVal ? photo.frameNumber : maxVal,
    );
    final startingFrame = maxFrame + 1;

    List<FilmPhoto> newPhotos = [];
    try {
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
    } on PhotoImportException catch (e) {
      if (e.importedPhotos.isNotEmpty) {
        final currentIndex = _rolls.indexWhere((r) => r.id == rollId);
        if (currentIndex != -1) {
          await _appendImportedPhotos(currentIndex, e.importedPhotos);
        }
      }
      rethrow;
    }

    if (newPhotos.isEmpty) return 0;

    final currentIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (currentIndex == -1) return 0;
    await _appendImportedPhotos(currentIndex, newPhotos);
    return newPhotos.length;
  }

  /// 按本地路径批量导入底片（桌面拖拽导入）。
  ///
  /// 复用现有落盘存储、帧号顺延、首张自动设为封面及元数据原子写入逻辑；
  /// 返回实际导入数量与跳过 / 失败明细。胶卷不存在或路径为空时安全返回空结果。
  Future<ImportFromPathsResult> importPhotosFromPaths(
    String rollId,
    List<String> paths,
  ) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1 || paths.isEmpty) {
      return const ImportFromPathsResult();
    }

    final roll = _rolls[rollIndex];
    final maxFrame = roll.photos.fold<int>(
      0,
      (maxVal, photo) => photo.frameNumber > maxVal ? photo.frameNumber : maxVal,
    );

    final result = await _importService.importPhotosFromPaths(
      rollId,
      paths,
      startingFrameNumber: maxFrame + 1,
    );

    if (result.importedPhotos.isNotEmpty) {
      final currentIndex = _rolls.indexWhere((r) => r.id == rollId);
      if (currentIndex == -1) return result;
      await _appendImportedPhotos(currentIndex, result.importedPhotos);
    }
    return result;
  }

  /// 删除单张照片（同时物理清理底片库内的受管文件）
  Future<void> deletePhoto({
    required String rollId,
    required String photoId,
  }) async {
    final rollIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (rollIndex == -1) return;

    final roll = _rolls[rollIndex];
    final targetIndex = roll.photos.indexWhere((p) => p.id == photoId);
    if (targetIndex == -1) return;
    final targetPhoto = roll.photos[targetIndex];

    final updatedPhotos = roll.photos.where((p) => p.id != photoId).toList();
    String? newCover = roll.coverPhotoPath;
    if (newCover != null && !updatedPhotos.any((p) => p.filePath == newCover)) {
      newCover = updatedPhotos.isNotEmpty ? updatedPhotos.first.filePath : null;
    }

    final updatedRoll = roll.copyWith(
      photos: updatedPhotos,
      coverPhotoPath: newCover,
      clearCoverPhotoPath: newCover == null,
      updatedAt: DateTime.now(),
    );

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls[rollIndex] = updatedRoll;
    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }

    await _deleteManagedPhotoFileIfUnreferenced(targetPhoto.filePath);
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

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls[rollIndex] = updatedRoll;
    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }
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

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls[rollIndex] = updatedRoll;
    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }
  }

  /// 更新胶卷元信息（含状态快捷切换）
  Future<void> updateRoll(FilmRoll roll) async {
    final index = _rolls.indexWhere((r) => r.id == roll.id);
    if (index == -1) return;

    final matchedCam = _findCameraByModel(roll.cameraModel);
    final updated = roll.copyWith(
      cameraId: matchedCam?.id,
      clearCameraId: matchedCam == null,
      updatedAt: DateTime.now(),
    );

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls[index] = updated;
    _sortRolls();
    notifyListeners();
    try {
      await _persistVault();
    } catch (_) {
      _rolls = previousRolls;
      notifyListeners();
      rethrow;
    }
  }

  /// 删除一整卷（同时物理清理受管底片文件与该卷子目录）
  Future<void> deleteRoll(String rollId) async {
    final targetIndex = _rolls.indexWhere((r) => r.id == rollId);
    if (targetIndex == -1) return;
    final targetRoll = _rolls[targetIndex];

    final previousRolls = List<FilmRoll>.from(_rolls);
    _rolls.removeAt(targetIndex);
    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }

    for (final photo in targetRoll.photos) {
      await _deleteManagedPhotoFileIfUnreferenced(photo.filePath);
    }
    await _deleteManagedRollDirectory(rollId);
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
    final previousCameras = List<UserCamera>.from(_cameras);
    final previousRolls = List<FilmRoll>.from(_rolls);

    final existingIndex = _cameras.indexWhere(
      (c) => c.name.trim().toLowerCase() == trimmedName.toLowerCase(),
    );

    final UserCamera savedCamera;
    if (existingIndex != -1) {
      savedCamera = _cameras[existingIndex].copyWith(
        brand: brand?.trim().isNotEmpty == true ? brand!.trim() : _cameras[existingIndex].brand,
        format: format?.trim().isNotEmpty == true ? format!.trim() : _cameras[existingIndex].format,
      );
      _cameras[existingIndex] = savedCamera;
    } else {
      savedCamera = UserCamera(
        id: _uuid.v4(),
        name: trimmedName,
        brand: brand?.trim().isNotEmpty == true ? brand!.trim() : null,
        format: format?.trim().isNotEmpty == true ? format!.trim() : null,
        createdAt: DateTime.now(),
      );
      _cameras.insert(0, savedCamera);
    }

    _rolls = _rolls.map((r) {
      if ((r.cameraId == null || r.cameraId!.isEmpty) &&
          _isRollMatchingCamera(
            r,
            cameraName: savedCamera.name,
            fullName: savedCamera.fullName,
          )) {
        return r.copyWith(cameraId: savedCamera.id);
      }
      return r;
    }).toList();

    try {
      await _persistVault();
      notifyListeners();
      return savedCamera;
    } catch (_) {
      _cameras = previousCameras;
      _rolls = previousRolls;
      rethrow;
    }
  }

  /// 更新相机信息（并自动级联更新该相机名下所有胶卷的 cameraId 与 cameraModel）
  Future<void> updateCamera(UserCamera camera) async {
    final index = _cameras.indexWhere((c) => c.id == camera.id);
    if (index == -1) return;

    final oldCamera = _cameras[index];
    final previousCameras = List<UserCamera>.from(_cameras);
    final previousRolls = List<FilmRoll>.from(_rolls);

    _cameras[index] = camera;

    final oldNameLower = oldCamera.name.trim().toLowerCase();
    final oldFullLower = oldCamera.fullName.trim().toLowerCase();
    final now = DateTime.now();

    _rolls = _rolls.map((roll) {
      final isLinkedById = roll.cameraId == oldCamera.id;
      final rollModelLower = roll.cameraModel.trim().toLowerCase();
      final isLinkedByOldName = (roll.cameraId == null || roll.cameraId!.isEmpty) &&
          (rollModelLower == oldNameLower || rollModelLower == oldFullLower);

      if (isLinkedById || isLinkedByOldName) {
        final nextModel =
            (rollModelLower == oldFullLower && oldFullLower != oldNameLower)
                ? camera.fullName
                : camera.name;
        return roll.copyWith(
          cameraId: camera.id,
          cameraModel: nextModel,
          updatedAt: now,
        );
      }
      return roll;
    }).toList();

    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _cameras = previousCameras;
      _rolls = previousRolls;
      rethrow;
    }
  }

  /// 删除相机（保留历史胶卷与相机名称文本，仅解除 cameraId 外键关联）
  Future<void> deleteCamera(String cameraId) async {
    final previousCameras = List<UserCamera>.from(_cameras);
    final previousRolls = List<FilmRoll>.from(_rolls);

    _cameras.removeWhere((c) => c.id == cameraId);
    _rolls = _rolls.map((roll) {
      if (roll.cameraId == cameraId) {
        return roll.copyWith(clearCameraId: true);
      }
      return roll;
    }).toList();

    try {
      await _persistVault();
      notifyListeners();
    } catch (_) {
      _cameras = previousCameras;
      _rolls = previousRolls;
      rethrow;
    }
  }

  /// 获取某台相机拍摄过的所有胶卷（优先按 cameraId 匹配，兼容型号名与品牌+型号全名）
  List<FilmRoll> getRollsByCamera(
    String cameraName, {
    String? fullName,
    String? cameraId,
  }) {
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    if ((cameraId == null || cameraId.isEmpty) &&
        target1.isEmpty &&
        (target2 == null || target2.isEmpty)) {
      return [];
    }
    final rolls = _rolls
        .where(
          (r) => _isRollMatchingCamera(
            r,
            cameraId: cameraId,
            cameraName: cameraName,
            fullName: fullName,
          ),
        )
        .toList();

    rolls.sort((a, b) {
      final cmp = b.startDate.compareTo(a.startDate);
      if (cmp != 0) return cmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return rolls;
  }

  /// 获取某台相机拍摄过的所有底片列表（携带所属 FilmRoll 信息）
  List<CameraPhotoItem> getPhotosByCamera(
    String cameraName, {
    String? fullName,
    String? cameraId,
  }) {
    final target1 = cameraName.trim().toLowerCase();
    final target2 = fullName?.trim().toLowerCase();
    if ((cameraId == null || cameraId.isEmpty) &&
        target1.isEmpty &&
        (target2 == null || target2.isEmpty)) {
      return [];
    }

    final result = <CameraPhotoItem>[];
    final rolls = _rolls
        .where(
          (r) => _isRollMatchingCamera(
            r,
            cameraId: cameraId,
            cameraName: cameraName,
            fullName: fullName,
          ),
        )
        .toList();

    rolls.sort((a, b) => b.startDate.compareTo(a.startDate));

    for (final roll in rolls) {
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

  /// 底片文件安全复制迁移并写入目标元数据目录（由 SettingsProvider 切换目录时调用）
  Future<int> migratePhotosAndPersist({
    required String targetPhotosPath,
    required String targetVaultRoot,
    required bool migrateExisting,
  }) async {
    final previousRolls = List<FilmRoll>.from(_rolls);
    int migratedCount = 0;

    try {
      if (migrateExisting && !kIsWeb) {
        final List<FilmRoll> updatedRolls = [];
        for (final roll in _rolls) {
          final targetRollDir = Directory(p.join(targetPhotosPath, roll.id));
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
              if (p.normalize(oldFile.path) != p.normalize(newFilePath)) {
                await oldFile.copy(newFilePath);
                migratedCount++;
              }
              updatedPhotos.add(photo.copyWith(filePath: newFilePath));
              if (roll.coverPhotoPath == photo.filePath) {
                newCoverPath = newFilePath;
              }
            } else {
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
      }

      await _persistVault(targetVaultRoot: targetVaultRoot);
      notifyListeners();
      return migratedCount;
    } catch (_) {
      _rolls = previousRolls;
      rethrow;
    }
  }

  /// 将当前档案元数据同步持久化到指定根目录（供恢复默认路径时调用）
  Future<void> persistCurrentVaultToRoot(String targetVaultRoot) async {
    await _persistVault(targetVaultRoot: targetVaultRoot);
  }
}
