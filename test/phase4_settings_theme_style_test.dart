import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:film_vault/providers/settings_provider.dart';
import 'package:film_vault/providers/vault_provider.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';
import 'package:film_vault/widgets/storage_settings_dialog.dart';

/// 模拟持久化失败的存储服务：用于验证 setThemeStyle 的乐观更新回滚
class _FailingThemeStyleStorage extends StorageService {
  _FailingThemeStyleStorage({required String root})
      : super(
          overrideDefaultRootDir: root,
          overridePortableRootDir: root,
          overrideSupportsDesktopStorage: true,
        );

  @override
  Future<void> setThemeStyle(ThemeStyle style) async {
    throw const VaultStorageException('模拟界面风格写入失败');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot =
        Directory.systemTemp.createTempSync('film_vault_phase4_settings_test_');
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

  /// 交替推进 FakeAsync 微任务与异步回调，确保持久化链路完整落盘。
  Future<void> settleRealAsync(WidgetTester tester, [int ms = 80]) async {
    final rounds = (ms / 5).ceil().clamp(30, 120);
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
  }) async {
    final storage = service ?? storageService;
    final settings = SettingsProvider(storageService: storage);
    final vault = VaultProvider(
      storageService: storage,
      settingsProvider: settings,
    );
    await storage.saveRolls([]);
    await storage.saveCameras([]);
    await settings.initialize();
    await vault.initialize();
    return (settings, vault);
  }

