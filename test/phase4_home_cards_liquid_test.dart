import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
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
import 'package:film_vault/widgets/camera_card.dart';
import 'package:film_vault/widgets/film_card.dart';
import 'package:film_vault/widgets/film_image.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';
import 'package:film_vault/widgets/vault_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase4_home_test_');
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

  // ---------------------------------------------------------------------------
  // 测试数据与工具
  // ---------------------------------------------------------------------------

  final now = DateTime(2026, 12, 20);

  FilmRoll buildRoll(
    String id, {
    String? stock,
    int photos = 0,
    RollStatus status = RollStatus.shooting,
    String cameraModel = 'Nikon F3HP',
    String? cameraId,
    int dayOffset = 0,
  }) {
    final date = now.subtract(Duration(days: dayOffset));
    return FilmRoll(
      id: id,
      filmStock: stock ?? 'Kodak Gold 200',
      formatId: '135_full',
      startDate: date,
      endLocation: '东京',
      cameraId: cameraId,
      cameraModel: cameraModel,
      status: status,
      createdAt: date,
      updatedAt: date,
      photos: [
        for (var i = 1; i <= photos; i++)
          FilmPhoto(
            id: '${id}_p$i',
            rollId: id,
            filePath: '/tmp/${id}_p$i.jpg',
            fileName: '${id}_p$i.jpg',
            frameNumber: i,
            importedAt: date,
          ),
      ],
    );
  }

  final defaultRolls = [
    buildRoll('r1', stock: 'Kodak Gold 200', photos: 1, dayOffset: 0),
    buildRoll(
      'r2',
      stock: 'Ilford HP5 Plus 400',
      photos: 1,
      status: RollStatus.developed,
      cameraModel: 'Leica M6',
      dayOffset: 1,
    ),
    buildRoll(
      'r3',
      stock: 'Fuji C200',
      photos: 0,
      status: RollStatus.developed,
      cameraModel: 'Leica M6',
      dayOffset: 2,
    ),
    buildRoll('r4', stock: 'Kodak Portra 400', photos: 0, dayOffset: 3),
  ];

  final defaultCameras = [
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

  Finder byKey(String key) => find.byKey(ValueKey(key));

  int countBackdropFilters(WidgetTester tester) =>
      find.byType(BackdropFilter).evaluate().length;

  /// 严格遍历整棵元素树，返回 BackdropFilter 的最大嵌套深度：
  /// 0 = 全页无模糊；1 = 存在真实模糊但零嵌套（禁止 2 层及以上嵌套）。
  int maxBackdropDepth(WidgetTester tester) {
    var maxDepth = 0;
    void visit(Element element, int depth) {
      var next = depth;
      if (element.widget is BackdropFilter) {
        next = depth + 1;
        if (next > maxDepth) maxDepth = next;
      }
      element.visitChildren((child) => visit(child, next));
    }

    visit(tester.element(find.byType(MaterialApp)), 0);
    return maxDepth;
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    required ThemeStyle style,
    bool dark = false,
    double textScale = 1.0,
    List<FilmRoll>? rolls,
    List<UserCamera>? cameras,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 先卸载旧树，确保同一用例内多次 pump 时 Navigator / 路由完全重建
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls(rolls ?? defaultRolls);
      await storageService.saveCameras(cameras ?? defaultCameras);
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
          theme: AppTheme.themeFor(
            style,
            dark ? Brightness.dark : Brightness.light,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 将鼠标移入 [location] 触发 Hover；结束后必须调用 [leaveHover]。
  Future<TestGesture> hoverAt(WidgetTester tester, Offset location) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await tester.pump();
    await gesture.moveTo(location);
    await tester.pumpAndSettle();
    return gesture;
  }

  Future<void> leaveHover(WidgetTester tester, TestGesture gesture) async {
    await gesture.moveTo(const Offset(5, 5));
    await tester.pumpAndSettle();
    await gesture.removePointer();
    await tester.pump();
  }

  /// 在 [root] 子树中读取所有指定类型的 Widget
  List<T> widgetsIn<T extends Widget>(WidgetTester tester, Finder root) {
    return tester
        .widgetList<T>(find.descendant(of: root, matching: find.byType(T)))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // 1. Liquid Glass 桌面首页结构
  // ---------------------------------------------------------------------------

  group('1. Liquid Glass 桌面首页（1440×900）', () {
    testWidgets(
        '透明 Scaffold、顶部渐隐 IgnorePointer、搜索胶囊 T2 r999 h38、分段筛选轨道 T2 r999 p4、实色胶囊主按钮、模糊=3 且零嵌套',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.light,
      );

      // Scaffold 透明，让外层 VaultShell 的 AmbientCanvas(1.0) 透出
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, Colors.transparent);
      expect(scaffold.extendBody, isFalse);
      expect(find.byType(AmbientCanvas), findsOneWidget);
      expect(
        tester.widget<AmbientCanvas>(find.byType(AmbientCanvas)).intensity,
        1.0,
      );

      // 顶部渐隐遮罩：IgnorePointer + bgCanvas 0.92 → 0.65@55% → 0，零模糊
      final fadeFinder = byKey('vault_top_fade');
      expect(fadeFinder, findsOneWidget);
      expect(
        find.ancestor(of: fadeFinder, matching: find.byType(IgnorePointer)),
        findsWidgets,
      );
      final fade = tester.widget<Container>(fadeFinder);
      final fadeGrad =
          (fade.decoration! as BoxDecoration).gradient! as LinearGradient;
      expect(fadeGrad.colors.first, t.bgCanvas.withValues(alpha: 0.92));
      expect(fadeGrad.colors[1], t.bgCanvas.withValues(alpha: 0.65));
      expect(fadeGrad.colors.last.a, 0.0);
      expect(fadeGrad.stops, const [0.0, 0.55, 1.0]);
      expect(
        find.descendant(of: fadeFinder, matching: find.byType(BackdropFilter)),
        findsNothing,
      );

      // 悬浮搜索胶囊：T2 pill / r999 / 320×38，仍是原 vault_search_field
      final searchIslandFinder = byKey('vault_search_island');
      final searchIsland = tester.widget<GlassSurface>(searchIslandFinder);
      expect(searchIsland.tier, GlassTier.pill);
      expect(searchIsland.borderRadius, BorderRadius.circular(999));
      expect(
        tester.getSize(searchIslandFinder),
        const Size(320, 38),
      );
      expect(tester.getSize(byKey('vault_search_box')).height, 38.0);
      expect(byKey('vault_search_field'), findsOneWidget);
      expect(byKey('vault_search_kbd'), findsOneWidget);
      // 搜索框不在硬切通栏顶栏里，而是 Stack 顶部浮岛（Positioned 内）
      expect(
        find.ancestor(of: searchIslandFinder, matching: find.byType(Positioned)),
        findsWidgets,
      );

      // 分段筛选轨道：整条 T2 玻璃胶囊（r999 / 内距 4px / 高 38）
      final trackFinder = byKey('vault_filter_track');
      final track = tester.widget<GlassSurface>(trackFinder);
      expect(track.tier, GlassTier.pill);
      expect(track.borderRadius, BorderRadius.circular(999));
      expect(track.padding, const EdgeInsets.all(4));
      expect(tester.getSize(trackFinder).height, 38.0);
      expect(
        find.descendant(
          of: trackFinder,
          matching: byKey('roll_status_segmented_control'),
        ),
        findsOneWidget,
      );
      // 高亮为独立 T0 滑块胶囊（浅色 #EBFFFFFF + 柔影，240ms + Cubic(0.22,1,0.36,1)），
      // 选项自身仅保留透明点击层；内部零二次模糊
      final sliderFinder = byKey('roll_status_slider');
      final sliderPositioned = tester.widget<AnimatedPositioned>(sliderFinder);
      expect(sliderPositioned.duration, const Duration(milliseconds: 240));
      final sliderCurve = sliderPositioned.curve;
      expect(sliderCurve, isA<Cubic>());
      final cubic = sliderCurve as Cubic;
      expect(cubic.a, 0.22);
      expect(cubic.b, 1.0);
      expect(cubic.c, 0.36);
      expect(cubic.d, 1.0);
      final allDeco = tester
          .widget<DecoratedBox>(
            find.descendant(
              of: sliderFinder,
              matching: find.byType(DecoratedBox),
            ),
          )
          .decoration as BoxDecoration;
      expect(allDeco.color, const Color(0xEBFFFFFF));
      expect(allDeco.borderRadius, BorderRadius.circular(999));
      expect(allDeco.boxShadow, isNotEmpty);
      expect(allDeco.gradient, isNull);
      expect(
        tester.widget<Material>(byKey('roll_filter_pill_all')).color,
        Colors.transparent,
      );
      expect(
        tester.widget<Material>(byKey('roll_filter_pill_shooting')).color,
        Colors.transparent,
      );
      // 初始滑块与「全部」选项矩形重合
      Rect rectOf(Finder f) => tester.getRect(f);
      expect(rectOf(sliderFinder).left, closeTo(rectOf(byKey('roll_filter_pill_all')).left, 0.01));
      expect(rectOf(sliderFinder).width, closeTo(rectOf(byKey('roll_filter_pill_all')).width, 0.01));
      expect(rectOf(sliderFinder).height, closeTo(rectOf(byKey('roll_filter_pill_all')).height, 0.01));
      expect(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 点击筛选胶囊：滑块从「全部」平移至「已冲洗」，中段位置严格介于两端之间
      final allRect = rectOf(byKey('roll_filter_pill_all'));
      final developedRect = rectOf(byKey('roll_filter_pill_developed'));
      await tester.tap(byKey('roll_filter_pill_developed'));
      await tester.pump(); // 重建帧 + PostFrame 测量落位新目标
      await tester.pump(const Duration(milliseconds: 60));
      final midRect = rectOf(sliderFinder);
      expect(midRect.left, greaterThan(allRect.left + 0.5));
      expect(midRect.left, lessThan(developedRect.left - 0.5));
      expect(midRect.width, greaterThan(allRect.width + 0.5));
      expect(midRect.width, lessThan(developedRect.width - 0.5));
      await tester.pumpAndSettle();
      final settledRect = rectOf(sliderFinder);
      expect(settledRect.left, closeTo(developedRect.left, 0.01));
      expect(settledRect.width, closeTo(developedRect.width, 0.01));
      expect(settledRect.height, closeTo(developedRect.height, 0.01));
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      await tester.tap(byKey('roll_filter_pill_all'));
      await tester.pumpAndSettle();
      expect(rectOf(sliderFinder).left, closeTo(allRect.left, 0.01));
      expect(find.text('Kodak Gold 200'), findsOneWidget);

      // 主操作按钮：实色 accentBg 全圆角胶囊 + 顶部柔光 0→45%（白 22%→0）+ 1px 白 35% 内镜面环
      final primaryFinder = byKey('vault_primary_button');
      expect(primaryFinder, findsOneWidget);
      expect(
        find.descendant(of: primaryFinder, matching: find.text('新建胶卷')),
        findsOneWidget,
      );
      final accentBox = widgetsIn<Container>(tester, primaryFinder).firstWhere(
        (c) =>
            c.decoration is BoxDecoration &&
            (c.decoration! as BoxDecoration).color == t.accentBg,
      );
      final primaryDeco = accentBox.decoration! as BoxDecoration;
      expect(primaryDeco.borderRadius, BorderRadius.circular(999));
      expect(primaryDeco.boxShadow, isNotEmpty);
      final sheenBox = widgetsIn<DecoratedBox>(tester, primaryFinder).firstWhere(
        (w) =>
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).gradient is LinearGradient,
      );
      final sheenGrad =
          (sheenBox.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(sheenGrad.colors.first, Colors.white.withValues(alpha: 0.22));
      expect(sheenGrad.colors.last.a, 0.0);
      expect(sheenGrad.stops, const [0.0, 0.45]);
      final ringPaint = widgetsIn<CustomPaint>(tester, primaryFinder).firstWhere(
        (c) => c.foregroundPainter is SpecularRimPainter,
      );
      final ring = ringPaint.foregroundPainter! as SpecularRimPainter;
      expect(ring.rimWidth, 1.0);
      expect(ring.rimColors, [
        Colors.white.withValues(alpha: 0.35),
        Colors.white.withValues(alpha: 0.35),
      ]);
      expect(ring.borderRadius, BorderRadius.circular(999));

      // 按压缩放反馈（0.96 → 回弹 1.0），取消手势不触发创建
      final press = await tester.startGesture(tester.getCenter(primaryFinder));
      await tester.pump(const Duration(milliseconds: 120));
      final pressedScale = widgetsIn<AnimatedScale>(
        tester,
        primaryFinder,
      ).first;
      expect(pressedScale.scale, 0.96);
      await press.cancel();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        widgetsIn<AnimatedScale>(tester, primaryFinder).first.scale,
        1.0,
      );

      // 模糊预算：侧栏 + 搜索胶囊 + 筛选轨道 = 3（≤4），整页零嵌套
      expect(countBackdropFilters(tester), 3);
      expect(countBackdropFilters(tester), lessThanOrEqualTo(4));
      expect(maxBackdropDepth(tester), 1);
      // 卡片内部严格 0 个 BackdropFilter
      expect(
        find.descendant(
          of: find.byType(FilmCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 点击主按钮可正常唤起新建胶卷弹窗
      await tester.tap(primaryFinder);
      await tester.pumpAndSettle();
      expect(byKey('new_roll_dialog'), findsOneWidget);
    });

    testWidgets('Liquid 800 平板（导览轨）：模糊=导览轨+搜索+筛选=3，浮岛下移 154，筛选条含计数/视图切换/排序', (tester) async {
      await pumpHome(
        tester,
        size: const Size(800, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      expect(byKey('vault_rail'), findsOneWidget);
      expect(byKey('vault_sidebar'), findsNothing);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
      expect(tester.getSize(byKey('vault_search_island')).height, 38.0);
      expect(find.text('共 4 卷胶卷'), findsOneWidget);
      expect(byKey('roll_view_mode_switch'), findsOneWidget);

      final slivers = tester
          .widget<CustomScrollView>(byKey('rolls_view_grouped'))
          .slivers;
      expect(
        ((slivers.first as SliverToBoxAdapter).child! as SizedBox).height,
        154.0,
      );
      final firstCardTop = tester.getTopLeft(find.byType(FilmCard).first).dy;
      expect(
        firstCardTop,
        greaterThanOrEqualTo(tester.getRect(byKey('vault_filter_track')).bottom),
      );

      // 视图切换与排序在液态玻璃下仍可用
      await tester.tap(byKey('roll_view_mode_timeline'));
      await tester.pumpAndSettle();
      expect(byKey('rolls_view_timeline'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 3);
    });

    testWidgets('滚动列表从 y=0 全幅穿透：首屏卡片在浮岛下方，滚动后卡片进入搜索胶囊下方', (tester) async {
      final manyRolls = [
        for (var i = 0; i < 16; i++)
          buildRoll(
            'm$i',
            stock: 'Kodak Gold 200',
            photos: 1,
            dayOffset: i,
          ),
      ];
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        rolls: manyRolls,
      );
      expect(tester.takeException(), isNull);

      final scrollFinder = byKey('rolls_view_grouped');
      final scrollRect = tester.getRect(scrollFinder);
      expect(scrollRect.top, 0.0);
      expect(scrollRect.bottom, 900.0);
      expect(scrollRect.left, 232.0); // 侧栏右侧即内容区

      // 首屏：首张卡片位于顶部浮岛（筛选轨道底边）下方
      final islandBottom = tester.getRect(byKey('vault_filter_track')).bottom;
      expect(islandBottom, 110.0 - 12.0); // 12 + 38 + 10 + 38
      final initialTop = tester.getTopLeft(find.byType(FilmCard).first).dy;
      expect(initialTop, greaterThanOrEqualTo(islandBottom));

      // 向上拖动 150px：列表仍铺满 y=0..900，卡片滚入浮岛/搜索胶囊下方（穿透）
      await tester.drag(scrollFinder, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(tester.getRect(scrollFinder).top, 0.0);
      final afterTop = tester.getTopLeft(find.byType(FilmCard).first).dy;
      expect(afterTop, lessThan(initialTop - 100));
      expect(afterTop, lessThan(0.0));
      final searchBottom = tester.getRect(byKey('vault_search_island')).bottom;
      final cardBottom =
          tester.getRect(find.byType(FilmCard).first).bottom;
      expect(cardBottom, greaterThan(searchBottom));

      // 穿透滚动后搜索胶囊仍正常可交互
      await tester.tap(byKey('vault_search_field'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(byKey('vault_search_field')).focusNode!.hasFocus,
        isTrue,
      );
      // 聚焦后仍只有 3 个 BackdropFilter 且零嵌套
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
    });
  });

  // ---------------------------------------------------------------------------
  // 2. Liquid Glass 移动端首页结构
  // ---------------------------------------------------------------------------

  group('2. Liquid Glass 移动端首页（390×844）', () {
    testWidgets(
        'extendBody、悬浮 Dock + 搜索胶囊 44 + 分段轨道 44、44dp 圆形主按钮、模糊=Dock+搜索+筛选=3 且零嵌套、底部留白 96',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, Colors.transparent);
      expect(scaffold.extendBody, isTrue);
      expect(find.byType(AmbientCanvas), findsOneWidget);
      expect(
        tester.widget<AmbientCanvas>(find.byType(AmbientCanvas)).intensity,
        1.0,
      );

      // 悬浮 Dock 位于底部安全区上方 14px（内容滚过其下方）
      final dockRect = tester.getRect(byKey('vault_mobile_tabbar'));
      expect(dockRect.height, 60.0);
      expect(dockRect.bottom, 844.0 - 14.0);

      // 搜索胶囊：全宽 358×44，T2 pill r999；移动端常显且不自动抢焦点
      final searchIslandFinder = byKey('vault_search_island');
      final searchIsland = tester.widget<GlassSurface>(searchIslandFinder);
      expect(searchIsland.tier, GlassTier.pill);
      expect(searchIsland.borderRadius, BorderRadius.circular(999));
      expect(tester.getSize(searchIslandFinder), const Size(358, 44));
      expect(tester.getRect(searchIslandFinder).left, 16.0);
      final field = tester.widget<TextField>(byKey('vault_search_field'));
      expect(field.focusNode!.hasFocus, isFalse);
      expect(find.byTooltip('搜索胶卷或相机'), findsNothing);

      // 分段筛选轨道：全宽 358×44，T2 pill r999 内距 4，横向可滚动
      final trackFinder = byKey('vault_filter_track');
      final track = tester.widget<GlassSurface>(trackFinder);
      expect(track.tier, GlassTier.pill);
      expect(track.borderRadius, BorderRadius.circular(999));
      expect(track.padding, const EdgeInsets.all(4));
      expect(tester.getSize(trackFinder), const Size(358, 44));
      final scroller = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: trackFinder,
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scroller.scrollDirection, Axis.horizontal);
      expect(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 移动端主按钮：44×44 圆形实色胶囊 + 顶部柔光 + 镜面环，无桌面文字按钮
      final createBtn = byKey('vault_mobile_create_button');
      expect(createBtn, findsOneWidget);
      expect(tester.getSize(createBtn), const Size(44, 44));
      expect(find.byTooltip('打开新卷'), findsOneWidget);
      expect(find.text('新建胶卷'), findsNothing);
      expect(find.text('胶卷档案'), findsOneWidget);
      expect(byKey('vault_topbar_title'), findsOneWidget);
      expect(byKey('vault_topbar_count'), findsOneWidget);

      // 模糊预算：Dock + 搜索 + 筛选轨道 = 3（≤3），整页零嵌套
      expect(countBackdropFilters(tester), 3);
      expect(countBackdropFilters(tester), lessThanOrEqualTo(3));
      expect(maxBackdropDepth(tester), 1);
      expect(
        find.descendant(
          of: find.byType(FilmCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 滚动列表铺满整屏（0..844），首部留出浮岛高度 212，底部留出 24 + 96 = 120
      final scrollFinder = byKey('rolls_view_grouped');
      final scrollRect = tester.getRect(scrollFinder);
      expect(scrollRect.top, 0.0);
      expect(scrollRect.bottom, 844.0);
      final slivers = tester.widget<CustomScrollView>(scrollFinder).slivers;
      expect(
        ((slivers.first as SliverToBoxAdapter).child! as SizedBox).height,
        212.0,
      );
      expect(
        ((slivers.last as SliverToBoxAdapter).child! as SizedBox).height,
        24.0 + 96.0,
      );
      final ctx = tester.element(find.byType(Scaffold).first);
      expect(VaultMobileTabBar.contentBottomInset(ctx), 96.0);
      expect(VaultMobileTabBar.liquidDockBottomInset(ctx), 96.0);

      // 首张卡片位于浮岛下方
      final firstCardTop = tester.getTopLeft(find.byType(FilmCard).first).dy;
      expect(
        firstCardTop,
        greaterThanOrEqualTo(tester.getRect(trackFinder).bottom),
      );

      // 滚到底部：末张卡片完整停在 Dock 上方（底部留白 120 - Dock 60 - 间距 14 - 呼吸 22 生效）
      await tester.drag(scrollFinder, const Offset(0, -3000));
      await tester.pumpAndSettle();
      final dockTop = tester.getRect(byKey('vault_mobile_tabbar')).top;
      final lastCardBottom = tester.getRect(find.byType(FilmCard).last).bottom;
      expect(lastCardBottom, lessThan(dockTop - 20));
      expect(tester.takeException(), isNull);

      // 移动端两态筛选切换正常（无「已归档」项）
      expect(byKey('roll_filter_pill_archived'), findsNothing);
      await tester.tap(byKey('roll_filter_pill_developed'));
      await tester.pumpAndSettle();
      expect(find.text('Fuji C200'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('切到相机 Tab：模糊=Dock+搜索=2（无筛选轨道），CameraCard 内部 0 个 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      await tester.tap(byKey('vault_tab_cameras'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(CameraCard), findsWidgets);
      expect(byKey('vault_filter_track'), findsNothing);
      expect(byKey('vault_mobile_create_button'), findsOneWidget);
      expect(find.byTooltip('添加相机'), findsOneWidget);
      expect(find.text('相机机身'), findsOneWidget);
      expect(countBackdropFilters(tester), 2);
      expect(countBackdropFilters(tester), lessThanOrEqualTo(3));
      expect(maxBackdropDepth(tester), 1);
      expect(
        find.descendant(
          of: find.byType(CameraCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 无筛选条时首部留白为 114（10 + 44 + 8 + 44 + 8），底部 20 + 96
      final slivers = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .slivers;
      expect(
        ((slivers.first as SliverToBoxAdapter).child! as SizedBox).height,
        114.0,
      );
      expect(
        ((slivers.last as SliverToBoxAdapter).child! as SizedBox).height,
        20.0 + 96.0,
      );
    });
  });

  // ---------------------------------------------------------------------------
  // 3. Liquid 桌面相机 Tab 与深色
  // ---------------------------------------------------------------------------

  group('3. Liquid Glass 桌面相机 Tab 与深色', () {
    testWidgets('深色 1440 切相机机身：模糊=侧栏+搜索=2，CameraCard 深色 T0 渐变 r19 + 深色棱边（无外廓），悬停上浮 2px', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.dark,
      );
      expect(countBackdropFilters(tester), 3);

      await tester.tap(byKey('vault_nav_cameras'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(CameraCard), findsWidgets);
      expect(byKey('vault_filter_track'), findsNothing);
      expect(find.text('添加相机'), findsOneWidget);

      expect(countBackdropFilters(tester), 2);
      expect(countBackdropFilters(tester), lessThanOrEqualTo(4));
      expect(maxBackdropDepth(tester), 1);
      expect(
        find.descendant(
          of: find.byType(CameraCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      final camFinder = byKey('camera_card_cam_nikon');
      final cam = tester.widget<AnimatedContainer>(camFinder);
      expect(cam.duration, const Duration(milliseconds: 160));
      expect(cam.curve, Curves.easeOutCubic);
      expect(cam.clipBehavior, Clip.none);
      final deco = cam.decoration! as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(19));
      expect(deco.color, isNull);
      expect(deco.border, isNull);
      expect(deco.gradient, isNull);
      expect(deco.boxShadow, t.glass.cardShadow);
      final clip = cam.child! as ClipRRect;
      expect(clip.borderRadius, BorderRadius.circular(19));
      expect(clip.clipBehavior, Clip.antiAlias);
      final fillDeco = tester
          .widget<DecoratedBox>(byKey('camera_card_fill_cam_nikon'))
          .decoration as BoxDecoration;
      final grad = fillDeco.gradient! as LinearGradient;
      expect(grad.colors, [t.glass.cardFillStart, t.glass.cardFillEnd]);

      final rim = tester
          .widget<CustomPaint>(byKey('camera_card_rim_cam_nikon'))
          .foregroundPainter! as SpecularRimPainter;
      expect(rim.borderRadius, BorderRadius.circular(19));
      expect(rim.rimColors, t.glass.rimColors);
      expect(rim.rimStops, t.glass.rimStops);
      expect(rim.rimWidth, 1.0);
      expect(rim.outlineColor, const Color(0x16FFFFFF));
      expect(rim.outlineWidth, 0.5);
      expect(
        SpecularRimPainter.rimInsetFor(
          rimWidth: rim.rimWidth,
          outlineWidth: rim.outlineWidth,
          outlineColor: rim.outlineColor,
        ),
        1.0,
      );

      // 顶部柔光位于内容之下：不包裹底片缩略图
      final sheenFinder = byKey('camera_card_sheen_cam_nikon');
      expect(sheenFinder, findsOneWidget);
      expect(
        find.descendant(of: sheenFinder, matching: find.byType(FilmImage)),
        findsNothing,
      );

      // 悬停：translateY(-2px) + 悬停阴影
      final hover = await hoverAt(tester, tester.getCenter(camFinder));
      final hovered = tester.widget<AnimatedContainer>(camFinder);
      expect(hovered.transform!.storage[13], -2.0);
      final hoveredDeco = hovered.decoration! as BoxDecoration;
      expect(hoveredDeco.boxShadow, t.glass.cardHoverShadow);
      expect(hoveredDeco.border, isNull);
      await leaveHover(tester, hover);
      expect(
        tester.widget<AnimatedContainer>(camFinder).transform!.storage[13],
        0.0,
      );
    });
  });

  // ---------------------------------------------------------------------------
  // 4. Liquid 卡片（FilmCard / CameraCard）：零 BackdropFilter、棱边、柔光、封面原色
  // ---------------------------------------------------------------------------

  group('4. Liquid Glass 胶卷卡片（FilmCard）', () {
    testWidgets('1440：T0 r19 155° 渐变 + 135° 棱边/0.75 外廓 + 柔光在封面之下 + 封面原色零覆盖 + 160ms 悬停', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.light,
      );

      final cardFinder = byKey('film_card_r1');
      final card = tester.widget<AnimatedContainer>(cardFinder);
      expect(card.duration, const Duration(milliseconds: 160));
      expect(card.curve, Curves.easeOutCubic);
      // 无溢角分层：外层 AnimatedContainer 无 border / color / clipBehavior
      expect(card.clipBehavior, Clip.none);
      final deco = card.decoration! as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(19));
      expect(deco.color, isNull);
      expect(deco.border, isNull);
      expect(deco.gradient, isNull);
      expect(deco.boxShadow, t.glass.cardShadow);
      // 全卡唯一权威裁剪边界：ClipRRect(r19)
      final cardClip = card.child! as ClipRRect;
      expect(cardClip.borderRadius, BorderRadius.circular(19));
      expect(cardClip.clipBehavior, Clip.antiAlias);
      final fillDeco = tester
          .widget<DecoratedBox>(byKey('film_card_fill_r1'))
          .decoration as BoxDecoration;
      final grad = fillDeco.gradient! as LinearGradient;
      expect(grad.begin, const Alignment(-0.4226, -0.9063));
      expect(grad.end, const Alignment(0.4226, 0.9063));
      expect(grad.colors, [t.glass.cardFillStart, t.glass.cardFillEnd]);

      // 135° 镜面棱边 + 浅色 0.75px 冷暗外廓（严格内缩无重叠），零 BackdropFilter
      final rimFinder = byKey('film_card_rim_r1');
      final rim = tester.widget<CustomPaint>(rimFinder).foregroundPainter!
          as SpecularRimPainter;
      expect(rim.borderRadius, BorderRadius.circular(19));
      expect(rim.rimColors, t.glass.rimColors);
      expect(rim.rimStops, t.glass.rimStops);
      expect(rim.rimWidth, 1.0);
      expect(rim.outlineColor, t.glass.outerOutlineColor);
      expect(rim.outlineColor, const Color(0x110F172A));
      expect(rim.outlineWidth, 0.75);
      expect(
        SpecularRimPainter.rimInsetFor(
          rimWidth: rim.rimWidth,
          outlineWidth: rim.outlineWidth,
          outlineColor: rim.outlineColor,
        ),
        closeTo(1.25, 0.001),
      );
      expect(
        find.descendant(of: rimFinder, matching: find.byType(FilmImage)),
        findsNothing,
      );
      expect(
        find.descendant(of: cardFinder, matching: find.byType(BackdropFilter)),
        findsNothing,
      );

      // 顶部内柔光：位于 Stack 底层（fill → sheen → surface → rim），不包裹封面
      final sheenFinder = byKey('film_card_sheen_r1');
      final sheen = tester.widget<DecoratedBox>(sheenFinder);
      final sheenGrad =
          (sheen.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(sheenGrad.begin, Alignment.topCenter);
      expect(sheenGrad.end, Alignment.bottomCenter);
      expect(sheenGrad.colors.first, t.glass.sheenColor);
      expect(sheenGrad.colors.last.a, 0.0);
      expect(sheenGrad.stops, [0.0, t.glass.sheenStop, 1.0]);
      expect(
        find.descendant(of: sheenFinder, matching: find.byType(FilmImage)),
        findsNothing,
      );
      final stack = tester.widget<Stack>(
        find.descendant(of: cardFinder, matching: find.byType(Stack)).first,
      );
      expect(stack.children.length, 4);
      expect(
        find.descendant(
          of: find.byWidget(stack.children[0]),
          matching: byKey('film_card_fill_r1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byWidget(stack.children[1]),
          matching: sheenFinder,
        ),
        findsOneWidget,
      );
      expect(stack.children[2], isA<Material>());
      expect(
        find.descendant(
          of: find.byWidget(stack.children[2]),
          matching: find.byType(FilmImage),
        ),
        findsWidgets,
      );

      // Liquid 画册封面：6px 同心内缩 + r13 圆角 + 0.5px 极细内轮廓
      final coverInset = tester.widget<Padding>(byKey('film_card_cover_inset_r1'));
      expect(coverInset.padding, const EdgeInsets.fromLTRB(6, 6, 6, 0));
      final coverClip = tester.widget<ClipRRect>(byKey('film_card_cover_clip_r1'));
      expect(coverClip.borderRadius, BorderRadius.circular(13));
      final coverRim = tester
          .widget<CustomPaint>(byKey('film_card_cover_rim_r1'))
          .foregroundPainter! as SolidCardBorderPainter;
      expect(coverRim.borderRadius, BorderRadius.circular(13));
      expect(coverRim.strokeWidth, 0.5);
      expect(coverRim.color, const Color(0x100F172A));

      // 封面原图 100% 原始色彩：无滤镜 / 遮罩 / 透明度 / 模糊覆盖
      final coverFinder = byKey('film_card_cover_r1');
      expect(
        find.descendant(of: coverFinder, matching: find.byType(FilmImage)),
        findsOneWidget,
      );
      for (final forbidden in const <Type>[
        ColorFiltered,
        ShaderMask,
        Opacity,
        ImageFiltered,
        BackdropFilter,
        AnimatedOpacity,
      ]) {
        expect(
          find.descendant(of: coverFinder, matching: find.byType(forbidden)),
          findsNothing,
          reason: '封面区域不得出现 $forbidden 覆盖原图色彩',
        );
      }
      final coverImage = tester.widget<FilmImage>(
        find.descendant(of: coverFinder, matching: find.byType(FilmImage)),
      );
      expect(coverImage.fit, BoxFit.cover);
      expect(coverImage.path, '/tmp/r1_p1.jpg');

      // 悬停：translateY(-2px) + 悬停阴影 + 底栏日期/微操作原地交叉淡入（计数静止）
      final progressBefore = tester.getRect(byKey('film_card_progress_r1'));
      expect(
        tester
            .widget<FadeTransition>(byKey('film_card_date_fade_r1'))
            .opacity
            .value,
        1.0,
      );
      expect(
        tester
            .widget<FadeTransition>(byKey('film_card_actions_fade_r1'))
            .opacity
            .value,
        0.0,
      );
      final hover = await hoverAt(tester, tester.getCenter(cardFinder));
      final hovered = tester.widget<AnimatedContainer>(cardFinder);
      expect(hovered.transform!.storage[13], -2.0);
      final hoveredDeco = hovered.decoration! as BoxDecoration;
      expect(hoveredDeco.boxShadow, t.glass.cardHoverShadow);
      expect(hoveredDeco.border, isNull);
      expect(
        tester
            .widget<FadeTransition>(byKey('film_card_date_fade_r1'))
            .opacity
            .value,
        0.0,
      );
      expect(
        tester
            .widget<FadeTransition>(byKey('film_card_actions_fade_r1'))
            .opacity
            .value,
        1.0,
      );
      final progressAfter = tester.getRect(byKey('film_card_progress_r1'));
      expect(progressAfter.left, closeTo(progressBefore.left, 0.5));
      expect(progressAfter.right, closeTo(progressBefore.right, 0.5));
      await leaveHover(tester, hover);
      expect(
        tester.widget<AnimatedContainer>(cardFinder).transform!.storage[13],
        0.0,
      );
    });

    testWidgets('深色 1440：FilmCard 深色渐变 r19 + 深色 rim（外廓透明），0 个 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      expect(tester.takeException(), isNull);
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.dark,
      );
      final deco =
          tester.widget<AnimatedContainer>(byKey('film_card_r1')).decoration!
              as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(19));
      expect(deco.border, isNull);
      expect(deco.boxShadow, t.glass.cardShadow);
      final fillDeco = tester
          .widget<DecoratedBox>(byKey('film_card_fill_r1'))
          .decoration as BoxDecoration;
      final grad = fillDeco.gradient! as LinearGradient;
      expect(grad.colors, [t.glass.cardFillStart, t.glass.cardFillEnd]);
      final rim = tester
          .widget<CustomPaint>(byKey('film_card_rim_r1'))
          .foregroundPainter! as SpecularRimPainter;
      expect(rim.rimColors, t.glass.rimColors);
      expect(rim.outlineWidth, 0.5);
      expect(
        SpecularRimPainter.rimInsetFor(
          rimWidth: rim.rimWidth,
          outlineWidth: rim.outlineWidth,
          outlineColor: rim.outlineColor,
        ),
        1.0,
      );
      expect(
        find.descendant(
          of: byKey('film_card_r1'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      // 零胶片片盒卡同样具备 T0 r19 + rim（且外层无 border）
      final cassetteDeco =
          tester.widget<AnimatedContainer>(byKey('film_card_r3')).decoration!
              as BoxDecoration;
      expect(cassetteDeco.borderRadius, BorderRadius.circular(19));
      expect(cassetteDeco.border, isNull);
      expect(byKey('film_card_rim_r3'), findsOneWidget);
      expect(byKey('film_card_sheen_r3'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // 5. 卡片底部操作单（Liquid 模态玻璃，条目零嵌套模糊）
  // ---------------------------------------------------------------------------

  group('5. Liquid 卡片操作单（GlassSurface modal）', () {
    testWidgets('移动端胶卷操作单：T3 modal 玻璃 r26，条目零嵌套模糊，关闭后预算复原', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      expect(countBackdropFilters(tester), 3);

      await tester.tap(byKey('film_card_more_r3'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('胶卷操作'), findsOneWidget);
      final sheetFinder = byKey('film_card_action_sheet');
      final sheet = tester.widget<GlassSurface>(sheetFinder);
      expect(sheet.tier, GlassTier.modal);
      expect(
        sheet.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      // 模态操作单自带 1 个真实模糊，且条目（导入/编辑/状态/删除）无任何嵌套模糊
      expect(countBackdropFilters(tester), 4);
      expect(maxBackdropDepth(tester), 1);
      expect(
        find.descendant(
          of: sheetFinder,
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );
      expect(find.text('导入照片'), findsOneWidget);
      expect(find.text('删除该卷'), findsOneWidget);

      // 点击遮罩关闭后恢复 3 个
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(byKey('film_card_action_sheet'), findsNothing);
      expect(countBackdropFilters(tester), 3);
    });

    testWidgets('移动端相机操作单：T3 modal 玻璃，条目零嵌套模糊', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      await tester.tap(byKey('vault_tab_cameras'));
      await tester.pumpAndSettle();
      expect(countBackdropFilters(tester), 2);

      await tester.tap(byKey('camera_more_cam_nikon'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('相机操作'), findsOneWidget);
      final sheetFinder = byKey('camera_card_action_sheet');
      final sheet = tester.widget<GlassSurface>(sheetFinder);
      expect(sheet.tier, GlassTier.modal);
      expect(
        sheet.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
      expect(
        find.descendant(
          of: sheetFinder,
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );
      expect(find.text('为此机装卷'), findsWidgets);
      expect(find.text('删除相机'), findsOneWidget);

      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(byKey('camera_card_action_sheet'), findsNothing);
      expect(countBackdropFilters(tester), 2);
    });
  });

  // ---------------------------------------------------------------------------
  // 6. 搜索胶囊聚焦态
  // ---------------------------------------------------------------------------

  group('6. Liquid 搜索胶囊聚焦态', () {
    testWidgets('聚焦：1.5px accentBg 内镜面环 + accentSoft 外发光 blurRadius 10；失焦还原且不新增模糊', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.light,
      );

      BoxDecoration boxDeco() =>
          tester.widget<AnimatedContainer>(byKey('vault_search_box')).decoration!
              as BoxDecoration;
      SpecularRimPainter? ring() {
        // 仅取包裹搜索浮岛的外层 CustomPaint（GlassSurface 自身棱边位于浮岛内部，不算聚焦环）
        final ancestorPaints = find.ancestor(
          of: byKey('vault_search_island'),
          matching: find.byType(CustomPaint),
        );
        for (final element in ancestorPaints.evaluate()) {
          final paint = element.widget as CustomPaint;
          if (paint.foregroundPainter is SpecularRimPainter) {
            return paint.foregroundPainter! as SpecularRimPainter;
          }
        }
        return null;
      }

      expect(boxDeco().boxShadow, isEmpty);
      expect(ring(), isNull);

      await tester.tap(byKey('vault_search_field'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(byKey('vault_search_field')).focusNode!.hasFocus,
        isTrue,
      );
      final shadow = boxDeco().boxShadow!;
      expect(shadow.length, 1);
      expect(shadow.first.color, t.accentSoft);
      expect(shadow.first.blurRadius, 10.0);
      final r = ring()!;
      expect(r.borderRadius, BorderRadius.circular(999));
      expect(r.rimWidth, 1.5);
      expect(r.rimColors, [t.accentBg, t.accentBg]);
      expect(r.rimStops, const [0.0, 1.0]);
      // 聚焦仅叠加发光/描边，不新增 BackdropFilter
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      // 输入搜索词 → 过滤内容并出现清空按钮
      await tester.enterText(byKey('vault_search_field'), 'Ilford');
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(find.byTooltip('清空搜索'), findsOneWidget);

      // 失焦还原
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(boxDeco().boxShadow, isEmpty);
      expect(ring(), isNull);
    });

    testWidgets('深色聚焦：外发光 accentSoft 使用深色 token', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.dark,
      );
      await tester.tap(byKey('vault_search_field'));
      await tester.pumpAndSettle();
      final deco =
          tester.widget<AnimatedContainer>(byKey('vault_search_box')).decoration!
              as BoxDecoration;
      expect(deco.boxShadow!.single.color, t.accentSoft);
      expect(deco.boxShadow!.single.color, const Color(0x260A84FF));
    });
  });

  // ---------------------------------------------------------------------------
  // 7. Liquid 空态与 Optical 零回归
  // ---------------------------------------------------------------------------

  group('7. 空态', () {
    testWidgets('Liquid 桌面空态：maxWidth 360 T0 卡 r24 零模糊 + 56×56 圆形徽章；无筛选轨道模糊=2', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        rolls: const [],
        cameras: const [],
      );
      expect(tester.takeException(), isNull);
      final t = FilmVaultTokens.resolve(
        ThemeStyle.liquidGlass,
        Brightness.light,
      );
      expect(find.text('还没有开启任何胶卷'), findsOneWidget);
      final cardFinder = byKey('vault_empty_card');
      final card = tester.widget<Container>(cardFinder);
      final deco = card.decoration! as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(24));
      expect(deco.color, isNull);
      final grad = deco.gradient! as LinearGradient;
      expect(grad.colors, [t.glass.cardFillStart, t.glass.cardFillEnd]);
      expect(deco.border, Border.all(color: t.borderSubtle, width: 1));
      expect(deco.boxShadow, t.glass.cardShadow);
      expect(tester.getSize(cardFinder).width, 360.0);
      expect(
        find.descendant(of: cardFinder, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      expect(
        find.descendant(of: cardFinder, matching: find.byType(GlassSurface)),
        findsNothing,
      );
      final badgeFinder = byKey('vault_empty_badge');
      final badgeDeco =
          tester.widget<Container>(badgeFinder).decoration! as BoxDecoration;
      expect(badgeDeco.shape, BoxShape.circle);
      expect(badgeDeco.gradient, isA<LinearGradient>());
      expect(tester.getSize(badgeFinder), const Size(56, 56));
      expect(find.text('打开新卷'), findsOneWidget);

      // 空态下无筛选轨道：侧栏 + 搜索 = 2
      expect(byKey('vault_filter_track'), findsNothing);
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);

      // 相机空态同样使用 T0 空态卡
      await tester.tap(byKey('vault_nav_cameras'));
      await tester.pumpAndSettle();
      expect(find.text('还没有添加任何相机'), findsOneWidget);
      expect(byKey('vault_empty_card'), findsOneWidget);
      expect(byKey('vault_empty_badge'), findsOneWidget);
      expect(countBackdropFilters(tester), 2);
    });

    testWidgets('Liquid 移动端空态：卡片宽度随视口收缩（342），模糊=Dock+搜索=2', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
        rolls: const [],
        cameras: const [],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('还没有开启任何胶卷'), findsOneWidget);
      expect(tester.getSize(byKey('vault_empty_card')).width, 342.0);
      expect(tester.getSize(byKey('vault_empty_badge')), const Size(56, 56));
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);
    });

    testWidgets('Optical 空态零回归：无 Liquid 空态卡 / 无 GlassSurface / 0 个 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
        rolls: const [],
        cameras: const [],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('还没有开启任何胶卷'), findsOneWidget);
      expect(byKey('vault_empty_card'), findsNothing);
      expect(byKey('vault_empty_badge'), findsNothing);
      expect(find.byType(GlassSurface), findsNothing);
      expect(countBackdropFilters(tester), 0);
    });
  });

  group('8. Optical 画册零回归', () {
    testWidgets('Optical 1440 桌面：整页 0 个 BackdropFilter，原顶栏 / 筛选 / ElevatedButton / 实色 r14 卡片 100% 保持', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 0);
      expect(maxBackdropDepth(tester), 0);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(find.byType(GlassSurface), findsNothing);
      expect(byKey('vault_search_island'), findsNothing);
      expect(byKey('vault_filter_track'), findsNothing);
      expect(byKey('vault_top_fade'), findsNothing);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, FilmVaultTokens.light.bgCanvas);
      expect(scaffold.extendBody, isFalse);

      // 原顶栏：标题 / 计数 / 320×36 搜索框 / 提示键帽
      expect(
        tester.widget<Text>(byKey('vault_topbar_title')).data,
        '胶卷档案',
      );
      expect(byKey('vault_topbar_count'), findsOneWidget);
      expect(tester.getSize(byKey('vault_search_box')), const Size(320, 36));
      final searchDeco =
          tester.widget<AnimatedContainer>(byKey('vault_search_box')).decoration!
              as BoxDecoration;
      expect(searchDeco.color, FilmVaultTokens.light.bgSurface);
      expect(
        searchDeco.borderRadius,
        BorderRadius.circular(FilmVaultRadii.rFull),
      );
      expect(byKey('vault_search_kbd'), findsOneWidget);

      // 原 ElevatedButton 主按钮
      final primary = tester.widget<ElevatedButton>(
        byKey('vault_primary_button'),
      );
      expect(
        primary.style!.backgroundColor!.resolve(<WidgetState>{}),
        FilmVaultTokens.light.accentBg,
      );
      expect(
        primary.style!.backgroundColor!.resolve({WidgetState.pressed}),
        FilmVaultTokens.light.accentBgHover,
      );
      expect(find.byTooltip('新建胶卷'), findsNothing); // 无 Liquid Tooltip 包装

      // 原分段筛选（无 Liquid 轨道 / 无 pill key）
      expect(byKey('roll_status_segmented_control'), findsOneWidget);
      expect(byKey('roll_filter_pill_all'), findsNothing);
      expect(byKey('roll_view_mode_switch'), findsOneWidget);

      // 原卡片：180ms 原曲线、无溢角分层（实色 bgSurface 填充、r14、无 Liquid sheen、满出血封面）
      final card = tester.widget<AnimatedContainer>(byKey('film_card_r1'));
      expect(card.duration, const Duration(milliseconds: 180));
      expect(card.clipBehavior, Clip.none);
      final cardDeco = card.decoration! as BoxDecoration;
      expect(cardDeco.color, isNull);
      expect(cardDeco.border, isNull);
      expect(cardDeco.borderRadius, BorderRadius.circular(14));
      expect(cardDeco.gradient, isNull);
      final cardFill = tester
          .widget<DecoratedBox>(byKey('film_card_fill_r1'))
          .decoration as BoxDecoration;
      expect(cardFill.color, FilmVaultTokens.light.bgSurface);
      final cardRim = tester
          .widget<CustomPaint>(byKey('film_card_rim_r1'))
          .foregroundPainter! as SolidCardBorderPainter;
      expect(cardRim.color, FilmVaultTokens.light.borderSubtle);
      expect(cardRim.strokeWidth, 1.0);
      expect(byKey('film_card_sheen_r1'), findsNothing);
      expect(byKey('film_card_cover_inset_r1'), findsNothing);
      expect(byKey('film_card_cover_clip_r1'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FilmCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 相机 Tab 同样零回归
      await tester.tap(byKey('vault_nav_cameras'));
      await tester.pumpAndSettle();
      expect(countBackdropFilters(tester), 0);
      expect(byKey('camera_card_sheen_cam_nikon'), findsNothing);
      final cam = tester.widget<AnimatedContainer>(
        byKey('camera_card_cam_nikon'),
      );
      expect(cam.duration, const Duration(milliseconds: 180));
      final camDeco = cam.decoration! as BoxDecoration;
      expect(camDeco.color, isNull);
      expect(camDeco.border, isNull);
      expect(camDeco.borderRadius, BorderRadius.circular(14));
      final camFill = tester
          .widget<DecoratedBox>(byKey('camera_card_fill_cam_nikon'))
          .decoration as BoxDecoration;
      expect(camFill.color, FilmVaultTokens.light.bgSurface);
      expect(
        tester
            .widget<CustomPaint>(byKey('camera_card_rim_cam_nikon'))
            .foregroundPainter,
        isA<SolidCardBorderPainter>(),
      );
    });

    testWidgets('Optical 390 移动端：bgCanvas 实底、贴底实色 Dock、2 层顶栏默认收起搜索、0 个 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 0);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(find.byType(GlassSurface), findsNothing);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, FilmVaultTokens.light.bgCanvas);
      expect(scaffold.extendBody, isFalse);

      final tabbar = tester.widget<ColoredBox>(byKey('vault_mobile_tabbar'));
      expect(tabbar.color, FilmVaultTokens.light.bgSurface);
      expect(tester.getRect(byKey('vault_mobile_tabbar')).bottom, 844.0);

      expect(byKey('vault_search_field'), findsNothing); // 默认收起
      expect(find.byTooltip('搜索胶卷或相机'), findsOneWidget);
      expect(find.byTooltip('打开新卷'), findsOneWidget);
      expect(byKey('vault_top_fade'), findsNothing);
      expect(byKey('vault_filter_track'), findsNothing);
      expect(byKey('vault_mobile_create_button'), findsNothing);
      expect(find.text('共 4 卷胶卷'), findsOneWidget);

      // 展开搜索：原 40 高实色圆角搜索框
      await tester.tap(find.byTooltip('搜索胶卷或相机'));
      await tester.pumpAndSettle();
      expect(byKey('vault_search_field'), findsOneWidget);
      final searchDeco =
          tester.widget<AnimatedContainer>(byKey('vault_search_box')).decoration!
              as BoxDecoration;
      expect(searchDeco.color, FilmVaultTokens.light.bgSurface);
      expect(
        searchDeco.borderRadius,
        BorderRadius.circular(FilmVaultRadii.rSm),
      );
      expect(tester.getSize(byKey('vault_search_box')).height, 40.0);
      expect(countBackdropFilters(tester), 0);

      // 原筛选仍可切换
      await tester.tap(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.text('已冲洗'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(countBackdropFilters(tester), 0);
    });
  });

  // ---------------------------------------------------------------------------
  // 9. 多字号 / 多断点无溢出
  // ---------------------------------------------------------------------------

  group('9. 多字号无溢出', () {
    testWidgets('Liquid 1280×800 1.3x 深色桌面与 360×780 1.3x 深色移动端均零溢出', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
        dark: true,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      await pumpHome(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.liquidGlass,
        dark: true,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      // 窄屏横向滚动：筛选轨道可滚动而不溢出
      final scrollable = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: byKey('vault_filter_track'),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scrollable.scrollDirection, Axis.horizontal);

      // 切换到相机 Tab 同样零溢出
      await tester.tap(byKey('vault_tab_cameras'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);
    });
  });

  // ---------------------------------------------------------------------------
  // 10. _RollPickerRow 硬编码悬停底色修复
  // ---------------------------------------------------------------------------

  group('10. _RollPickerRow 悬停底色 token 化', () {
    test('源码级：_RollPickerRow 使用 tokens.bgSurfaceHover，无硬编码黑白 / 透明度叠色', () {
      final source = File('lib/screens/home_screen.dart').readAsStringSync();
      final start = source.indexOf('class _RollPickerRowState');
      expect(start, greaterThanOrEqualTo(0));
      final end = source.indexOf('class _LiquidPrimaryButton', start);
      expect(end, greaterThan(start));
      final block = source.substring(start, end);
      expect(block, contains('tokens.bgSurfaceHover'));
      expect(block, isNot(contains('Colors.white')));
      expect(block, isNot(contains('Colors.black')));
      expect(block, isNot(contains('withValues')));
      expect(block, isNot(contains('withOpacity')));
      expect(block, isNot(contains('withAlpha')));
      // 悬停材质色仍由 _hovered 驱动，点击回调保持原样
      expect(block, contains('color: _hovered ? hoverTint : Colors.transparent'));
      expect(block, contains('onTap: widget.onTap'));
    });

    test('四套 token 的 bgSurfaceHover 真值（悬停底色来源唯一）', () {
      expect(
        FilmVaultTokens.resolve(ThemeStyle.opticalGallery, Brightness.light)
            .bgSurfaceHover,
        const Color(0xFFFFFFFF),
      );
      expect(
        FilmVaultTokens.resolve(ThemeStyle.opticalGallery, Brightness.dark)
            .bgSurfaceHover,
        const Color(0xFF232731),
      );
      expect(
        FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light)
            .bgSurfaceHover,
        const Color(0xEBFFFFFF),
      );
      expect(
        FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark)
            .bgSurfaceHover,
        const Color(0xE01F2430),
      );
    });
  });
}
