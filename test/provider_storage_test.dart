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
import 'package:film_vault/models/user_camera.dart';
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

FilmRoll _makeRoll(String id, String endLocation) {
  final now = DateTime(2026, 1, 1);
  return FilmRoll(
    id: id,
    filmStock: 'Kodak Portra 400',
    formatId: '135_full',
    startDate: now,
    endLocation: endLocation,
    cameraModel: 'Nikon FM2',
    createdAt: now,
    updatedAt: now,
  );
}

FilmRoll _makeRollWithPhotos(
  String id,
  String endLocation,
  List<({String fileName, String filePath})> photos,
) {
  final now = DateTime(2026, 1, 1);
  return FilmRoll(
    id: id,
    filmStock: 'Kodak Portra 400',
    formatId: '135_full',
    startDate: now,
    endLocation: endLocation,
    cameraModel: 'Nikon FM2',
    coverPhotoPath: photos.isEmpty ? null : photos.first.filePath,
    createdAt: now,
    updatedAt: now,
    photos: [
      for (var i = 0; i < photos.length; i++)
        FilmPhoto(
          id: '${id}_p_${i + 1}',
          rollId: id,
          filePath: photos[i].filePath,
          fileName: photos[i].fileName,
          frameNumber: i + 1,
          importedAt: now,
        ),
    ],
  );
}

Future<void> _writeBackupZipFile(
  String zipPath, {
  required List<FilmRoll> rolls,
  required List<UserCamera> cameras,
  required Map<String, List<int>> photoFiles,
}) async {
  final archive = Archive();
  final metadataBytes = utf8.encode(jsonEncode({
    'schemaVersion': 1,
    'exportedAt': DateTime(2026, 1, 1).toIso8601String(),
    'rolls': rolls.map((r) => r.toJson()).toList(),
    'cameras': cameras.map((c) => c.toJson()).toList(),
  }));
  archive.addFile(ArchiveFile.bytes('vault_metadata.json', metadataBytes));
  photoFiles.forEach((entryName, bytes) {
    archive.addFile(ArchiveFile.bytes(entryName, bytes));
  });
  final file = File(zipPath);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(ZipEncoder().encodeBytes(archive), flush: true);
}

Future<List<String>> _listZipEntryNames(String zipPath) async {
  final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
  return archive.files.map((f) => f.name).toList();
}

