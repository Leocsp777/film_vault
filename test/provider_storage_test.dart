import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/providers/film_vault_provider.dart';
import 'package:film_vault/services/storage_service.dart';

void main() {
  late StorageService storageService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService();
  });

  group('StorageService & FilmVaultProvider Tests', () {
    test('Can save and reload rolls via StorageService', () async {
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
      final loaded = await storageService.loadRolls();

      expect(loaded.length, equals(1));
      expect(loaded.first.filmStock, equals('Ilford HP5+ 400'));
      expect(loaded.first.cameraModel, equals('Hasselblad 500C/M'));
      expect(loaded.first.formatId, equals('120_6x6'));
      expect(loaded.first.photoCount, equals(1));
    });

    test('FilmVaultProvider can create, retrieve and delete roll', () async {
      final provider = FilmVaultProvider(storageService: storageService);
      await provider.initialize();
      expect(provider.rolls.isEmpty, isTrue);

      // 创建新卷
      final created = await provider.createRoll(
        filmStock: 'Kodak Gold 200',
        formatId: '135_full',
        startDate: DateTime.now(),
        endLocation: '杭州·西湖',
        cameraModel: 'Nikon FM2',
        notes: '晴天金黄色温',
      );

      expect(provider.rolls.length, equals(1));
      expect(provider.rolls.first.id, equals(created.id));
      expect(provider.rolls.first.filmStock, equals('Kodak Gold 200'));

      // 删除卷
      await provider.deleteRoll(created.id);
      expect(provider.rolls.isEmpty, isTrue);
    });

    test('ThemeMode preference persistence and provider switching', () async {
      final provider = FilmVaultProvider(storageService: storageService);
      await provider.initialize();
      expect(provider.themeMode, equals(ThemeMode.system));
      expect(provider.themeModeName, equals('跟随系统'));

      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, equals(ThemeMode.dark));
      expect(provider.themeModeName, equals('深色模式'));
      expect(await storageService.getThemeMode(), equals('dark'));

      await provider.setThemeMode(ThemeMode.light);
      expect(provider.themeMode, equals(ThemeMode.light));
      expect(provider.themeModeName, equals('浅色模式'));
      expect(await storageService.getThemeMode(), equals('light'));

      // 重新实例化初始化加载
      final newProvider = FilmVaultProvider(storageService: storageService);
      await newProvider.initialize();
      expect(newProvider.themeMode, equals(ThemeMode.light));
    });
  });
}
