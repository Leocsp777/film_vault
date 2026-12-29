import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/providers/settings_provider.dart';
import 'package:film_vault/providers/vault_provider.dart';
import 'package:film_vault/screens/photo_viewer_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase3c_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempRoot.path,
    );
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService(
      overrideDefaultRootDir: p.join(tempRoot.path, 'default_vault'),
    );
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  final baseDate = DateTime(2026, 12, 20);

  FilmRoll makeRoll({
    List<FilmPhoto>? photos,
    String cameraModel = 'Nikon F3HP',
    String endLocation = '',
    String filmLab = '',
    String scanner = '',
    String notes = '',
    String? coverPhotoPath,
  }) {
    final items = photos ??
        [
          FilmPhoto(
            id: 'p1',
            rollId: 'r1',
            filePath: '/tmp/p1.jpg',
            fileName: 'frame_01.jpg',
            frameNumber: 1,
            importedAt: baseDate,
          ),
          FilmPhoto(
            id: 'p2',
            rollId: 'r1',
            filePath: '/tmp/p2.jpg',
            fileName: 'frame_02.jpg',
            frameNumber: 2,
            importedAt: baseDate,
            rotation: 1,
          ),
          FilmPhoto(
            id: 'p3',
            rollId: 'r1',
            filePath: '/tmp/p3.jpg',
            fileName: 'frame_03.jpg',
            frameNumber: 3,
            importedAt: baseDate,
          ),
        ];
    return FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Portra 400',
      formatId: '135_full',
      startDate: baseDate,
      endLocation: endLocation,
      cameraModel: cameraModel,
      filmLab: filmLab,
      scanner: scanner,
      notes: notes,
      coverPhotoPath: coverPhotoPath ?? items.first.filePath,
      createdAt: baseDate,
      updatedAt: baseDate,
      photos: items,
    );
  }

  Finder byKey(String key) => find.byKey(ValueKey(key));

  Future<void> settleRealAsync(WidgetTester tester, [int ms = 120]) async {
    final rounds = (ms / 5).ceil().clamp(40, 120);
    for (var i = 0; i < rounds; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<VaultProvider> pumpViewer(
    WidgetTester tester, {
    required Size size,
    required FilmRoll roll,
    FilmPhoto? initialPhoto,
    bool pushFromLauncher = false,
    bool darkTheme = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider(storageService: storageService);
    final vault = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls([roll]);
      await settings.initialize();
      await vault.initialize();
    });

    final liveRoll = vault.getRollById(roll.id)!;
    final targetPhoto = initialPhoto ?? liveRoll.photos.first;

    final home = pushFromLauncher
        ? Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('open_viewer'),
                  onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute(
                      builder: (_) => PhotoViewerScreen(
                        roll: vault.getRollById(roll.id)!,
                        photo: vault
                            .getRollById(roll.id)!
                            .photos
                            .firstWhere((x) => x.id == targetPhoto.id),
                      ),
                    ),
                  ),
                  child: const Text('打开灯箱'),
                ),
              ),
            ),
          )
        : PhotoViewerScreen(roll: liveRoll, photo: targetPhoto);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: vault),
        ],
        child: MaterialApp(
          theme: darkTheme ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return vault;
  }

  group('Phase 3C 全屏照片查看器（新看图灯箱）', () {
    testWidgets('顶栏 HUD、单击显隐、4 档画布背景色环（纸白高对比）及重开恢复默认暗墨', (tester) async {
      final roll = makeRoll();
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        roll: roll,
        pushFromLauncher: true,
      );
      await tester.tap(byKey('open_viewer'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 默认暗墨 #0F1013 + 顶栏标题与序号 + 底部 64px 缩略条
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxInk,
      );
      expect(find.text('#01 · Kodak Portra 400'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(tester.getSize(byKey('lightbox_thumbnail_strip')).height, 64);

      // 切换 4 档画布背景：18% 灰 -> 纯黑 -> 纸白（深色前景防白底白字）
      await tester.tap(byKey('lightbox_backdrop_1'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxGray18,
      );

      await tester.tap(byKey('lightbox_backdrop_2'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxPureBlack,
      );

      await tester.tap(byKey('lightbox_backdrop_3'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxPaperWhite,
      );
      final titleText = tester.widget<Text>(byKey('lightbox_title'));
      expect(titleText.style!.color, FilmVaultTokens.light.textPrimary);

      // 单击画布隐藏/恢复 HUD 与缩略条（等待双击手势 300ms 消歧定时器）
      await tester.tapAt(const Offset(720, 450));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(byKey('lightbox_hud_opacity')).opacity, 0);
      expect(tester.widget<AnimatedOpacity>(byKey('lightbox_strip_opacity')).opacity, 0);
      await tester.tapAt(const Offset(720, 450));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(byKey('lightbox_hud_opacity')).opacity, 1);

      // 退出并重新打开，画布恢复默认暗墨（不持久化）
      await tester.tap(byKey('lightbox_back_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('open_viewer'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxInk,
      );
    });

    testWidgets('缩略条点击秒跳、设为封面、旋转持久化、双击缩放与复位', (tester) async {
      final roll = makeRoll();
      final vault = await pumpViewer(
        tester,
        size: const Size(1440, 900),
        roll: roll,
        pushFromLauncher: true,
      );
      await tester.tap(byKey('open_viewer'));
      await tester.pumpAndSettle();

      // 点击第 3 张缩略图秒跳
      await tester.tap(byKey('lightbox_thumb_2'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text('#03 · Kodak Portra 400'), findsOneWidget);

      // 设为封面并持久化
      await tester.tap(byKey('lightbox_cover_button'));
      await settleRealAsync(tester);
      expect(vault.getRollById('r1')!.coverPhotoPath, '/tmp/p3.jpg');

      // 右旋 90° 并持久化，退出重进保持角度
      await tester.tap(byKey('lightbox_rotate_right'));
      await settleRealAsync(tester);
      final p3After =
          vault.getRollById('r1')!.photos.firstWhere((x) => x.id == 'p3');
      expect(p3After.rotation, 1);
      final rotWidget =
          tester.widget<AnimatedRotation>(byKey('lightbox_rotation_p3'));
      expect(rotWidget.turns, closeTo(0.25, 0.001));

      // 双击缩放 1x -> 2.5x，再点倍率一键复位 100%
      await tester.tapAt(const Offset(720, 450));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(720, 450));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(byKey('lightbox_zoom_label')).data, '250%');
      await tester.tap(byKey('lightbox_zoom_reset'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(byKey('lightbox_zoom_label')).data, '100%');
    });

    testWidgets('键盘快捷键 ← / → / [ / ] / Esc 全部有效', (tester) async {
      final roll = makeRoll();
      final vault = await pumpViewer(
        tester,
        size: const Size(1440, 900),
        roll: roll,
        pushFromLauncher: true,
      );
      await tester.tap(byKey('open_viewer'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
      await settleRealAsync(tester);
      expect(
        vault.getRollById('r1')!.photos.firstWhere((x) => x.id == 'p1').rotation,
        1,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
      await settleRealAsync(tester);
      expect(
        vault.getRollById('r1')!.photos.firstWhere((x) => x.id == 'p1').rotation,
        0,
      );

      // 打开右侧信息栏后，第 1 次 Esc 收起信息栏，第 2 次 Esc 退出灯箱
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('lightbox_info_panel'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(byKey('lightbox_info_panel'), findsNothing);
      expect(byKey('lightbox_scaffold'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(byKey('lightbox_scaffold'), findsNothing);
      expect(byKey('open_viewer'), findsOneWidget);
    });

    testWidgets('桌面 280px 毛玻璃信息栏 & 移动底部半屏 Sheet：键值间距 <=24px 且隐藏空字段',
        (tester) async {
      final roll = makeRoll(
        cameraModel: 'Nikon F3HP',
        endLocation: '',
        filmLab: '',
        scanner: '',
        notes: '',
      );

      // 桌面 1440x900
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        roll: roll,
      );
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final panelRect = tester.getRect(byKey('lightbox_info_panel'));
      expect(panelRect.width, closeTo(280, 0.5));
      // 键值水平间距严格 <= 24px
      final labelRect = tester.getRect(byKey('lightbox_meta_label_0'));
      final valueRect = tester.getRect(byKey('lightbox_meta_value_0'));
      expect(valueRect.left - labelRect.right, lessThanOrEqualTo(24));
      // 空字段隐藏，不渲染孤立短横线
      expect(find.text('-'), findsNothing);
      expect(find.text('—'), findsNothing);
      expect(find.text('地点'), findsNothing);
      expect(find.text('冲洗店'), findsNothing);
      expect(find.text('扫描仪'), findsNothing);
      expect(find.text('Nikon F3HP'), findsOneWidget);

      // 移动 390x844 + 1.3x 字号无溢出
      await pumpViewer(
        tester,
        size: const Size(390, 844),
        roll: roll,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('lightbox_info_sheet'), findsOneWidget);
      final sLabel = tester.getRect(byKey('lightbox_sheet_meta_label_0'));
      final sValue = tester.getRect(byKey('lightbox_sheet_meta_value_0'));
      expect(sValue.left - sLabel.right, lessThanOrEqualTo(24));
      expect(find.text('-'), findsNothing);
      expect(find.text('—'), findsNothing);
    });
  });
}
