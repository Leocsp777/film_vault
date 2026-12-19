import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/providers/film_vault_provider.dart';
import 'package:film_vault/services/photo_import_service.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/services/vault_backup_service.dart';
import 'package:film_vault/theme/app_theme.dart';

class _StubPhotoImportService extends PhotoImportService {
  final List<FilmPhoto> Function(String rollId, int startingFrame) onPick;

  _StubPhotoImportService({
    required super.storageService,
    required this.onPick,
  });

  @override
  Future<List<FilmPhoto>> pickFromFiles({
    required String rollId,
    required int startingFrameNumber,
  }) async {
    return onPick(rollId, startingFrameNumber);
  }
}

void main() {
  late Directory tempRoot;
  late StorageService storageService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('film_vault_test_');
    storageService = StorageService(
      overrideDefaultRootDir: p.join(tempRoot.path, 'default_vault'),
      overridePortableRootDir: p.join(tempRoot.path, 'portable_vault'),
      overrideSupportsDesktopStorage: true,
    );
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('StorageService & FilmVaultProvider Tests', () {
    test('Can save and reload rolls atomically via vault_metadata.json with .bak backup', () async {
      final now = DateTime.now();
      final roll = FilmRoll(
        id: 'r-1',
        filmStock: 'Ilford HP5+ 400',
        formatId: '120_6x6',
        startDate: now,
        endLocation: '东京',
        cameraModel: 'Hasselblad 500C/M',
        notes: '黑白配方 D-76',
        createdAt: now,
        updatedAt: now,
        photos: [
          FilmPhoto(
            id: 'p-1',
            rollId: 'r-1',
            filePath: '/dummy/path.jpg',
            fileName: 'path.jpg',
            frameNumber: 1,
            importedAt: now,
          ),
        ],
      );

      await storageService.saveRolls([roll]);
      final rootDir = await storageService.getDefaultVaultRootPath();
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));
      expect(await metaFile.exists(), isTrue);

      // 第二次写入会生成 .bak 备份
      await storageService.saveRolls([roll.copyWith(endLocation: '京都')]);
      final bakFile = File(p.join(rootDir, '${StorageService.metadataFileName}.bak'));
      expect(await bakFile.exists(), isTrue);

      final loaded = await storageService.loadRolls();
      expect(loaded.length, equals(1));
      expect(loaded.first.endLocation, equals('京都'));
      expect(loaded.first.filmStock, equals('Ilford HP5+ 400'));

      // 模拟主元数据文件损坏 -> 应从 .bak 自动恢复
      await metaFile.writeAsString('{broken json');
      final recovered = await storageService.loadVaultData();
      expect(recovered.recoveredFromBackup, isTrue);
      expect(recovered.rolls.length, equals(1));
      expect(recovered.rolls.first.endLocation, equals('东京'));

      // 模拟主文件与备份同时损坏 -> 禁止静默返回空列表，必须抛 VaultStorageException
      await metaFile.writeAsString('{broken');
      await bakFile.writeAsString('{broken_bak');
      await expectLater(
        storageService.loadVaultData(),
        throwsA(isA<VaultStorageException>()),
      );
    });

    test('One-time migration from legacy SharedPreferences into vault_metadata.json', () async {
      final now = DateTime.now();
      final legacyRoll = FilmRoll(
        id: 'legacy-1',
        filmStock: 'Kodak Portra 400',
        formatId: '135_full',
        startDate: now,
        endLocation: '上海',
        cameraModel: 'Leica M6',
        createdAt: now,
        updatedAt: now,
      );
      SharedPreferences.setMockInitialValues({
        'film_vault_rolls_data': jsonEncode([legacyRoll.toJson()]),
      });

      final snapshot = await storageService.loadVaultData();
      expect(snapshot.migratedFromPreferences, isTrue);
      expect(snapshot.rolls.length, equals(1));
      expect(snapshot.rolls.first.id, equals('legacy-1'));

      final rootDir = await storageService.getDefaultVaultRootPath();
      expect(await File(p.join(rootDir, StorageService.metadataFileName)).exists(), isTrue);
    });

    test('Portable mode writes metadata into portable root and auto-detects on fresh PC', () async {
      final provider = FilmVaultProvider(storageService: storageService);
      await provider.initialize();
      await provider.createRoll(
        filmStock: 'Kodak Gold 200',
        formatId: '135_full',
        startDate: DateTime.now(),
        endLocation: '西湖',
        cameraModel: 'Nikon FM2',
        notes: '便携测试',
      );

      await provider.enablePortableMode(migrateExisting: true);
      final portableRoot = await storageService.getPortableVaultRootPath();
      expect(
        await File(p.join(portableRoot, StorageService.metadataFileName)).exists(),
        isTrue,
      );

      // 模拟将便携文件夹插到一台 SharedPreferences 完全空白的新电脑
      SharedPreferences.setMockInitialValues({});
      final newMachineProvider = FilmVaultProvider(storageService: storageService);
      await newMachineProvider.initialize();
      expect(newMachineProvider.isPortableMode, isTrue);
      expect(newMachineProvider.rolls.length, equals(1));
      expect(newMachineProvider.rolls.first.filmStock, equals('Kodak Gold 200'));
    });

    test('Non-desktop platforms block portable/custom mode cleanly', () async {
      final mobileStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'mobile_vault'),
        overrideSupportsDesktopStorage: false,
      );
      final provider = FilmVaultProvider(storageService: mobileStorage);
      await provider.initialize();

      expect(mobileStorage.canManageDesktopStorage, isFalse);
      await expectLater(
        provider.enablePortableMode(),
        throwsA(isA<VaultStorageException>()),
      );
      await expectLater(
        provider.updateStoragePath(p.join(tempRoot.path, 'other')),
        throwsA(isA<VaultStorageException>()),
      );
    });

    test('deletePhoto & deleteRoll clean managed physical files and frame numbers use max+1', () async {
      late String rollPhotosDir;
      int createdCount = 0;

      final stubImport = _StubPhotoImportService(
        storageService: storageService,
        onPick: (rollId, startingFrame) {
          final photos = <FilmPhoto>[];
          final countToCreate = createdCount == 0 ? 3 : 1;
          for (int i = 0; i < countToCreate; i++) {
            final frame = startingFrame + i;
            final filePath = p.join(rollPhotosDir, 'frame_$frame.jpg');
            File(filePath)
              ..createSync(recursive: true)
              ..writeAsStringSync('img_$frame');
            photos.add(
              FilmPhoto(
                id: 'photo_$frame',
                rollId: rollId,
                filePath: filePath,
                fileName: 'frame_$frame.jpg',
                frameNumber: frame,
                importedAt: DateTime.now(),
              ),
            );
          }
          createdCount++;
          return photos;
        },
      );

      final provider = FilmVaultProvider(
        storageService: storageService,
        importService: stubImport,
      );
      await provider.initialize();

      final roll = await provider.createRoll(
        filmStock: 'Kodak Gold 200',
        formatId: '135_full',
        startDate: DateTime.now(),
        endLocation: '杭州',
        cameraModel: 'Nikon FM2',
        notes: '',
      );
      rollPhotosDir = p.join(provider.effectiveStoragePath, roll.id);

      // 首次导入 3 张 -> 帧号 #01, #02, #03
      await provider.importPhotos(rollId: roll.id, source: ImportSource.files);
      var currentRoll = provider.getRollById(roll.id)!;
      expect(currentRoll.photos.map((e) => e.frameNumber).toList(), equals([1, 2, 3]));
      final frame2Path = currentRoll.photos[1].filePath;
      expect(File(frame2Path).existsSync(), isTrue);

      // 删除 #02 -> 物理文件应被删除
      await provider.deletePhoto(rollId: roll.id, photoId: 'photo_2');
      expect(File(frame2Path).existsSync(), isFalse);

      // 再次导入 1 张 -> 帧号必须为 max(1,3)+1 = 4，而不是重复的 3
      await provider.importPhotos(rollId: roll.id, source: ImportSource.files);
      currentRoll = provider.getRollById(roll.id)!;
      expect(currentRoll.photos.map((e) => e.frameNumber).toList(), equals([1, 3, 4]));

      // 删除整卷 -> 物理子目录应被清理
      await provider.deleteRoll(roll.id);
      expect(provider.rolls.isEmpty, isTrue);
      expect(Directory(rollPhotosDir).existsSync(), isFalse);
    });

    test('cameraId links rolls and updateCamera cascades name changes to linked rolls', () async {
      final provider = FilmVaultProvider(storageService: storageService);
      await provider.initialize();

      final cam = await provider.addCamera(name: 'OM-1', brand: 'Olympus');
      final roll = await provider.createRoll(
        filmStock: 'Ilford HP5 Plus 400',
        formatId: '135_full',
        startDate: DateTime.now(),
        endLocation: '京都',
        cameraModel: 'OM-1',
        notes: '',
      );

      expect(roll.cameraId, equals(cam.id));

      // 修改相机型号名称 -> 已关联胶卷自动级联更新，不断联
      final renamed = cam.copyWith(name: 'OM-1N');
      await provider.updateCamera(renamed);

      final linkedRolls = provider.getRollsByCamera(
        renamed.name,
        fullName: renamed.fullName,
        cameraId: renamed.id,
      );
      expect(linkedRolls.length, equals(1));
      expect(linkedRolls.first.cameraId, equals(cam.id));
      expect(linkedRolls.first.cameraModel, equals('OM-1N'));
    });

    test('ThemeMode preference persistence, light contrast colors, and RAW filter', () async {
      final provider = FilmVaultProvider(storageService: storageService);
      await provider.initialize();
      expect(provider.themeMode, equals(ThemeMode.system));

      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, equals(ThemeMode.dark));
      expect(await storageService.getThemeMode(), equals('dark'));

      await provider.setThemeMode(ThemeMode.light);
      expect(provider.themeMode, equals(ThemeMode.light));
      expect(await storageService.getThemeMode(), equals('light'));

      // 校验浅色模式语义前景色与 6px 分类色点色（零色偏中性灰阶新色板）
      expect(AppTheme.lightColors.accentText, equals(const Color(0xFF9A5B00)));
      expect(AppTheme.lightColors.ilfordText, equals(const Color(0xFF8A8A90)));
      expect(AppTheme.lightColors.portableGreenText, equals(const Color(0xFF1F8847)));
      expect(
        AppTheme.lightColors.brandTextColorForStock('Ilford HP5 Plus 400'),
        equals(const Color(0xFF8A8A90)),
      );

      // 校验不可解码的 RAW 格式已从白名单移除
      expect(PhotoImportService.supportedExtensions, containsAll(['jpg', 'jpeg', 'png', 'heic', 'webp']));
      expect(PhotoImportService.supportedExtensions, isNot(contains('dng')));
      expect(PhotoImportService.supportedExtensions, isNot(contains('cr2')));
      expect(PhotoImportService.supportedExtensions, isNot(contains('nef')));
      expect(PhotoImportService.supportedExtensions, isNot(contains('arw')));
    });

    test('SettingsProvider and VaultProvider notify independently without cross-rebuilds', () async {
      final settings = SettingsProvider(storageService: storageService);
      final vault = VaultProvider(
        storageService: storageService,
        settingsProvider: settings,
      );
      await settings.initialize();
      await vault.initialize();

      int settingsNotifies = 0;
      int vaultNotifies = 0;
      settings.addListener(() => settingsNotifies++);
      vault.addListener(() => vaultNotifies++);

      // 业务数据变动只触发 VaultProvider，不触发 SettingsProvider
      await vault.createRoll(
        filmStock: 'Kodak Portra 160',
        formatId: '135_full',
        startDate: DateTime(2026, 6, 1),
        endLocation: '大阪',
        cameraModel: 'Nikon FM2',
      );
      expect(vaultNotifies, equals(1));
      expect(settingsNotifies, equals(0));

      // 主题变更只触发 SettingsProvider，不触发 VaultProvider
      await settings.setThemeMode(ThemeMode.dark);
      expect(settingsNotifies, equals(1));
      expect(vaultNotifies, equals(1));
    });

    test('VaultBackupService exports full ZIP and restores with cross-device path remapping', () async {
      // 1. 在源底片库（设备 A）创建相机、胶卷和真实照片文件
      final sourceStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'device_a_vault'),
      );
      final sourceVault = VaultProvider(storageService: sourceStorage);
      await sourceVault.initialize();
      await sourceVault.addCamera(name: 'Leica M6', brand: 'Leica');

      final photosDirA = await sourceStorage.getEffectiveStoragePath();
      final rollDirA = Directory(p.join(photosDirA, 'roll_backup_1'));
      await rollDirA.create(recursive: true);
      final photoFileA = File(p.join(rollDirA.path, 'frame_01.jpg'));
      final expectedBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
      await photoFileA.writeAsBytes(expectedBytes);

      final now = DateTime(2026, 7, 1);
      final roll = FilmRoll(
        id: 'roll_backup_1',
        filmStock: 'Kodak Vision3 250D',
        formatId: '135_full',
        startDate: now,
        endLocation: '上海',
        cameraModel: 'Leica M6',
        status: RollStatus.developed,
        coverPhotoPath: photoFileA.path,
        createdAt: now,
        updatedAt: now,
        photos: [
          FilmPhoto(
            id: 'p_backup_1',
            rollId: 'roll_backup_1',
            filePath: photoFileA.path,
            fileName: 'frame_01.jpg',
            frameNumber: 1,
            importedAt: now,
          ),
        ],
      );
      await sourceStorage.saveVaultData(rolls: [roll], cameras: sourceVault.cameras);

      // 2. 导出 ZIP 备份包
      final exportService = VaultBackupService(storageService: sourceStorage);
      final exported = await exportService.createBackupArchive();
      expect(exported.rollCount, equals(1));
      expect(exported.cameraCount, equals(1));
      expect(exported.photoFileCount, equals(1));
      expect(exported.zipBytes, isNotEmpty);

      // 3. 在目标底片库（设备 B）恢复 ZIP，验证路径重映射与文件字节完全一致
      final targetStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'device_b_vault'),
      );
      final restoreService = VaultBackupService(storageService: targetStorage);
      final restored = await restoreService.restoreBackupFromBytes(exported.zipBytes);
      expect(restored.rollCount, equals(1));
      expect(restored.cameraCount, equals(1));
      expect(restored.photoFileCount, equals(1));

      final targetVault = VaultProvider(storageService: targetStorage);
      await targetVault.initialize();
      expect(targetVault.rolls.length, equals(1));
      expect(targetVault.cameras.length, equals(1));

      final restoredRoll = targetVault.rolls.first;
      final restoredPhoto = restoredRoll.photos.first;
      expect(restoredPhoto.filePath, contains('device_b_vault'));
      expect(restoredRoll.coverPhotoPath, equals(restoredPhoto.filePath));
      expect(await File(restoredPhoto.filePath).readAsBytes(), equals(expectedBytes));
    });

    test('VaultBackupService rejects corrupted ZIP and Zip-Slip paths without harming existing data', () async {
      final targetStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'protected_vault'),
      );
      final vault = VaultProvider(storageService: targetStorage);
      await vault.initialize();
      await vault.createRoll(
        filmStock: 'Fuji C200',
        formatId: '135_full',
        startDate: DateTime(2026, 8, 1),
        endLocation: '成都',
        cameraModel: 'Canon AE-1',
      );

      final backupService = VaultBackupService(storageService: targetStorage);

      // 损坏字节应抛异常
      await expectLater(
        () => backupService.restoreBackupFromBytes(Uint8List.fromList([1, 2, 3, 4, 5])),
        throwsA(isA<VaultBackupException>()),
      );

      // 含 Zip-Slip 越权路径的恶意包应被拒绝
      final maliciousArchive = Archive()
        ..addFile(ArchiveFile('vault_metadata.json', 28, utf8.encode('{"rolls":[],"cameras":[]}')))
        ..addFile(ArchiveFile('photos/../../escape.txt', 4, utf8.encode('evil')));
      final maliciousBytes = Uint8List.fromList(ZipEncoder().encode(maliciousArchive)!);

      await expectLater(
        () => backupService.restoreBackupFromBytes(maliciousBytes),
        throwsA(isA<VaultBackupException>()),
      );

      // 校验原底片库毫发无损
      await vault.reloadFromStorage();
      expect(vault.rolls.length, equals(1));
      expect(vault.rolls.first.filmStock, equals('Fuji C200'));
    });
  });
}