  Future<void> pumpLauncher(
    WidgetTester tester, {
    required Size size,
    required SettingsProvider settings,
    required VaultProvider vault,
    ThemeStyle style = ThemeStyle.opticalGallery,
    bool dark = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 先卸载旧树，确保同一用例内多次 pump 时弹窗路由与 Navigator 状态完全重建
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
                  onPressed: () => StorageSettingsDialog.show(ctx),
                  child: const Text('打开设置'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(byKey('launcher_btn'));
    await tester.pumpAndSettle();
  }

  Color miniBg(WidgetTester tester, String key) {
    final container = tester.widget<Container>(byKey(key));
    final decoration = container.decoration! as BoxDecoration;
    return decoration.color!;
  }

  AnimatedContainer presetCardContainer(WidgetTester tester, String key) {
    return tester.widget<AnimatedContainer>(
      find.descendant(of: byKey(key), matching: find.byType(AnimatedContainer)),
    );
  }

  // ===========================================================================
  // 1. 默认值、持久化、重载还原与非法值回退
  // ===========================================================================

  group('1. 主题风格默认值、持久化与非法值回退', () {
    test('清空配置首次启动严格默认 ThemeStyle.opticalGallery 且不写入风格键', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('film_vault_theme_style'), isNull);

      expect(await storageService.getThemeStyle(), ThemeStyle.opticalGallery);

      final settings = SettingsProvider(storageService: storageService);
      expect(settings.themeStyle, ThemeStyle.opticalGallery);
      await settings.initialize();
      expect(settings.themeStyle, ThemeStyle.opticalGallery);
      expect(settings.themeMode, ThemeMode.system);
      expect(prefs.getString('film_vault_theme_style'), isNull);
    });

    test('StorageService 持久化、重载还原，与主题模式并行且互不干扰', () async {
      await storageService.setThemeStyle(ThemeStyle.liquidGlass);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('film_vault_theme_style'), 'liquidGlass');
      expect(prefs.getString('film_vault_theme_mode'), isNull);

      final reloaded = SettingsProvider(storageService: storageService);
      await reloaded.initialize();
      expect(reloaded.themeStyle, ThemeStyle.liquidGlass);
      expect(reloaded.themeMode, ThemeMode.system);

      // 切换亮暗模式不影响界面风格
      await reloaded.setThemeMode(ThemeMode.dark);
      expect(reloaded.themeStyle, ThemeStyle.liquidGlass);
      expect(reloaded.themeMode, ThemeMode.dark);
      expect(await storageService.getThemeMode(), 'dark');
      expect(await storageService.getThemeStyle(), ThemeStyle.liquidGlass);

      // 切换界面风格不影响亮暗模式
      await reloaded.setThemeStyle(ThemeStyle.opticalGallery);
      expect(reloaded.themeStyle, ThemeStyle.opticalGallery);
      expect(reloaded.themeMode, ThemeMode.dark);
      expect(await storageService.getThemeStyle(), ThemeStyle.opticalGallery);
      expect(await storageService.getThemeMode(), 'dark');

      // 再次冷启动重载仍能还原两者
      final again = SettingsProvider(storageService: storageService);
      await again.initialize();
      expect(again.themeStyle, ThemeStyle.opticalGallery);
      expect(again.themeMode, ThemeMode.dark);
    });

    test('非法持久化值安全回退 opticalGallery，且不破坏主题模式读取', () async {
      SharedPreferences.setMockInitialValues({
        'film_vault_theme_style': 'neon_glass',
        'film_vault_theme_mode': 'dark',
      });
      expect(await storageService.getThemeStyle(), ThemeStyle.opticalGallery);
      final settings = SettingsProvider(storageService: storageService);
      await settings.initialize();
      expect(settings.themeStyle, ThemeStyle.opticalGallery);
      expect(settings.themeMode, ThemeMode.dark);

      SharedPreferences.setMockInitialValues({'film_vault_theme_style': ''});
      expect(await storageService.getThemeStyle(), ThemeStyle.opticalGallery);
    });

    test('setThemeStyle 乐观更新，写入失败回滚并恢复通知', () async {
      final failing = _FailingThemeStyleStorage(
        root: p.join(tempRoot.path, 'failing_vault'),
      );
      final settings = SettingsProvider(storageService: failing);
      await settings.initialize();
      expect(settings.themeStyle, ThemeStyle.opticalGallery);

      final observed = <ThemeStyle>[];
      settings.addListener(() => observed.add(settings.themeStyle));

      await expectLater(
        settings.setThemeStyle(ThemeStyle.liquidGlass),
        throwsA(isA<VaultStorageException>()),
      );
      // 先乐观置为 liquidGlass，再回滚为 opticalGallery
      expect(observed, [ThemeStyle.liquidGlass, ThemeStyle.opticalGallery]);
      expect(settings.themeStyle, ThemeStyle.opticalGallery);
    });
  });

  // ===========================================================================
  // 2. 设置页两级卡片切换与实时双向联动
  // ===========================================================================

  group('2. 设置页两级卡片切换与实时双向联动', () {
    testWidgets('光学浅色宿主：默认选中光学画册，风格大卡与色彩小卡实时联动并持久化',
        (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 900),
        settings: settings,
        vault: vault,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull);

      const opticalLight = FilmVaultTokens.light;
      const opticalDark = FilmVaultTokens.dark;
      final liquidLight =
          FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light);
      final liquidDark =
          FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark);

      // 两级结构文案与 Key
      expect(find.text('界面风格'), findsOneWidget);
      expect(find.text('色彩外观'), findsOneWidget);
      expect(byKey('theme_preset_opticalGallery'), findsOneWidget);
      expect(byKey('theme_preset_liquidGlass'), findsOneWidget);
      expect(byKey('theme_preview_light'), findsOneWidget);
      expect(byKey('theme_preview_dark'), findsOneWidget);
      expect(byKey('theme_preview_system'), findsOneWidget);
      expect(find.text('光学画册'), findsOneWidget);
      expect(find.text('默认'), findsOneWidget);
      expect(find.text('策展印样台 · 实体纸感'), findsOneWidget);
      expect(find.text('液态玻璃'), findsOneWidget);
      expect(find.text('Liquid'), findsOneWidget);
      expect(find.text('Apple 光学通透 · 悬浮层级'), findsOneWidget);

      // 默认选中光学画册：1.5px accentBg 边 + accentSoft 底 + 右上角勾选圆章
      final opticalDeco = presetCardContainer(tester, 'theme_preset_opticalGallery')
          .decoration! as BoxDecoration;
      expect(opticalDeco.color, opticalLight.accentSoft);
      expect((opticalDeco.border! as Border).top.color, opticalLight.accentBg);
      expect((opticalDeco.border! as Border).top.width, 1.5);
      expect(
        find.descendant(
          of: byKey('theme_preset_opticalGallery'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );

      // 液态玻璃未选中：普通边 + well 底 + 无勾选圆章
      final liquidDecoBefore =
          presetCardContainer(tester, 'theme_preset_liquidGlass')
              .decoration! as BoxDecoration;
      expect(liquidDecoBefore.color, opticalLight.bgSurfaceSubtle);
      expect(
        (liquidDecoBefore.border! as Border).top.color,
        opticalLight.borderSubtle,
      );
      expect((liquidDecoBefore.border! as Border).top.width, 1);
      expect(
        find.descendant(
          of: byKey('theme_preset_liquidGlass'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsNothing,
      );

      // 风格大卡迷你预览各自按预设风格 + 生效亮度（浅色）绘制
      expect(miniBg(tester, 'theme_preset_opticalGallery_mini'),
          opticalLight.bgCanvas);
      expect(miniBg(tester, 'theme_preset_liquidGlass_mini'),
          liquidLight.bgCanvas);

      // 色彩外观副文案（光学画册）
      expect(find.text('光学纸感'), findsOneWidget);
      expect(find.text('低眩光台'), findsOneWidget);
      expect(find.text('自动匹配'), findsOneWidget);
      expect(find.text('晴空通透'), findsNothing);
      expect(find.text('黑曜折射'), findsNothing);

      // 色彩小卡预览按当前风格（光学）解析浅/深/分屏
      expect(miniBg(tester, 'theme_preview_light_mini'), opticalLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_dark_mini'), opticalDark.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_light'),
          opticalLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_dark'),
          opticalDark.bgCanvas);

      // 点击液态玻璃大卡 → 状态、持久化、选中态、副文案与色彩小卡预览全部联动
      await tester.tap(byKey('theme_preset_liquidGlass'));
      await settleRealAsync(tester);
      expect(tester.takeException(), isNull);
      expect(settings.themeStyle, ThemeStyle.liquidGlass);
      expect(settings.themeMode, ThemeMode.system);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('film_vault_theme_style'), 'liquidGlass');
      expect(prefs.getString('film_vault_theme_mode'), isNull);

      final liquidDecoAfter =
          presetCardContainer(tester, 'theme_preset_liquidGlass')
              .decoration! as BoxDecoration;
      expect(liquidDecoAfter.color, opticalLight.accentSoft);
      expect((liquidDecoAfter.border! as Border).top.color,
          opticalLight.accentBg);
      expect((liquidDecoAfter.border! as Border).top.width, 1.5);
      expect(
        find.descendant(
          of: byKey('theme_preset_liquidGlass'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: byKey('theme_preset_opticalGallery'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsNothing,
      );

      expect(find.text('晴空通透'), findsOneWidget);
      expect(find.text('黑曜折射'), findsOneWidget);
      expect(find.text('自动匹配'), findsOneWidget);
      expect(find.text('光学纸感'), findsNothing);
      expect(find.text('低眩光台'), findsNothing);

      expect(miniBg(tester, 'theme_preview_light_mini'), liquidLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_dark_mini'), liquidDark.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_light'),
          liquidLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_dark'),
          liquidDark.bgCanvas);

      // 色彩外观小卡：切深色 → 状态、选中态与持久化，风格保持不变
      await tester.tap(byKey('theme_preview_dark'));
      await settleRealAsync(tester);
      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.themeStyle, ThemeStyle.liquidGlass);
      expect(prefs.getString('film_vault_theme_mode'), 'dark');
      expect(prefs.getString('film_vault_theme_style'), 'liquidGlass');
      final darkCardMaterial = tester.widget<Material>(
        find
            .descendant(of: byKey('theme_preview_dark'), matching: find.byType(Material))
            .first,
      );
      expect(darkCardMaterial.color, opticalLight.accentSoft);
      expect(
        find.descendant(
          of: byKey('theme_preview_dark'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: byKey('theme_preview_system'),
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsNothing,
      );

      // 切回浅色，再切回光学画册 → 副文案与预览全部回退
      await tester.tap(byKey('theme_preview_light'));
      await settleRealAsync(tester);
      expect(settings.themeMode, ThemeMode.light);
      expect(settings.themeStyle, ThemeStyle.liquidGlass);

      await tester.tap(byKey('theme_preset_opticalGallery'));
      await settleRealAsync(tester);
      expect(settings.themeStyle, ThemeStyle.opticalGallery);
      expect(settings.themeMode, ThemeMode.light);
      expect(prefs.getString('film_vault_theme_style'), 'opticalGallery');
      expect(find.text('光学纸感'), findsOneWidget);
      expect(find.text('低眩光台'), findsOneWidget);
      expect(find.text('晴空通透'), findsNothing);
      expect(miniBg(tester, 'theme_preview_light_mini'), opticalLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_dark_mini'), opticalDark.bgCanvas);
    });

    testWidgets('深色宿主：两张风格大卡预览实时跟随生效亮度渲染深色状态', (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 900),
        settings: settings,
        vault: vault,
        dark: true,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull);

      const opticalDark = FilmVaultTokens.dark;
      final liquidDark =
          FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark);
      final liquidLight =
          FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light);

      // 风格大卡预览跟随当前生效亮度（深色）渲染，而非各自写死浅色
      expect(miniBg(tester, 'theme_preset_opticalGallery_mini'),
          opticalDark.bgCanvas);
      expect(miniBg(tester, 'theme_preset_liquidGlass_mini'),
          liquidDark.bgCanvas);
      // 色彩小卡仍分别呈现浅色 / 深色
      expect(miniBg(tester, 'theme_preview_light_mini'),
          FilmVaultTokens.light.bgCanvas);
      expect(miniBg(tester, 'theme_preview_dark_mini'), opticalDark.bgCanvas);

      await tester.tap(byKey('theme_preset_liquidGlass'));
      await settleRealAsync(tester);
      expect(settings.themeStyle, ThemeStyle.liquidGlass);
      expect(find.text('晴空通透'), findsOneWidget);
      expect(miniBg(tester, 'theme_preview_light_mini'), liquidLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_dark_mini'), liquidDark.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_light'),
          liquidLight.bgCanvas);
      expect(miniBg(tester, 'theme_preview_system_mini_dark'),
          liquidDark.bgCanvas);
    });
  });

  // ===========================================================================
  // 3. 弹窗玻璃外壳、遮罩对齐与零嵌套模糊
  // ===========================================================================

  group('3. 弹窗玻璃外壳、遮罩对齐与零嵌套模糊', () {
    testWidgets('Optical 桌面弹窗 0 个 BackdropFilter，回退原外壳样式与光学圆角',
        (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 900),
        settings: settings,
        vault: vault,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull);

      expect(find.byType(BackdropFilter), findsNothing);
      final shell = tester.widget<GlassSurface>(byKey('settings_dialog'));
      expect(shell.tier, GlassTier.modal);
      // 光学画册下圆角取 glass.radiusModal（光学 20 / 液态 26）
      expect(shell.borderRadius, BorderRadius.circular(20));
      expect(
        shell.borderRadius,
        BorderRadius.circular(FilmVaultTokens.light.glass.radiusModal),
      );

      // 光学回退装饰：bgCanvas + 20 圆角 + borderDefault + modalShadow
      final fallback = shell.opticalFallbackDecoration! as BoxDecoration;
      expect(fallback.color, FilmVaultTokens.light.bgCanvas);
      expect(fallback.borderRadius, FilmVaultRadii.lgAll);
      final shellContainer = tester.widget<Container>(
        find
            .descendant(of: byKey('settings_dialog'), matching: find.byType(Container))
            .first,
      );
      expect(shellContainer.decoration, fallback);

      // 遮罩色对齐光学 bgScrim
      expect(
        tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
        FilmVaultTokens.light.bgScrim,
      );

      // 分组卡片圆角走 radiusCard(14)，内部控件走 radiusControl(10)
      final themeGroup =
          tester.widget<Container>(byKey('settings_group_theme'));
      expect(
        (themeGroup.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(14),
      );
      final chip = tester.widget<Material>(
        find
            .descendant(of: byKey('storage_mode_default'), matching: find.byType(Material))
            .first,
      );
      expect(chip.borderRadius, BorderRadius.circular(10));

      // 光学顶栏保持 bgSurfaceElevated 实色底
      final headerBox = tester.widget<ColoredBox>(
        find
            .ancestor(
              of: find.text('应用偏好设置'),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(headerBox.color, FilmVaultTokens.light.bgSurfaceElevated);
    });

    testWidgets('Liquid Glass 桌面弹窗仅外壳 1 个 BackdropFilter，无嵌套模糊，r26 与遮罩对齐',
        (tester) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      await pumpLauncher(
        tester,
        size: const Size(1280, 900),
        settings: settings,
        vault: vault,
        style: ThemeStyle.liquidGlass,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull);

      // 整个弹窗仅外壳 1 个 BackdropFilter，无任何嵌套模糊
      expect(find.byType(BackdropFilter), findsOneWidget);
      final bfFinder = find.byType(BackdropFilter);
      expect(
        find.descendant(of: bfFinder, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      final scopes = tester.widgetList<GlassBlurScope>(
        find.descendant(of: bfFinder, matching: find.byType(GlassBlurScope)),
      );
      expect(scopes, isNotEmpty);
      expect(scopes.every((s) => s.hasBlurAncestor), isTrue);

      final shell = tester.widget<GlassSurface>(byKey('settings_dialog'));
      expect(shell.tier, GlassTier.modal);
      expect(shell.borderRadius, BorderRadius.circular(26));
      expect(
        shell.borderRadius,
        BorderRadius.circular(
          FilmVaultTokens.liquidGlassLight.glass.radiusModal,
        ),
      );

      // 遮罩色对齐液态玻璃 bgScrim（浅 rgba(15,23,42,.26)）
      expect(
        tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
        FilmVaultTokens.liquidGlassLight.bgScrim,
      );

      // 分组卡片 19、控件 12、顶栏自然融入玻璃主体（透明底）
      final themeGroup =
          tester.widget<Container>(byKey('settings_group_theme'));
      expect(
        (themeGroup.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(19),
      );
      final chip = tester.widget<Material>(
        find
            .descendant(of: byKey('storage_mode_default'), matching: find.byType(Material))
            .first,
      );
      expect(chip.borderRadius, BorderRadius.circular(12));
      final headerBox = tester.widget<ColoredBox>(
        find
            .ancestor(
              of: find.text('应用偏好设置'),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(headerBox.color, Colors.transparent);
    });

    testWidgets('Liquid Glass 深色移动全屏设置页包裹 AmbientCanvas(1.0)，0 个 BackdropFilter',
        (tester) async {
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
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull);

      expect(byKey('settings_fullscreen_page'), findsOneWidget);
      expect(byKey('settings_dialog'), findsNothing);
      final ambient = tester.widget<AmbientCanvas>(find.byType(AmbientCanvas));
      expect(ambient.intensity, 1.0);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is AmbientCanvasPainter,
        ),
        findsWidgets,
      );
      expect(
        tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
        FilmVaultTokens.liquidGlassDark.bgScrim,
      );
    });
  });

  // ===========================================================================
  // 4. 桌面 1280x800 / 移动 360x780 在 1.3x 字号下零溢出
  // ===========================================================================

  group('4. 桌面 1280x800 与移动 360x780 在 1.3x 字号下零溢出', () {
    Future<void> verifyNoOverflow(
      WidgetTester tester, {
      required Size size,
      required ThemeStyle style,
      required bool dark,
    }) async {
      late SettingsProvider settings;
      late VaultProvider vault;
      await tester.runAsync(() async {
        (settings, vault) = await initProviders();
      });

      final label = '$size style=${style.name} dark=$dark';
      await pumpLauncher(
        tester,
        size: size,
        settings: settings,
        vault: vault,
        style: style,
        dark: dark,
        textScale: 1.3,
      );
      await openSettings(tester);
      expect(tester.takeException(), isNull, reason: 'open: $label');

      // 两级卡片全部可见且无溢出
      expect(byKey('theme_preset_opticalGallery'), findsOneWidget, reason: label);
      expect(byKey('theme_preset_liquidGlass'), findsOneWidget, reason: label);
      expect(byKey('theme_preview_light'), findsOneWidget, reason: label);
      expect(byKey('theme_preview_dark'), findsOneWidget, reason: label);
      expect(byKey('theme_preview_system'), findsOneWidget, reason: label);

      // 滚动到底部检查 02/03 分组
      await tester.ensureVisible(byKey('settings_restore_zip_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'scroll bottom: $label');

      // 切换界面风格与色彩外观后重建仍零溢出
      await tester.ensureVisible(byKey('theme_preset_liquidGlass'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('theme_preset_liquidGlass'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after style switch: $label');
      expect(settings.themeStyle, ThemeStyle.liquidGlass, reason: label);

      await tester.ensureVisible(byKey('theme_preview_dark'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('theme_preview_dark'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after mode switch: $label');
      expect(settings.themeMode, ThemeMode.dark, reason: label);
    }

    testWidgets('桌面 1280x800 1.3x：光学浅色与液态玻璃深色均零溢出', (tester) async {
      await verifyNoOverflow(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.opticalGallery,
        dark: false,
      );
      await verifyNoOverflow(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
    });

    testWidgets('移动 360x780 1.3x：液态玻璃浅色与光学深色均零溢出', (tester) async {
      await verifyNoOverflow(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.liquidGlass,
        dark: false,
      );
      await verifyNoOverflow(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.opticalGallery,
        dark: true,
      );
    });
  });
}