List<String> _listVaultBackupFileNames(String rootDir) {
  return Directory(rootDir)
      .listSync()
      .whereType<File>()
      .map((f) => p.basename(f.path))
      .where((name) =>
          name == StorageService.latestBackupFileName ||
          name.startsWith(StorageService.backupGenerationPrefix))
      .toList()
    ..sort();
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

    test('Serial write queue keeps FIFO order, protects read-modify-write, and isolates failures', () async {
      final rootDir = await storageService.getDefaultVaultRootPath();
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));

      // 1) 并发连续触发 10 次不同内容的保存：全部成功且最终落盘为最后一次入队内容
      final burst = <Future<void>>[];
      for (var i = 1; i <= 10; i++) {
        burst.add(
          storageService.saveVaultData(
            rolls: [_makeRoll('r-$i', '地点-$i')],
            cameras: const [],
          ),
        );
      }
      await Future.wait(burst);
      var snapshot = await storageService.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('地点-10'));
      expect(await metaFile.exists(), isTrue);

      // 2) 并发 saveRolls + saveCameras：读-改-写互不丢数据
      await Future.wait([
        storageService.saveRolls([_makeRoll('r-rolls', '杭州')]),
        storageService.saveCameras([
          UserCamera(
            id: 'cam-1',
            name: 'Nikon FM2',
            createdAt: DateTime(2026, 1, 1),
          ),
        ]),
      ]);
      snapshot = await storageService.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('杭州'));
      expect(snapshot.cameras.single.name, equals('Nikon FM2'));

      // 3) 队列中某次写入失败不能毒化后续排队任务
      final blockingFile = File(p.join(tempRoot.path, 'not_a_directory'));
      await blockingFile.writeAsString('x');
      final failing = storageService.saveVaultData(
        rolls: [_makeRoll('r-fail', '失败')],
        cameras: const [],
        targetVaultRoot: blockingFile.path,
      );
      final following = storageService.saveVaultData(
        rolls: [_makeRoll('r-after', '恢复')],
        cameras: const [],
      );
      await expectLater(failing, throwsA(isA<VaultStorageException>()));
      await following;
      snapshot = await storageService.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('恢复'));
    });

    test('Backup rotation keeps only the latest 3 Windows-safe generations', () async {
      final rootDir = await storageService.getDefaultVaultRootPath();
      for (var i = 1; i <= 5; i++) {
        await storageService.saveVaultData(
          rolls: [_makeRoll('r-rotate', '版本-$i')],
          cameras: const [],
        );
      }

      // 主文件为 v5，最新 .bak 为 v4
      final latestBak = File(p.join(rootDir, StorageService.latestBackupFileName));
      expect(await latestBak.exists(), isTrue);
      final latestJson = jsonDecode(await latestBak.readAsString()) as Map<String, dynamic>;
      expect((latestJson['rolls'] as List).first['endLocation'], equals('版本-4'));

      // 总世代上限 3：.bak 占 1 份，历史世代仅保留最近 2 份（v2、v3），v1 已被清理
      final generationFiles = Directory(rootDir)
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          .where((name) => name.startsWith(StorageService.backupGenerationPrefix))
          .toList()
        ..sort();
      expect(generationFiles.length, equals(StorageService.maxBackupGenerations - 1));
      expect(generationFiles.length, equals(2));

      final generationPattern = RegExp(r'^vault_metadata\.bak\.\d{8}_\d{6}_\d{3}\.json$');
      final windowsForbidden = RegExp(r'[<>:"/\\|?*]');
      final generationLocations = <String>[];
      for (final name in generationFiles) {
        expect(generationPattern.hasMatch(name), isTrue, reason: '非法备份文件名: $name');
        expect(windowsForbidden.hasMatch(name), isFalse, reason: '文件名含 Windows 非法字符: $name');
        final json = jsonDecode(File(p.join(rootDir, name)).readAsStringSync()) as Map<String, dynamic>;
        generationLocations.add((json['rolls'] as List).first['endLocation'] as String);
      }
      expect(generationLocations, equals(['版本-2', '版本-3']));

      final snapshot = await storageService.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('版本-5'));
    });

    test('Corrupted primary and newest backup fall back to older generation; all-corrupt aborts safely', () async {
      final rootDir = await storageService.getDefaultVaultRootPath();
      for (var i = 1; i <= 5; i++) {
        await storageService.saveVaultData(
          rolls: [_makeRoll('r-fallback', '版本-$i')],
          cameras: const [],
        );
      }
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));
      final latestBak = File(p.join(rootDir, StorageService.latestBackupFileName));
      final generations = Directory(rootDir)
          .listSync()
          .whereType<File>()
          .map((f) => f.path)
          .where((path) => p.basename(path).startsWith(StorageService.backupGenerationPrefix))
          .toList()
        ..sort();
      expect(generations.length, equals(2));

      // 主文件损坏 + 最新 .bak 损坏 -> 回退到最新历史世代（v3）并写回主文件
      await metaFile.writeAsString('{broken_main');
      await latestBak.writeAsString('{broken_latest_bak');
      final recovered = await storageService.loadVaultData();
      expect(recovered.recoveredFromBackup, isTrue);
      expect(recovered.rolls.single.endLocation, equals('版本-3'));
      final repairedJson = jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
      expect((repairedJson['rolls'] as List).first['endLocation'], equals('版本-3'));

      // 主文件与全部备份均损坏 -> 抛错中止，且不删除/清空任何现有文件
      await metaFile.writeAsString('{broken_main');
      await latestBak.writeAsString('{broken_latest_bak');
      for (final path in generations) {
        await File(path).writeAsString('{broken_generation');
      }
      await expectLater(
        storageService.loadVaultData(),
        throwsA(isA<VaultStorageException>()),
      );
      expect(await metaFile.readAsString(), equals('{broken_main'));
      expect(await latestBak.readAsString(), equals('{broken_latest_bak'));
      for (final path in generations) {
        expect(await File(path).exists(), isTrue);
        expect(await File(path).readAsString(), equals('{broken_generation'));
      }
    });

    test('Legacy single vault_metadata.json.bak is readable and rotates into generations smoothly', () async {
      final rootDir = await storageService.getDefaultVaultRootPath();
      await Directory(rootDir).create(recursive: true);
      final legacyJson = jsonEncode({
        'schemaVersion': 1,
        'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
        'rolls': [_makeRoll('legacy-bak-1', '旧版备份').toJson()],
        'cameras': <dynamic>[],
      });
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));
      final legacyBak = File(p.join(rootDir, StorageService.latestBackupFileName));
      await metaFile.writeAsString('{broken_legacy_main');
      await legacyBak.writeAsString(legacyJson);

      // 仅存在旧版单个 .bak 时仍可回滚恢复
      final recovered = await storageService.loadVaultData();
      expect(recovered.recoveredFromBackup, isTrue);
      expect(recovered.rolls.single.id, equals('legacy-bak-1'));
      expect(recovered.rolls.single.endLocation, equals('旧版备份'));

      // 旧 .bak 平滑进入历史世代，新 .bak 保存上一版主文件，并受 3 世代上限约束
      await storageService.saveVaultData(
        rolls: [_makeRoll('new-1', '新版一')],
        cameras: const [],
      );
      await storageService.saveVaultData(
        rolls: [_makeRoll('new-2', '新版二')],
        cameras: const [],
      );
      await storageService.saveVaultData(
        rolls: [_makeRoll('new-3', '新版三')],
        cameras: const [],
      );
      final generationFiles = Directory(rootDir)
          .listSync()
          .whereType<File>()
          .map((f) => p.basename(f.path))
          .where((name) => name.startsWith(StorageService.backupGenerationPrefix))
          .toList()
        ..sort();
      expect(generationFiles.length, equals(StorageService.maxBackupGenerations - 1));
      final generationLocations = generationFiles.map((name) {
        final json = jsonDecode(
          File(p.join(rootDir, name)).readAsStringSync(),
        ) as Map<String, dynamic>;
        return (json['rolls'] as List).first['endLocation'] as String;
      }).toList();
      expect(generationLocations, equals(['旧版备份', '新版一']));

      final latestJson = jsonDecode(await legacyBak.readAsString()) as Map<String, dynamic>;
      expect((latestJson['rolls'] as List).first['endLocation'], equals('新版二'));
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

      // 校验浅色模式语义前景色与乳剂色码（光学画册新色板）
      expect(FilmVaultTokens.light.accentText, equals(const Color(0xFF2454D6)));
      expect(FilmVaultTokens.light.emulsionBw, equals(const Color(0xFF525866)));
      expect(FilmVaultTokens.light.emulsionFuji, equals(const Color(0xFF1E8E5A)));
      expect(
        FilmVaultTokens.light.emulsionColor('Ilford HP5 Plus 400'),
        equals(const Color(0xFF525866)),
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

    test('VaultBackupService streams ZIP export and restores with cross-device path remapping', () async {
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

      // 2. 流式导出 ZIP 到目标文件（先写 .zip.tmp 再原子替换目标）
      final exportPath = p.join(tempRoot.path, 'exports', 'device_a_backup.zip');
      final exportService = VaultBackupService(storageService: sourceStorage);
      final exported = await exportService.createBackupArchiveToFile(exportPath);
      expect(exported.rollCount, equals(1));
      expect(exported.cameraCount, equals(1));
      expect(exported.photoFileCount, equals(1));
      expect(exported.zipFilePath, equals(exportPath));
      expect(await File(exportPath).exists(), isTrue);
      expect(await File(exportPath).length(), greaterThan(0));
      expect(await File('$exportPath.tmp').exists(), isFalse);
      expect(
        await _listZipEntryNames(exportPath),
        containsAll(['vault_metadata.json', 'photos/roll_backup_1/frame_01.jpg']),
      );

      // 覆盖同一目标路径再次导出也应成功且不残留临时/旧文件
      final exportedAgain = await exportService.createBackupArchiveToFile(exportPath);
      expect(exportedAgain.photoFileCount, equals(1));
      expect(await File('$exportPath.old').exists(), isFalse);

      // 3. 在目标底片库（设备 B）流式恢复 ZIP，验证路径重映射与文件字节完全一致
      final targetRoot = p.join(tempRoot.path, 'device_b_vault');
      final targetStorage = StorageService(overrideDefaultRootDir: targetRoot);
      final restoreService = VaultBackupService(storageService: targetStorage);
      final restored = await restoreService.restoreBackupFromFile(exportPath);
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

      // 源照片保持不变，目标库无暂存/回滚目录残留
      expect(await photoFileA.readAsBytes(), equals(expectedBytes));
      final targetRootNames = Directory(targetRoot).listSync().map((e) => p.basename(e.path)).toList();
      expect(
        targetRootNames.where((n) =>
            n.startsWith(VaultBackupService.restoreTempDirPrefix) ||
            n.startsWith(VaultBackupService.restoreOldDirPrefix)),
        isEmpty,
      );
    });

    test('VaultBackupService rejects corrupted ZIP and Zip-Slip paths and filters __MACOSX entries', () async {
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

      // 损坏字节与空文件均应抛 VaultBackupException
      final corruptedPath = p.join(tempRoot.path, 'corrupted.zip');
      await File(corruptedPath).writeAsBytes([1, 2, 3, 4, 5]);
      await expectLater(
        () => backupService.restoreBackupFromFile(corruptedPath),
        throwsA(isA<VaultBackupException>()),
      );
      final emptyPath = p.join(tempRoot.path, 'empty.zip');
      await File(emptyPath).writeAsBytes(const []);
      await expectLater(
        () => backupService.restoreBackupFromFile(emptyPath),
        throwsA(isA<VaultBackupException>()),
      );

      // 含 Zip-Slip 越权路径的恶意包应被拒绝且不写出任何逃逸文件
      final emptyMetaBytes =
          utf8.encode(jsonEncode({'schemaVersion': 1, 'rolls': [], 'cameras': []}));
      final maliciousArchive = Archive()
        ..addFile(ArchiveFile.bytes('vault_metadata.json', emptyMetaBytes))
        ..addFile(ArchiveFile.bytes('photos/../../escape.txt', utf8.encode('evil')));
      final maliciousPath = p.join(tempRoot.path, 'malicious.zip');
      await File(maliciousPath).writeAsBytes(ZipEncoder().encodeBytes(maliciousArchive));
      await expectLater(
        () => backupService.restoreBackupFromFile(maliciousPath),
        throwsA(isA<VaultBackupException>()),
      );
      expect(await File(p.join(tempRoot.path, 'escape.txt')).exists(), isFalse);

      // 校验原底片库毫发无损
      await vault.reloadFromStorage();
      expect(vault.rolls.length, equals(1));
      expect(vault.rolls.first.filmStock, equals('Fuji C200'));

      // 合法包混入 __MACOSX 与 ._ 垃圾条目：垃圾条目被跳过，仅恢复有效照片
      final validRoll = _makeRollWithPhotos('r_macos', '京都', [
        (fileName: 'frame.jpg', filePath: '/old_machine/photos/r_macos/frame.jpg'),
      ]);
      final validPath = p.join(tempRoot.path, 'with_macosx.zip');
      await _writeBackupZipFile(
        validPath,
        rolls: [validRoll],
        cameras: const [],
        photoFiles: {
          '__MACOSX/photos/r_macos/._frame.jpg': [1, 2, 3],
          'photos/r_macos/._frame.jpg': [1, 2, 3],
          'photos/r_macos/frame.jpg': [7, 8, 9],
        },
      );
      final restored = await backupService.restoreBackupFromFile(validPath);
      expect(restored.rollCount, equals(1));
      expect(restored.photoFileCount, equals(1));
      final restoredPhotosDir = await targetStorage.getEffectiveStoragePath();
      expect(
        await File(p.join(restoredPhotosDir, 'r_macos', 'frame.jpg')).readAsBytes(),
        equals([7, 8, 9]),
      );
      expect(await File(p.join(restoredPhotosDir, 'r_macos', '._frame.jpg')).exists(), isFalse);
      await vault.reloadFromStorage();
      expect(vault.rolls.single.endLocation, equals('京都'));
    });

    test('Custom same-directory layout skips backups and temp dirs on export and preserves metadata generations on restore', () async {
      final customRoot = p.join(tempRoot.path, 'custom_vault');
      final customStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'unused_default'),
        overridePortableRootDir: p.join(tempRoot.path, 'unused_portable'),
        overrideSupportsDesktopStorage: true,
      );
      await customStorage.setCustomStoragePath(customRoot);
      await customStorage.setStorageMode(StorageMode.custom);

      final photoFile = File(p.join(customRoot, 'roll_custom_1', 'frame_01.jpg'));
      await photoFile.parent.create(recursive: true);
      final photoBytes = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      await photoFile.writeAsBytes(photoBytes);
      final roll = _makeRollWithPhotos('roll_custom_1', '自定义-0', [
        (fileName: 'frame_01.jpg', filePath: photoFile.path),
      ]);
      // 连续保存 4 次生成 .bak + 2 份历史世代
      for (var i = 0; i < 4; i++) {
        await customStorage.saveVaultData(
          rolls: [roll.copyWith(endLocation: '自定义-$i')],
          cameras: const [],
        );
      }
      expect(_listVaultBackupFileNames(customRoot).length, equals(3));

      // 残留恢复临时目录不应进入导出包
      final leftoverTmp = Directory(p.join(customRoot, 'photos_restore_tmp_leftover'));
      await leftoverTmp.create(recursive: true);
      await File(p.join(leftoverTmp.path, 'ghost.jpg')).writeAsBytes([9, 9, 9]);

      final exportPath = p.join(tempRoot.path, 'custom_export.zip');
      final exportService = VaultBackupService(storageService: customStorage);
      final exported = await exportService.createBackupArchiveToFile(exportPath);
      expect(exported.photoFileCount, equals(1));
      final entryNames = await _listZipEntryNames(exportPath);
      expect(entryNames, containsAll(['vault_metadata.json', 'photos/roll_custom_1/frame_01.jpg']));
      expect(entryNames.length, equals(2));
      expect(
        entryNames.where((n) =>
            n.startsWith('photos/vault_metadata') ||
            n.contains('restore_tmp') ||
            n.endsWith('.bak') ||
            n.endsWith('.tmp')),
        isEmpty,
      );

      // 清理残留临时目录，制造一份“当前多出来的旧照片”用于验证恢复时会被替换
      await leftoverTmp.delete(recursive: true);
      final stalePhoto = File(p.join(customRoot, 'roll_custom_1', 'stale_extra.jpg'));
      await stalePhoto.writeAsBytes([4, 4, 4]);

      final metaFile = File(p.join(customRoot, StorageService.metadataFileName));
      final mainContentBefore = await metaFile.readAsString();
      final backupNamesBefore = _listVaultBackupFileNames(customRoot);
      expect(backupNamesBefore.length, equals(3));

      final restoreService = VaultBackupService(storageService: customStorage);
      final restored = await restoreService.restoreBackupFromFile(exportPath);
      expect(restored.rollCount, equals(1));
      expect(restored.photoFileCount, equals(1));

      // 恢复后：新照片到位、旧多余照片被清理、元数据与多世代 .bak 未被误删
      expect(await File(photoFile.path).readAsBytes(), equals(photoBytes));
      expect(await stalePhoto.exists(), isFalse);
      expect(await metaFile.exists(), isTrue);
      final snapshot = await customStorage.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('自定义-3'));
      expect(snapshot.rolls.single.photos.single.filePath, equals(photoFile.path));
      // 恢复写元数据前，旧主文件被正常轮转为最新 .bak（证明元数据未被恢复流程删除）
      expect(
        await File(p.join(customRoot, StorageService.latestBackupFileName)).readAsString(),
        equals(mainContentBefore),
      );
      expect(
        _listVaultBackupFileNames(customRoot).length,
        equals(StorageService.maxBackupGenerations),
      );
      final rootNamesAfter = Directory(customRoot).listSync().map((e) => p.basename(e.path)).toList();
      expect(
        rootNamesAfter.where((n) =>
            n.startsWith(VaultBackupService.sameDirStagingPrefix) ||
            n.startsWith(VaultBackupService.sameDirRollbackPrefix) ||
            n.startsWith(VaultBackupService.restoreTempDirPrefix) ||
            n.startsWith(VaultBackupService.restoreOldDirPrefix)),
        isEmpty,
      );
    });

    test('Streaming restore rolls back photos and metadata on injected failures and cleans staging dirs', () async {
      final targetRoot = p.join(tempRoot.path, 'rollback_vault');
      final targetStorage = StorageService(
        overrideDefaultRootDir: targetRoot,
        overrideSupportsDesktopStorage: true,
      );
      final photosDir = await targetStorage.getEffectiveStoragePath();
      final oldPhoto = File(p.join(photosDir, 'roll_old', 'frame_01.jpg'));
      await oldPhoto.parent.create(recursive: true);
      await oldPhoto.writeAsBytes(utf8.encode('OLD_PHOTO_BYTES'));
      final oldRoll = _makeRollWithPhotos('roll_old', '旧数据', [
        (fileName: 'frame_01.jpg', filePath: oldPhoto.path),
      ]);
      await targetStorage.saveVaultData(rolls: [oldRoll], cameras: const []);
      final metaFile = File(p.join(targetRoot, StorageService.metadataFileName));
      final mainContentBefore = await metaFile.readAsString();

      final newRoll = _makeRollWithPhotos('roll_new', '新数据', [
        (fileName: 'frame_01.jpg', filePath: '/other_machine/photos/roll_new/frame_01.jpg'),
        (fileName: 'frame_02.jpg', filePath: '/other_machine/photos/roll_new/frame_02.jpg'),
      ]);
      final backupZipPath = p.join(tempRoot.path, 'new_backup.zip');
      await _writeBackupZipFile(
        backupZipPath,
        rolls: [newRoll],
        cameras: const [],
        photoFiles: {
          'photos/roll_new/frame_01.jpg': utf8.encode('NEW_PHOTO_1'),
          'photos/roll_new/frame_02.jpg': utf8.encode('NEW_PHOTO_2'),
        },
      );

      final failingPhases = [
        VaultBackupRestorePhases.extractEntry,
        VaultBackupRestorePhases.afterMoveOld,
        VaultBackupRestorePhases.afterMoveNew,
        VaultBackupRestorePhases.beforeSaveMetadata,
      ];
      for (final failPhase in failingPhases) {
        var extractCalls = 0;
        final failingService = VaultBackupService(
          storageService: targetStorage,
          onRestorePhase: (phase) async {
            if (failPhase == VaultBackupRestorePhases.extractEntry &&
                phase == VaultBackupRestorePhases.extractEntry) {
              extractCalls++;
              if (extractCalls == 2) {
                throw StateError('injected failure at $phase');
              }
              return;
            }
            if (phase == failPhase) {
              throw StateError('injected failure at $phase');
            }
          },
        );
        await expectLater(
          failingService.restoreBackupFromFile(backupZipPath),
          throwsA(isA<VaultBackupException>()),
          reason: 'phase=$failPhase',
        );
        // 原有照片与元数据 100% 完好
        expect(await oldPhoto.readAsBytes(), equals(utf8.encode('OLD_PHOTO_BYTES')), reason: 'phase=$failPhase');
        expect(await metaFile.readAsString(), equals(mainContentBefore), reason: 'phase=$failPhase');
        expect(await Directory(p.join(photosDir, 'roll_new')).exists(), isFalse, reason: 'phase=$failPhase');
        // 暂存/回滚目录清理干净
        final rootNames = Directory(targetRoot).listSync().map((e) => p.basename(e.path)).toList();
        expect(
          rootNames.where((n) =>
              n.startsWith(VaultBackupService.restoreTempDirPrefix) ||
              n.startsWith(VaultBackupService.restoreOldDirPrefix)),
          isEmpty,
          reason: 'phase=$failPhase leftover=$rootNames',
        );
      }

      // 移除故障注入后正常恢复成功，旧照片目录被替换且元数据轮转保存旧主文件为 .bak
      final restored = await VaultBackupService(storageService: targetStorage)
          .restoreBackupFromFile(backupZipPath);
      expect(restored.photoFileCount, equals(2));
      expect(await oldPhoto.exists(), isFalse);
      expect(
        await File(p.join(photosDir, 'roll_new', 'frame_01.jpg')).readAsString(),
        equals('NEW_PHOTO_1'),
      );
      expect(
        await File(p.join(photosDir, 'roll_new', 'frame_02.jpg')).readAsString(),
        equals('NEW_PHOTO_2'),
      );
      expect(
        await File(p.join(targetRoot, StorageService.latestBackupFileName)).readAsString(),
        equals(mainContentBefore),
      );
      final snapshot = await targetStorage.loadVaultData();
      expect(snapshot.rolls.single.endLocation, equals('新数据'));
    });

    test('Custom same-directory restore rolls back photos and preserves metadata backups on injected failure', () async {
      final customRoot = p.join(tempRoot.path, 'custom_rollback_vault');
      final customStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'unused_default_2'),
        overridePortableRootDir: p.join(tempRoot.path, 'unused_portable_2'),
        overrideSupportsDesktopStorage: true,
      );
      await customStorage.setCustomStoragePath(customRoot);
      await customStorage.setStorageMode(StorageMode.custom);

      final oldPhoto = File(p.join(customRoot, 'roll_old', 'frame_01.jpg'));
      await oldPhoto.parent.create(recursive: true);
      await oldPhoto.writeAsString('CUSTOM_OLD');
      final oldRoll = _makeRollWithPhotos('roll_old', '旧自定义', [
        (fileName: 'frame_01.jpg', filePath: oldPhoto.path),
      ]);
      await customStorage.saveVaultData(rolls: [oldRoll], cameras: const []);
      await customStorage.saveVaultData(
        rolls: [oldRoll.copyWith(endLocation: '旧自定义-2')],
        cameras: const [],
      );
      final metaFile = File(p.join(customRoot, StorageService.metadataFileName));
      final mainContentBefore = await metaFile.readAsString();
      final backupNamesBefore = _listVaultBackupFileNames(customRoot);

      final newRoll = _makeRollWithPhotos('roll_new', '新自定义', [
        (fileName: 'frame_01.jpg', filePath: '/other/photos/roll_new/frame_01.jpg'),
      ]);
      final backupZipPath = p.join(tempRoot.path, 'custom_rollback_new.zip');
      await _writeBackupZipFile(
        backupZipPath,
        rolls: [newRoll],
        cameras: const [],
        photoFiles: {'photos/roll_new/frame_01.jpg': utf8.encode('CUSTOM_NEW')},
      );

      final failingService = VaultBackupService(
        storageService: customStorage,
        onRestorePhase: (phase) async {
          if (phase == VaultBackupRestorePhases.beforeSaveMetadata) {
            throw StateError('injected failure at $phase');
          }
        },
      );
      await expectLater(
        failingService.restoreBackupFromFile(backupZipPath),
        throwsA(isA<VaultBackupException>()),
      );

      // 旧照片、元数据、多世代备份原样保留，新条目与临时目录清理干净
      expect(await oldPhoto.readAsString(), equals('CUSTOM_OLD'));
      expect(await File(p.join(customRoot, 'roll_new', 'frame_01.jpg')).exists(), isFalse);
      expect(await metaFile.readAsString(), equals(mainContentBefore));
      for (final name in backupNamesBefore) {
        expect(await File(p.join(customRoot, name)).exists(), isTrue, reason: '备份文件不应被删除: $name');
      }
      final rootNames = Directory(customRoot).listSync().map((e) => p.basename(e.path)).toList();
      expect(
        rootNames.where((n) =>
            n.startsWith(VaultBackupService.sameDirStagingPrefix) ||
            n.startsWith(VaultBackupService.sameDirRollbackPrefix)),
        isEmpty,
        reason: 'leftover=$rootNames',
      );

      // 移除故障后恢复成功
      final restored = await VaultBackupService(storageService: customStorage)
          .restoreBackupFromFile(backupZipPath);
      expect(restored.photoFileCount, equals(1));
      expect(await File(p.join(customRoot, 'roll_new', 'frame_01.jpg')).readAsString(), equals('CUSTOM_NEW'));
      expect(await oldPhoto.exists(), isFalse);
      final snapshot = await customStorage.loadVaultData();
      expect(snapshot.rolls.single.id, equals('roll_new'));
      expect(await metaFile.exists(), isTrue);
      expect(await File(p.join(customRoot, StorageService.latestBackupFileName)).exists(), isTrue);
    });
  });
}
