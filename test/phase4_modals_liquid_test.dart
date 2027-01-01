import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/providers/settings_provider.dart';
import 'package:film_vault/providers/vault_provider.dart';
import 'package:film_vault/screens/new_roll_sheet.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/add_camera_dialog.dart';
import 'package:film_vault/widgets/film_date_picker_dialog.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';
import 'package:film_vault/widgets/import_source_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot =
        Directory.systemTemp.createTempSync('film_vault_phase4_modals_test_');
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

  Finder byKey(String key) => find.byKey(ValueKey(key));

  FilmRoll makeRoll() => FilmRoll(
        id: 'roll_1',
        filmStock: 'Kodak Portra 400',
        formatId: '135_full',
        startDate: DateTime(2026, 6, 1),
        endLocation: '',
        cameraModel: 'Leica M6',
        createdAt: DateTime(2026, 6, 1),
        updatedAt: DateTime(2026, 6, 1),
      );

  Future<(SettingsProvider, VaultProvider)> initProviders({
    List<FilmRoll> rolls = const [],
  }) async {
    final settings = SettingsProvider(storageService: storageService);
    final vault = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await storageService.saveRolls(rolls);
    await storageService.saveCameras([]);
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
    ThemeStyle style = ThemeStyle.opticalGallery,
    bool dark = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 先卸载旧树，确保同一用例内多次 pump 时弹窗路由完全重建
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: vault),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            style,
            dark ? Brightness.dark : Brightness.light,
          ),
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
                  child: const Text('打开弹窗'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(byKey('launcher_btn'));
    await tester.pumpAndSettle();
  }

  int countBackdropFilters(WidgetTester tester) =>
      tester.widgetList(find.byType(BackdropFilter)).length;

  bool hasNestedBackdropFilter(WidgetTester tester) {
    final bf = find.byType(BackdropFilter);
    return find.descendant(of: bf, matching: bf).evaluate().isNotEmpty;
  }

  bool hasBarrierColor(WidgetTester tester, Color color) => tester
      .widgetList<ModalBarrier>(find.byType(ModalBarrier))
      .any((b) => b.color == color);

  BorderRadius? inputEnabledRadius(WidgetTester tester, String key) {
    final field = tester.widget<TextField>(
      find.descendant(of: byKey(key), matching: find.byType(TextField)),
    );
    final border = field.decoration?.enabledBorder as OutlineInputBorder?;
    return border?.borderRadius;
  }

  const liquidLight = FilmVaultTokens.liquidGlassLight;
  const liquidDark = FilmVaultTokens.liquidGlassDark;
  const opticalLight = FilmVaultTokens.light;

  // ===========================================================================
  // 1. NewRollSheet
  // ===========================================================================
  group('1. NewRollSheet 液态玻璃外壳与光学零回归', () {
    testWidgets(
        'Liquid 桌面 1280x800（1.3x）：T3 玻璃 r26、680 双栏、仅 1 个 BackdropFilter 零嵌套、输入框 r12、胶卷库弹窗同为玻璃',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface = tester.widget<GlassSurface>(byKey('new_roll_dialog'));
      expect(surface.tier, GlassTier.modal);
      expect(surface.borderRadius, BorderRadius.circular(26));
      expect(tester.getRect(byKey('new_roll_dialog')).width, closeTo(680, 1.0));
      expect(byKey('new_roll_two_column'), findsOneWidget);
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      // 内部输入框圆角对齐 radiusControl = 12
      expect(
        inputEnabledRadius(tester, 'new_roll_stock_input'),
        BorderRadius.circular(12),
      );

      // 内部胶卷库选择器：同样 T3 玻璃 r26，与底层弹窗并列而非嵌套
      await tester.tap(byKey('new_roll_open_stock_picker'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final picker = tester.widget<GlassSurface>(byKey('stock_picker_dialog'));
      expect(picker.tier, GlassTier.modal);
      expect(picker.borderRadius, BorderRadius.circular(26));
      expect(countBackdropFilters(tester), 2);
      expect(hasNestedBackdropFilter(tester), isFalse);

      await tester.tap(
        find.descendant(
          of: byKey('stock_picker_dialog'),
          matching: find.byTooltip('关闭'),
        ),
      );
      await tester.pumpAndSettle();
      expect(byKey('stock_picker_dialog'), findsNothing);
      expect(countBackdropFilters(tester), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Liquid 移动 390x844（1.3x）：AmbientCanvas(1.0) 全屏透明 Sheet、0 个 BackdropFilter、胶卷库抽屉为 T3 顶圆角 26',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      expect(find.byType(AmbientCanvas), findsOneWidget);
      expect(
        tester.widget<AmbientCanvas>(find.byType(AmbientCanvas)).intensity,
        1.0,
      );
      expect(
        find.descendant(
          of: find.byType(AmbientCanvas),
          matching: byKey('new_roll_fullscreen_sheet'),
        ),
        findsOneWidget,
      );
      final sheet =
          tester.widget<Container>(byKey('new_roll_fullscreen_sheet'));
      expect(sheet.color, Colors.transparent);
      final rect = tester.getRect(byKey('new_roll_fullscreen_sheet'));
      expect(rect.width, 390);
      expect(rect.height, 844);
      expect(countBackdropFilters(tester), 0);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);
      expect(
        tester.getSize(byKey('new_roll_submit_button')).height,
        greaterThanOrEqualTo(44),
      );

      // 胶卷库底部抽屉：T3 玻璃 + 顶部圆角 26 + 36x4 抓手
      await tester.tap(byKey('new_roll_open_stock_picker'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final picker = tester.widget<GlassSurface>(byKey('stock_picker_sheet'));
      expect(picker.tier, GlassTier.modal);
      expect(
        picker.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
    });

    testWidgets(
        'Optical 零回归：桌面 680 Container 原样式、移动全屏原色 Container，0 个 BackdropFilter / 0 个 AmbientCanvas',
        (tester) async {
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
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final dialog = tester.widget<Container>(byKey('new_roll_dialog'));
      final deco = dialog.decoration! as BoxDecoration;
      expect(deco.color, opticalLight.bgSurfaceElevated);
      expect(deco.borderRadius, FilmVaultRadii.lgAll);
      expect(tester.getRect(byKey('new_roll_dialog')).width, closeTo(680, 1.0));
      expect(countBackdropFilters(tester), 0);
      expect(find.byType(AmbientCanvas), findsNothing);

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final sheet =
          tester.widget<Container>(byKey('new_roll_fullscreen_sheet'));
      expect(sheet.color, opticalLight.bgSurfaceElevated);
      expect(countBackdropFilters(tester), 0);
      expect(find.byType(AmbientCanvas), findsNothing);
      final rect = tester.getRect(byKey('new_roll_fullscreen_sheet'));
      expect(rect.width, 390);
      expect(rect.height, 844);
    });
  });

  // ===========================================================================
  // 2. ImportSourceDialog
  // ===========================================================================
  group('2. ImportSourceDialog 液态玻璃外壳与光学零回归', () {
    testWidgets(
        'Liquid 桌面 1280x800（1.3x）：T3 玻璃 r26、双列卡片 r19、仅 1 个 BackdropFilter 零嵌套、遮罩对齐',
        (tester) async {
      final roll = makeRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) =>
            () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface =
          tester.widget<GlassSurface>(byKey('import_source_dialog'));
      expect(surface.tier, GlassTier.modal);
      expect(surface.borderRadius, BorderRadius.circular(26));
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      // 双列卡片并排 + 卡片圆角 radiusCard = 19
      final gRect = tester.getRect(byKey('import_option_gallery'));
      final fRect = tester.getRect(byKey('import_option_files'));
      expect((gRect.top - fRect.top).abs(), lessThan(1));
      expect(fRect.left, greaterThan(gRect.right));
      final cardMaterial = tester.widget<Material>(
        find
            .descendant(
              of: byKey('import_option_gallery'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(cardMaterial.borderRadius, BorderRadius.circular(19));
    });

    testWidgets(
        'Liquid 移动 390x844（1.3x）：底部抽屉 T3 玻璃顶圆角 26、36x4 抓手、仅 1 个 BackdropFilter 零嵌套',
        (tester) async {
      final roll = makeRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) =>
            () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface = tester.widget<GlassSurface>(byKey('import_source_sheet'));
      expect(surface.tier, GlassTier.modal);
      expect(
        surface.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(
        tester.getSize(byKey('import_source_sheet_handle')),
        const Size(36, 4),
      );
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);
      expect(
        tester.getSize(byKey('import_option_gallery')).height,
        greaterThanOrEqualTo(76),
      );
      expect(
        tester.getSize(byKey('import_option_files')).height,
        greaterThanOrEqualTo(76),
      );
    });

    testWidgets(
        'Optical 零回归：桌面 Container 原样式、移动抽屉 Container 原样式，0 个 BackdropFilter',
        (tester) async {
      final roll = makeRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        onOpen: (ctx) =>
            () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final dialog = tester.widget<Container>(byKey('import_source_dialog'));
      final deco = dialog.decoration! as BoxDecoration;
      expect(deco.color, opticalLight.bgSurfaceElevated);
      expect(deco.borderRadius, FilmVaultRadii.lgAll);
      expect(countBackdropFilters(tester), 0);

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        onOpen: (ctx) =>
            () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final sheet = tester.widget<Container>(byKey('import_source_sheet'));
      final sheetDeco = sheet.decoration! as BoxDecoration;
      expect(sheetDeco.color, opticalLight.bgSurfaceElevated);
      expect(
        sheetDeco.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(FilmVaultRadii.rLg)),
      );
      expect(countBackdropFilters(tester), 0);
    });
  });

  // ===========================================================================
  // 3. FilmDatePickerDialog
  // ===========================================================================
  group('3. FilmDatePickerDialog 液态玻璃外壳与光学零回归', () {
    testWidgets(
        'Liquid 桌面 1280x800（1.3x）：T3 玻璃 r26、仅 1 个 BackdropFilter 零嵌套、选日确认返回正常',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () async {
          result = await FilmDatePickerDialog.show(
            context: ctx,
            initialDate: DateTime(2026, 6, 10),
            firstDate: DateTime(2020, 1, 1),
            lastDate: DateTime(2030, 12, 31),
          );
        },
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface =
          tester.widget<GlassSurface>(byKey('film_date_picker_dialog'));
      expect(surface.tier, GlassTier.modal);
      expect(surface.borderRadius, BorderRadius.circular(26));
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      await tester.tap(find.text('15'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, '确定'));
      await tester.pumpAndSettle();
      expect(result, DateTime(2026, 6, 15));
      expect(byKey('film_date_picker_dialog'), findsNothing);
    });

    testWidgets(
        'Liquid 移动 390x844（1.3x）：T3 玻璃 r26、仅 1 个 BackdropFilter 零嵌套、零溢出',
        (tester) async {
      DateTime? result;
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () async {
          result = await FilmDatePickerDialog.show(
            context: ctx,
            initialDate: DateTime(2026, 6, 10),
            firstDate: DateTime(2020, 1, 1),
            lastDate: DateTime(2030, 12, 31),
          );
        },
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface =
          tester.widget<GlassSurface>(byKey('film_date_picker_dialog'));
      expect(surface.tier, GlassTier.modal);
      expect(surface.borderRadius, BorderRadius.circular(26));
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      await tester.tap(find.text('15'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, '确定'));
      await tester.pumpAndSettle();
      expect(result, DateTime(2026, 6, 15));
    });

    testWidgets('Optical 零回归：原 Container 外壳与 rLg 圆角，0 个 BackdropFilter',
        (tester) async {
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
        onOpen: (ctx) => () => FilmDatePickerDialog.show(
          context: ctx,
          initialDate: DateTime(2026, 6, 10),
          firstDate: DateTime(2020, 1, 1),
          lastDate: DateTime(2030, 12, 31),
        ),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final dialog =
          tester.widget<Container>(byKey('film_date_picker_dialog'));
      final deco = dialog.decoration! as BoxDecoration;
      expect(deco.color, opticalLight.bgSurfaceElevated);
      expect(deco.borderRadius, FilmVaultRadii.lgAll);
      expect(countBackdropFilters(tester), 0);
    });
  });

  // ===========================================================================
  // 4. AddCameraDialog
  // ===========================================================================
  group('4. AddCameraDialog 液态玻璃外壳与光学零回归', () {
    testWidgets(
        'Liquid 桌面 1280x800（1.3x）：T3 玻璃 r26、宽 500、仅 1 个 BackdropFilter 零嵌套、输入框 r12',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () => AddCameraDialog.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface = tester.widget<GlassSurface>(byKey('add_camera_dialog'));
      expect(surface.tier, GlassTier.modal);
      expect(surface.borderRadius, BorderRadius.circular(26));
      expect(tester.getRect(byKey('add_camera_dialog')).width, closeTo(500, 1));
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      expect(
        inputEnabledRadius(tester, 'camera_name_input'),
        BorderRadius.circular(12),
      );
    });

    testWidgets(
        'Liquid 移动 390x844（1.3x）：底部抽屉 T3 玻璃顶圆角 26、仅 1 个 BackdropFilter 零嵌套、零溢出',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
        onOpen: (ctx) => () => AddCameraDialog.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final surface = tester.widget<GlassSurface>(byKey('add_camera_sheet'));
      expect(surface.tier, GlassTier.modal);
      expect(
        surface.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
      expect(hasBarrierColor(tester, liquidLight.bgScrim), isTrue);

      expect(
        inputEnabledRadius(tester, 'camera_name_input'),
        BorderRadius.circular(12),
      );
    });

    testWidgets(
        'Optical 零回归：桌面 / 移动均为原 Container 样式与 rLg 圆角，0 个 BackdropFilter',
        (tester) async {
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
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final dialog = tester.widget<Container>(byKey('add_camera_dialog'));
      final deco = dialog.decoration! as BoxDecoration;
      expect(deco.color, opticalLight.bgSurfaceElevated);
      expect(deco.borderRadius, FilmVaultRadii.lgAll);
      expect(deco.boxShadow, isNotEmpty);
      expect(tester.getRect(byKey('add_camera_dialog')).width, closeTo(500, 1));
      expect(countBackdropFilters(tester), 0);

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        onOpen: (ctx) => () => AddCameraDialog.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);

      final sheet = tester.widget<Container>(byKey('add_camera_sheet'));
      final sheetDeco = sheet.decoration! as BoxDecoration;
      expect(sheetDeco.color, opticalLight.bgSurfaceElevated);
      expect(
        sheetDeco.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(FilmVaultRadii.rLg)),
      );
      expect(countBackdropFilters(tester), 0);
    });
  });

  // ===========================================================================
  // 5. Liquid 深色：遮罩对齐 bgScrim（rgba(5,7,10,.60)）
  // ===========================================================================
  group('5. Liquid 深色遮罩与玻璃外壳', () {
    testWidgets('深色桌面 NewRollSheet 与深色移动 ImportSourceDialog 遮罩均为 0x9905070A',
        (tester) async {
      final roll = makeRoll();
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders(rolls: [roll]);
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 800),
        settings: settings,
        vault: vault,
        style: ThemeStyle.liquidGlass,
        dark: true,
        onOpen: (ctx) => () => NewRollSheet.show(ctx),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      expect(hasBarrierColor(tester, liquidDark.bgScrim), isTrue);
      expect(
        tester.widget<GlassSurface>(byKey('new_roll_dialog')).tier,
        GlassTier.modal,
      );
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);

      await pumpLauncher(
        tester,
        size: const Size(390, 844),
        settings: settings,
        vault: vault,
        style: ThemeStyle.liquidGlass,
        dark: true,
        onOpen: (ctx) =>
            () => ImportSourceDialog.show(context: ctx, roll: roll),
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      expect(hasBarrierColor(tester, liquidDark.bgScrim), isTrue);
      expect(
        tester.widget<GlassSurface>(byKey('import_source_sheet')).tier,
        GlassTier.modal,
      );
      expect(countBackdropFilters(tester), 1);
      expect(hasNestedBackdropFilter(tester), isFalse);
    });
  });
}
