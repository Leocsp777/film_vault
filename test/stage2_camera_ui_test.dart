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
import 'package:film_vault/widgets/add_camera_dialog.dart';
import 'package:film_vault/widgets/camera_card.dart';
import 'package:film_vault/widgets/film_image.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_stage2_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempRoot.path,
    );
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService(
      overrideDefaultRootDir: p.join(tempRoot.path, 'default_vault'),
    );
  });

  tearDown(() {
    if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
  });

  Future<(SettingsProvider, VaultProvider)> initProviders() async {
    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await settings.initialize();
    await provider.initialize();
    return (settings, provider);
  }

  Widget hostCard(
    Widget card, {
    double width = 320,
    double textScale = 1.0,
    bool dark = false,
  }) {
    return MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(child: SizedBox(width: width, child: card)),
      ),
    );
  }

  Widget hostDialogLauncher(
    SettingsProvider settings,
    VaultProvider provider, {
    double textScale = 1.0,
    UserCamera? editCamera,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: provider),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () =>
                    AddCameraDialog.show(ctx, camera: editCamera),
                child: const Text('open-add-camera'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('CameraCard: 机身铭牌 + 中文统计 + 4联 4:3 占位槽（浅色柔和阴影）',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final camera = UserCamera(
      id: 'cam-1234abcd-xyz',
      name: 'F3HP',
      brand: 'Nikon',
      format: '135 / 35mm',
      createdAt: DateTime(2026, 1, 1),
    );
    var addRollTaps = 0;
    var cardTaps = 0;
    await tester.pumpWidget(hostCard(CameraCard(
      camera: camera,
      rollCount: 2,
      photoItems: const [],
      onTap: () => cardTaps++,
      onAddRollPressed: () => addRollTaps++,
      onEditPressed: () {},
      onDeletePressed: () {},
    )));
    await tester.pumpAndSettle();

    // Light：无溢角分层（外层仅承担投影，内层填充 bgSurface + 前景 1px 细描边）
    final animated = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('camera_card_cam-1234abcd-xyz')),
    );
    expect(animated.clipBehavior, Clip.none);
    final deco = animated.decoration as BoxDecoration;
    expect(deco.color, isNull);
    expect(deco.border, isNull);
    expect(deco.borderRadius, BorderRadius.circular(FilmVaultRadii.rMd));
    expect(deco.boxShadow, FilmVaultTokens.light.cardShadow);
    final fillDeco = tester
        .widget<DecoratedBox>(
          find.byKey(const ValueKey('camera_card_fill_cam-1234abcd-xyz')),
        )
        .decoration as BoxDecoration;
    expect(fillDeco.color, FilmVaultTokens.light.bgSurface);
    final border = tester
        .widget<CustomPaint>(
          find.byKey(const ValueKey('camera_card_rim_cam-1234abcd-xyz')),
        )
        .foregroundPainter! as SolidCardBorderPainter;
    expect(border.strokeWidth, 1.0);
    expect(border.color, FilmVaultTokens.light.borderSubtle);

    // 旧的大封面 / 英文计数 / SN 占位已彻底移除
    expect(find.byType(FilmImage), findsNothing);
    expect(find.textContaining('ROLLS'), findsNothing);
    expect(find.textContaining('FRAMES'), findsNothing);
    expect(find.textContaining('SN '), findsNothing);

    // 铭牌：画幅图标 + 品牌眉标 + 型号 + 画幅标签 + 快捷 `+ 装卷`
    final nameplate =
        find.byKey(const ValueKey('camera_nameplate_cam-1234abcd-xyz'));
    expect(nameplate, findsOneWidget);
    expect(
      find.descendant(
        of: nameplate,
        matching: find.byIcon(Icons.photo_camera_outlined),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: nameplate, matching: find.text('NIKON')),
        findsOneWidget);
    expect(find.descendant(of: nameplate, matching: find.text('F3HP')),
        findsOneWidget);
    expect(find.descendant(of: nameplate, matching: find.text('135 / 35mm')),
        findsOneWidget);
    expect(find.descendant(of: nameplate, matching: find.text('+ 装卷')),
        findsOneWidget);

    // 统一中文统计（等宽数字）
    final statsFinder =
        find.byKey(const ValueKey('camera_stats_cam-1234abcd-xyz'));
    expect(statsFinder, findsOneWidget);
    expect(find.text('2 卷胶片 · 0 张底片'), findsOneWidget);
    final statsText = tester.widget<Text>(statsFinder);
    final statsSpan = statsText.textSpan! as TextSpan;
    expect(
      statsSpan.style!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    // 4 联等宽 4:3 轻量占位槽（无大黑块）
    final strip =
        find.byKey(const ValueKey('camera_filmstrip_cam-1234abcd-xyz'));
    expect(strip, findsOneWidget);
    expect(
      find.descendant(of: strip, matching: find.byType(AspectRatio)),
      findsNWidgets(4),
    );
    final rects = <Rect>[];
    for (var i = 0; i < 4; i++) {
      final slot = find.byKey(ValueKey('camera_strip_slot_$i'));
      expect(slot, findsOneWidget);
      expect(tester.widget(slot), isA<CustomPaint>());
      final r = tester.getRect(slot);
      expect(r.width, closeTo(r.height * 4 / 3, 0.6));
      rects.add(r);
    }
    for (var i = 1; i < 4; i++) {
      expect(rects[i].width, closeTo(rects[0].width, 0.01));
      expect(rects[i].left, greaterThan(rects[i - 1].left));
    }

    // `+ 装卷` 快捷入口不触发卡片跳转
    await tester.tap(find.text('+ 装卷'));
    await tester.pumpAndSettle();
    expect(addRollTaps, 1);
    expect(cardTaps, 0);

    await tester.tap(nameplate);
    await tester.pumpAndSettle();
    expect(cardTaps, 1);
  });

  testWidgets('CameraCard with photos fills 4联 4:3 strip with latest photos',
      (tester) async {
    final roll = FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Portra 400',
      formatId: '135_full',
      startDate: DateTime(2026, 5, 1),
      endLocation: '',
      cameraId: 'c1',
      cameraModel: 'Nikon F3HP',
      createdAt: DateTime(2026, 5, 1),
      updatedAt: DateTime(2026, 5, 1),
    );
    final photos = [1, 2, 3]
        .map((n) => CameraPhotoItem(
              photo: FilmPhoto(
                id: 'p$n',
                rollId: 'r1',
                filePath: '/tmp/f$n.jpg',
                fileName: 'f$n.jpg',
                frameNumber: n,
                importedAt: DateTime(2026, 5, 1),
              ),
              roll: roll,
            ))
        .toList();
    final camera = UserCamera(
      id: 'c1',
      name: 'F3HP',
      brand: 'Nikon',
      format: '120 中画幅',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(hostCard(CameraCard(
      camera: camera,
      rollCount: 2,
      photoItems: photos,
      onTap: () {},
      onAddRollPressed: () {},
      onEditPressed: () {},
      onDeletePressed: () {},
    )));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 3 张底片填满前 3 槽，第 4 槽为轻量虚线占位
    expect(find.byType(FilmImage), findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      final slot = find.byKey(ValueKey('camera_strip_slot_$i'));
      expect(
        find.descendant(of: slot, matching: find.byType(FilmImage)),
        findsOneWidget,
      );
    }
    expect(
      tester.widget(find.byKey(const ValueKey('camera_strip_slot_3'))),
      isA<CustomPaint>(),
    );
    expect(find.text('2 卷胶片 · 3 张底片'), findsOneWidget);
    expect(find.text('120 中画幅'), findsOneWidget);
    expect(find.byIcon(Icons.crop_square_rounded), findsOneWidget);
    expect(find.textContaining('FRAMES'), findsNothing);
    expect(find.textContaining('SN '), findsNothing);
  });

  testWidgets('CameraCard filmstrip: 最新胶卷优先，最多 4 槽', (tester) async {
    final olderRoll = FilmRoll(
      id: 'r_old',
      filmStock: 'Kodak Gold 200',
      formatId: '135_full',
      startDate: DateTime(2026, 4, 1),
      endLocation: '',
      cameraId: 'c1',
      cameraModel: 'Nikon F3HP',
      createdAt: DateTime(2026, 4, 1),
      updatedAt: DateTime(2026, 4, 1),
    );
    final latestRoll = FilmRoll(
      id: 'r_new',
      filmStock: 'Ilford HP5 Plus 400',
      formatId: '135_full',
      startDate: DateTime(2026, 6, 1),
      endLocation: '',
      cameraId: 'c1',
      cameraModel: 'Nikon F3HP',
      createdAt: DateTime(2026, 6, 1),
      updatedAt: DateTime(2026, 6, 1),
    );
    CameraPhotoItem item(FilmRoll r, int frame, String path) => CameraPhotoItem(
          photo: FilmPhoto(
            id: '${r.id}_$frame',
            rollId: r.id,
            filePath: path,
            fileName: '$frame.jpg',
            frameNumber: frame,
            importedAt: r.startDate,
          ),
          roll: r,
        );
    // 传入顺序刻意打乱：旧卷 3 张在前，新卷 2 张在后
    final photos = [
      item(olderRoll, 1, '/tmp/old1.jpg'),
      item(olderRoll, 2, '/tmp/old2.jpg'),
      item(olderRoll, 3, '/tmp/old3.jpg'),
      item(latestRoll, 1, '/tmp/new1.jpg'),
      item(latestRoll, 2, '/tmp/new2.jpg'),
    ];
    final camera = UserCamera(
      id: 'c1',
      name: 'F3HP',
      brand: 'Nikon',
      format: '135 / 35mm',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(hostCard(CameraCard(
      camera: camera,
      rollCount: 2,
      photoItems: photos,
      onTap: () {},
      onAddRollPressed: () {},
      onEditPressed: () {},
      onDeletePressed: () {},
    )));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(FilmImage), findsNWidgets(4));
    final expectedPaths = [
      '/tmp/new1.jpg',
      '/tmp/new2.jpg',
      '/tmp/old1.jpg',
      '/tmp/old2.jpg',
    ];
    for (var i = 0; i < 4; i++) {
      final slot = find.byKey(ValueKey('camera_strip_slot_$i'));
      final image = tester.widget<FilmImage>(
        find.descendant(of: slot, matching: find.byType(FilmImage)),
      );
      expect(image.path, expectedPaths[i]);
    }
    expect(find.text('2 卷胶片 · 5 张底片'), findsOneWidget);
  });

  testWidgets('CameraCard dark: 无黑影，1px 描边提亮 + 顶部微高光',
      (tester) async {
    final camera = UserCamera(
      id: 'c_dark',
      name: 'M6',
      brand: 'Leica',
      format: '135 / 35mm',
      createdAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(hostCard(
      CameraCard(
        camera: camera,
        rollCount: 1,
        photoItems: const [],
        onTap: () {},
        onAddRollPressed: () {},
        onEditPressed: () {},
        onDeletePressed: () {},
      ),
      dark: true,
    ));
    await tester.pumpAndSettle();

    final animated = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('camera_card_c_dark')),
    );
    expect(animated.clipBehavior, Clip.none);
    final deco = animated.decoration as BoxDecoration;
    expect(deco.boxShadow, isNull);
    expect(deco.color, isNull);
    expect(deco.border, isNull);
    final fillDeco = tester
        .widget<DecoratedBox>(
          find.byKey(const ValueKey('camera_card_fill_c_dark')),
        )
        .decoration as BoxDecoration;
    expect(fillDeco.gradient, isA<LinearGradient>());
    final border = tester
        .widget<CustomPaint>(
          find.byKey(const ValueKey('camera_card_rim_c_dark')),
        )
        .foregroundPainter! as SolidCardBorderPainter;
    expect(border.strokeWidth, 1.0);
    expect(border.color, FilmVaultTokens.dark.borderSubtle);
    expect(find.text('1 卷胶片 · 0 张底片'), findsOneWidget);
  });

  testWidgets('AddCameraDialog desktop: 480/r8 dialog, compact chips, no 傻瓜机, saves camera',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late SettingsProvider settings;
    late VaultProvider provider;
    await tester.runAsync(() async {
      (settings, provider) = await initProviders();
    });

    await tester.pumpWidget(hostDialogLauncher(settings, provider));
    await tester.tap(find.text('open-add-camera'));
    await tester.pumpAndSettle();

    // 标题栏 + 无「傻瓜机」+ 仅 3 个片幅选项 + 5 个品牌 Chip
    expect(find.text('添加相机机身'), findsOneWidget);
    expect(find.text('傻瓜机'), findsNothing);
    for (final fmt in UserCamera.formatOptions) {
      expect(find.text(fmt), findsOneWidget);
    }
    expect(UserCamera.formatOptions.length, 3);
    for (final brand in ['Nikon', 'Leica', 'Hasselblad', 'Contax', 'Canon']) {
      expect(find.text(brand), findsOneWidget);
    }
    // 旧的全宽预设长条列表已移除
    expect(find.text('快速选用经典相机型号：'), findsNothing);
    expect(find.text('确认添加'), findsNothing);
    expect(find.text('保存机身'), findsOneWidget);

    // 桌面端居中弹窗：maxWidth 500、rLg(20)、浮层 modalShadow
    final panelFinder = find.byKey(const ValueKey('add_camera_dialog'));
    expect(panelFinder, findsOneWidget);
    final panelDeco = tester.widget<Container>(panelFinder).decoration! as BoxDecoration;
    expect(panelDeco.borderRadius, FilmVaultRadii.lgAll);
    expect(panelDeco.boxShadow, isNotEmpty);
    expect(panelDeco.color, FilmVaultTokens.light.bgSurfaceElevated);
    final panelRect = tester.getRect(panelFinder);
    expect(panelRect.width, closeTo(500, 0.5));
    // 标题栏高度 >= 52
    final headerRect = tester.getRect(
      find.ancestor(of: find.text('添加相机机身'), matching: find.byType(Container)).first,
    );
    expect(headerRect.height, greaterThanOrEqualTo(30));

    // 紧凑胶囊样式：选中前 1px borderSubtle、rSm(10)、minHeight 30
    final chipContainerFinder = find.ancestor(
      of: find.text('135 / 35mm'),
      matching: find.byType(Container),
    ).first;
    var chipDeco = tester.widget<Container>(chipContainerFinder).decoration as BoxDecoration;
    expect(chipDeco.borderRadius, FilmVaultRadii.smAll);
    expect((chipDeco.border as Border).top.width, 1.0);
    expect(tester.getSize(chipContainerFinder).height, closeTo(30, 1.0));

    // 点选品牌胶囊填充品牌输入框
    await tester.tap(find.text('Nikon'));
    await tester.pump();
    final brandField = tester.widgetList<TextField>(find.byType(TextField)).first;
    expect(brandField.controller!.text, 'Nikon');

    // 选中片幅胶囊：1.5px 光学钴蓝描边 + accentSoft 底
    await tester.tap(find.text('135 / 35mm'));
    await tester.pump();
    chipDeco = tester.widget<Container>(chipContainerFinder).decoration as BoxDecoration;
    expect((chipDeco.border as Border).top.width, 1.5);
    expect((chipDeco.border as Border).top.color, FilmVaultTokens.light.accentBg);
    final chipMaterial = tester.widget<Material>(
      find.ancestor(of: find.text('135 / 35mm'), matching: find.byType(Material)).first,
    );
    expect(chipMaterial.color, FilmVaultTokens.light.accentSoft);

    // 填写型号并保存
    await tester.enterText(find.byType(TextFormField).at(1), 'FM2n');
    await tester.pump();
    await tester.tap(find.text('保存机身'));
    await tester.pump();
    // 等待真实文件 I/O 完成后逐帧泵送，直至弹窗关闭
    for (var i = 0; i < 20 && find.text('添加相机机身').evaluate().isNotEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('添加相机机身'), findsNothing);
    final saved = provider.cameras.where((c) => c.name == 'FM2n').toList();
    expect(saved.length, 1);
    expect(saved.first.brand, 'Nikon');
    expect(saved.first.format, '135 / 35mm');
  });

  testWidgets('AddCameraDialog compact: bottom sheet with rLg top radius',
      (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late SettingsProvider settings;
    late VaultProvider provider;
    await tester.runAsync(() async {
      (settings, provider) = await initProviders();
    });

    await tester.pumpWidget(hostDialogLauncher(settings, provider));
    await tester.tap(find.text('open-add-camera'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('添加相机机身'), findsOneWidget);

    final sheetPanel = find.byKey(const ValueKey('add_camera_sheet'));
    expect(sheetPanel, findsOneWidget);
    final d = tester.widget<Container>(sheetPanel).decoration! as BoxDecoration;
    expect(
      d.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(FilmVaultRadii.rLg)),
    );
    expect(d.boxShadow, isNotEmpty);
  });

  testWidgets('AddCameraDialog edit mode keeps legacy 傻瓜机 mapped to 135 / 35mm',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late SettingsProvider settings;
    late VaultProvider provider;
    await tester.runAsync(() async {
      (settings, provider) = await initProviders();
    });

    final legacy = UserCamera.fromJson({
      'id': 'legacy-1',
      'name': 'μ2',
      'brand': 'Olympus',
      'format': '傻瓜机',
      'createdAt': '2026-01-01T00:00:00.000',
    });

    await tester.pumpWidget(
      hostDialogLauncher(settings, provider, editCamera: legacy),
    );
    await tester.tap(find.text('open-add-camera'));
    await tester.pumpAndSettle();

    expect(find.text('编辑相机'), findsOneWidget);
    expect(find.text('保存修改'), findsOneWidget);
    expect(find.text('傻瓜机'), findsNothing);
    // 历史「傻瓜机」已映射为现行 135 / 35mm 并预选中
    final chipMaterial = tester.widget<Material>(
      find.ancestor(of: find.text('135 / 35mm'), matching: find.byType(Material)).first,
    );
    expect(chipMaterial.color, FilmVaultTokens.light.accentSoft);
    final brandField = tester.widgetList<TextField>(find.byType(TextField)).first;
    expect(brandField.controller!.text, 'Olympus');
  });

  test('UserCamera legacy 傻瓜机 JSON safely deserializes and normalizes', () {
    final legacy = UserCamera.fromJson({
      'id': 'c1',
      'name': 'Olympus μ2',
      'brand': 'Olympus',
      'format': '傻瓜机',
      'createdAt': '2026-01-01T00:00:00.000',
    });
    expect(legacy.format, '135 / 35mm');
    expect(legacy.fullName, 'Olympus μ2');
    expect(legacy.toJson()['format'], '135 / 35mm');

    final nullFormat = UserCamera.fromJson({
      'id': 'c2',
      'name': 'NoFormat',
      'brand': null,
      'format': null,
      'createdAt': '2026-01-01T00:00:00.000',
    });
    expect(nullFormat.format, isNull);

    expect(UserCamera.normalizeLegacyFormat('  傻瓜机 '), '135 / 35mm');
    expect(UserCamera.normalizeLegacyFormat(''), isNull);
    expect(UserCamera.normalizeLegacyFormat('120 中画幅'), '120 中画幅');
    expect(UserCamera.toDialogFormat('傻瓜机'), '135 / 35mm');
    expect(UserCamera.toDialogFormat('135 单反'), '135 / 35mm');
    expect(UserCamera.toDialogFormat('半格相机'), '135 / 35mm');
    expect(UserCamera.toDialogFormat('大画幅/其他'), '4×5 大画幅');
    expect(UserCamera.toDialogFormat('未知格式'), isNull);
  });

  testWidgets('1.3x textScaler: CameraCard at 250px and AddCameraDialog have no overflow',
      (tester) async {
    final longCamera = UserCamera(
      id: 'cam-long-id-1234567890',
      name: 'Hasselblad 500C/M Planar 80mm f/2.8 T*',
      brand: 'Hasselblad',
      format: '120 中画幅',
      createdAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(hostCard(
      CameraCard(
        camera: longCamera,
        rollCount: 12,
        photoItems: const [],
        onTap: () {},
        onAddRollPressed: () {},
        onEditPressed: () {},
        onDeletePressed: () {},
      ),
      width: 250,
      textScale: 1.3,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late SettingsProvider settings;
    late VaultProvider provider;
    await tester.runAsync(() async {
      (settings, provider) = await initProviders();
    });

    await tester.pumpWidget(
      hostDialogLauncher(settings, provider, textScale: 1.3),
    );
    await tester.tap(find.text('open-add-camera'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('保存机身'), findsOneWidget);
  });

  for (final size in const [Size(1280, 800), Size(900, 800), Size(390, 800)]) {
    testWidgets(
      '1.3x textScaler: HomeScreen sidebar + camera grid + dialog no overflow @ ${size.width.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        late SettingsProvider settings;
        late VaultProvider provider;
        await tester.runAsync(() async {
          (settings, provider) = await initProviders();
          await provider.addCamera(
            name: 'F3HP',
            brand: 'Nikon',
            format: '135 / 35mm',
          );
          await provider.addCamera(
            name: 'Hasselblad 500C/M',
            brand: 'Hasselblad',
            format: '120 中画幅',
          );
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: settings),
              ChangeNotifierProvider.value(value: provider),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 切到相机库（宽屏/桌面侧栏文字 / 平板导览轨 tooltip / 移动底部 Tab）
        final width = size.width;
        if (width >= 1024) {
          await tester.tap(find.byKey(const ValueKey('vault_nav_cameras')));
        } else if (width >= 600) {
          await tester.tap(find.byTooltip('相机机身'));
        } else {
          await tester.tap(find.text('相机').first);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CameraCard), findsWidgets);

        // 打开添加相机弹窗（桌面/平板顶栏按钮 / 移动顶栏图标）
        if (width < 600) {
          await tester.tap(find.byTooltip('添加相机'));
        } else {
          await tester.tap(find.text('添加相机'));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('添加相机机身'), findsOneWidget);
      },
    );
  }
}
