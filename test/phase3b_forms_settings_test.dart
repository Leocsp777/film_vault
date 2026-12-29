import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:film_vault/models/film_format.dart';
import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/models/user_camera.dart';
import 'package:film_vault/providers/settings_provider.dart';
import 'package:film_vault/providers/vault_provider.dart';
import 'package:film_vault/screens/new_roll_sheet.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/add_camera_dialog.dart';
import 'package:film_vault/widgets/film_date_picker_dialog.dart';
import 'package:film_vault/widgets/import_source_dialog.dart';
import 'package:film_vault/widgets/storage_settings_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase3b_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempRoot.path,
    );
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService(
      overrideDefaultRootDir: p.join(tempRoot.path, 'default_vault'),
      overridePortableRootDir: p.join(tempRoot.path, 'portable_vault'),
      overrideSupportsDesktopStorage: true,
    );
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  const light = FilmVaultTokens.light;
  const dark = FilmVaultTokens.dark;

  final baseDate = DateTime(2026, 12, 20);

  FilmRoll sampleRoll({List<FilmPhoto> photos = const []}) => FilmRoll(
        id: 'r1',
        filmStock: 'Kodak Portra 400',
        formatId: '135_full',
        startDate: baseDate,
        endLocation: '东京 · 代官山',
        cameraModel: 'Nikon F3HP',
        scanner: 'Noritsu HS-1800',
        filmLab: '白塔暗房',
        notes: 'C-41',
        status: RollStatus.developed,
        createdAt: baseDate,
        updatedAt: baseDate,
        photos: photos,
      );

  Finder byKey(String key) => find.byKey(ValueKey(key));

  /// 交替推进 FakeAsync 微任务与 dart:io 异步回调，确保持久化链路完整落盘。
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

  Future<(SettingsProvider, VaultProvider)> initProviders({
    StorageService? service,
    List<FilmRoll> rolls = const [],
    List<UserCamera> cameras = const [],
  }) async {
    final storage = service ?? storageService;
    final settings = SettingsProvider(storageService: storage);
    final vault = VaultProvider(
      storageService: storage,
      settingsProvider: settings,
    );
    await storage.saveRolls(rolls);
    await storage.saveCameras(cameras);
    await settings.initialize();
    await vault.initialize();
    return (settings, vault);
  }

  Future<void> pumpLauncher(
    WidgetTester tester, {
    required Size size,
    required SettingsProvider settings,
    required VaultProvider vault,
    required VoidCallback Function(BuildContext ctx) onOpen,
    bool darkTheme = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('launcher_btn'),
                  onPressed: onOpen(ctx),
                  child: const Text('打开'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // ===========================================================================
  // 1. NewRollSheet 桌面 1440x900 双栏瘦身
  // ===========================================================================

  group('1. NewRollSheet 桌面 680px 双栏与移动端全屏 Sheet', () {
    testWidgets('1440x900 宽约 680px 双栏布局、7 画幅 Wrap <= 2 行、核心与提交一屏可见',
        (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(
          cameras: [
            UserCamera(
              id: 'c1',
              name: 'F3HP',
              brand: 'Nikon',
              format: '135 / 35mm',
              createdAt: baseDate,
            ),
          ],
        );
      });

      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => NewRollSheet.show(
              ctx,
              initialCameraModel: 'F3HP',
            ),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 宽 680px 居中双栏弹窗
      final dialogRect = tester.getRect(byKey('new_roll_dialog'));
      expect(dialogRect.width, closeTo(680, 1.0));
      expect(byKey('new_roll_two_column'), findsOneWidget);
      final leftRect = tester.getRect(byKey('new_roll_left_column'));
      final rightRect = tester.getRect(byKey('new_roll_right_column'));
      expect(rightRect.left, greaterThan(leftRect.right));

      // 7 种画幅 Wrap 胶囊 <= 2 行
      final rowTops = <double>{};
      for (final fmt in FilmFormat.presets) {
        final pillFinder = byKey('format_pill_${fmt.id}');
        expect(pillFinder, findsOneWidget, reason: fmt.id);
        rowTops.add((tester.getRect(pillFinder).top / 4).round() * 4.0);
      }
      expect(rowTops.length, lessThanOrEqualTo(2));

      // 核心必填项 + 提交按钮全部在 1440x900 一屏可视范围内（无需滚动）
      for (final key in [
        'new_roll_stock_input',
        'new_roll_format_wrap',
        'new_roll_status_segment',
        'new_roll_camera_input',
        'new_roll_submit_button',
      ]) {
        final rect = tester.getRect(byKey(key));
        expect(rect.top, greaterThanOrEqualTo(0), reason: key);
        expect(rect.bottom, lessThanOrEqualTo(900), reason: key);
      }

      // 预填相机 + 3 态语义色切换
      final camInput = tester.widget<TextFormField>(byKey('new_roll_camera_input'));
      expect(camInput.controller!.text, 'F3HP');
      await tester.tap(byKey('new_roll_status_developed'));
      await tester.pump();
      expect(
        tester.widget<Material>(byKey('new_roll_status_developed')).color,
        light.statusDevelopedBg,
      );

      // 冲洗配方快捷标签回填至备注框
      await tester.tap(byKey('recipe_tag_ECN-2'));
      await tester.pump();
      await tester.tap(byKey('recipe_tag_迫冲 +1'));
      await tester.pump();
      final notesInput = tester.widget<TextFormField>(byKey('new_roll_notes_input'));
      expect(notesInput.controller!.text, 'ECN-2 · 迫冲 +1');

      // 内置胶卷库搜索 + A–Z 索引 + 乳剂色点
      await tester.tap(byKey('new_roll_open_stock_picker'));
      await tester.pumpAndSettle();
      expect(byKey('stock_picker_dialog'), findsOneWidget);
      expect(byKey('stock_letter_index_bar'), findsOneWidget);
      expect(byKey('stock_index_letter_K'), findsOneWidget);

      await tester.enterText(byKey('stock_picker_search_input'), 'Portra 400');
      await tester.pumpAndSettle();
      expect(find.text('Kodak Portra 400'), findsOneWidget);
      final dot = tester.widget<Container>(byKey('stock_dot_Kodak Portra 400'));
      expect(
        (dot.decoration! as BoxDecoration).color,
        light.emulsionKodak,
      );
      await tester.tap(find.text('Kodak Portra 400'));
      await tester.pumpAndSettle();

      // 选中后提交建卷并持久化
      final stockInput = tester.widget<TextFormField>(byKey('new_roll_stock_input'));
      expect(stockInput.controller!.text, 'Kodak Portra 400');
      await tester.tap(byKey('new_roll_submit_button'));
      await settleRealAsync(tester);
      expect(byKey('new_roll_dialog'), findsNothing);
      expect(vault.rolls.length, 1);
      expect(vault.rolls.single.filmStock, 'Kodak Portra 400');
      expect(vault.rolls.single.status, RollStatus.developed);
      expect(vault.rolls.single.notes, 'ECN-2 · 迫冲 +1');
    });

    testWidgets('编辑模式正确回填并保存修改', (tester) async {
      final roll = sampleRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 820),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => NewRollSheet.show(ctx, roll: roll),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();

      expect(find.text('编辑胶卷档案'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(byKey('new_roll_stock_input')).controller!.text,
        'Kodak Portra 400',
      );
      expect(
        tester.widget<TextFormField>(byKey('new_roll_location_input')).controller!.text,
        '东京 · 代官山',
      );

      await tester.tap(byKey('recipe_tag_迫冲 +2'));
      await tester.pump();
      await tester.tap(byKey('new_roll_submit_button'));
      await settleRealAsync(tester);
      expect(vault.rolls.single.notes, contains('迫冲 +2'));
    });

    testWidgets('移动端 390x844 全屏 Sheet 无溢出、触控热区 >=44dp', (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(byKey('new_roll_fullscreen_sheet'), findsOneWidget);
      expect(byKey('new_roll_two_column'), findsNothing);
      final sheetRect = tester.getRect(byKey('new_roll_fullscreen_sheet'));
      expect(sheetRect.width, 390);
      expect(sheetRect.height, 844);
      expect(tester.getSize(byKey('new_roll_submit_button')).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(byKey('format_pill_135_full')).height, greaterThanOrEqualTo(44));
    });
  });

  // ===========================================================================
  // 2. FilmDatePickerDialog
  // ===========================================================================

  group('2. FilmDatePickerDialog 新 Token 样式与回调', () {
    testWidgets('桌面双栏与 Dark 主题光学钴蓝选中态，点击日期并确认返回', (tester) async {
      DateTime? result;
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        darkTheme: true,
        onOpen: (ctx) => () async {
          result = await FilmDatePickerDialog.show(
            context: ctx,
            initialDate: DateTime(2026, 6, 10),
            firstDate: DateTime(2020, 1, 1),
            lastDate: DateTime(2030, 12, 31),
          );
        },
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final dialog = tester.widget<Container>(byKey('film_date_picker_dialog'));
      final deco = dialog.decoration! as BoxDecoration;
      expect(deco.color, dark.bgSurfaceElevated);
      expect(deco.borderRadius, FilmVaultRadii.lgAll);

      await tester.tap(find.text('15'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, '确定'));
      await tester.pumpAndSettle();
      expect(result, DateTime(2026, 6, 15));
    });
  });

  // ===========================================================================
  // 3. AddCameraDialog
  // ===========================================================================

  group('3. AddCameraDialog 11 品牌胶囊 + 画幅单选 + 编辑兼容', () {
    testWidgets('品牌胶囊全量渲染并同步输入框，支持自定义输入与画幅单选', (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => AddCameraDialog.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      for (final brand in [
        'Leica',
        'Nikon',
        'Canon',
        'Contax',
        'Pentax',
        'Hasselblad',
        'Mamiya',
        'Olympus',
        'Rollei',
        'Fujifilm',
        'Minolta',
      ]) {
        expect(find.text(brand), findsOneWidget, reason: brand);
      }

      await tester.tap(find.text('Leica'));
      await tester.pump();
      expect(
        tester.widget<TextFormField>(byKey('camera_brand_input')).controller!.text,
        'Leica',
      );
      await tester.enterText(byKey('camera_name_input'), 'M6 TTL');
      await tester.tap(find.text('135 / 35mm'));
      await tester.pump();
      await tester.tap(find.text('保存机身'));
      await settleRealAsync(tester);

      expect(vault.cameras.length, 1);
      expect(vault.cameras.single.brand, 'Leica');
      expect(vault.cameras.single.name, 'M6 TTL');
    });
  });

  // ===========================================================================
  // 4. ImportSourceDialog
  // ===========================================================================

  group('4. ImportSourceDialog 双触控卡片（宽屏弹窗 / 移动抽屉）', () {
    testWidgets('宽屏居中双列卡片 + 移动端底部抽屉卡片均无溢出', (tester) async {
      final roll = sampleRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      // 宽屏弹窗
      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('import_source_dialog'), findsOneWidget);
      expect(byKey('import_option_gallery'), findsOneWidget);
      expect(byKey('import_option_files'), findsOneWidget);
      final gRect = tester.getRect(byKey('import_option_gallery'));
      final fRect = tester.getRect(byKey('import_option_files'));
      expect((gRect.top - fRect.top).abs(), lessThan(1));
      expect(fRect.left, greaterThan(gRect.right));
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();

      // 移动抽屉
      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        darkTheme: true,
        onOpen: (ctx) => () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('import_source_sheet'), findsOneWidget);
      expect(tester.getSize(byKey('import_option_gallery')).height, greaterThanOrEqualTo(76));
      expect(tester.getSize(byKey('import_option_files')).height, greaterThanOrEqualTo(76));
    });
  });

  // ===========================================================================
  // 5. StorageSettingsDialog 3 分组 + 3 主题预览卡 + 桌面存储与 ZIP 恢复确认
  // ===========================================================================

  group('5. StorageSettingsDialog 3 分组设置中心', () {
    testWidgets('宽屏 3 分组、3 张主题预览卡即时切换并持久化、便携迁移确认与 ZIP 高危确认',
        (tester) async {
      final photo = FilmPhoto(
        id: 'p1',
        rollId: 'r1',
        filePath: '/tmp/p1.jpg',
        fileName: 'p1.jpg',
        frameNumber: 1,
        importedAt: baseDate,
      );
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(
          rolls: [sampleRoll(photos: [photo])],
        );
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 900),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => StorageSettingsDialog.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(byKey('settings_dialog'), findsOneWidget);
      expect(byKey('settings_group_theme'), findsOneWidget);
      expect(byKey('settings_group_storage'), findsOneWidget);
      expect(byKey('settings_group_backup'), findsOneWidget);

      // 3 张主题预览卡切换并持久化
      expect(byKey('theme_preview_light'), findsOneWidget);
      expect(byKey('theme_preview_dark'), findsOneWidget);
      expect(byKey('theme_preview_system'), findsOneWidget);
      await tester.tap(byKey('theme_preview_dark'));
      await settleRealAsync(tester);
      expect(settings.themeMode, ThemeMode.dark);
      await tester.tap(byKey('theme_preview_light'));
      await settleRealAsync(tester);
      expect(settings.themeMode, ThemeMode.light);

      // 桌面存储模式与复制路径
      expect(byKey('storage_mode_default'), findsOneWidget);
      expect(byKey('storage_mode_portable'), findsOneWidget);
      expect(byKey('storage_mode_custom'), findsOneWidget);
      expect(byKey('storage_copy_path_button'), findsOneWidget);

      // 已有底片时点击便携模式弹出二次确认
      await tester.tap(byKey('storage_mode_portable'));
      await tester.pumpAndSettle();
      expect(find.text('开启绿色便携模式'), findsOneWidget);
      expect(find.text('同步迁移现有底片（推荐）'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // ZIP 恢复高危二次确认弹窗使用 danger 语义色
      await tester.ensureVisible(byKey('settings_restore_zip_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('settings_restore_zip_button'));
      await tester.pumpAndSettle();
      expect(find.text('确认从备份覆盖恢复？'), findsOneWidget);
      final dangerBtn = tester.widget<ElevatedButton>(byKey('settings_danger_confirm'));
      expect(
        dangerBtn.style!.backgroundColor!.resolve(<WidgetState>{}),
        light.danger,
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    });

    testWidgets('移动端 390x844 全屏设置页无溢出且隐藏桌面存储选项', (tester) async {
      final mobileStorage = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'mobile_vault'),
        overrideSupportsDesktopStorage: false,
      );
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(service: mobileStorage);
      });

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        darkTheme: true,
        onOpen: (ctx) => () => StorageSettingsDialog.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('settings_fullscreen_page'), findsOneWidget);
      expect(find.text('本地底片库存储'), findsOneWidget);
      expect(find.text('一键开启便携模式'), findsNothing);
    });
  });

  // ===========================================================================
  // 6. 1.3x 字号 + Dark 主题全面无溢出
  // ===========================================================================

  group('6. Light / Dark 与 1.3x 字号全弹窗无溢出', () {
    testWidgets('1.3x 字号 Dark 桌面：5 个弹窗全部无溢出', (tester) async {
      final roll = sampleRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      // NewRollSheet
      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        darkTheme: true,
        textScale: 1.3,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();

      // AddCameraDialog
      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        darkTheme: true,
        textScale: 1.3,
        onOpen: (ctx) => () => AddCameraDialog.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();

      // ImportSourceDialog
      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        darkTheme: true,
        textScale: 1.3,
        onOpen: (ctx) => () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();

      // FilmDatePickerDialog
      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        darkTheme: true,
        textScale: 1.3,
        onOpen: (ctx) => () => FilmDatePickerDialog.show(
              context: ctx,
              initialDate: baseDate,
              firstDate: DateTime(2020, 1, 1),
              lastDate: DateTime(2030, 12, 31),
            ),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.widgetWithText(TextButton, '取消'));
      await tester.pumpAndSettle();

      // StorageSettingsDialog
      await pumpLauncher(
        tester,
        size: const Size(1440, 900),
        settings: settings,
        vault: vault,
        darkTheme: true,
        textScale: 1.3,
        onOpen: (ctx) => () => StorageSettingsDialog.show(ctx),
      );
      await tester.tap(byKey('launcher_btn'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('关闭设置'));
      await tester.pumpAndSettle();
    });
  });
}
