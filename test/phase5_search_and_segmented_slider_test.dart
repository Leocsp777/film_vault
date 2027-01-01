import 'dart:io';

import 'package:flutter/foundation.dart';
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
import 'package:film_vault/widgets/sliding_segmented_control.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot =
        Directory.systemTemp.createTempSync('film_vault_phase5_slider_test_');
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

  final now = DateTime(2026, 12, 20);

  FilmRoll buildRoll(
    String id, {
    String? stock,
    int photos = 0,
    RollStatus status = RollStatus.shooting,
    String cameraModel = 'Nikon F3HP',
    int dayOffset = 0,
  }) {
    final date = now.subtract(Duration(days: dayOffset));
    return FilmRoll(
      id: id,
      filmStock: stock ?? 'Kodak Gold 200',
      formatId: '135_full',
      startDate: date,
      endLocation: '东京',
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
  ];

  Finder byKey(String key) => find.byKey(ValueKey(key));

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    required ThemeStyle style,
    bool dark = false,
    double textScale = 1.0,
    List<FilmRoll>? rolls,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls(rolls ?? defaultRolls);
      await storageService.saveCameras(defaultCameras);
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

  BoxDecoration sliderDecorationOf(WidgetTester tester, String sliderKey) {
    final slider = byKey(sliderKey);
    return tester
        .widget<DecoratedBox>(
          find.descendant(of: slider, matching: find.byType(DecoratedBox)),
        )
        .decoration as BoxDecoration;
  }

  void expectSliderMotion(WidgetTester tester, String sliderKey) {
    final positioned = tester.widget<AnimatedPositioned>(byKey(sliderKey));
    expect(positioned.duration, const Duration(milliseconds: 240));
    final curve = positioned.curve;
    expect(curve, isA<Cubic>());
    final cubic = curve as Cubic;
    expect(cubic.a, 0.22);
    expect(cubic.b, 1.0);
    expect(cubic.c, 0.36);
    expect(cubic.d, 1.0);
  }

  Rect pillRectInControl(WidgetTester tester, String controlKey, String text) {
    final textFinder = find.descendant(
      of: byKey(controlKey),
      matching: find.text(text),
    );
    final material = find
        .ancestor(of: textFinder, matching: find.byType(Material))
        .first;
    return tester.getRect(material);
  }

  // ---------------------------------------------------------------------------
  // 1. 搜索框提示垂直居中
  // ---------------------------------------------------------------------------
  group('1. 搜索框提示垂直居中', () {
    const hintRolls = '搜索型号、相机、地点、冲洗店或备注...';

    void expectCentered(WidgetTester tester, Finder scope, Finder box) {
      final boxRect = tester.getRect(box);
      final fieldFinder = find.descendant(
        of: scope,
        matching: byKey('vault_search_field'),
      );
      final field = tester.widget<TextField>(fieldFinder);
      expect(field.textAlignVertical, TextAlignVertical.center);
      expect(field.maxLines, 1);
      // 彻底移除 InputDecoration（decoration: null），绕开 InputDecorator 在 macOS 下
      // 叠加隐藏 +4px 垂直偏移 / +4px 水平内缩的问题，改由 Stack 覆盖层自绘提示。
      expect(field.decoration, isNull);
      expect(field.cursorHeight, isNotNull);
      expect(field.style!.leadingDistribution, TextLeadingDistribution.even);
      expect(field.style!.height, 1.25);
      expect(field.style!.fontFamily, FilmVaultType.sansFamily);
      expect(field.strutStyle, isNotNull);
      expect(field.strutStyle!.forceStrutHeight, isTrue);
      expect(field.strutStyle!.height, field.style!.height);
      expect(field.strutStyle!.fontSize, field.style!.fontSize);
      expect(
        field.strutStyle!.leadingDistribution,
        TextLeadingDistribution.even,
      );

      // TextField 行盒中心 == 搜索框中心
      final fieldRect = tester.getRect(fieldFinder);
      expect(fieldRect.center.dy, closeTo(boxRect.center.dy, 0.5));

      // 提示文字（覆盖层 Text）：与输入文字完全同源字阶，行盒中心 == 搜索框中心
      final hintFinder = find.descendant(
        of: scope,
        matching: find.text(hintRolls),
      );
      expect(hintFinder, findsOneWidget);
      final hintText = tester.widget<Text>(hintFinder);
      expect(hintText.style!.fontSize, field.style!.fontSize);
      expect(hintText.style!.height, field.style!.height);
      expect(hintText.style!.fontFamily, field.style!.fontFamily);
      expect(hintText.style!.leadingDistribution, TextLeadingDistribution.even);
      final hintRect = tester.getRect(hintFinder);
      expect(hintRect.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect((hintRect.center.dy - fieldRect.center.dy).abs(), lessThanOrEqualTo(0.5));

      // 真实 RenderEditable 光标高度与垂直中心严格对齐（聚焦空态）
      final editable = tester.state<EditableTextState>(
        find.descendant(of: fieldFinder, matching: find.byType(EditableText)),
      ).renderEditable;
      final edRect = editable.localToGlobal(Offset.zero) & editable.size;
      final caretRect = editable
          .getLocalRectForCaret(const TextPosition(offset: 0))
          .shift(edRect.topLeft);
      expect(edRect.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect(caretRect.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect(caretRect.center.dy, closeTo(hintRect.center.dy, 0.5));
      final expectedHeight = boxRect.height >= 40 ? 16.0 : 15.0;
      expect(caretRect.height, closeTo(expectedHeight, 0.5));

      // 左侧放大镜图标与提示文字共用同一垂直中心
      final iconFinder = find.descendant(
        of: scope,
        matching: find.byIcon(Icons.search),
      );
      expect(iconFinder, findsOneWidget);
      final iconRect = tester.getRect(iconFinder);
      expect(iconRect.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect(
        (hintRect.center.dy - iconRect.center.dy).abs(),
        lessThanOrEqualTo(0.5),
      );
    }

    testWidgets('macOS 平台回归：decoration:null + cursorHeight=13 实绘 15px，光标/输入/提示/图标零偏移', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpHome(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      final island = byKey('vault_search_island');
      final box = byKey('vault_search_box');
      expectCentered(tester, island, box);

      final field = tester.widget<TextField>(byKey('vault_search_field'));
      expect(field.cursorHeight, 13.0);

      // 聚焦输入中文 + 英文混合后光标与文字仍严丝合缝居中
      await tester.tap(byKey('vault_search_field'));
      await tester.enterText(byKey('vault_search_field'), 'Kodak 东京');
      await tester.pump();
      final boxRect = tester.getRect(box);
      final editable = tester.state<EditableTextState>(
        find.descendant(
          of: byKey('vault_search_field'),
          matching: find.byType(EditableText),
        ),
      ).renderEditable;
      final edRect = editable.localToGlobal(Offset.zero) & editable.size;
      final typedCaret = editable
          .getLocalRectForCaret(const TextPosition(offset: 8))
          .shift(edRect.topLeft);
      expect(edRect.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect(typedCaret.center.dy, closeTo(boxRect.center.dy, 0.5));
      expect(typedCaret.height, closeTo(15.0, 0.1));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Liquid 1280 桌面：搜索胶囊提示/输入/图标共用垂直中心，聚焦输入后不偏移', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      final island = byKey('vault_search_island');
      final box = byKey('vault_search_box');
      expect(tester.getSize(box).height, 38.0);
      expectCentered(tester, island, box);

      // 输入文字后仍保持居中，且 TextField 矩形不变
      final before = tester.getRect(byKey('vault_search_field'));
      await tester.enterText(byKey('vault_search_field'), 'Kodak');
      await tester.pump();
      final field = tester.widget<TextField>(byKey('vault_search_field'));
      expect(field.style!.leadingDistribution, TextLeadingDistribution.even);
      expect(tester.getRect(byKey('vault_search_field')).center.dy,
          closeTo(before.center.dy, 0.01));
      expect(byKey('vault_search_kbd'), findsNothing); // 已切换为清空按钮
    });

    testWidgets('Liquid 390 移动端：44 高搜索胶囊提示垂直居中', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      final island = byKey('vault_search_island');
      final box = byKey('vault_search_box');
      expect(tester.getSize(island), const Size(358, 44));
      expectCentered(tester, island, box);
    });

    testWidgets('Optical 1440 桌面与 390 移动端：提示垂直居中、even 行距、0 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.getSize(byKey('vault_search_box')).height, 36.0);
      expectCentered(tester, byKey('vault_search_box'), byKey('vault_search_box'));

      await pumpHome(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(byKey('vault_search_field'), findsNothing);
      await tester.tap(find.byTooltip('搜索胶卷或相机'));
      await tester.pumpAndSettle();
      expect(tester.getSize(byKey('vault_search_box')).height, 40.0);
      expectCentered(tester, byKey('vault_search_box'), byKey('vault_search_box'));
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  // ---------------------------------------------------------------------------
  // 2. 顶部两个分段 bar：滑块平移动画
  // ---------------------------------------------------------------------------
  group('2. 顶部双 Bar 滑块平移动画', () {
    testWidgets('Liquid 1440 筛选条：滑块 240ms+Cubic 平移、快速连点无异常、模糊预算不变', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter).evaluate().length, 3);

      const sliderKey = 'roll_status_slider';
      expectSliderMotion(tester, sliderKey);
      final deco = sliderDecorationOf(tester, sliderKey);
      expect(deco.color, const Color(0xEBFFFFFF));
      expect(deco.borderRadius, BorderRadius.circular(999));
      expect(deco.boxShadow, isNotEmpty);
      expect(deco.gradient, isNull);

      Rect sliderRect() => tester.getRect(byKey(sliderKey));
      final allRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '全部',
      );
      expect(sliderRect().left, closeTo(allRect.left, 0.01));
      expect(sliderRect().width, closeTo(allRect.width, 0.01));
      expect(sliderRect().height, closeTo(allRect.height, 0.01));
      expect(sliderRect().height, 30.0);
      expect(
        tester.widget<Material>(byKey('roll_filter_pill_all')).color,
        Colors.transparent,
      );
      expect(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 点击「已冲洗」：中段严格介于起点与终点之间，结束精确对齐目标胶囊
      final developedRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '已冲洗',
      );
      await tester.tap(byKey('roll_filter_pill_developed'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = sliderRect();
      expect(mid.left, greaterThan(allRect.left + 0.5));
      expect(mid.left, lessThan(developedRect.left - 0.5));
      expect(mid.width, greaterThan(allRect.width + 0.5));
      expect(mid.width, lessThan(developedRect.width - 0.5));
      await tester.pumpAndSettle();
      expect(sliderRect().left, closeTo(developedRect.left, 0.01));
      expect(sliderRect().width, closeTo(developedRect.width, 0.01));
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(find.byType(BackdropFilter).evaluate().length, 3);

      // 快速连点：全部 → 拍摄中 → 已冲洗 → 全部（不等动画结束）
      await tester.tap(byKey('roll_filter_pill_all'));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(byKey('roll_filter_pill_shooting'));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(byKey('roll_filter_pill_developed'));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(byKey('roll_filter_pill_all'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(sliderRect().left, closeTo(allRect.left, 0.01));
      expect(sliderRect().width, closeTo(allRect.width, 0.01));
      expect(find.text('Kodak Gold 200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);

      // 两态精简：无「已归档」胶囊，已冲洗筛选仍可正常平移与过滤
      expect(byKey('roll_filter_pill_archived'), findsNothing);
      expect(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.text('已归档'),
        ),
        findsNothing,
      );
      await tester.tap(byKey('roll_filter_pill_developed'));
      await tester.pumpAndSettle();
      expect(sliderRect().left, closeTo(developedRect.left, 0.01));
      expect(sliderRect().width, closeTo(developedRect.width, 0.01));
      expect(find.text('Fuji C200'), findsOneWidget);
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
    });

    testWidgets('Liquid 1440 视图切换栏：画册分组↔时间轴 滑块平移且视图切换正常、零模糊', (tester) async {
      // 使用均有底片的胶卷，聚焦验证视图切换滑块本身（不触及待 Designer 重设计的时间轴无图卡）
      final albumRolls = [
        buildRoll('a1', stock: 'Kodak Gold 200', photos: 1, dayOffset: 0),
        buildRoll(
          'a2',
          stock: 'Ilford HP5 Plus 400',
          photos: 2,
          status: RollStatus.developed,
          dayOffset: 1,
        ),
      ];
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        rolls: albumRolls,
      );
      expect(tester.takeException(), isNull);

      const sliderKey = 'roll_view_slider';
      expectSliderMotion(tester, sliderKey);
      final deco = sliderDecorationOf(tester, sliderKey);
      expect(deco.color, const Color(0xEBFFFFFF));
      expect(deco.borderRadius, BorderRadius.circular(FilmVaultRadii.rXs));
      expect(deco.boxShadow, isNotEmpty);
      expect(
        find.descendant(
          of: byKey('roll_view_mode_switch'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      Rect sliderRect() => tester.getRect(byKey(sliderKey));
      final groupedRect = tester.getRect(byKey('roll_view_mode_grouped'));
      final timelineRect = tester.getRect(byKey('roll_view_mode_timeline'));
      expect(sliderRect().left, closeTo(groupedRect.left, 0.01));
      expect(sliderRect().width, closeTo(groupedRect.width, 0.01));
      expect(sliderRect().height, 28.0);
      expect(byKey('rolls_view_grouped'), findsOneWidget);

      await tester.tap(byKey('roll_view_mode_timeline'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = sliderRect();
      expect(mid.left, greaterThan(groupedRect.left + 0.5));
      expect(mid.left, lessThan(timelineRect.left - 0.5));
      await tester.pumpAndSettle();
      expect(sliderRect().left, closeTo(timelineRect.left, 0.01));
      expect(sliderRect().width, closeTo(timelineRect.width, 0.01));
      expect(byKey('rolls_view_timeline'), findsOneWidget);
      expect(byKey('rolls_view_grouped'), findsNothing);

      await tester.tap(byKey('roll_view_mode_grouped'));
      await tester.pumpAndSettle();
      expect(sliderRect().left, closeTo(groupedRect.left, 0.01));
      expect(byKey('rolls_view_grouped'), findsOneWidget);
      expect(find.byType(BackdropFilter).evaluate().length, 3);
    });

    testWidgets('Liquid 深色 1280：滑块为 #24FFFFFF + 顶微光渐变 + 深色接触影', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      expect(tester.takeException(), isNull);

      for (final sliderKey in ['roll_status_slider', 'roll_view_slider']) {
        final deco = sliderDecorationOf(tester, sliderKey);
        expect(deco.color, const Color(0x24FFFFFF));
        expect(deco.boxShadow, isNotEmpty);
        expect(deco.boxShadow!.single.color, const Color(0x59000000));
        final gradient = deco.gradient! as LinearGradient;
        expect(gradient.begin, Alignment.topCenter);
        expect(gradient.end, Alignment.bottomCenter);
        expect(gradient.colors, const [Color(0x24FFFFFF), Color(0x00FFFFFF)]);
        expect(gradient.stops, const [0.0, 0.55]);
      }

      final allRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '全部',
      );
      await tester.tap(byKey('roll_filter_pill_shooting'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(byKey('roll_status_slider')).left,
        greaterThan(allRect.left + 1),
      );
    });

    testWidgets('Optical 1440：保留独立胶囊底衬 + 滑块 accentSoft 平移，视图切换白底滑块，0 BackdropFilter', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      const t = FilmVaultTokens.light;

      // Optical 不新增 Liquid pill key（零回归断言保持）
      expect(byKey('roll_filter_pill_all'), findsNothing);
      expectSliderMotion(tester, 'roll_status_slider');

      final filterDeco = sliderDecorationOf(tester, 'roll_status_slider');
      expect(filterDeco.color, t.accentSoft);
      expect(filterDeco.borderRadius, BorderRadius.circular(FilmVaultRadii.rFull));
      final border = filterDeco.border! as Border;
      expect(border.top.color, t.accentText);
      expect(border.top.width, 1.0);

      // 独立胶囊静态底衬（bgSurface + borderSubtle）由 CustomPaint 绘制在滑块之下
      expect(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter != null,
          ),
        ),
        findsOneWidget,
      );

      Rect sliderRect(String key) => tester.getRect(byKey(key));
      final allRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '全部',
      );
      final developedRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '已冲洗',
      );
      expect(sliderRect('roll_status_slider').left, closeTo(allRect.left, 0.01));
      expect(sliderRect('roll_status_slider').width, closeTo(allRect.width, 0.01));
      expect(sliderRect('roll_status_slider').height, 30.0);

      await tester.tap(
        find.descendant(
          of: byKey('roll_status_segmented_control'),
          matching: find.text('已冲洗'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = sliderRect('roll_status_slider');
      expect(mid.left, greaterThan(allRect.left + 0.5));
      expect(mid.left, lessThan(developedRect.left - 0.5));
      await tester.pumpAndSettle();
      expect(sliderRect('roll_status_slider').left,
          closeTo(developedRect.left, 0.01));
      expect(sliderRect('roll_status_slider').width,
          closeTo(developedRect.width, 0.01));
      expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
      expect(find.text('Kodak Gold 200'), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      // 视图切换：Optical 白底滑块 + rXs 圆角，平移切换视图
      expectSliderMotion(tester, 'roll_view_slider');
      final viewDeco = sliderDecorationOf(tester, 'roll_view_slider');
      expect(viewDeco.color, t.bgSurfaceElevated);
      expect(viewDeco.borderRadius, BorderRadius.circular(FilmVaultRadii.rXs));
      final groupedRect = tester.getRect(byKey('roll_view_mode_grouped'));
      final timelineRect = tester.getRect(byKey('roll_view_mode_timeline'));
      expect(sliderRect('roll_view_slider').left,
          closeTo(groupedRect.left, 0.01));

      await tester.tap(byKey('roll_view_mode_timeline'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final viewMid = sliderRect('roll_view_slider');
      expect(viewMid.left, greaterThan(groupedRect.left + 0.5));
      expect(viewMid.left, lessThan(timelineRect.left - 0.5));
      await tester.pumpAndSettle();
      expect(sliderRect('roll_view_slider').left,
          closeTo(timelineRect.left, 0.01));
      expect(byKey('rolls_view_timeline'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Liquid 360×780 1.3x 深色：筛选轨道可横向滚动、滑块跟随且零溢出', (tester) async {
      await pumpHome(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.liquidGlass,
        dark: true,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);

      final scrollable = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: byKey('vault_filter_track'),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scrollable.scrollDirection, Axis.horizontal);
      expect(byKey('roll_status_slider'), findsOneWidget);

      final allRect = pillRectInControl(
        tester,
        'roll_status_segmented_control',
        '全部',
      );
      await tester.tap(byKey('roll_filter_pill_shooting'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(byKey('roll_status_slider')).left,
        greaterThan(allRect.left + 1),
      );
      expect(
        tester.getRect(byKey('roll_status_slider')).left,
        closeTo(
          pillRectInControl(
            tester,
            'roll_status_segmented_control',
            '拍摄中',
          ).left,
          0.01,
        ),
      );
    });

    testWidgets('SlidingSegmentedControl：选项数 4→2 精简时零改动自适应重落位', (tester) async {
      final harnessKey = GlobalKey<_SliderHarnessState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: _SliderHarness(key: harnessKey),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('harness_slider'), findsOneWidget);
      final item0 = tester.getRect(byKey('harness_item_0'));
      expect(tester.getRect(byKey('harness_slider')).left,
          closeTo(item0.left, 0.01));
      expect(tester.getRect(byKey('harness_slider')).width,
          closeTo(item0.width, 0.01));

      harnessKey.currentState!.shrinkToTwo();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final item1 = tester.getRect(byKey('harness_item_1'));
      final slider = tester.getRect(byKey('harness_slider'));
      expect(slider.left, closeTo(item1.left, 0.01));
      expect(slider.width, closeTo(item1.width, 0.01));
      expect(find.byKey(const ValueKey('harness_item_2')), findsNothing);
    });
  });
}

class _SliderHarness extends StatefulWidget {
  const _SliderHarness({super.key});

  @override
  State<_SliderHarness> createState() => _SliderHarnessState();
}

class _SliderHarnessState extends State<_SliderHarness> {
  int _count = 4;
  int _selected = 0;

  void shrinkToTwo() {
    setState(() {
      _count = 2;
      _selected = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SlidingSegmentedControl(
      itemCount: _count,
      selectedIndex: _selected,
      gap: 8,
      sliderKey: const ValueKey('harness_slider'),
      sliderDecoration: BoxDecoration(
        color: const Color(0x1A2454D6),
        borderRadius: BorderRadius.circular(999),
      ),
      itemBuilder: (context, i) => GestureDetector(
        key: ValueKey('harness_item_$i'),
        onTap: () => setState(() => _selected = i),
        child: SizedBox(
          width: 56.0 + i * 12,
          height: 30,
          child: Center(child: Text('项$i')),
        ),
      ),
    );
  }
}
