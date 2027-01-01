import 'dart:io';
import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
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
import 'package:film_vault/screens/roll_detail_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/film_image.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase4_detail_');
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
    debugDefaultTargetPlatformOverride = null;
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  final baseDate = DateTime(2026, 12, 20);
  const light = FilmVaultTokens.light;
  const liquidLight = FilmVaultTokens.liquidGlassLight;

  FilmPhoto photo(String id, int frame, {int rotation = 0}) => FilmPhoto(
        id: id,
        rollId: 'r1',
        filePath: '/tmp/$id.jpg',
        fileName: '$id.jpg',
        frameNumber: frame,
        importedAt: baseDate,
        rotation: rotation,
      );

  FilmRoll makeRoll({int photoCount = 3, String notes = '室温 20°C，C-41 标准冲洗'}) {
    return FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Portra 400',
      formatId: '135_full',
      startDate: baseDate,
      endLocation: '东京 · 代官山',
      cameraModel: 'Nikon F3HP',
      scanner: 'Noritsu HS-1800',
      filmLab: '白塔暗房',
      notes: notes,
      status: RollStatus.developed,
      coverPhotoPath: '/tmp/p1.jpg',
      createdAt: baseDate,
      updatedAt: baseDate,
      photos: [for (var i = 1; i <= photoCount; i++) photo('p$i', i)],
    );
  }

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder inKey(String key, Finder matching) =>
      find.descendant(of: byKey(key), matching: matching);

  int countBackdropFilters(WidgetTester tester) =>
      find.byType(BackdropFilter).evaluate().length;

  /// 遍历整棵元素树返回 BackdropFilter 最大嵌套深度（0=无模糊，1=有模糊但零嵌套）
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

  Future<void> sendDesktopDropEvent(String method, Object? arguments) async {
    const codec = StandardMethodCodec();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      'desktop_drop',
      codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
  }

  Widget buildApp({
    required ThemeStyle style,
    required bool dark,
    required Widget home,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: AppTheme.themeFor(style, Brightness.light),
      darkTheme: AppTheme.themeFor(style, Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    );
  }

  Future<VaultProvider> pumpDetail(
    WidgetTester tester, {
    required Size size,
    required ThemeStyle style,
    bool dark = false,
    double textScale = 1.0,
    FilmRoll? roll,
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
      await storageService.saveRolls([roll ?? makeRoll()]);
      await settings.initialize();
      await provider.initialize();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: provider),
        ],
        child: buildApp(
          style: style,
          dark: dark,
          textScale: textScale,
          home: const RollDetailScreen(rollId: 'r1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  Future<void> pumpViewer(
    WidgetTester tester, {
    required Size size,
    required ThemeStyle style,
    bool dark = false,
    double textScale = 1.0,
    FilmRoll? roll,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    final settings = SettingsProvider(storageService: storageService);
    final vault = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    final data = roll ?? makeRoll();
    await tester.runAsync(() async {
      await storageService.saveRolls([data]);
      await settings.initialize();
      await vault.initialize();
    });

    final liveRoll = vault.getRollById('r1')!;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: vault),
        ],
        child: buildApp(
          style: style,
          dark: dark,
          textScale: textScale,
          home: PhotoViewerScreen(roll: liveRoll, photo: liveRoll.photos.first),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  BackdropFilter backdropOf(WidgetTester tester, Finder scope) {
    return tester.widget<BackdropFilter>(
      find.descendant(of: scope, matching: find.byType(BackdropFilter)).first,
    );
  }

  // ===========================================================================
  // 1. 印样台（RollDetailScreen）Liquid Glass
  // ===========================================================================
  group('1. 印样台 Liquid Glass', () {
    testWidgets('桌面 1440x900：35% 底衬、透明 Scaffold、双悬浮工具胶囊、312px 悬浮检视栏与零模糊印样卡',
        (tester) async {
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      // 底层 AmbientCanvas(0.35) + Scaffold 透明
      final ambient = tester.widget<AmbientCanvas>(find.byType(AmbientCanvas));
      expect(ambient.intensity, 0.35);
      expect(find.byType(AmbientCanvas), findsOneWidget);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, Colors.transparent);

      // 顶部双悬浮液态玻璃工具胶囊（r999）
      final left = tester.widget<GlassSurface>(byKey('roll_detail_toolbar_left'));
      final right = tester.widget<GlassSurface>(byKey('roll_detail_toolbar_right'));
      expect(left.tier, GlassTier.pill);
      expect(left.borderRadius, BorderRadius.circular(999));
      expect(right.tier, GlassTier.pill);
      expect(right.borderRadius, BorderRadius.circular(999));
      final toolbarRect = tester.getRect(byKey('roll_detail_toolbar'));
      expect(toolbarRect.top, closeTo(10, 0.01));
      expect(toolbarRect.height, 44);
      expect(byKey('roll_detail_back'), findsOneWidget);
      expect(byKey('roll_detail_title'), findsOneWidget);
      expect(byKey('roll_detail_subtitle'), findsOneWidget);
      expect(byKey('roll_grid_mode_switch'), findsOneWidget);
      expect(byKey('roll_import_button'), findsOneWidget);
      expect(byKey('roll_inspector_toggle'), findsOneWidget);

      // 网格可穿透滚动：CustomScrollView 从 y=0 铺满至底（在顶栏渐隐遮罩与浮岛下方）
      final scrollRect = tester.getRect(byKey('roll_photos_scroll'));
      expect(scrollRect.top, 0);
      expect(scrollRect.height, closeTo(900, 0.01));
      expect(scrollRect.width, closeTo(1440 - 312, 0.5));
      expect(byKey('roll_detail_top_fade'), findsOneWidget);
      expect(inKey('roll_detail_top_fade', find.byType(BackdropFilter)), findsNothing);

      // 312px 悬浮玻璃检视栏：内缩 (0,12,12,12)，r22，σ=20
      final panelRect = tester.getRect(byKey('roll_inspector_panel'));
      expect(panelRect.width, 312);
      expect(panelRect.right, closeTo(1440, 0.01));
      final panelPadding = tester.widget<Padding>(
        inKey('roll_inspector_panel', find.byType(Padding)).first,
      );
      expect(panelPadding.padding, const EdgeInsets.fromLTRB(0, 12, 12, 12));
      final surface = tester.widget<GlassSurface>(byKey('roll_inspector_surface'));
      expect(surface.tier, GlassTier.chrome);
      expect(surface.borderRadius, BorderRadius.circular(22));
      expect(backdropOf(tester, byKey('roll_inspector_surface')).filter,
          ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.clamp));
      final surfaceRect = tester.getRect(byKey('roll_inspector_surface'));
      expect(surfaceRect.top, closeTo(12, 0.01));
      expect(surfaceRect.right, closeTo(1440 - 12, 0.01));
      expect(surfaceRect.bottom, closeTo(900 - 12, 0.01));

      // 内部元数据凹槽卡片：bgSurfaceSubtle + r12，零嵌套模糊
      final fieldGroup = tester.widget<Container>(
        inKey('roll_field_group_basic', find.byType(Container)).first,
      );
      final groupDeco = fieldGroup.decoration! as BoxDecoration;
      expect(groupDeco.color, liquidLight.bgSurfaceSubtle);
      expect(groupDeco.borderRadius, BorderRadius.circular(12));

      // 印样照片卡片：零 BackdropFilter、1px borderSubtle、r12、照片原色无覆盖
      for (final id in ['p1', 'p2', 'p3']) {
        expect(
          inKey('roll_photo_frame_$id', find.byType(BackdropFilter)),
          findsNothing,
          reason: id,
        );
        final canvas = tester.widget<Container>(byKey('roll_photo_canvas_$id'));
        final deco = canvas.decoration! as BoxDecoration;
        expect(deco.borderRadius, BorderRadius.circular(12));
        expect(deco.border!.top.width, 1);
        expect(deco.border!.top.color, liquidLight.borderSubtle);
        expect(
          inKey('roll_photo_image_$id', find.byType(BackdropFilter)),
          findsNothing,
        );
      }
      final image = tester.widget<FilmImage>(byKey('roll_photo_image_p1'));
      expect(image.fit, BoxFit.contain);

      // 全页 BackdropFilter：工具栏 2 + 检视栏 1 = 3，零嵌套
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
    });

    testWidgets('桌面滚动穿透：网格照片可滚入顶部渐隐遮罩与工具胶囊下方', (tester) async {
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        roll: makeRoll(photoCount: 40),
      );
      expect(tester.takeException(), isNull);
      final before = tester.getRect(byKey('roll_photo_frame_p1'));
      expect(before.top, greaterThan(54));

      await tester.drag(byKey('roll_photos_scroll'), const Offset(0, -120));
      await tester.pumpAndSettle();
      final after = tester.getRect(byKey('roll_photo_frame_p1'));
      expect(after.top, lessThan(54));
      // 滚动穿透后仍保持零嵌套、总数不变
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
    });

    testWidgets('移动 390x844：双胶囊浮岛、摘要头入滚动流、2 个 BackdropFilter 零嵌套', (tester) async {
      await pumpDetail(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
        roll: makeRoll(photoCount: 12),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AmbientCanvas), findsOneWidget);
      expect(tester.getRect(byKey('roll_photos_scroll')).top, 0);
      expect(byKey('roll_inspector_panel'), findsNothing);

      // 摘要头为 T0 伪玻璃卡片（渐变、r19），并位于滚动流顶部（工具栏下方留白）
      final header = tester.widget<Container>(byKey('roll_summary_header'));
      final deco = header.decoration! as BoxDecoration;
      expect(deco.gradient, isNotNull);
      expect(deco.borderRadius, BorderRadius.circular(19));
      final headerRect = tester.getRect(byKey('roll_summary_header'));
      expect(headerRect.top, closeTo(10 + 44 + 12, 0.5));
      expect(headerRect.left, 16);

      // 仅双工具胶囊 2 个 BackdropFilter，零嵌套
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);
      for (final id in ['p1', 'p2', 'p3']) {
        expect(
          inKey('roll_photo_frame_$id', find.byType(BackdropFilter)),
          findsNothing,
        );
      }

      // 滚动后摘要头滚入工具栏下方
      await tester.drag(byKey('roll_photos_scroll'), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(tester.getRect(byKey('roll_summary_header')).top, lessThan(54));
      expect(countBackdropFilters(tester), 2);
    });

    testWidgets('Liquid 拖拽导入遮罩：σ=14 TileMode.clamp + 中心 r24 无模糊提示卡 + 1.5px accentBg 描边',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(byKey('roll_drop_target'), findsOneWidget);

      await sendDesktopDropEvent('entered', <double>[500.0, 320.0]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(byKey('roll_drop_overlay'), findsOneWidget);
      expect(find.text(RollDropHintOverlay.hintText), findsOneWidget);

      final overlayBf = backdropOf(tester, byKey('roll_drop_overlay'));
      expect(
        overlayBf.filter,
        ImageFilter.blur(sigmaX: 14, sigmaY: 14, tileMode: TileMode.clamp),
      );
      final clip = tester.widget<ClipRRect>(
        inKey('roll_drop_overlay', find.byType(ClipRRect)).first,
      );
      expect(clip.borderRadius, BorderRadius.circular(24));

      final card = tester.widget<Container>(byKey('roll_drop_hint_card'));
      final cardDeco = card.decoration! as BoxDecoration;
      expect(cardDeco.borderRadius, BorderRadius.circular(24));
      expect(cardDeco.border!.top.width, 1.5);
      expect(cardDeco.border!.top.color, liquidLight.accentBg);
      // 提示卡内零模糊
      expect(inKey('roll_drop_hint_card', find.byType(BackdropFilter)), findsNothing);

      await sendDesktopDropEvent('exited', null);
      await tester.pump();
      expect(byKey('roll_drop_overlay'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Liquid 桌面 Hover 底条操作：无模糊深色半透明圆按钮，仍 3 个 BackdropFilter 零嵌套',
        (tester) async {
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      await tester.pump();
      await gesture.moveTo(tester.getCenter(byKey('roll_photo_frame_p2')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AnimatedOpacity>(byKey('roll_photo_hover_actions_p2'))
            .opacity,
        1,
      );
      for (final key in [
        'roll_photo_action_cover_p2',
        'roll_photo_action_view_p2',
        'roll_photo_action_delete_p2',
      ]) {
        expect(byKey(key), findsOneWidget, reason: key);
        expect(inKey(key, find.byType(BackdropFilter)), findsNothing);
        final material = tester.widget<Material>(
          inKey(key, find.byType(Material)).first,
        );
        expect(material.color, const Color(0xAD0F1013));
        expect(material.shape, const CircleBorder());
      }
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      await gesture.moveTo(const Offset(2, 2));
      await tester.pumpAndSettle();
      await gesture.removePointer();
    });

    testWidgets('Liquid 深色桌面 1440x900 与移动 360x780（1.3x 字号）零溢出', (tester) async {
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
      final darkSurface =
          tester.widget<GlassSurface>(byKey('roll_inspector_surface'));
      expect(darkSurface.tier, GlassTier.chrome);

      await pumpDetail(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.liquidGlass,
        dark: true,
        textScale: 1.3,
        roll: makeRoll(photoCount: 12),
      );
      expect(tester.takeException(), isNull);
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);
      // 切换网格模式与滚动不溢出
      await tester.tap(byKey('roll_grid_mode_square'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.drag(byKey('roll_photos_scroll'), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Optical 零回归：原 Container 检视栏 / 工具栏、0 个 AmbientCanvas、0 个 BackdropFilter',
        (tester) async {
      await pumpDetail(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(countBackdropFilters(tester), 0);
      expect(maxBackdropDepth(tester), 0);

      final panel = tester.widget<Container>(byKey('roll_inspector_panel'));
      expect(tester.getRect(byKey('roll_inspector_panel')).width, 312);
      expect(tester.getRect(byKey('roll_inspector_panel')).right, closeTo(1440, 0.01));
      final panelDeco = panel.decoration! as BoxDecoration;
      expect(panelDeco.color, light.bgSurface);
      final panelBorder = panelDeco.border! as Border;
      expect(panelBorder.left.width, 1);
      expect(panelBorder.left.color, light.borderSubtle);

      final toolbar = tester.widget<Container>(byKey('roll_detail_toolbar'));
      expect((toolbar.decoration! as BoxDecoration).color, light.bgCanvas);
      expect(tester.getRect(byKey('roll_photos_scroll')).top, 56);
    });
  });

  // ===========================================================================
  // 2. 看图灯箱（PhotoViewerScreen）Liquid Glass
  // ===========================================================================
  group('2. 看图灯箱 Liquid Glass', () {
    testWidgets('桌面 1440x900：0 个 AmbientCanvas、4 档纯色画布、双胶囊 HUD、64px 同心悬浮缩略条',
        (tester) async {
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      // 绝对红线：0 个 AmbientCanvas
      expect(find.byType(AmbientCanvas), findsNothing);
      final scaffold = tester.widget<Scaffold>(byKey('lightbox_scaffold'));
      expect(scaffold.backgroundColor, FilmVaultTokens.lightboxInk);

      // 顶栏双悬浮胶囊（高 44, r999, σ=18），距顶 14 / 左右 16
      final leftCapsule =
          tester.widget<GlassSurface>(byKey('lightbox_hud_left_capsule'));
      final rightCapsule =
          tester.widget<GlassSurface>(byKey('lightbox_hud_right_capsule'));
      for (final cap in [leftCapsule, rightCapsule]) {
        expect(cap.tier, GlassTier.pill);
        expect(cap.borderRadius, BorderRadius.circular(999));
        expect(cap.overrideBlurSigma, 18);
        expect(cap.overrideFill, const Color(0x941C1F26));
        expect(cap.overrideBorderColor, const Color(0x24FFFFFF));
      }
      final leftRect = tester.getRect(byKey('lightbox_hud_left_capsule'));
      expect(leftRect.top, closeTo(14, 0.01));
      expect(leftRect.left, closeTo(16, 0.01));
      expect(leftRect.height, 44);
      final rightRect = tester.getRect(byKey('lightbox_hud_right_capsule'));
      expect(rightRect.top, closeTo(14, 0.01));
      expect(rightRect.right, closeTo(1440 - 16, 0.01));
      expect(rightRect.height, 44);
      expect(byKey('lightbox_back_button'), findsOneWidget);
      expect(byKey('lightbox_cover_button'), findsOneWidget);
      expect(byKey('lightbox_rotate_right'), findsOneWidget);
      expect(byKey('lightbox_info_toggle'), findsOneWidget);
      final title = tester.widget<Text>(byKey('lightbox_title'));
      expect(title.style!.color, const Color(0xFFF4F7FC));

      // 底部 64px 同心悬浮缩略条：外 r20 / 内距 6 / 缩略图 52 r14 / σ=18
      final strip =
          tester.widget<GlassSurface>(byKey('lightbox_thumbnail_strip'));
      expect(strip.borderRadius, BorderRadius.circular(20));
      expect(strip.padding, const EdgeInsets.all(6));
      expect(strip.overrideFill, const Color(0x941C1F26));
      expect(strip.overrideBlurSigma, 18);
      final stripRect = tester.getRect(byKey('lightbox_thumbnail_strip'));
      expect(stripRect.height, 64);
      expect(stripRect.bottom, closeTo(900 - 14, 0.01));
      expect(stripRect.left, greaterThanOrEqualTo(16));
      expect(stripRect.right, lessThanOrEqualTo(1440 - 16 + 0.01));
      expect(
        backdropOf(tester, byKey('lightbox_thumbnail_strip')).filter,
        ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
      );

      final thumb0 = tester.widget<AnimatedContainer>(
        inKey('lightbox_thumb_0', find.byType(AnimatedContainer)),
      );
      final thumb1 = tester.widget<AnimatedContainer>(
        inKey('lightbox_thumb_1', find.byType(AnimatedContainer)),
      );
      final thumb0Deco = thumb0.decoration! as BoxDecoration;
      final thumb1Deco = thumb1.decoration! as BoxDecoration;
      expect(thumb0Deco.borderRadius, BorderRadius.circular(14));
      expect(thumb0Deco.border!.top.width, 2);
      expect(thumb0Deco.border!.top.color, const Color(0xFFFFFFFF));
      expect(thumb1Deco.border!.top.color, Colors.transparent);
      expect(tester.getSize(byKey('lightbox_thumb_0')).height, 52);

      // 照片 100% 原色：灯箱图片无任何 BackdropFilter 祖先
      expect(
        find.ancestor(
          of: byKey('lightbox_image_p1'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 全页 BackdropFilter：左胶囊 + 右胶囊 + 缩略条 = 3，零嵌套
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      // 切换 4 档画布：纯色不变，纸白自动切换浅色玻璃 + 深墨字 + 深墨激活框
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
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_hud_left_capsule'))
            .overrideFill,
        const Color(0xADFFFFFF),
      );
      expect(
        tester.widget<Text>(byKey('lightbox_title')).style!.color,
        const Color(0xFF14161A),
      );
      expect(
        (tester
                .widget<AnimatedContainer>(
                  inKey('lightbox_thumb_0', find.byType(AnimatedContainer)),
                )
                .decoration! as BoxDecoration)
            .border!
            .top
            .color,
        const Color(0xFF14161A),
      );
      // 纸白下全页仍 0 个 AmbientCanvas、3 个零嵌套 BackdropFilter
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
    });

    testWidgets('独立反色：全局暗色 + 纸白画布 → 浅色玻璃/深墨字；全局浅色 + 暗墨画布 → 深色玻璃/亮白字',
        (tester) async {
      // 1) 全局暗色主题 + 纸白画布
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        dark: true,
      );
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_hud_left_capsule'))
            .overrideFill,
        const Color(0x941C1F26),
      );
      await tester.tap(byKey('lightbox_backdrop_3'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_hud_left_capsule'))
            .overrideFill,
        const Color(0xADFFFFFF),
      );
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_hud_right_capsule'))
            .overrideFill,
        const Color(0xADFFFFFF),
      );
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_thumbnail_strip'))
            .overrideFill,
        const Color(0xADFFFFFF),
      );
      expect(
        tester.widget<Text>(byKey('lightbox_title')).style!.color,
        const Color(0xFF14161A),
      );

      // 打开信息面板：纸白面板色 + 0.5px 暗廓棱边
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      final panel = tester.widget<GlassSurface>(byKey('lightbox_info_panel'));
      expect(panel.overrideFill, const Color(0xCCFAFAF8));
      expect(panel.borderRadius, BorderRadius.circular(22));
      expect(panel.overrideBlurSigma, 22);
      final panelRect = tester.getRect(byKey('lightbox_info_panel'));
      expect(panelRect.width, 280);
      expect(panelRect.top, closeTo(66, 0.01));
      expect(panelRect.right, closeTo(1440 - 14, 0.01));
      expect(panelRect.bottom, closeTo(900 - 16, 0.01));
      final outline = tester.widget<CustomPaint>(byKey('lightbox_info_outline'));
      final rimPaint = outline.foregroundPainter! as SpecularRimPainter;
      expect(rimPaint.outlineColor, const Color(0x1A0F172A));
      expect(rimPaint.outlineWidth, 0.5);
      expect(rimPaint.rimWidth, 0);
      // 面板表面自身棱边为 135° 亮白高光
      expect(panel.overrideRimColors, const [Color(0xF2FFFFFF), Color(0x40FFFFFF), Color(0x99FFFFFF)]);
      // 面板内部字段零嵌套模糊
      expect(
        inKey('lightbox_info_panel', find.byType(BackdropFilter)).evaluate().length,
        1,
      );
      expect(countBackdropFilters(tester), 4);
      expect(maxBackdropDepth(tester), 1);

      // 2) 全局浅色主题 + 暗墨画布（重开恢复默认暗墨）
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
      );
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_hud_left_capsule'))
            .overrideFill,
        const Color(0x941C1F26),
      );
      expect(
        tester.widget<Text>(byKey('lightbox_title')).style!.color,
        const Color(0xFFF4F7FC),
      );
      expect(
        tester
            .widget<GlassSurface>(byKey('lightbox_thumbnail_strip'))
            .overrideFill,
        const Color(0x941C1F26),
      );
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      final darkPanel =
          tester.widget<GlassSurface>(byKey('lightbox_info_panel'));
      expect(darkPanel.overrideFill, const Color(0xB8161920));
      expect(
        backdropOf(tester, byKey('lightbox_info_panel')).filter,
        ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
      );
      // 深色画布群无 0.5px 暗廓叠加层（仅纸白画布启用）
      expect(byKey('lightbox_info_outline'), findsNothing);
      expect(darkPanel.overrideRimColors,
          const [Color(0x52FFFFFF), Color(0x14FFFFFF), Color(0x24FFFFFF)]);
      expect(countBackdropFilters(tester), 4);
      expect(maxBackdropDepth(tester), 1);
    });

    testWidgets('移动 390x844：胶囊 HUD、64px 缩略条、半屏 26px 玻璃 Sheet 与 0 嵌套模糊',
        (tester) async {
      await pumpViewer(
        tester,
        size: const Size(390, 844),
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(byKey('lightbox_hud_left_capsule'), findsOneWidget);
      expect(byKey('lightbox_hud_right_capsule'), findsOneWidget);
      expect(byKey('lightbox_more_button'), findsOneWidget);
      expect(tester.getSize(byKey('lightbox_thumbnail_strip')).height, 64);
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);

      // 打开移动半屏 Sheet：顶部圆角 26、36x4 拖拽条、σ=22、面板底色
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('lightbox_info_sheet'), findsOneWidget);
      final sheet = tester.widget<Container>(byKey('lightbox_info_sheet'));
      final sheetDeco = sheet.decoration! as BoxDecoration;
      expect(
        sheetDeco.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(sheetDeco.color, const Color(0xB8161920));
      expect(tester.getSize(byKey('lightbox_sheet_handle')), const Size(36, 4));
      final sheetBf = tester.widget<BackdropFilter>(
        find
            .ancestor(
              of: byKey('lightbox_info_sheet'),
              matching: find.byType(BackdropFilter),
            )
            .first,
      );
      expect(
        sheetBf.filter,
        ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
      );
      final sheetClip = tester.widget<ClipRRect>(
        find
            .ancestor(
              of: byKey('lightbox_info_sheet'),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(
        sheetClip.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(26)),
      );
      expect(countBackdropFilters(tester), 4);
      expect(maxBackdropDepth(tester), 1);
      expect(find.text('Nikon F3HP'), findsOneWidget);
    });

    testWidgets('Liquid 1.3x 字号：桌面 1280x800 与移动 360x780 零溢出', (tester) async {
      await pumpViewer(
        tester,
        size: const Size(1280, 800),
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await pumpViewer(
        tester,
        size: const Size(360, 780),
        style: ThemeStyle.liquidGlass,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Optical 零回归：0 个 AmbientCanvas、原 HUD 顶栏与 64px 缩略条、3 个 BackdropFilter',
        (tester) async {
      await pumpViewer(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(
        tester.widget<Scaffold>(byKey('lightbox_scaffold')).backgroundColor,
        FilmVaultTokens.lightboxInk,
      );
      // 原顶栏 HUD 为通栏 Container（不再是胶囊）
      final hud = tester.widget<Container>(byKey('lightbox_top_hud'));
      final hudDeco = hud.decoration! as BoxDecoration;
      expect(hudDeco.color, FilmVaultTokens.lightboxInk.withValues(alpha: 0.76));
      expect(byKey('lightbox_hud_left_capsule'), findsNothing);
      expect(tester.getSize(byKey('lightbox_thumbnail_strip')).height, 64);
      expect(countBackdropFilters(tester), 2);
      expect(maxBackdropDepth(tester), 1);

      await tester.tap(byKey('lightbox_info_toggle'));
      await tester.pumpAndSettle();
      final panel = tester.widget<Container>(byKey('lightbox_info_panel'));
      expect(tester.getRect(byKey('lightbox_info_panel')).width, 280);
      expect(tester.getRect(byKey('lightbox_info_panel')).right, closeTo(1440, 0.01));
      expect((panel.decoration! as BoxDecoration).color, const Color(0xCC17191E));
      expect(countBackdropFilters(tester), 3);
      expect(maxBackdropDepth(tester), 1);
    });
  });
}
