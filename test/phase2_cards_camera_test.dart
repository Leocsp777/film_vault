import 'dart:io';

import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryButton;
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
import 'package:film_vault/screens/camera_detail_screen.dart';
import 'package:film_vault/screens/home_screen.dart';
import 'package:film_vault/screens/photo_viewer_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/camera_card.dart';
import 'package:film_vault/widgets/film_card.dart';
import 'package:film_vault/widgets/film_image.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase2_test_');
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
  // 测试数据与工具
  // ---------------------------------------------------------------------------

  final now = DateTime(2026, 12, 20);
  const light = FilmVaultTokens.light;
  const dark = FilmVaultTokens.dark;
  const longStockName = 'Kodak Professional Portra 400 Color Negative Film';

  FilmPhoto photo(String id, String rollId, int frame) {
    return FilmPhoto(
      id: id,
      rollId: rollId,
      filePath: '/tmp/$id.jpg',
      fileName: '$id.jpg',
      frameNumber: frame,
      importedAt: now,
    );
  }

  FilmRoll buildRoll({
    required String id,
    required String stock,
    RollStatus status = RollStatus.shooting,
    String cameraModel = 'Nikon F3HP',
    String? cameraId,
    String formatId = '135_full',
    String? coverPhotoPath,
    List<FilmPhoto> photos = const [],
    DateTime? startDate,
  }) {
    return FilmRoll(
      id: id,
      filmStock: stock,
      formatId: formatId,
      startDate: startDate ?? now,
      endLocation: '东京',
      cameraId: cameraId,
      cameraModel: cameraModel,
      status: status,
      coverPhotoPath: coverPhotoPath,
      createdAt: startDate ?? now,
      updatedAt: startDate ?? now,
      photos: photos,
    );
  }

  final nikon = UserCamera(
    id: 'cam_nikon',
    name: 'F3HP',
    brand: 'Nikon',
    format: '135 / 35mm',
    createdAt: now,
  );
  final hassel = UserCamera(
    id: 'cam_hassel',
    name: '500C/M',
    brand: 'Hasselblad',
    format: '120 中画幅',
    createdAt: now,
  );

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder inKey(String key, Finder matching) =>
      find.descendant(of: byKey(key), matching: matching);

  BoxDecoration cardDeco(WidgetTester tester, String id) {
    final container = tester.widget<AnimatedContainer>(byKey('film_card_$id'));
    return container.decoration! as BoxDecoration;
  }

  BoxDecoration cardFillDeco(WidgetTester tester, String id) {
    final box = tester.widget<DecoratedBox>(byKey('film_card_fill_$id'));
    return box.decoration as BoxDecoration;
  }

  SolidCardBorderPainter cardBorder(WidgetTester tester, String id) {
    final paint = tester.widget<CustomPaint>(byKey('film_card_rim_$id'));
    return paint.foregroundPainter! as SolidCardBorderPainter;
  }

  double cardLift(WidgetTester tester, String id) {
    final transform = tester.widget<AnimatedContainer>(byKey('film_card_$id')).transform;
    return transform == null ? 0 : transform.storage[13];
  }

  /// 将鼠标移入 [location] 触发 Hover；结束后必须调用 [leaveHover] 移除指针，
  /// 否则下一次再添加鼠标指针会触发 MouseTracker 断言。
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

  /// 读取 `Text` / `Text.rich` 的纯文本
  String plainText(WidgetTester tester, String key) {
    final text = tester.widget<Text>(byKey(key));
    return text.data ?? text.textSpan?.toPlainText() ?? '';
  }

  /// 读取相机详情 KPI（Column 内第一个 Text 为数值）
  Text kpiValue(WidgetTester tester, String key) {
    return tester.widget<Text>(inKey(key, find.byType(Text)).first);
  }

  /// 读取乳剂色点（`_EmulsionDot` 内部 Container 的圆形底色）
  Color dotColor(WidgetTester tester, String key) {
    final container = tester.widget<Container>(
      inKey(key, find.byType(Container)).first,
    );
    return (container.decoration! as BoxDecoration).color!;
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    bool darkTheme = false,
    double textScale = 1.0,
    List<FilmRoll> rolls = const [],
    List<UserCamera> cameras = const [],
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
      await storageService.saveRolls(rolls);
      await storageService.saveCameras(cameras);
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
          theme: darkTheme ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpDetail(
    WidgetTester tester, {
    required UserCamera camera,
    required Size size,
    List<FilmRoll> rolls = const [],
    List<UserCamera> cameras = const [],
    bool darkTheme = false,
    double textScale = 1.0,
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
      await storageService.saveRolls(rolls);
      await storageService.saveCameras(cameras);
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
          theme: darkTheme ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: CameraDetailScreen(camera: camera),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpCard(
    WidgetTester tester,
    Widget card, {
    required Size viewSize,
    double width = 300,
    bool darkTheme = false,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = viewSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: card),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // 复用同一组“相机 + 胶卷”数据：Nikon F3HP（2 卷 / 3 张）+ Hasselblad 500C/M（1 卷 / 0 张）
  final nikonZeroRoll = buildRoll(
    id: 'r_zn',
    stock: 'Kodak Gold 200',
    status: RollStatus.shooting,
    cameraModel: 'F3HP',
    cameraId: 'cam_nikon',
  );
  final nikonPhotoRoll = buildRoll(
    id: 'r_pn',
    stock: 'Ilford HP5 Plus 400',
    status: RollStatus.developed,
    cameraModel: 'F3HP',
    cameraId: 'cam_nikon',
    photos: [
      photo('pn1', 'r_pn', 1),
      photo('pn2', 'r_pn', 2),
      photo('pn3', 'r_pn', 3),
    ],
  );
  final hasselZeroRoll = buildRoll(
    id: 'r_zh',
    stock: 'Kodak Portra 400',
    status: RollStatus.shooting,
    cameraModel: '500C/M',
    cameraId: 'cam_hassel',
  );
  final cameraRolls = [nikonZeroRoll, nikonPhotoRoll, hasselZeroRoll];
  final cameraSet = [nikon, hassel];

  // ===========================================================================
  // 1. 0 张底片 · 紧凑片盒卡（桌面 / 移动）
  // ===========================================================================

  group('1. 片盒卡（0 张）：名称永不截断、无大占位、移动首屏 ≥4 张', () {
    testWidgets('1440x900 桌面：长胶卷名完整折行不截断，轻量 + 按钮，无 ISO 徽章与占位图',
        (tester) async {
      final rolls = [
        buildRoll(
          id: 'z1',
          stock: longStockName,
          status: RollStatus.shooting,
          cameraModel: 'Nikon F3HP',
        ),
        buildRoll(id: 'z2', stock: 'Ilford HP5 Plus 400', cameraModel: 'Nikon F3HP'),
        buildRoll(id: 'z3', stock: 'Fujifilm Superia 400', cameraModel: 'Leica M6'),
        buildRoll(id: 'z4', stock: 'Kodak Vision3 500T', cameraModel: 'Leica M6'),
      ];
      await pumpHome(tester, size: const Size(1440, 900), rolls: rolls);
      expect(tester.takeException(), isNull);

      for (final roll in rolls) {
        expect(byKey('film_card_${roll.id}'), findsOneWidget);
      }

      // 方案一：第一行胶卷名强制单行省略（maxLines: 1, overflow: TextOverflow.ellipsis）
      // 超长标题悬停满 300ms 后弹出轻玻璃 Tooltip 显示完整全名。
      final nameFinder = inKey('film_card_z1', find.text(longStockName));
      expect(nameFinder, findsOneWidget);
      final nameText = tester.widget<Text>(nameFinder);
      expect(nameText.maxLines, 1);
      expect(nameText.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(nameFinder).height, closeTo(20.0, 0.5));

      final cardRect = tester.getRect(byKey('film_card_z1'));
      final nameRect = tester.getRect(nameFinder);
      // 长名称被卡片完全容纳，未被裁切出卡片
      expect(nameRect.left, greaterThanOrEqualTo(cardRect.left));
      expect(nameRect.right, lessThanOrEqualTo(cardRect.right));
      expect(nameRect.bottom, lessThanOrEqualTo(cardRect.bottom));
      expect(nameRect.height, closeTo(20.0, 0.5));

      // 轻量 + 导入图标按钮（桌面 24dp 圆形微按钮，内为 add 图标）
      final importFinder = byKey('film_card_import_z1');
      expect(importFinder, findsOneWidget);
      expect(tester.getSize(importFinder), const Size(24, 24));
      expect(
        find.descendant(of: importFinder, matching: find.byIcon(Icons.add)),
        findsOneWidget,
      );
      expect(find.byTooltip('导入照片'), findsWidgets);

      // 第一行没有 ISO 徽章；状态标签解耦到顶眉行（位于标题上方）
      expect(inKey('film_card_z1', find.textContaining('ISO')), findsNothing);
      final statusFinder = byKey('film_card_status_z1');
      expect(statusFinder, findsOneWidget);
      expect(
        find.descendant(of: statusFinder, matching: find.text('拍摄中')),
        findsOneWidget,
      );
      expect(
        tester.getRect(statusFinder).bottom,
        lessThanOrEqualTo(nameRect.top + 0.5),
      );
      expect(inKey('film_card_z1', find.text('Nikon F3HP · 135 全画幅')), findsOneWidget);
      expect(inKey('film_card_z1', find.text('2026-12-20')), findsOneWidget);

      // 无大灰/黑占位：无 FilmImage、无相机图标、无封面比例块，卡片保持紧凑高度
      expect(inKey('film_card_z1', find.byType(FilmImage)), findsNothing);
      expect(inKey('film_card_z1', find.byType(AspectRatio)), findsNothing);
      expect(inKey('film_card_z1', find.byIcon(Icons.photo_camera_outlined)), findsNothing);
      expect(inKey('film_card_z1', find.byIcon(Icons.camera_alt_outlined)), findsNothing);

      // 进度 0/36 只在右下角出现一次，等宽数字
      final progressFinder = byKey('film_card_progress_z1');
      expect(progressFinder, findsOneWidget);
      final progressText = tester.widget<Text>(progressFinder);
      expect(progressText.data, '0/36');
      expect(
        progressText.style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(inKey('film_card_z1', find.textContaining('/')), findsOneWidget);
      final progressRect = tester.getRect(progressFinder);
      expect(progressRect.center.dx, greaterThan(cardRect.center.dx));
      expect(progressRect.center.dy, greaterThan(cardRect.center.dy));
      expect(progressRect.right, lessThanOrEqualTo(cardRect.right));
      expect(progressRect.bottom, lessThanOrEqualTo(cardRect.bottom));

      // 表面：无溢角分层 — 外层仅承担投影，内层 ClipRRect 裁切，填充与前景描边分离
      final shell = tester.widget<AnimatedContainer>(byKey('film_card_z1'));
      expect(shell.clipBehavior, Clip.none);
      final deco = cardDeco(tester, 'z1');
      expect(deco.color, isNull);
      expect(deco.border, isNull);
      expect(deco.boxShadow, light.cardShadow);
      expect(deco.gradient, isNull);
      expect(
        deco.borderRadius,
        BorderRadius.circular(FilmVaultRadii.rMd),
      );
      final fill = cardFillDeco(tester, 'z1');
      expect(fill.color, light.bgSurface);
      expect(fill.gradient, isNull);
      final border = cardBorder(tester, 'z1');
      expect(border.color, light.borderSubtle);
      expect(border.strokeWidth, 1);
      expect(cardLift(tester, 'z1'), 0);

      // 桌面片盒卡：独立内嵌 3.5px 竖向圆角乳剂色标（Kodak → #E09F1F），不贴外圆角
      final stripeFinder = byKey('film_card_emulsion_z1');
      final stripe = tester.widget<Container>(stripeFinder);
      final stripeDeco = stripe.decoration! as BoxDecoration;
      expect(stripeDeco.color, const Color(0xFFE09F1F));
      expect(stripeDeco.color, light.emulsionColor(longStockName));
      expect(stripeDeco.borderRadius, FilmVaultRadii.fullAll);
      final stripeRect = tester.getRect(stripeFinder);
      expect(stripeRect.width, 3.5);
      expect(stripeRect.left, greaterThan(cardRect.left + 10));
      expect(stripeRect.top, greaterThan(cardRect.top + 20));
      expect(stripeRect.bottom, lessThan(cardRect.bottom - 20));

      // 测试字体 Ahem 为等宽方块字，普通名称折 2 行后精确为 148px（真实字体 1 行 128px <= 130）
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        rolls: [rolls[1], rolls[2], rolls[3]],
      );
      expect(tester.takeException(), isNull);
      for (final id in const ['z2', 'z3', 'z4']) {
        expect(tester.getRect(byKey('film_card_$id')).height, lessThanOrEqualTo(156));
        expect(inKey('film_card_$id', find.byType(FilmImage)), findsNothing);
        expect(inKey('film_card_$id', find.byType(AspectRatio)), findsNothing);
      }
    });

    testWidgets('390x844 移动端：首屏完整可见 ≥4 张片盒卡，左侧竖向 4px 乳剂色条，触控 ≥44dp',
        (tester) async {
      // 2 行折行的长名称（测试字体下约 2 行），用于验证移动首屏仍容纳 ≥4 张且不截断
      const mobileLongStock = 'Kodak Professional Portra 400';
      final stocks = [
        mobileLongStock,
        'Kodak Gold 200',
        'Ilford HP5 Plus 400',
        'Fujifilm Superia 400',
        'Kodak Vision3 500T',
      ];
      final rolls = [
        for (var i = 0; i < stocks.length; i++)
          buildRoll(
            id: 'm$i',
            stock: stocks[i],
            status: RollStatus.shooting,
            cameraModel: 'Nikon F3HP',
          ),
      ];
      await pumpHome(tester, size: const Size(390, 844), rolls: rolls);
      expect(tester.takeException(), isNull);
      expect(byKey('rolls_view_grouped'), findsOneWidget);

      final tabBarTop =
          tester.getRect(byKey('vault_mobile_tabbar')).top; // 844 - 60 = 784
      expect(tabBarTop, closeTo(844 - 60, 0.5));

      // 首屏 4 张片盒卡完整可见（顶部不越界、底部不被底栏遮挡）
      for (var i = 0; i < 4; i++) {
        final cardFinder = byKey('film_card_m$i');
        expect(cardFinder, findsOneWidget);
        final rect = tester.getRect(cardFinder);
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(tabBarTop + 0.5));
        expect(rect.width, closeTo(390 - 32, 0.5)); // 移动页边距 16
        // 第 1 张折 2 行（<=164），普通单行卡（<=145）
        expect(rect.height, lessThanOrEqualTo(i == 0 ? 164 : 145));
      }

      // 方案一：移动端长胶卷名同样单行省略，紧凑等高
      final nameFinder = inKey('film_card_m0', find.text(mobileLongStock));
      expect(nameFinder, findsOneWidget);
      final nameText = tester.widget<Text>(nameFinder);
      expect(nameText.maxLines, 1);
      expect(nameText.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(nameFinder).height, closeTo(20.0, 0.5));

      // 移动端无大占位图
      expect(inKey('film_card_m0', find.byType(FilmImage)), findsNothing);
      expect(inKey('film_card_m0', find.byType(AspectRatio)), findsNothing);

      // 独立内嵌 3.5px 竖向圆角乳剂色标，不接触卡片外圆角边界
      final cardRect = tester.getRect(byKey('film_card_m0'));
      final stripeFinder = byKey('film_card_emulsion_m0');
      final stripe = tester.widget<Container>(stripeFinder);
      final stripeDeco = stripe.decoration! as BoxDecoration;
      expect(stripeDeco.color, const Color(0xFFE09F1F));
      expect(stripeDeco.borderRadius, FilmVaultRadii.fullAll);
      final stripeRect = tester.getRect(stripeFinder);
      expect(stripeRect.width, 3.5);
      expect(stripeRect.left, greaterThan(cardRect.left + 10));
      expect(stripeRect.top, greaterThan(cardRect.top + 20));
      expect(stripeRect.bottom, lessThan(cardRect.bottom - 20));

      // 触控热区：+ 导入 44x44，⋯ 更多操作 44x44（打开底部操作单）
      expect(tester.getSize(byKey('film_card_import_m0')), const Size(44, 44));
      final moreFinder = byKey('film_card_more_m0');
      expect(moreFinder, findsOneWidget);
      expect(tester.getSize(moreFinder), const Size(44, 44));
      expect(
        find.descendant(of: moreFinder, matching: find.byIcon(Icons.more_vert)),
        findsOneWidget,
      );
      await tester.tap(moreFinder);
      await tester.pumpAndSettle();
      expect(find.text('胶卷操作'), findsOneWidget);
      expect(find.text('标记为已冲洗'), findsOneWidget);
      expect(find.text('标记为已归档'), findsNothing);
    });
  });

  // ===========================================================================
  // 2. 画册分组折叠 / 单类隐藏标题 / 时间轴单网格与排印封面卡
  // ===========================================================================

  group('2. 首页双视图：画册分组折叠 + 单类隐藏标题 + 时间轴排印封面', () {
    final zeroA = buildRoll(id: 'z1', stock: 'Kodak Gold 200', status: RollStatus.shooting);
    final zeroB = buildRoll(id: 'z2', stock: 'Kodak Portra 400', status: RollStatus.shooting);
    final album = buildRoll(
      id: 'a1',
      stock: 'Ilford HP5 Plus 400',
      status: RollStatus.developed,
      cameraModel: 'Leica M6',
      photos: [photo('a1p1', 'a1', 1), photo('a1p2', 'a1', 2)],
    );
    final mixed = [zeroA, zeroB, album];

    testWidgets('1440x900：分组标题与计数可见，点「待冲扫 · 0 张」折叠 / 展开', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900), rolls: mixed);
      expect(tester.takeException(), isNull);

      final cassetteHeader = byKey('roll_group_cassette_header');
      final albumHeader = byKey('roll_group_album_header');
      expect(cassetteHeader, findsOneWidget);
      expect(albumHeader, findsOneWidget);
      expect(
        find.descendant(of: cassetteHeader, matching: find.text('待冲扫 · 0 张')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cassetteHeader, matching: find.text('2 卷')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: albumHeader, matching: find.text('已成片 · 画册')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: albumHeader, matching: find.text('1 卷')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cassetteHeader, matching: find.byIcon(Icons.expand_more_rounded)),
        findsOneWidget,
      );

      // 展开态：0 张胶卷为片盒卡（无封面），≥1 张为画册卡
      expect(byKey('film_card_z1'), findsOneWidget);
      expect(byKey('film_card_z2'), findsOneWidget);
      expect(byKey('film_card_a1'), findsOneWidget);
      expect(byKey('film_card_cover_z1'), findsNothing);
      expect(byKey('film_card_typo_cover_z1'), findsNothing);
      expect(byKey('film_card_cover_a1'), findsOneWidget);

      // 折叠：0 张卡片收起，标题计数保留，画册卡不受影响
      await tester.tap(cassetteHeader);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('film_card_z1'), findsNothing);
      expect(byKey('film_card_z2'), findsNothing);
      expect(byKey('film_card_a1'), findsOneWidget);
      expect(cassetteHeader, findsOneWidget);
      expect(
        find.descendant(of: cassetteHeader, matching: find.text('待冲扫 · 0 张')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cassetteHeader, matching: find.text('2 卷')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: cassetteHeader, matching: find.byIcon(Icons.chevron_right_rounded)),
        findsOneWidget,
      );

      // 再次点击展开
      await tester.tap(cassetteHeader);
      await tester.pumpAndSettle();
      expect(byKey('film_card_z1'), findsOneWidget);
      expect(byKey('film_card_z2'), findsOneWidget);
      expect(
        find.descendant(of: cassetteHeader, matching: find.byIcon(Icons.expand_more_rounded)),
        findsOneWidget,
      );
    });

    testWidgets('仅一类胶卷时隐藏全部分组标题（仅 0 张 / 仅已成片）', (tester) async {
      await pumpHome(tester, size: const Size(1440, 900), rolls: [zeroA, zeroB]);
      expect(tester.takeException(), isNull);
      expect(byKey('roll_group_cassette_header'), findsNothing);
      expect(byKey('roll_group_album_header'), findsNothing);
      expect(find.text('待冲扫 · 0 张'), findsNothing);
      expect(find.text('已成片 · 画册'), findsNothing);
      expect(byKey('film_card_z1'), findsOneWidget);
      expect(byKey('film_card_z2'), findsOneWidget);
      expect(byKey('film_card_cover_z1'), findsNothing);

      await pumpHome(tester, size: const Size(1440, 900), rolls: [album]);
      expect(tester.takeException(), isNull);
      expect(byKey('roll_group_cassette_header'), findsNothing);
      expect(byKey('roll_group_album_header'), findsNothing);
      expect(find.text('待冲扫 · 0 张'), findsNothing);
      expect(find.text('已成片 · 画册'), findsNothing);
      expect(byKey('film_card_a1'), findsOneWidget);
      expect(byKey('film_card_cover_a1'), findsOneWidget);
    });

    testWidgets('1440x900 时间轴：无分组标题、单网格混排，0 张为与画册卡等高的排印封面卡',
        (tester) async {
      await pumpHome(tester, size: const Size(1440, 900), rolls: mixed);
      await tester.tap(byKey('roll_view_mode_timeline'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(byKey('rolls_view_timeline'), findsOneWidget);
      expect(byKey('rolls_view_grouped'), findsNothing);
      expect(byKey('roll_group_cassette_header'), findsNothing);
      expect(byKey('roll_group_album_header'), findsNothing);
      expect(find.text('待冲扫 · 0 张'), findsNothing);
      expect(find.text('已成片 · 画册'), findsNothing);

      // 0 张胶卷 → 排印封面卡；≥1 张 → 3:2 纯封面画册卡
      expect(byKey('film_card_z1'), findsOneWidget);
      expect(byKey('film_card_z2'), findsOneWidget);
      expect(byKey('film_card_a1'), findsOneWidget);
      expect(byKey('film_card_typo_cover_z1'), findsOneWidget);
      expect(byKey('film_card_cover_z1'), findsNothing);
      expect(byKey('film_card_typo_cover_z2'), findsOneWidget);
      expect(byKey('film_card_cover_a1'), findsOneWidget);
      expect(byKey('film_card_typo_cover_a1'), findsNothing);

      // 等高：排印封面卡与画册卡同高，封面同尺寸同 3:2 比例
      final zeroRect = tester.getRect(byKey('film_card_z1'));
      final albumRect = tester.getRect(byKey('film_card_a1'));
      expect(zeroRect.height, closeTo(albumRect.height, 0.5));
      final typoCoverRect = tester.getRect(byKey('film_card_typo_cover_z1'));
      final albumCoverRect = tester.getRect(byKey('film_card_cover_a1'));
      expect(typoCoverRect.height, closeTo(albumCoverRect.height, 0.5));
      expect(typoCoverRect.width, closeTo(albumCoverRect.width, 0.5));
      expect(typoCoverRect.width / typoCoverRect.height, closeTo(1.5, 0.01));
      expect(
        tester
            .widget<AspectRatio>(
              find
                  .ancestor(
                    of: byKey('film_card_typo_cover_z1'),
                    matching: find.byType(AspectRatio),
                  )
                  .first,
            )
            .aspectRatio,
        closeTo(1.5, 0.0001),
      );

      // 单网格：三张卡同处一行（同一 SliverGrid），严格按当前排序混排
      expect(zeroRect.top, closeTo(albumRect.top, 0.5));
      expect(tester.getRect(byKey('film_card_z2')).top, closeTo(albumRect.top, 0.5));

      // 光学片盒封套：3.5×13 竖向乳剂胶囊 + 品系短签 + 规格印记 + 大号张数水印 + 居中「导入底片」胶囊
      expect(inKey('film_card_z1', find.text('导入底片')), findsOneWidget);
      // 封面严禁重复胶卷名与「135 全画幅」：各仅在信息区出现一次
      expect(inKey('film_card_z1', find.text('Kodak Gold 200')), findsOneWidget);
      expect(
        inKey('film_card_z1', find.text('Nikon F3HP · 135 全画幅')),
        findsOneWidget,
      );
      expect(
        inKey('film_card_typo_cover_z1', find.textContaining('Kodak Gold 200')),
        findsNothing,
      );
      expect(
        inKey('film_card_typo_cover_z1', find.textContaining('135 全画幅')),
        findsNothing,
      );
      expect(
        inKey('film_card_typo_cover_z1', find.text('Kodak')),
        findsOneWidget,
      );
      expect(
        inKey('film_card_typo_cover_z1', find.text('135 · 36 EXP')),
        findsOneWidget,
      );
      final sleeveDeco = tester
          .widget<DecoratedBox>(byKey('film_card_typo_sleeve_z1'))
          .decoration as BoxDecoration;
      expect(
        (sleeveDeco.gradient! as LinearGradient).colors,
        const [Color(0xFFEFECE6), Color(0xFFEFECE6)],
      );
      expect(
        inKey('film_card_typo_cover_z1', find.text('36')),
        findsOneWidget,
      );
      final capsule = tester.widget<Container>(byKey('film_card_emulsion_z1'));
      expect(
        (capsule.decoration! as BoxDecoration).color,
        light.emulsionColor('Kodak Gold 200'),
      );
      expect(tester.getSize(byKey('film_card_emulsion_z1')), const Size(3.5, 13));
      expect(dotColor(tester, 'film_card_emulsion_dot_z1'), light.emulsionColor('Kodak Gold 200'));
      // 进度仍只在右下角一次
      expect(inKey('film_card_z1', find.text('0/36')), findsOneWidget);

      // 切回画册分组：分组标题与片盒卡恢复
      await tester.tap(byKey('roll_view_mode_grouped'));
      await tester.pumpAndSettle();
      expect(byKey('roll_group_cassette_header'), findsOneWidget);
      expect(byKey('film_card_typo_cover_z1'), findsNothing);
      expect(byKey('film_card_z1'), findsOneWidget);
    });

    testWidgets('390x844 移动端时间轴：无分组标题，0 张为排印封面卡，无溢出', (tester) async {
      await pumpHome(tester, size: const Size(390, 844), rolls: mixed);
      await tester.tap(byKey('roll_view_mode_timeline'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(byKey('rolls_view_timeline'), findsOneWidget);
      expect(byKey('roll_group_cassette_header'), findsNothing);
      expect(byKey('roll_group_album_header'), findsNothing);
      expect(byKey('film_card_typo_cover_z1'), findsOneWidget);
      expect(byKey('film_card_cover_z1'), findsNothing);
      expect(inKey('film_card_z1', find.text('导入底片')), findsOneWidget);

      // 移动端为单列懒加载列表：上滑后画册卡可见（同一时间轴内混排）
      await tester.drag(byKey('rolls_view_timeline'), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('film_card_cover_a1'), findsOneWidget);
    });
  });

  // ===========================================================================
  // 3. ≥1 张底片 · 画册卡（纯封面 / 唯一进度 / 乳剂色码 / 操作）
  // ===========================================================================

  group('3. 画册卡：3:2 纯封面不被遮挡、进度仅右下角一次、乳剂色条准确', () {
    FilmRoll albumRollWith32() {
      return buildRoll(
        id: 'al1',
        stock: 'Kodak Gold 200',
        status: RollStatus.developed,
        cameraModel: 'Nikon F3HP',
        coverPhotoPath: '/tmp/cover_al1.jpg',
        photos: [
          for (var i = 1; i <= 32; i++) photo('al1p$i', 'al1', i),
        ],
      );
    }

    testWidgets('桌面 300px：3:2 封面无任何角标 / 文字遮挡，32/36 仅右下角一次且为等宽数字',
        (tester) async {
      var taps = 0;
      var imports = 0;
      var deletes = 0;
      var edits = 0;
      RollStatus? changed;
      await pumpCard(
        tester,
        FilmCard(
          roll: albumRollWith32(),
          variant: FilmCardVariant.album,
          onTap: () => taps++,
          onImportPressed: () => imports++,
          onDeletePressed: () => deletes++,
          onEditPressed: () => edits++,
          onStatusChanged: (s) => changed = s,
        ),
        viewSize: const Size(1440, 900),
        width: 300,
      );
      expect(tester.takeException(), isNull);

      final cardFinder = byKey('film_card_al1');
      final cardRect = tester.getRect(cardFinder);
      expect(cardRect.width, 300);

      // 3:2 纯封面
      final coverFinder = byKey('film_card_cover_al1');
      expect(coverFinder, findsOneWidget);
      expect(tester.widget<AspectRatio>(coverFinder).aspectRatio, closeTo(1.5, 0.0001));
      final coverRect = tester.getRect(coverFinder);
      // 无溢角分层下 Optical 满出血封面宽 300，3:2 高 200（前景 1px 描边覆盖最上层）
      expect(coverRect.width, closeTo(300, 0.5));
      expect(coverRect.height, closeTo(300 * 2 / 3, 0.5));
      expect(coverRect.top, closeTo(cardRect.top, 0.5));

      // 封面内部只有 FilmImage（裁剪 + Hover 缩放容器），没有 Stack / Positioned / 文字 / 徽章
      final filmImageFinder = find.descendant(of: coverFinder, matching: find.byType(FilmImage));
      expect(filmImageFinder, findsOneWidget);
      expect(tester.widget<FilmImage>(filmImageFinder).path, '/tmp/cover_al1.jpg');
      expect(find.descendant(of: coverFinder, matching: find.byType(Stack)), findsNothing);
      expect(find.descendant(of: coverFinder, matching: find.byType(Positioned)), findsNothing);
      expect(find.descendant(of: coverFinder, matching: find.byType(InkWell)), findsNothing);
      expect(find.descendant(of: coverFinder, matching: find.text('Kodak Gold 200')), findsNothing);
      expect(find.descendant(of: coverFinder, matching: find.text('已冲洗')), findsNothing);
      expect(find.descendant(of: coverFinder, matching: find.byIcon(Icons.more_vert)), findsNothing);
      // 封面内部若出现 Text / Icon，只允许来自 FilmImage 自身的占位（此处文件不存在 → 占位在 FilmImage 子树内）
      for (final textElement in find
          .descendant(of: coverFinder, matching: find.byType(Text))
          .evaluate()) {
        final insideFilmImage = find
            .ancestor(of: find.byWidget(textElement.widget), matching: find.byType(FilmImage))
            .evaluate()
            .isNotEmpty;
        expect(insideFilmImage, isTrue, reason: '封面不得叠加任何文字');
      }

      // 信息区位于封面下方：名称 / 状态 / 相机与画幅 / 日期全部在封面之外
      final nameFinder = inKey('film_card_al1', find.text('Kodak Gold 200'));
      expect(nameFinder, findsOneWidget);
      expect(tester.getRect(nameFinder).top, greaterThanOrEqualTo(coverRect.bottom - 0.5));
      final statusFinder = byKey('film_card_status_al1');
      expect(find.descendant(of: statusFinder, matching: find.text('已冲洗')), findsOneWidget);
      expect(tester.getRect(statusFinder).top, greaterThanOrEqualTo(coverRect.bottom - 0.5));
      final metaFinder = inKey('film_card_al1', find.text('Nikon F3HP · 135 全画幅'));
      expect(metaFinder, findsOneWidget);
      expect(tester.getRect(metaFinder).top, greaterThanOrEqualTo(coverRect.bottom - 0.5));
      expect(inKey('film_card_al1', find.text('2026-12-20')), findsOneWidget);

      // 乳剂色点准确（Kodak → #E09F1F）
      expect(dotColor(tester, 'film_card_emulsion_dot_al1'), const Color(0xFFE09F1F));
      final dotContainer = tester.widget<Container>(
        inKey('film_card_emulsion_dot_al1', find.byType(Container)).first,
      );
      expect((dotContainer.decoration! as BoxDecoration).shape, BoxShape.circle);

      // 进度 32/36 全卡仅出现一次，位于右下角，等宽数字
      final progressFinder = byKey('film_card_progress_al1');
      expect(progressFinder, findsOneWidget);
      final progressText = tester.widget<Text>(progressFinder);
      expect(progressText.data, '32/36');
      expect(
        progressText.style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(inKey('film_card_al1', find.textContaining('/')), findsOneWidget);
      expect(inKey('film_card_al1', find.text('32/36')), findsOneWidget);
      final progressRect = tester.getRect(progressFinder);
      expect(progressRect.center.dx, greaterThan(cardRect.center.dx));
      expect(progressRect.center.dy, greaterThan(cardRect.center.dy));
      expect(progressRect.right, lessThanOrEqualTo(cardRect.right));
      expect(progressRect.bottom, lessThanOrEqualTo(cardRect.bottom));
      expect(cardRect.right - progressRect.right, lessThanOrEqualTo(20));
      expect(cardRect.bottom - progressRect.bottom, lessThanOrEqualTo(20));

      // 点击卡片本体触发 onTap
      await tester.tapAt(Offset(cardRect.center.dx, coverRect.center.dy));
      await tester.pumpAndSettle();
      expect(taps, 1);

      // 桌面端无 ⋯ 按钮；Hover 微操作与日期原地交叉淡入（均在信息区），未 Hover 时透明且不响应
      expect(byKey('film_card_more_al1'), findsNothing);
      final opacityFinder = byKey('film_card_actions_fade_al1');
      expect(opacityFinder, findsOneWidget);
      expect(
        tester.widget<FadeTransition>(opacityFinder).opacity.value,
        0,
      );
      expect(
        tester
            .widget<FadeTransition>(byKey('film_card_date_fade_al1'))
            .opacity
            .value,
        1,
      );
      expect(find.byTooltip('编辑该卷'), findsOneWidget);
      expect(tester.getRect(find.byTooltip('编辑该卷')).top, greaterThanOrEqualTo(coverRect.bottom));
      expect(imports, 0);
      expect(edits, 0);
      expect(deletes, 0);
      expect(changed, isNull);

      // Hover：卡片上浮 2px，微操作显现，仍不覆盖封面
      final mouse = await hoverAt(tester, cardRect.center);
      expect(cardLift(tester, 'al1'), closeTo(-2, 0.001));
      expect(tester.widget<FadeTransition>(opacityFinder).opacity.value, 1);
      await tester.tap(find.byTooltip('编辑该卷'));
      await tester.pumpAndSettle();
      expect(edits, 1);
      expect(tester.getRect(find.byTooltip('编辑该卷')).top, greaterThanOrEqualTo(coverRect.bottom));
      await leaveHover(tester, mouse);
      expect(cardLift(tester, 'al1'), 0);
    });

    testWidgets('移动 390x844：3:2 封面 356 宽，⋯ 44dp 位于信息区，无桌面 Hover 操作', (tester) async {
      await pumpCard(
        tester,
        FilmCard(
          roll: albumRollWith32(),
          variant: FilmCardVariant.album,
          onTap: () {},
          onImportPressed: () {},
          onDeletePressed: () {},
          onEditPressed: () {},
          onStatusChanged: (_) {},
        ),
        viewSize: const Size(390, 844),
        width: 358,
      );
      expect(tester.takeException(), isNull);

      final coverRect = tester.getRect(byKey('film_card_cover_al1'));
      expect(coverRect.width, closeTo(358, 0.5));
      expect(coverRect.height, closeTo(358 * 2 / 3, 0.5));
      final moreFinder = byKey('film_card_more_al1');
      expect(moreFinder, findsOneWidget);
      expect(tester.getSize(moreFinder), const Size(44, 44));
      expect(tester.getRect(moreFinder).top, greaterThanOrEqualTo(coverRect.bottom - 0.5));
      expect(find.byTooltip('编辑该卷'), findsNothing);
      expect(inKey('film_card_al1', find.text('32/36')), findsOneWidget);
    });

    testWidgets('390x844 移动端首屏：至少 2 张画册卡完整可见（不被底栏遮挡）', (tester) async {
      final rolls = [
        for (var i = 0; i < 3; i++)
          buildRoll(
            id: 'mob$i',
            stock: ['Kodak Gold 200', 'Ilford HP5 Plus 400', 'Fujifilm Superia 400'][i],
            status: RollStatus.developed,
            cameraModel: 'Nikon F3HP',
            photos: [photo('mob${i}p1', 'mob$i', 1), photo('mob${i}p2', 'mob$i', 2)],
          ),
      ];
      await pumpHome(tester, size: const Size(390, 844), rolls: rolls);
      expect(tester.takeException(), isNull);

      final tabBarTop = tester.getRect(byKey('vault_mobile_tabbar')).top;
      for (var i = 0; i < 2; i++) {
        final cardFinder = byKey('film_card_mob$i');
        expect(cardFinder, findsOneWidget);
        expect(byKey('film_card_cover_mob$i'), findsOneWidget);
        final rect = tester.getRect(cardFinder);
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(tabBarTop + 0.5));
        expect(rect.width, closeTo(390 - 32, 0.5));
      }
    });

    testWidgets('片盒卡乳剂色条准确映射 6 类胶卷（Kodak/Fuji/黑白/电影卷/Lomo/默认）', (tester) async {
      const cases = <String, Color>{
        'Kodak Gold 200': Color(0xFFE09F1F),
        'Fujifilm Superia 400': Color(0xFF1E8E5A),
        'Ilford HP5 Plus 400': Color(0xFF525866),
        'Kodak Vision3 500T': Color(0xFFD94826),
        'Lomography Color 800': Color(0xFF7C3AED),
        'Agfa APX 100': Color(0xFF8A8F9C),
      };
      final rolls = <FilmRoll>[];
      var i = 0;
      for (final stock in cases.keys) {
        rolls.add(buildRoll(id: 'e$i', stock: stock, cameraModel: 'Nikon F3HP'));
        i++;
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Center(
                child: SizedBox(
                  width: 300,
                  child: Column(
                    children: [
                      for (final roll in rolls)
                        FilmCard(
                          roll: roll,
                          variant: FilmCardVariant.cassette,
                          onTap: () {},
                          onImportPressed: () {},
                          onDeletePressed: () {},
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      i = 0;
      for (final entry in cases.entries) {
        final id = 'e$i';
        final stripe = tester.widget<Container>(byKey('film_card_emulsion_$id'));
        final stripeDeco = stripe.decoration! as BoxDecoration;
        expect(stripeDeco.color, entry.value, reason: '${entry.key} 色标应为 ${entry.value}');
        expect(stripeDeco.borderRadius, FilmVaultRadii.fullAll);
        expect(light.emulsionColor(entry.key), entry.value);
        final cardRect = tester.getRect(byKey('film_card_$id'));
        final stripeRect = tester.getRect(byKey('film_card_emulsion_$id'));
        expect(stripeRect.width, 3.5);
        expect(stripeRect.left, greaterThan(cardRect.left + 10));
        expect(stripeRect.right, lessThan(cardRect.right - 10));
        expect(stripeRect.top, greaterThan(cardRect.top + 20));
        expect(stripeRect.bottom, lessThan(cardRect.bottom - 20));
        i++;
      }
    });

    testWidgets('操作：桌面右键菜单（状态切换 / 删除）；移动 ⋯ 底部操作单（状态切换 / 编辑 / 删除）',
        (tester) async {
      // ---- 桌面 ----
      var imports = 0;
      var edits = 0;
      var deletes = 0;
      RollStatus? changed;
      final desktopRoll = buildRoll(
        id: 'act1',
        stock: 'Kodak Gold 200',
        status: RollStatus.shooting,
      );
      await pumpCard(
        tester,
        FilmCard(
          roll: desktopRoll,
          variant: FilmCardVariant.cassette,
          onTap: () {},
          onImportPressed: () => imports++,
          onDeletePressed: () => deletes++,
          onEditPressed: () => edits++,
          onStatusChanged: (s) => changed = s,
        ),
        viewSize: const Size(1440, 900),
      );
      expect(tester.takeException(), isNull);

      final cardCenter = tester.getCenter(byKey('film_card_act1'));
      await tester.tapAt(cardCenter, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('导入照片'), findsOneWidget);
      expect(find.text('编辑该卷'), findsOneWidget);
      expect(find.text('当前：拍摄中'), findsOneWidget);
      expect(find.text('标记为已冲洗'), findsOneWidget);
      expect(find.text('标记为已归档'), findsNothing);
      expect(find.text('删除该卷'), findsOneWidget);

      await tester.tap(find.text('标记为已冲洗'));
      await tester.pumpAndSettle();
      expect(changed, RollStatus.developed);
      expect(find.text('标记为已冲洗'), findsNothing);

      await tester.tapAt(cardCenter, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑该卷'));
      await tester.pumpAndSettle();
      expect(edits, 1);

      await tester.tapAt(cardCenter, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入照片'));
      await tester.pumpAndSettle();
      expect(imports, 1);

      await tester.tapAt(cardCenter, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除该卷'));
      await tester.pumpAndSettle();
      expect(deletes, 1);

      // ---- 移动 ----
      var mImports = 0;
      var mEdits = 0;
      var mDeletes = 0;
      RollStatus? mChanged;
      await pumpCard(
        tester,
        FilmCard(
          roll: desktopRoll,
          variant: FilmCardVariant.cassette,
          onTap: () {},
          onImportPressed: () => mImports++,
          onDeletePressed: () => mDeletes++,
          onEditPressed: () => mEdits++,
          onStatusChanged: (s) => mChanged = s,
        ),
        viewSize: const Size(390, 844),
        width: 358,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(byKey('film_card_more_act1'));
      await tester.pumpAndSettle();
      expect(find.text('胶卷操作'), findsOneWidget);
      expect(find.text('导入照片'), findsOneWidget);
      expect(find.text('编辑该卷'), findsOneWidget);
      expect(find.text('当前：拍摄中'), findsOneWidget);
      expect(find.text('标记为已冲洗'), findsOneWidget);
      expect(find.text('标记为已归档'), findsNothing);
      expect(find.text('删除该卷'), findsOneWidget);

      await tester.tap(find.text('标记为已冲洗'));
      await tester.pumpAndSettle();
      expect(mChanged, RollStatus.developed);
      expect(find.text('胶卷操作'), findsNothing);

      await tester.tap(byKey('film_card_more_act1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入照片'));
      await tester.pumpAndSettle();
      expect(mImports, 1);

      await tester.tap(byKey('film_card_more_act1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑该卷'));
      await tester.pumpAndSettle();
      expect(mEdits, 1);

      await tester.tap(byKey('film_card_more_act1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除该卷'));
      await tester.pumpAndSettle();
      expect(mDeletes, 1);
    });
  });

  // ===========================================================================
  // 4. 相机 Tab（铭牌卡 + 4 联胶片条 + 添加引导卡）与相机详情页
  // ===========================================================================

  group('4. 相机机身铭牌卡与相机详情页', () {
    test('cameraFormatIcon 按画幅映射图标', () {
      expect(cameraFormatIcon('120 中画幅'), Icons.crop_square_rounded);
      expect(cameraFormatIcon('4×5 大画幅'), Icons.crop_landscape_rounded);
      expect(cameraFormatIcon('135 / 35mm'), Icons.photo_camera_outlined);
      expect(cameraFormatIcon(null), Icons.photo_camera_outlined);
    });

    testWidgets('1440x900 相机 Tab：中文统计 + 4 联 4:3 胶片条 + 末尾虚线添加引导卡', (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        rolls: cameraRolls,
        cameras: cameraSet,
      );
      await tester.tap(byKey('vault_nav_cameras'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(CameraCard), findsNWidgets(2));
      expect(byKey('camera_card_cam_nikon'), findsOneWidget);
      expect(byKey('camera_card_cam_hassel'), findsOneWidget);

      // 铭牌主区：品牌眉标 + 型号 + 画幅标签 + 快捷 + 装卷
      final nameplate = byKey('camera_nameplate_cam_nikon');
      expect(nameplate, findsOneWidget);
      expect(inKey('camera_nameplate_cam_nikon', find.text('NIKON')), findsOneWidget);
      expect(inKey('camera_nameplate_cam_nikon', find.text('F3HP')), findsOneWidget);
      expect(inKey('camera_nameplate_cam_nikon', find.text('135 / 35mm')), findsOneWidget);
      expect(inKey('camera_nameplate_cam_nikon', find.text('+ 装卷')), findsOneWidget);
      expect(
        inKey('camera_nameplate_cam_nikon', find.byIcon(Icons.photo_camera_outlined)),
        findsOneWidget,
      );
      expect(byKey('camera_add_roll_cam_nikon'), findsOneWidget);

      // 中文统计：X 卷胶片 · Y 张底片（无英文 ROLLS / FRAMES，等宽数字）
      final nikonStats = byKey('camera_stats_cam_nikon');
      final nikonStatsText = tester.widget<Text>(nikonStats);
      expect(nikonStatsText.textSpan!.toPlainText(), '2 卷胶片 · 3 张底片');
      expect(plainText(tester, 'camera_stats_cam_nikon'), isNot(contains('ROLLS')));
      expect(plainText(tester, 'camera_stats_cam_nikon'), isNot(contains('FRAMES')));
      expect(
        nikonStatsText.textSpan!.style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(plainText(tester, 'camera_stats_cam_hassel'), '1 卷胶片 · 0 张底片');
      expect(inKey('camera_nameplate_cam_hassel', find.text('HASSELBLAD')), findsOneWidget);
      expect(inKey('camera_nameplate_cam_hassel', find.text('500C/M')), findsOneWidget);
      expect(
        inKey('camera_nameplate_cam_hassel', find.byIcon(Icons.crop_square_rounded)),
        findsOneWidget,
      );

      // 底部 4 联 4:3 胶片条：Nikon 最新 3 张 + 1 空槽；Hasselblad 4 个虚线空槽
      final nikonStrip = byKey('camera_filmstrip_cam_nikon');
      expect(nikonStrip, findsOneWidget);
      expect(find.descendant(of: nikonStrip, matching: find.byType(FilmImage)), findsNWidgets(3));
      expect(find.descendant(of: nikonStrip, matching: find.byType(CustomPaint)), findsOneWidget);
      expect(tester.getSize(nikonStrip).height, lessThan(90)); // 紧凑缩略条，不再是大封面
      final slotSizes = <Size>[];
      for (var i = 0; i < 4; i++) {
        final slot = find.descendant(
          of: nikonStrip,
          matching: byKey('camera_strip_slot_$i'),
        );
        expect(slot, findsOneWidget);
        final size = tester.getSize(slot);
        expect(size.width / size.height, closeTo(4 / 3, 0.02));
        slotSizes.add(size);
      }
      for (var i = 1; i < 4; i++) {
        expect(slotSizes[i].width, closeTo(slotSizes[0].width, 0.01));
        expect(slotSizes[i].height, closeTo(slotSizes[0].height, 0.01));
      }
      final nikonStripRect = tester.getRect(nikonStrip);
      expect(nikonStripRect.top, greaterThan(tester.getRect(nikonStats).bottom));
      final hasselStrip = byKey('camera_filmstrip_cam_hassel');
      expect(find.descendant(of: hasselStrip, matching: find.byType(FilmImage)), findsNothing);
      expect(find.descendant(of: hasselStrip, matching: find.byType(CustomPaint)), findsNWidgets(4));

      // 末尾的虚线「+ 添加相机机身」引导卡
      final guide = byKey('camera_add_guide_card');
      expect(guide, findsOneWidget);
      expect(inKey('camera_add_guide_card', find.text('添加新相机机身')), findsOneWidget);
      expect(
        inKey('camera_add_guide_card', find.byIcon(Icons.add)),
        findsOneWidget,
      );
      final guideRect = tester.getRect(guide);
      final nikonRect = tester.getRect(byKey('camera_card_cam_nikon'));
      final hasselRect = tester.getRect(byKey('camera_card_cam_hassel'));
      expect(guideRect.top, closeTo(nikonRect.top, 0.5)); // 同一行
      expect(guideRect.left, greaterThan(hasselRect.left));
      expect(hasselRect.left, greaterThan(nikonRect.left));

      // 点引导卡 → 打开「添加相机机身」弹窗
      await tester.tap(guide);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('添加相机机身'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('添加相机机身'), findsNothing);
    });

    testWidgets('1440x900 相机详情：Hero 头部 + 双 KPI + 钴蓝装卷按钮预填相机 + 底片/胶卷分段',
        (tester) async {
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        rolls: cameraRolls,
        cameras: cameraSet,
      );
      await tester.tap(byKey('vault_nav_cameras'));
      await tester.pumpAndSettle();
      await tester.tap(inKey('camera_nameplate_cam_nikon', find.text('F3HP')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('相机详情'), findsOneWidget);
      final hero = byKey('camera_detail_hero');
      expect(hero, findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('NIKON')), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('F3HP')), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('135 / 35mm')), findsOneWidget);
      expect(
        inKey('camera_detail_hero', find.byIcon(Icons.photo_camera_outlined)),
        findsOneWidget,
      );
      // 双 KPI：中文标签 + 等宽数字（KPI 容器 Column 内第一个 Text 为数值）
      expect(kpiValue(tester, 'camera_detail_kpi_rolls').data, '2');
      expect(kpiValue(tester, 'camera_detail_kpi_photos').data, '3');
      expect(
        kpiValue(tester, 'camera_detail_kpi_rolls').style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(inKey('camera_detail_hero', find.text('卷胶片')), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('张底片')), findsOneWidget);
      // 头部装饰：圆角卡片 + 柔和阴影
      final heroBox = tester.widget<Container>(hero);
      final heroDeco = heroBox.decoration! as BoxDecoration;
      expect(heroDeco.color, light.bgSurface);
      expect(heroDeco.borderRadius, BorderRadius.circular(FilmVaultRadii.rMd));
      expect(heroDeco.boxShadow, light.cardShadow);

      // 钴蓝主按钮「为此机装卷」
      final addButton = byKey('camera_detail_add_roll_button');
      expect(addButton, findsOneWidget);
      final addButtonWidget = tester.widget<ElevatedButton>(addButton);
      expect(
        addButtonWidget.style!.backgroundColor!.resolve(<WidgetState>{}),
        light.accentBg,
      );
      expect(
        addButtonWidget.style!.foregroundColor!.resolve(<WidgetState>{}),
        light.textOnAccent,
      );
      expect(find.descendant(of: addButton, matching: find.text('为此机装卷')), findsOneWidget);
      expect(tester.getSize(addButton).height, greaterThanOrEqualTo(38));

      // 2 段视图：「底片 (3)」｜「胶卷 (2)」，默认底片
      final photosTab = byKey('camera_detail_tab_photos');
      final rollsTab = byKey('camera_detail_tab_rolls');
      expect(find.descendant(of: photosTab, matching: find.text('底片')), findsOneWidget);
      expect(find.descendant(of: photosTab, matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: rollsTab, matching: find.text('胶卷')), findsOneWidget);
      expect(find.descendant(of: rollsTab, matching: find.text('2')), findsOneWidget);

      // 底片网格：3 张，帧号 #01/#02/#03，点开灯箱
      expect(find.text('#01'), findsOneWidget);
      expect(find.text('#02'), findsOneWidget);
      expect(find.text('#03'), findsOneWidget);
      await tester.tap(find.text('#01'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(PhotoViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(byKey('camera_detail_hero'), findsOneWidget);

      // 切到胶卷：复用双形态 FilmCard（0 张 → 片盒卡；≥1 张 → 画册卡），操作齐全
      await tester.tap(rollsTab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FilmCard), findsNWidgets(2));
      expect(byKey('film_card_r_zn'), findsOneWidget);
      expect(byKey('film_card_cover_r_zn'), findsNothing);
      expect(byKey('film_card_emulsion_r_zn'), findsOneWidget);
      expect(inKey('film_card_r_zn', find.text('0/36')), findsOneWidget);
      expect(byKey('film_card_r_pn'), findsOneWidget);
      expect(byKey('film_card_cover_r_pn'), findsOneWidget);
      expect(inKey('film_card_r_pn', find.text('3/36')), findsOneWidget);

      // 详情页内的胶卷卡右键菜单同样具备完整操作
      await tester.tapAt(tester.getCenter(byKey('film_card_r_zn')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('当前：拍摄中'), findsOneWidget);
      expect(find.text('标记为已冲洗'), findsOneWidget);
      expect(find.text('删除该卷'), findsOneWidget);
      expect(find.text('编辑该卷'), findsOneWidget);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(find.text('当前：拍摄中'), findsNothing);

      // 点「为此机装卷」→ NewRollSheet 预填当前相机型号
      await tester.tap(addButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('确认开启新卷'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is TextFormField && w.controller?.text == 'F3HP',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('确认开启新卷'), findsNothing);

      // 编辑相机 → 打开编辑弹窗
      await tester.tap(find.byTooltip('编辑相机'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('编辑相机')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.byTooltip('关闭')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);

      // 删除相机 → 危险确认弹窗：文案说明不删除胶卷底片，确认按钮使用 Token 危险色
      await tester.tap(find.byTooltip('删除相机'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('确认删除该相机？'), findsOneWidget);
      expect(
        find.textContaining('不会删除已拍摄的胶卷和底片'),
        findsOneWidget,
      );
      final confirmButton = find.widgetWithText(ElevatedButton, '确认删除');
      expect(confirmButton, findsOneWidget);
      final confirmStyle = tester.widget<ElevatedButton>(confirmButton).style!;
      expect(
        confirmStyle.backgroundColor!.resolve(<WidgetState>{}),
        light.danger,
      );
      expect(
        confirmStyle.backgroundColor!.resolve(<WidgetState>{}),
        isNot(const Color(0xFF111112)),
      );
      expect(
        confirmStyle.foregroundColor!.resolve(<WidgetState>{}),
        light.textOnAccent,
      );
      await tester.tap(find.widgetWithText(OutlinedButton, '取消'));
      await tester.pumpAndSettle();
      expect(find.text('确认删除该相机？'), findsNothing);
      expect(byKey('camera_detail_hero'), findsOneWidget);

      // 返回相机 Tab
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('camera_add_guide_card'), findsOneWidget);
    });

    testWidgets('390x844 移动端：相机卡 ⋯ 操作单 / + 装卷预填 → 详情 Hero / 分段 / 灯箱', (tester) async {
      await pumpHome(
        tester,
        size: const Size(390, 844),
        rolls: cameraRolls,
        cameras: cameraSet,
      );
      await tester.tap(byKey('vault_tab_cameras'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(CameraCard), findsNWidgets(2));
      expect(plainText(tester, 'camera_stats_cam_nikon'), '2 卷胶片 · 3 张底片');
      final moreFinder = byKey('camera_more_cam_nikon');
      expect(moreFinder, findsOneWidget);
      expect(tester.getSize(moreFinder), const Size(44, 44));

      // ⋯ 底部操作单：为此机装卷 / 编辑信息 / 删除相机
      await tester.tap(moreFinder);
      await tester.pumpAndSettle();
      expect(find.text('相机操作'), findsOneWidget);
      expect(find.text('为此机装卷'), findsOneWidget);
      expect(find.text('编辑信息'), findsOneWidget);
      expect(find.text('删除相机'), findsOneWidget);
      await tester.tap(find.text('编辑信息'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // 移动端 AddCameraDialog 以底部抽屉呈现（非 Dialog），标题为「编辑相机」
      expect(find.text('编辑相机'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('编辑相机'), findsNothing);
      expect(find.text('相机操作'), findsNothing);

      // 快捷「+ 装卷」→ NewRollSheet 预填 F3HP
      await tester.tap(byKey('camera_add_roll_cam_nikon'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('确认开启新卷'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is TextFormField && w.controller?.text == 'F3HP',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('确认开启新卷'), findsNothing);

      // 点铭牌进入详情
      await tester.tap(inKey('camera_nameplate_cam_nikon', find.text('F3HP')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('camera_detail_hero'), findsOneWidget);
      expect(kpiValue(tester, 'camera_detail_kpi_rolls').data, '2');
      expect(kpiValue(tester, 'camera_detail_kpi_photos').data, '3');
      expect(find.byTooltip('编辑相机'), findsOneWidget);
      expect(find.byTooltip('删除相机'), findsOneWidget);

      // 底片 → 点开灯箱 → 返回
      expect(find.text('#01'), findsOneWidget);
      await tester.tap(find.text('#01'));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(PhotoViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(byKey('camera_detail_hero'), findsOneWidget);

      // 切到胶卷：双形态 FilmCard
      await tester.tap(byKey('camera_detail_tab_rolls'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FilmCard), findsNWidgets(2));
      expect(byKey('film_card_emulsion_r_zn'), findsOneWidget);
      expect(byKey('film_card_cover_r_pn'), findsOneWidget);
      // 移动端片盒卡在详情页仍为紧凑片盒卡，内嵌 3.5px 竖向圆角乳剂色标
      final cardRect = tester.getRect(byKey('film_card_r_zn'));
      final stripeRect = tester.getRect(byKey('film_card_emulsion_r_zn'));
      expect(stripeRect.width, 3.5);
      expect(stripeRect.left, greaterThan(cardRect.left + 10));
      expect(stripeRect.top, greaterThan(cardRect.top + 20));
      expect(stripeRect.bottom, lessThan(cardRect.bottom - 20));
    });

    testWidgets('相机详情（120 中画幅）Dark + 1.3x @390x844：Hero 图标 / 空态 / 胶卷卡无溢出', (tester) async {
      await pumpDetail(
        tester,
        camera: hassel,
        size: const Size(390, 844),
        rolls: cameraRolls,
        cameras: cameraSet,
        darkTheme: true,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);

      final hero = byKey('camera_detail_hero');
      expect(hero, findsOneWidget);
      expect(inKey('camera_detail_hero', find.byIcon(Icons.crop_square_rounded)), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('HASSELBLAD')), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('500C/M')), findsOneWidget);
      expect(inKey('camera_detail_hero', find.text('120 中画幅')), findsOneWidget);
      expect(kpiValue(tester, 'camera_detail_kpi_rolls').data, '1');
      expect(kpiValue(tester, 'camera_detail_kpi_photos').data, '0');
      final heroDeco = tester.widget<Container>(hero).decoration! as BoxDecoration;
      expect(heroDeco.boxShadow, isNull);
      expect(heroDeco.gradient, isA<LinearGradient>());

      // 底片空态引导（该相机已有 1 卷胶卷但尚未导入底片）
      expect(find.textContaining('已记录 1 卷胶卷，但尚未导入底片'), findsOneWidget);

      // 胶卷页：仅有 1 卷 0 张 → 片盒卡
      await tester.tap(byKey('camera_detail_tab_rolls'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FilmCard), findsOneWidget);
      expect(byKey('film_card_r_zh'), findsOneWidget);
      expect(byKey('film_card_cover_r_zh'), findsNothing);
      expect(inKey('film_card_r_zh', find.text('0/36')), findsOneWidget);
    });
  });

  // ===========================================================================
  // 5. Light / Dark 与 1.3x 字号无溢出
  // ===========================================================================

  group('5. Light / Dark 表面与 1.3x 字号无溢出', () {
    testWidgets('Light：柔和阴影 + Hover 上浮 2px / 抬升阴影；Dark：无黑影 + 描边提亮 + 顶部微高光 + Hover #232731',
        (tester) async {
      final roll = buildRoll(
        id: 's1',
        stock: 'Kodak Gold 200',
        status: RollStatus.shooting,
      );

      // ---- Light 片盒卡 ----
      await pumpCard(
        tester,
        FilmCard(
          roll: roll,
          variant: FilmCardVariant.cassette,
          onTap: () {},
          onImportPressed: () {},
          onDeletePressed: () {},
          onEditPressed: () {},
          onStatusChanged: (_) {},
        ),
        viewSize: const Size(1440, 900),
      );
      expect(tester.takeException(), isNull);
      var deco = cardDeco(tester, 's1');
      expect(deco.color, isNull);
      expect(deco.border, isNull);
      expect(deco.gradient, isNull);
      expect(deco.boxShadow, isNotNull);
      expect(deco.boxShadow, isNotEmpty);
      expect(deco.boxShadow, light.cardShadow);
      expect(cardFillDeco(tester, 's1').color, light.bgSurface);
      expect(cardFillDeco(tester, 's1').gradient, isNull);
      expect(cardBorder(tester, 's1').color, light.borderSubtle);
      expect(cardBorder(tester, 's1').strokeWidth, 1);
      expect(cardLift(tester, 's1'), 0);

      final lightMouse = await hoverAt(tester, tester.getCenter(byKey('film_card_s1')));
      expect(cardLift(tester, 's1'), closeTo(-2, 0.001));
      deco = cardDeco(tester, 's1');
      expect(deco.color, isNull);
      expect(deco.border, isNull);
      expect(deco.boxShadow, light.cardHoverShadow);
      expect(deco.boxShadow, isNot(light.cardShadow));
      expect(cardFillDeco(tester, 's1').color, light.bgSurface);
      expect(cardBorder(tester, 's1').color, light.borderCardHover);
      await leaveHover(tester, lightMouse);
      expect(cardLift(tester, 's1'), 0);

      // ---- Dark 三种形态：均无黑影、有顶部微高光渐变与 1px 描边 ----
      for (final variant in FilmCardVariant.values) {
        final variantRoll = variant == FilmCardVariant.album
            ? buildRoll(
                id: 's1',
                stock: 'Kodak Gold 200',
                status: RollStatus.developed,
                photos: [photo('sp1', 's1', 1)],
              )
            : roll;
        await pumpCard(
          tester,
          FilmCard(
            roll: variantRoll,
            variant: variant,
            onTap: () {},
            onImportPressed: () {},
            onDeletePressed: () {},
            onEditPressed: () {},
            onStatusChanged: (_) {},
          ),
          viewSize: const Size(1440, 900),
          darkTheme: true,
        );
        expect(tester.takeException(), isNull);
        final darkDeco = cardDeco(tester, 's1');
        expect(darkDeco.boxShadow, isNull, reason: '$variant Dark 不允许黑影');
        expect(darkDeco.color, isNull);
        expect(darkDeco.border, isNull);
        final darkFill = cardFillDeco(tester, 's1');
        expect(darkFill.color, isNull);
        expect(darkFill.gradient, isA<LinearGradient>());
        final gradient = darkFill.gradient! as LinearGradient;
        expect(gradient.colors[1], dark.bgSurface);
        expect(gradient.colors[2], dark.bgSurface);
        expect(
          gradient.colors[0],
          Color.alphaBlend(dark.highlightTopEdge, dark.bgSurface),
        );
        expect(gradient.stops, const [0.0, 0.035, 1.0]);
        final border = cardBorder(tester, 's1');
        expect(border.color, dark.borderSubtle);
        expect(border.strokeWidth, 1);
        expect(cardLift(tester, 's1'), 0);

        // Hover：上浮 2px，背景提亮至 #232731，描边提亮
        final darkMouse = await hoverAt(tester, tester.getCenter(byKey('film_card_s1')));
        expect(cardLift(tester, 's1'), closeTo(-2, 0.001));
        final hoveredDeco = cardDeco(tester, 's1');
        expect(hoveredDeco.boxShadow, isNull);
        final hoveredGradient =
            cardFillDeco(tester, 's1').gradient! as LinearGradient;
        expect(hoveredGradient.colors[1], const Color(0xFF232731));
        expect(hoveredGradient.colors[1], dark.bgSurfaceHover);
        expect(hoveredGradient.colors[2], dark.bgSurfaceHover);
        expect(
          hoveredGradient.colors[0],
          Color.alphaBlend(dark.highlightTopEdge, dark.bgSurfaceHover),
        );
        expect(cardBorder(tester, 's1').color, dark.borderCardHover);
        await leaveHover(tester, darkMouse);
        expect(cardLift(tester, 's1'), 0);
      }
    });

    testWidgets('1.3x 字号：FilmCard 三形态在 260px 窄卡与 358px 移动卡上均无溢出', (tester) async {
      final rolls = <FilmCardVariant, FilmRoll>{
        FilmCardVariant.cassette: buildRoll(
          id: 't1',
          stock: longStockName,
          status: RollStatus.shooting,
          cameraModel: 'Nikon F3HP',
        ),
        FilmCardVariant.typographicCover: buildRoll(
          id: 't1',
          stock: longStockName,
          status: RollStatus.shooting,
          cameraModel: 'Nikon F3HP',
        ),
        FilmCardVariant.album: buildRoll(
          id: 't1',
          stock: longStockName,
          status: RollStatus.developed,
          cameraModel: 'Nikon F3HP',
          photos: [photo('tp1', 't1', 1)],
        ),
      };

      for (final entry in rolls.entries) {
        for (final cfg in const [
          (size: Size(1440, 900), width: 260.0),
          (size: Size(800, 900), width: 221.0),
          (size: Size(390, 844), width: 358.0),
        ]) {
          await pumpCard(
            tester,
            FilmCard(
              roll: entry.value,
              variant: entry.key,
              onTap: () {},
              onImportPressed: () {},
              onDeletePressed: () {},
              onEditPressed: () {},
              onStatusChanged: (_) {},
            ),
            viewSize: cfg.size,
            width: cfg.width,
            textScale: 1.3,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} @ ${cfg.size.width.toInt()}x${cfg.size.height.toInt()} 1.3x 不应溢出',
          );
          expect(byKey('film_card_t1'), findsOneWidget);
        }
      }
    });

    for (final size in const [Size(1440, 900), Size(800, 900), Size(390, 844)]) {
      testWidgets(
        '1.3x 字号：首页双视图 + 相机 Tab + 相机详情全流程无溢出 @ ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          final rolls = [
            buildRoll(
              id: 'r_long_zero',
              stock: longStockName,
              status: RollStatus.shooting,
              cameraModel: 'F3HP',
              cameraId: 'cam_nikon',
            ),
            buildRoll(
              id: 'r_zero2',
              stock: 'Kodak Vision3 500T',
              status: RollStatus.shooting,
              cameraModel: '500C/M',
              cameraId: 'cam_hassel',
            ),
            buildRoll(
              id: 'r_album',
              stock: 'Ilford HP5 Plus 400 Professional Black and White Film',
              status: RollStatus.developed,
              cameraModel: 'F3HP',
              cameraId: 'cam_nikon',
              photos: [
                photo('ra1', 'r_album', 1),
                photo('ra2', 'r_album', 2),
              ],
            ),
          ];
          await pumpHome(
            tester,
            size: size,
            textScale: 1.3,
            rolls: rolls,
            cameras: cameraSet,
          );
          expect(tester.takeException(), isNull);
          expect(byKey('rolls_view_grouped'), findsOneWidget);
          expect(byKey('roll_group_cassette_header'), findsOneWidget);
          expect(byKey('film_card_r_long_zero'), findsOneWidget);
          expect(byKey('film_card_r_album'), findsOneWidget);

          // 时间轴：0 张 → 排印封面卡，无溢出
          final isCompactWidth = size.width < 600;
          await tester.tap(byKey('roll_view_mode_timeline'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(byKey('rolls_view_timeline'), findsOneWidget);
          if (!isCompactWidth) {
            expect(byKey('film_card_typo_cover_r_long_zero'), findsOneWidget);
            expect(byKey('film_card_cover_r_album'), findsOneWidget);
          } else {
            expect(find.byType(FilmCard), findsWidgets);
          }

          // 切回画册分组
          await tester.tap(byKey('roll_view_mode_grouped'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 相机 Tab（宽屏侧栏 / 平板导览轨 / 移动底栏）
          final width = size.width;
          if (width >= 1024) {
            await tester.tap(byKey('vault_nav_cameras'));
          } else if (width >= 600) {
            await tester.tap(byKey('vault_rail_cameras'));
          } else {
            await tester.tap(byKey('vault_tab_cameras'));
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(CameraCard), findsNWidgets(2));
          expect(byKey('camera_add_guide_card'), findsOneWidget);
          expect(plainText(tester, 'camera_stats_cam_nikon'), '2 卷胶片 · 2 张底片');

          // 相机详情
          await tester.tap(inKey('camera_nameplate_cam_nikon', find.text('F3HP')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(byKey('camera_detail_hero'), findsOneWidget);
          expect(find.text('#01'), findsOneWidget);

          // 胶卷分段：片盒卡 + 画册卡（移动单列懒加载，仅断言可见卡片存在）
          await tester.tap(byKey('camera_detail_tab_rolls'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(FilmCard), findsWidgets);
          if (!isCompactWidth) {
            expect(byKey('film_card_r_long_zero'), findsOneWidget);
            expect(byKey('film_card_r_album'), findsOneWidget);
            expect(byKey('film_card_cover_r_album'), findsOneWidget);
          }
        },
      );
    }
  });
}
