import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:film_vault/models/film_photo.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/models/user_camera.dart';
import 'package:film_vault/providers/settings_provider.dart';
import 'package:film_vault/providers/vault_provider.dart';
import 'package:film_vault/screens/home_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/aperture_logo.dart';
import 'package:film_vault/widgets/vault_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase1_test_');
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

  // ---------------------------------------------------------------------------
  // 测试数据
  // ---------------------------------------------------------------------------

  final now = DateTime(2026, 12, 20);

  FilmRoll buildRoll({
    required String id,
    required String stock,
    required RollStatus status,
    required String cameraModel,
    String? cameraId,
    List<FilmPhoto> photos = const [],
  }) {
    return FilmRoll(
      id: id,
      filmStock: stock,
      formatId: '135_full',
      startDate: now,
      endLocation: '东京',
      cameraId: cameraId,
      cameraModel: cameraModel,
      status: status,
      createdAt: now,
      updatedAt: now,
      photos: photos,
    );
  }

  final shootingRoll = buildRoll(
    id: 'r_shooting',
    stock: 'Kodak Gold 200',
    status: RollStatus.shooting,
    cameraModel: 'Nikon F3HP',
    cameraId: 'cam_nikon',
  );
  final developedRoll = buildRoll(
    id: 'r_developed',
    stock: 'Ilford HP5 Plus 400',
    status: RollStatus.developed,
    cameraModel: 'Leica M6',
    cameraId: 'cam_leica',
    photos: [
      FilmPhoto(
        id: 'p1',
        rollId: 'r_developed',
        filePath: '/tmp/p1.jpg',
        fileName: 'p1.jpg',
        frameNumber: 1,
        importedAt: now,
      ),
    ],
  );
  final allRolls = [shootingRoll, developedRoll];
  final allCameras = [
    UserCamera(
      id: 'cam_nikon',
      name: 'F3HP',
      brand: 'Nikon',
      format: '135 / 35mm',
      createdAt: now,
    ),
    UserCamera(
      id: 'cam_leica',
      name: 'M6',
      brand: 'Leica',
      format: '135 / 35mm',
      createdAt: now,
    ),
  ];

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    bool dark = false,
    List<FilmRoll>? rolls,
    List<UserCamera>? cameras,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls(rolls ?? allRolls);
      await storageService.saveCameras(cameras ?? allCameras);
      await settings.initialize();
      await provider.initialize();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: provider),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // ---------------------------------------------------------------------------
  // 1. Design Token
  // ---------------------------------------------------------------------------

  group('FilmVaultTokens', () {
    test('Light 关键色值与规范一致', () {
      const t = FilmVaultTokens.light;
      expect(t.isDark, isFalse);
      expect(t.bgCanvas, const Color(0xFFF6F5F2));
      expect(t.bgSidebar, const Color(0xFFEFECE6));
      expect(t.bgSurface, const Color(0xFFFFFFFF));
      expect(t.bgSurfaceElevated, const Color(0xFFFFFFFF));
      expect(t.bgSurfaceSubtle, const Color(0xFFECEAE4));
      expect(t.bgScrim, const Color(0x5C121316)); // rgba(18,19,22,0.36)
      expect(t.borderSubtle, const Color(0x14141518)); // rgba(20,21,24,0.08)
      expect(t.borderDefault, const Color(0x26141518)); // rgba(20,21,24,0.15)
      expect(t.highlightTopEdge.a, 0);
      expect(t.textPrimary, const Color(0xFF141518));
      expect(t.textSecondary, const Color(0xFF575B66));
      expect(t.textTertiary, const Color(0xFF8A8F9C));
      expect(t.accentBg, const Color(0xFF2454D6));
      expect(t.accentBgHover, const Color(0xFF1D46B8));
      expect(t.accentText, const Color(0xFF2454D6));
      expect(t.accentSoft, const Color(0x1A2454D6)); // rgba(36,84,214,0.10)
      expect(t.textOnAccent, const Color(0xFFFFFFFF));
      expect(t.statusShooting, const Color(0xFF15803D));
      expect(t.statusShootingBg, const Color(0x1A15803D));
      expect(t.statusDeveloped, const Color(0xFF2454D6));
      expect(t.statusDevelopedBg, const Color(0x1A2454D6));
      expect(t.danger, const Color(0xFFC81E1E));
      expect(t.dangerBg, const Color(0x14C81E1E));
    });

    test('Dark 关键色值与规范一致', () {
      const t = FilmVaultTokens.dark;
      expect(t.isDark, isTrue);
      expect(t.bgCanvas, const Color(0xFF121316));
      expect(t.bgSidebar, const Color(0xFF17191E));
      expect(t.bgSurface, const Color(0xFF1C1F26));
      expect(t.bgSurfaceHover, const Color(0xFF232731));
      expect(t.bgSurfaceElevated, const Color(0xFF242832));
      expect(t.bgSurfaceSubtle, const Color(0xFF22262F));
      expect(t.bgScrim, const Color(0xA3000000)); // rgba(0,0,0,0.64)
      expect(t.borderSubtle, const Color(0x14FFFFFF)); // rgba(255,255,255,0.08)
      expect(t.borderDefault, const Color(0x26FFFFFF)); // rgba(255,255,255,0.15)
      expect(t.highlightTopEdge, const Color(0x0FFFFFFF)); // rgba(255,255,255,0.06)
      expect(t.textPrimary, const Color(0xFFF2F4F8));
      expect(t.textSecondary, const Color(0xFFA0A7B8));
      expect(t.textTertiary, const Color(0xFF6C7385));
      expect(t.accentBg, const Color(0xFF2E61E6));
      expect(t.accentBgHover, const Color(0xFF3F72F5));
      expect(t.accentText, const Color(0xFF7AA5FF));
      expect(t.accentSoft, const Color(0x247AA5FF)); // rgba(122,165,255,0.14)
      expect(t.statusShooting, const Color(0xFF4ADE80));
      expect(t.statusShootingBg, const Color(0x244ADE80));
      expect(t.statusDeveloped, const Color(0xFF7AA5FF));
      expect(t.statusDevelopedBg, const Color(0x247AA5FF));
      expect(t.danger, const Color(0xFFF87171));
      expect(t.dangerBg, const Color(0x24F87171));
    });

    test('乳剂色码按 Kodak / Fuji / 黑白银盐 / 电影卷 / Lomo / 默认 分类', () {
      const light = FilmVaultTokens.light;
      const dark = FilmVaultTokens.dark;
      expect(light.emulsionKodak, const Color(0xFFE09F1F));
      expect(light.emulsionFuji, const Color(0xFF1E8E5A));
      expect(light.emulsionBw, const Color(0xFF525866));
      expect(dark.emulsionBw, const Color(0xFF9CA3AF));
      expect(light.emulsionCinema, const Color(0xFFD94826));
      expect(light.emulsionLomo, const Color(0xFF7C3AED));
      expect(light.emulsionDefault, const Color(0xFF8A8F9C));

      expect(light.emulsionColor('Kodak Portra 400'), light.emulsionKodak);
      expect(light.emulsionColor('Kodak Vision3 500T (5219)'), light.emulsionCinema);
      expect(light.emulsionColor('Cinestill 800T'), light.emulsionCinema);
      expect(light.emulsionColor('Amber 400'), light.emulsionCinema);
      expect(light.emulsionColor('Fujifilm Superia Premium 400'), light.emulsionFuji);
      expect(light.emulsionColor('Fujifilm Velvia 50'), light.emulsionFuji);
      expect(light.emulsionColor('Ilford HP5 Plus 400'), light.emulsionBw);
      expect(light.emulsionColor('Kodak Tri-X 400'), light.emulsionBw);
      expect(light.emulsionColor('Kodak T-Max 400'), light.emulsionBw);
      expect(light.emulsionColor('Fujifilm Neopan 100 Acros II'), light.emulsionBw);
      expect(light.emulsionColor('Lomography Color Negative 800'), light.emulsionLomo);
      expect(light.emulsionColor('Lucky SHD 100'), light.emulsionBw);
      expect(light.emulsionColor('未知杂牌卷'), light.emulsionDefault);
      expect(dark.emulsionColor('Ilford HP5 Plus 400'), dark.emulsionBw);
      expect(dark.emulsionColor('Kodak Portra 400'), dark.emulsionKodak);
    });

    test('灯箱 4 档画布背景常量', () {
      expect(FilmVaultTokens.lightboxInk, const Color(0xFF0F1013));
      expect(FilmVaultTokens.lightboxGray18, const Color(0xFF2C2E33));
      expect(FilmVaultTokens.lightboxPureBlack, const Color(0xFF000000));
      expect(FilmVaultTokens.lightboxPaperWhite, const Color(0xFFF3F2EE));
      expect(FilmVaultTokens.lightboxBackdrops.length, 4);
      expect(FilmVaultTokens.lightboxBackdrops.first.color, FilmVaultTokens.lightboxInk);
    });

    test('5 档圆角 / 4 档断点 / 字阶规格', () {
      expect(FilmVaultRadii.rXs, 6.0);
      expect(FilmVaultRadii.rSm, 10.0);
      expect(FilmVaultRadii.rMd, 14.0);
      expect(FilmVaultRadii.rLg, 20.0);
      expect(FilmVaultRadii.rFull, 999.0);
      expect(FilmVaultSpacing.minTouch, 44.0);

      expect(FilmVaultBreakpoints.wideDesktopMin, 1440.0);
      expect(FilmVaultBreakpoints.desktopMin, 1024.0);
      expect(FilmVaultBreakpoints.tabletMin, 600.0);
      expect(FilmVaultBreakpoints.sidebarWideWidth, 232.0);
      expect(FilmVaultBreakpoints.sidebarDesktopWidth, 220.0);
      expect(FilmVaultBreakpoints.railWidth, 72.0);
      expect(FilmVaultBreakpoints.mobileTabBarHeight, 60.0);

      expect(VaultBreakpoint.fromWidth(1440), VaultBreakpoint.wideDesktop);
      expect(VaultBreakpoint.fromWidth(1200), VaultBreakpoint.desktop);
      expect(VaultBreakpoint.fromWidth(800), VaultBreakpoint.tablet);
      expect(VaultBreakpoint.fromWidth(390), VaultBreakpoint.mobile);

      // 字体体系与原型 HTML 1:1：Inter（内嵌）+ JetBrains Mono（内嵌）
      expect(FilmVaultType.sansFamily, 'Inter');
      expect(FilmVaultType.sansFallback, contains('PingFang SC'));
      expect(FilmVaultType.monoFamily, 'JetBrains Mono');
      expect(FilmVaultType.monoFallback, contains('SF Mono'));
      expect(FilmVaultType.monoFallback, contains('PingFang SC'));
      expect(FilmVaultType.displayTitle(desktop: true).fontSize, 24.0);
      expect(FilmVaultType.displayTitle(desktop: false).fontSize, 20.0);
      expect(FilmVaultType.displayTitle(desktop: true).fontWeight, FontWeight.w700);
      expect(FilmVaultType.pageTitle(desktop: true).fontSize, 15.0);
      expect(FilmVaultType.pageTitle(desktop: false).fontSize, 16.0);
      expect(FilmVaultType.pageTitle(desktop: true).fontWeight, FontWeight.w700);
      expect(FilmVaultType.pageTitle(desktop: true).fontFamily, FilmVaultType.sansFamily);
      expect(FilmVaultType.sectionTitle().fontSize, 15.0);
      expect(FilmVaultType.sectionTitle().fontWeight, FontWeight.w700);
      expect(FilmVaultType.cardTitle(desktop: true).fontSize, 14.5);
      expect(FilmVaultType.cardTitle(desktop: false).fontSize, 15.0);
      expect(FilmVaultType.cardTitle(desktop: true).fontWeight, FontWeight.w700);
      expect(FilmVaultType.cardTitle(desktop: true).height, closeTo(20.0 / 14.5, 0.0001));
      expect(FilmVaultType.body(desktop: true).fontSize, 13.5);
      expect(FilmVaultType.body(desktop: false).fontSize, 14.0);
      expect(FilmVaultType.body(desktop: true).fontFamily, FilmVaultType.sansFamily);
      expect(FilmVaultType.caption().fontSize, 12.5);
      expect(FilmVaultType.microMono().fontSize, 11.0);
      expect(FilmVaultType.microMono().fontFamily, FilmVaultType.monoFamily);
      expect(FilmVaultType.microMono().fontWeight, FontWeight.w400);
      expect(FilmVaultType.microMono().fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(FilmVaultType.mono(fontSize: 11.5).fontFamily, FilmVaultType.monoFamily);
      expect(FilmVaultType.mono(fontSize: 11.5).fontFeatures, contains(const FontFeature.tabularFigures()));
      // 搜索框专用字阶：紧凑对称行高 + even 行距 + 强制 strut
      expect(FilmVaultType.searchInput(compact: false).fontSize, 12.5);
      expect(FilmVaultType.searchInput(compact: false).height, 1.25);
      expect(
        FilmVaultType.searchInput(compact: false).leadingDistribution,
        TextLeadingDistribution.even,
      );
      expect(FilmVaultType.searchStrut(compact: false).forceStrutHeight, isTrue);
      expect(FilmVaultType.searchStrut(compact: false).height, 1.25);
    });

    test('Light 卡片柔和扩散阴影；Dark 禁用黑影并改用边框提亮 + 顶部微高光 + Hover 提亮', () {
      const light = FilmVaultTokens.light;
      const dark = FilmVaultTokens.dark;

      final lightDeco = light.cardDecoration();
      expect(lightDeco.color, light.bgSurface);
      expect(lightDeco.boxShadow, isNotEmpty);
      expect(lightDeco.boxShadow, equals(light.cardShadow));
      final lightHover = light.cardDecoration(hovered: true);
      expect(lightHover.boxShadow, equals(light.cardHoverShadow));

      final darkDeco = dark.cardDecoration();
      expect(darkDeco.boxShadow, isNull);
      expect(darkDeco.gradient, isA<LinearGradient>());
      final darkHover = dark.cardDecoration(hovered: true);
      expect(darkHover.boxShadow, isNull);
      final gradient = darkHover.gradient as LinearGradient;
      expect(gradient.colors, contains(const Color(0xFF232731)));
      expect((darkHover.border as Border).top.color, dark.borderCardHover);
    });
  });

  // ---------------------------------------------------------------------------
  // 2. AppTheme 与 ThemeData 注册
  // ---------------------------------------------------------------------------

  group('AppTheme 主题注册', () {
    test('Light / Dark ThemeData 注册唯一 FilmVaultTokens 扩展，零旧暖金', () {
      final light = AppTheme.lightTheme;
      final dark = AppTheme.darkTheme;
      final lt = light.extension<FilmVaultTokens>()!;
      final dt = dark.extension<FilmVaultTokens>()!;
      expect(lt, same(FilmVaultTokens.light));
      expect(dt, same(FilmVaultTokens.dark));
      expect(lt.accentBg, isNot(const Color(0xFFC47A14)));
      expect(dt.accentBg, isNot(const Color(0xFFE59A2B)));
      expect(lt.accentBg, const Color(0xFF2454D6));
      expect(dt.accentBg, const Color(0xFF2E61E6));
      expect(lt.accentSoft, const Color(0x1A2454D6));
      expect(dt.accentSoft, const Color(0x247AA5FF));
      expect(lt.emulsionColor('Kodak Portra 400'), const Color(0xFFE09F1F));
      expect(lt.emulsionColor('Ilford HP5 Plus 400'), const Color(0xFF525866));
      expect(dt.emulsionColor('Ilford HP5 Plus 400'), const Color(0xFF9CA3AF));
      expect(light.scaffoldBackgroundColor, const Color(0xFFF6F5F2));
      expect(dark.scaffoldBackgroundColor, const Color(0xFF121316));
      expect(light.colorScheme.primary, const Color(0xFF2454D6));
      expect(dark.colorScheme.primary, const Color(0xFF2E61E6));
    });
  });

  // ---------------------------------------------------------------------------
  // 3. 6 叶片光圈 Logo
  // ---------------------------------------------------------------------------

  group('ApertureLogo', () {
    Future<ApertureLogoPainter> pumpLogo(
      WidgetTester tester, {
      required bool dark,
      double? size,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Center(
            child: size == null ? const ApertureLogo() : ApertureLogo(size: size),
          ),
        ),
      );
      await tester.pump();
      final customPaint = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('aperture_logo_paint')),
      );
      return customPaint.painter! as ApertureLogoPainter;
    }

    testWidgets('Light：32x32、#1A1C20 底 + #FFFFFF 描边', (tester) async {
      final painter = await pumpLogo(tester, dark: false);
      expect(tester.getSize(find.byType(ApertureLogo)), const Size(32, 32));
      expect(painter.isDark, isFalse);
      expect(painter.backgroundColor, const Color(0xFF1A1C20));
      expect(painter.strokeColor, const Color(0xFFFFFFFF));
      expect(ApertureLogoPainter.bladeSegments.length, 12); // 6 条叶片直线
      expect(painter.shouldRepaint(const ApertureLogoPainter(isDark: true, size: 32)), isTrue);
      expect(painter.shouldRepaint(const ApertureLogoPainter(isDark: false, size: 32)), isFalse);
    });

    testWidgets('Dark：反转为 #F2F4F8 底 + #121316 描边', (tester) async {
      final painter = await pumpLogo(tester, dark: true);
      expect(tester.getSize(find.byType(ApertureLogo)), const Size(32, 32));
      expect(painter.isDark, isTrue);
      expect(painter.backgroundColor, const Color(0xFFF2F4F8));
      expect(painter.strokeColor, const Color(0xFF121316));
    });

    testWidgets('支持自定义 size 等比缩放', (tester) async {
      final painter = await pumpLogo(tester, dark: false, size: 24);
      expect(tester.getSize(find.byType(ApertureLogo)), const Size(24, 24));
      expect(painter.size, 24);
      expect(tester.takeException(), isNull);
    });
  });

  // ---------------------------------------------------------------------------
  // 4. 4 档响应式壳层
  // ---------------------------------------------------------------------------

  group('4 档响应式壳层', () {
    testWidgets('1440 → Wide Desktop 232px 侧栏：品牌 / 3 态计数 / 常用机身 / 统计 / 设置', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);

      final sidebar = find.byKey(const ValueKey('vault_sidebar'));
      expect(sidebar, findsOneWidget);
      expect(tester.getSize(sidebar).width, 232.0);
      expect(find.byKey(const ValueKey('vault_rail')), findsNothing);
      expect(find.byKey(const ValueKey('vault_mobile_tabbar')), findsNothing);

      // 品牌：6 叶片光圈 Logo 32 + FilmVault + 35MM ARCHIVE 副标
      final brandLogo = find.descendant(of: sidebar, matching: find.byType(ApertureLogo));
      expect(brandLogo, findsOneWidget);
      expect(tester.getSize(brandLogo), const Size(32, 32));
      expect(find.descendant(of: sidebar, matching: find.text('FilmVault')), findsOneWidget);
      expect(find.descendant(of: sidebar, matching: find.text('35MM ARCHIVE')), findsOneWidget);

      // 「胶卷状态」分组：全部/拍摄中/已冲洗 同级平齐（无二次缩进，无「已归档」）
      expect(find.descendant(of: sidebar, matching: find.text('胶卷状态')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_nav_rolls')), matching: find.text('全部')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_nav_rolls')), matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_status_shooting')), matching: find.text('拍摄中')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_status_shooting')), matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_status_developed')), matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('vault_status_archived')), findsNothing);
      expect(find.descendant(of: sidebar, matching: find.text('已归档')), findsNothing);
      // 3 项严格同级左对齐
      final allLeft = tester.getRect(find.byKey(const ValueKey('vault_nav_rolls'))).left;
      expect(tester.getRect(find.byKey(const ValueKey('vault_status_shooting'))).left, allLeft);
      expect(tester.getRect(find.byKey(const ValueKey('vault_status_developed'))).left, allLeft);

      // 常用机身分组 + 右侧「管理 N」入口（保留 vault_nav_cameras Key 与真实管理功能）
      expect(find.descendant(of: sidebar, matching: find.text('常用机身')), findsOneWidget);
      expect(find.byKey(const ValueKey('vault_nav_cameras')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_nav_cameras')), matching: find.text('管理')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('vault_camera_filter_cam_nikon')), findsOneWidget);
      expect(find.byKey(const ValueKey('vault_camera_filter_cam_leica')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('vault_camera_filter_cam_nikon')),
          matching: find.byIcon(Icons.photo_camera_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_camera_filter_cam_nikon')), matching: find.text('Nikon F3HP')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('vault_camera_filter_cam_nikon')), matching: find.text('1')),
        findsOneWidget,
      );

      // 底部已移除「已入库底片」统计与进度条，仅保留清爽「设置」入口
      expect(find.descendant(of: sidebar, matching: find.text('已入库底片')), findsNothing);
      expect(find.byKey(const ValueKey('vault_sidebar_stats')), findsNothing);
      expect(find.byKey(const ValueKey('vault_sidebar_progress')), findsNothing);
      expect(find.byKey(const ValueKey('vault_sidebar_settings')), findsOneWidget);

      // 顶栏：320 搜索胶囊 + 主操作按钮（光学钴蓝）
      expect(find.byKey(const ValueKey('vault_search_field')), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('vault_search_box'))).width, 320.0);
      expect(find.text('新建胶卷'), findsOneWidget);
      final primary = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey('vault_primary_button')),
      );
      expect(
        primary.style!.backgroundColor!.resolve(<WidgetState>{}),
        FilmVaultTokens.light.accentBg,
      );
      expect(
        primary.style!.backgroundColor!.resolve({WidgetState.pressed}),
        FilmVaultTokens.light.accentBgHover,
      );
    });

    testWidgets('1200 → Desktop 220px 侧栏', (tester) async {
      await pumpHome(tester, size: const Size(1200, 800));
      expect(tester.takeException(), isNull);
      final sidebar = find.byKey(const ValueKey('vault_sidebar'));
      expect(sidebar, findsOneWidget);
      expect(tester.getSize(sidebar).width, 220.0);
      expect(find.byKey(const ValueKey('vault_rail')), findsNothing);
      expect(find.byKey(const ValueKey('vault_mobile_tabbar')), findsNothing);
    });

    testWidgets('800 → Tablet 72px 导览轨（tooltip 导航，无完整侧栏）', (tester) async {
      await pumpHome(tester, size: const Size(800, 900));
      expect(tester.takeException(), isNull);
      final rail = find.byKey(const ValueKey('vault_rail'));
      expect(rail, findsOneWidget);
      expect(tester.getSize(rail).width, 72.0);
      expect(find.byKey(const ValueKey('vault_sidebar')), findsNothing);
      expect(find.byKey(const ValueKey('vault_mobile_tabbar')), findsNothing);
      expect(find.byTooltip('胶卷档案'), findsOneWidget);
      expect(find.byTooltip('相机机身'), findsOneWidget);
      expect(find.byTooltip('设置'), findsOneWidget);
      // 顶栏仍为单层：主按钮带文字
      expect(find.text('新建胶卷'), findsOneWidget);

      // 点击导览轨切到相机机身
      await tester.tap(find.byTooltip('相机机身'));
      await tester.pumpAndSettle();
      expect(find.text('添加相机'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('390 → Mobile：底部 60px + SafeArea 3 Tab，顶部 2 层，无侧栏/导览轨', (tester) async {
      await pumpHome(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('vault_sidebar')), findsNothing);
      expect(find.byKey(const ValueKey('vault_rail')), findsNothing);

      final tabbar = find.byKey(const ValueKey('vault_mobile_tabbar'));
      expect(tabbar, findsOneWidget);
      expect(tester.getSize(tabbar).height, 60.0);
      expect(find.descendant(of: tabbar, matching: find.text('胶卷')), findsOneWidget);
      expect(find.descendant(of: tabbar, matching: find.text('相机')), findsOneWidget);
      expect(find.descendant(of: tabbar, matching: find.text('设置')), findsOneWidget);

      // 顶栏：Logo + 标题 + 搜索按钮 + 新建按钮
      expect(find.byType(ApertureLogo), findsOneWidget);
      expect(find.byTooltip('打开新卷'), findsOneWidget);
      expect(find.byTooltip('搜索胶卷或相机'), findsOneWidget);
      expect(find.text('新建胶卷'), findsNothing);

      // 底栏切到相机 Tab
      await tester.tap(find.byKey(const ValueKey('vault_tab_cameras')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('添加相机'), findsOneWidget);
      expect(find.text('相机机身'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('vault_tab_rolls')));
      await tester.pumpAndSettle();
      expect(find.text('胶卷档案'), findsOneWidget);
    });

    testWidgets('Dark 主题下壳层使用 Dark Token 画布底色', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900), dark: true);
      expect(tester.takeException(), isNull);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, FilmVaultTokens.dark.bgCanvas);
      final sidebar = tester.widget<Container>(find.byKey(const ValueKey('vault_sidebar')));
      final deco = sidebar.decoration! as BoxDecoration;
      expect(deco.color, FilmVaultTokens.dark.bgSidebar);
    });
  });

  // ---------------------------------------------------------------------------
  // 5. 两态筛选 / 视图切换 / 侧栏交互 / 快捷键
  // ---------------------------------------------------------------------------

  group('首页筛选与交互', () {
    Finder inSegmented(String text) => find.descendant(
          of: find.byKey(const ValueKey('roll_status_segmented_control')),
          matching: find.text(text),
        );

    testWidgets('桌面完整 3 态筛选（全部/拍摄中/已冲洗）+ 实时计数，无「已归档」', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);
      expect(inSegmented('全部'), findsOneWidget);
      expect(inSegmented('拍摄中'), findsOneWidget);
      expect(inSegmented('已冲洗'), findsOneWidget);
      expect(inSegmented('已归档'), findsNothing);
      expect(inSegmented('2'), findsOneWidget); // 全部
      expect(inSegmented('1'), findsNWidgets(2)); // 两态各 1

      // 点击「拍摄中」筛选
      await tester.tap(inSegmented('拍摄中'));
      await tester.pumpAndSettle();
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsNothing);

      // 点击「已冲洗」筛选
      await tester.tap(inSegmented('已冲洗'));
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);

      // 回到全部
      await tester.tap(inSegmented('全部'));
      await tester.pumpAndSettle();
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
    });

    testWidgets('视图切换默认「画册分组」，可切换「时间轴」，无旧文案「分组显示/混排」', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900));
      expect(find.text('分组显示'), findsNothing);
      expect(find.text('混排'), findsNothing);
      expect(find.text('画册分组'), findsOneWidget);
      expect(find.text('时间轴'), findsOneWidget);

      // 默认画册分组
      expect(find.byKey(const ValueKey('rolls_view_grouped')), findsOneWidget);
      expect(find.byKey(const ValueKey('rolls_view_timeline')), findsNothing);

      await tester.tap(find.text('时间轴'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rolls_view_timeline')), findsOneWidget);
      expect(find.byKey(const ValueKey('rolls_view_grouped')), findsNothing);
      // 卡片数据保持可见（0 张胶卷渲染为排印封面卡：封面与信息区各出现一次）
      expect(find.text('Kodak Gold 200'), findsWidgets);

      await tester.tap(find.text('画册分组'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rolls_view_grouped')), findsOneWidget);
    });

    testWidgets('侧栏两态直达与常用机身快捷过滤（再点取消）', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900));

      // 两态直达：已冲洗
      await tester.tap(find.byKey(const ValueKey('vault_status_developed')));
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);

      // 两态直达：拍摄中
      await tester.tap(find.byKey(const ValueKey('vault_status_shooting')));
      await tester.pumpAndSettle();
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsNothing);

      // 回到胶卷档案（全部）
      await tester.tap(find.byKey(const ValueKey('vault_nav_rolls')));
      await tester.pumpAndSettle();
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);

      // 常用机身过滤：Nikon F3HP → 1 卷
      await tester.tap(find.byKey(const ValueKey('vault_camera_filter_cam_nikon')));
      await tester.pumpAndSettle();
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsNothing);
      expect(find.byKey(const ValueKey('vault_camera_filter_pill')), findsOneWidget);

      // 再点一次取消过滤
      await tester.tap(find.byKey(const ValueKey('vault_camera_filter_cam_nikon')));
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.byKey(const ValueKey('vault_camera_filter_pill')), findsNothing);
    });

    testWidgets('Ctrl+K 快捷键聚焦搜索框', (tester) async {
      await pumpHome(tester, size: const Size(1200, 800));
      final fieldFinder = find.byKey(const ValueKey('vault_search_field'));
      expect(fieldFinder, findsOneWidget);
      expect(tester.widget<TextField>(fieldFinder).focusNode!.hasFocus, isFalse);
      expect(find.byKey(const ValueKey('vault_search_kbd')), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      await tester.pump();

      expect(tester.widget<TextField>(fieldFinder).focusNode!.hasFocus, isTrue);
    });

    testWidgets('移动端 3 态筛选与「画册分组 / 时间轴」切换可用且无溢出', (tester) async {
      await pumpHome(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      expect(inSegmented('全部'), findsOneWidget);
      expect(inSegmented('拍摄中'), findsOneWidget);
      expect(inSegmented('已冲洗'), findsOneWidget);
      expect(inSegmented('已归档'), findsNothing);
      expect(find.text('共 2 卷胶卷'), findsOneWidget);
      expect(find.text('画册分组'), findsOneWidget);
      expect(find.text('时间轴'), findsOneWidget);

      await tester.tap(find.text('时间轴'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rolls_view_timeline')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(inSegmented('已冲洗'));
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(find.text('共 1 卷胶卷'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
