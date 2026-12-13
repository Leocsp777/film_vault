import 'package:flutter/material.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../services/photo_import_service.dart';
import '../services/storage_service.dart';
import 'settings_provider.dart';
import 'vault_provider.dart';

export 'settings_provider.dart';
export 'vault_provider.dart';

/// 兼容门面 Provider：将历史聚合调用委托给拆离后的 SettingsProvider 与 VaultProvider。
/// 新代码与 UI 层应直接分别依赖 SettingsProvider / VaultProvider，避免数据变动引起全局重建。
class FilmVaultProvider extends ChangeNotifier {
  final SettingsProvider settingsProvider;
  final VaultProvider vaultProvider;
  final bool _ownsChildren;

  factory FilmVaultProvider({
    StorageService? storageService,
    PhotoImportService? importService,
    SettingsProvider? settingsProvider,
    VaultProvider? vaultProvider,
  }) {
    final storage = storageService ?? StorageService();
    final owns = settingsProvider == null && vaultProvider == null;
    final settings = settingsProvider ?? SettingsProvider(storageService: storage);
    final vault = vaultProvider ??
        VaultProvider(
          storageService: storage,
          importService: importService ?? PhotoImportService(storageService: storage),
          settingsProvider: settings,
        );
    return FilmVaultProvider._internal(
      settingsProvider: settings,
      vaultProvider: vault,
      ownsChildren: owns,
    );
  }

  FilmVaultProvider._internal({
    required this.settingsProvider,
    required this.vaultProvider,
    required bool ownsChildren,
  }) : _ownsChildren = ownsChildren {
    settingsProvider.addListener(_forwardNotify);
    vaultProvider.addListener(_forwardNotify);
  }

  void _forwardNotify() {
    notifyListeners();
  }

  @override
  void dispose() {
    settingsProvider.removeListener(_forwardNotify);
    vaultProvider.removeListener(_forwardNotify);
    if (_ownsChildren) {
      vaultProvider.dispose();
      settingsProvider.dispose();
    }
    super.dispose();
  }

  // ---- 聚合读写转发 ----
  StorageService get storageService => vaultProvider.storageService;
  List<FilmRoll> get rolls => vaultProvider.rolls;
  List<UserCamera> get cameras => vaultProvider.cameras;
  bool get isLoading => vaultProvider.isLoading;
  String? get errorMessage => vaultProvider.errorMessage;

  StorageMode get storageMode => settingsProvider.storageMode;
  RollSortOrder get rollSortOrder => vaultProvider.rollSortOrder;
  String get rollSortOrderLabel => vaultProvider.rollSortOrderLabel;
  ThemeMode get themeMode => settingsProvider.themeMode;
  String get themeModeName => settingsProvider.themeModeName;
  bool get isPortableMode => settingsProvider.isPortableMode;
  bool get isCustomMode => settingsProvider.isCustomMode;
  bool get isDefaultMode => settingsProvider.isDefaultMode;
  String? get customStoragePath => settingsProvider.customStoragePath;
  String get defaultStoragePath => settingsProvider.defaultStoragePath;
  String get portableStoragePath => settingsProvider.portableStoragePath;
  String get effectiveStoragePath => settingsProvider.effectiveStoragePath;
  bool get hasCustomStoragePath => settingsProvider.hasCustomStoragePath;

  Future<void> initialize() async {
    await settingsProvider.initialize();
    await vaultProvider.initialize();
  }

  Future<void> setThemeMode(ThemeMode mode) => settingsProvider.setThemeMode(mode);

  Future<void> setRollSortOrder(RollSortOrder order) async {
    await settingsProvider.setRollSortOrder(order);
    await vaultProvider.setRollSortOrder(order);
  }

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
  }) =>
      vaultProvider.createRoll(
        filmStock: filmStock,
        formatId: formatId,
        startDate: startDate,
        endLocation: endLocation,
        cameraId: cameraId,
        cameraModel: cameraModel,
        scanner: scanner,
        filmLab: filmLab,
        status: status,
        notes: notes,
      );

  Future<int> importPhotos({
    required String rollId,
    required ImportSource source,
  }) =>
      vaultProvider.importPhotos(rollId: rollId, source: source);

  Future<void> deletePhoto({
    required String rollId,
    required String photoId,
  }) =>
      vaultProvider.deletePhoto(rollId: rollId, photoId: photoId);

  Future<void> setCoverPhoto({
    required String rollId,
    required String photoPath,
  }) =>
      vaultProvider.setCoverPhoto(rollId: rollId, photoPath: photoPath);

  Future<void> updatePhotoRotation({
    required String rollId,
    required String photoId,
    required int rotation,
  }) =>
      vaultProvider.updatePhotoRotation(
        rollId: rollId,
        photoId: photoId,
        rotation: rotation,
      );

  Future<void> updateRoll(FilmRoll roll) => vaultProvider.updateRoll(roll);

  Future<void> deleteRoll(String rollId) => vaultProvider.deleteRoll(rollId);

  FilmRoll? getRollById(String rollId) => vaultProvider.getRollById(rollId);

  Future<UserCamera> addCamera({
    required String name,
    String? brand,
    String? format,
  }) =>
      vaultProvider.addCamera(name: name, brand: brand, format: format);

  Future<void> updateCamera(UserCamera camera) => vaultProvider.updateCamera(camera);

  Future<void> deleteCamera(String cameraId) => vaultProvider.deleteCamera(cameraId);

  List<FilmRoll> getRollsByCamera(
    String cameraName, {
    String? fullName,
    String? cameraId,
  }) =>
      vaultProvider.getRollsByCamera(
        cameraName,
        fullName: fullName,
        cameraId: cameraId,
      );

  List<CameraPhotoItem> getPhotosByCamera(
    String cameraName, {
    String? fullName,
    String? cameraId,
  }) =>
      vaultProvider.getPhotosByCamera(
        cameraName,
        fullName: fullName,
        cameraId: cameraId,
      );

  Future<int> enablePortableMode({bool migrateExisting = true}) {
    return settingsProvider.enablePortableMode(
      migrateExisting: migrateExisting,
      onMigrateVault: (targetPhotosPath, targetVaultRoot, migrate) =>
          vaultProvider.migratePhotosAndPersist(
        targetPhotosPath: targetPhotosPath,
        targetVaultRoot: targetVaultRoot,
        migrateExisting: migrate,
      ),
    );
  }

  Future<int> updateStoragePath(String newPath, {bool migrateExisting = true}) {
    return settingsProvider.updateStoragePath(
      newPath,
      migrateExisting: migrateExisting,
      onMigrateVault: (targetPhotosPath, targetVaultRoot, migrate) =>
          vaultProvider.migratePhotosAndPersist(
        targetPhotosPath: targetPhotosPath,
        targetVaultRoot: targetVaultRoot,
        migrateExisting: migrate,
      ),
    );
  }

  Future<void> resetStoragePath() {
    return settingsProvider.resetStoragePath(
      onPersistToDefault: (defaultVaultRoot) =>
          vaultProvider.persistCurrentVaultToRoot(defaultVaultRoot),
    );
  }
}
