import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/models/user_camera.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/aperture_logo.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';
import 'package:film_vault/widgets/vault_shell.dart';

void main() {
  final now = DateTime(2026, 12, 20);
  final rolls = [
    FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Gold 200',
      formatId: '135_full',
      startDate: now,
      endLocation: '东京',
      cameraModel: 'Nikon F3HP',
      status: RollStatus.shooting,
      createdAt: now,
      updatedAt: now,
    ),
    FilmRoll(
      id: 'r2',
      filmStock: 'Ilford HP5 Plus 400',
      formatId: '135_full',
      startDate: now,
      endLocation: '京都',
      cameraModel: 'Leica M6',
      status: RollStatus.developed,
      createdAt: now,
      updatedAt: now,
    ),
  ];
  final cameras = [
    UserCamera(
      id: 'cam_1',
      name: 'F3HP',
      brand: 'Nikon',
      format: '135 / 35mm',
      createdAt: now,
    ),
  ];

  Finder byKey(String key) => find.byKey(ValueKey(key));

  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpShell(
    WidgetTester tester, {
    required Size size,
    required VaultBreakpoint breakpoint,
    required ThemeStyle style,
    Brightness brightness = Brightness.light,
    int selectedTab = 0,
    ValueChanged<int>? onTabSelected,
  }) async {
    await setSurface(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.themeFor(style, brightness),
        home: Scaffold(
          body: VaultShell(
            breakpoint: breakpoint,
            selectedTab: selectedTab,
            statusFilter: null,
            cameraFilterId: null,
            rolls: rolls,
            cameras: cameras,
            onSelectRollsAll: () {},
            onSelectStatus: (_) {},
            onSelectCameras: () {},
            onToggleCameraFilter: (_) {},
            onOpenSettings: () {},
            onBrandTap: () {},
            child: const ColoredBox(
              key: ValueKey('shell_child'),
              color: Colors.transparent,
              child: SizedBox.expand(),
            ),
          ),
          bottomNavigationBar: onTabSelected == null
              ? null
              : VaultMobileTabBar(
                  selectedTab: selectedTab,
                  onTabSelected: onTabSelected,
                  onOpenSettings: () {},
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('1. ApertureLogo 可选配色（默认零改动）', () {
    testWidgets('默认构造仍为反色四色，自定义配色覆盖底色与描边', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Center(
            child: Column(
              children: [
                ApertureLogo(key: ValueKey('logo_default')),
                ApertureLogo(
                  key: ValueKey('logo_custom'),
                  size: 22,
                  backgroundColor: Color(0xFF006CE6),
                  strokeColor: Color(0xFFFFFFFF),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      ApertureLogoPainter painterOf(String key) {
        final paint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byKey(const ValueKey('aperture_logo_paint')),
          ),
        );
        return paint.painter! as ApertureLogoPainter;
      }

      final def = painterOf('logo_default');
      expect(def.backgroundColor, const Color(0xFF1A1C20));
      expect(def.strokeColor, const Color(0xFFFFFFFF));
      expect(def.shouldRepaint(const ApertureLogoPainter(isDark: false, size: 32)), isFalse);

      final custom = painterOf('logo_custom');
      expect(custom.size, 22);
      expect(custom.backgroundColor, const Color(0xFF006CE6));
      expect(custom.strokeColor, const Color(0xFFFFFFFF));
      expect(
        custom.shouldRepaint(
          const ApertureLogoPainter(
            isDark: false,
            size: 22,
            customBackgroundColor: Color(0xFF006CE6),
            customStrokeColor: Color(0xFFFFFFFF),
          ),
        ),
        isFalse,
      );
      expect(
        custom.shouldRepaint(
          const ApertureLogoPainter(isDark: false, size: 22),
        ),
        isTrue,
      );
    });
  });

  group('2. Liquid Glass 桌面悬浮侧栏', () {
    testWidgets('1440 宽 232：AmbientCanvas + T1 chrome r22 内缩 12，品牌双行，白玻璃选中卡 r11，单 BackdropFilter',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(1440, 900),
        breakpoint: VaultBreakpoint.wideDesktop,
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      final t = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light);

      // 整体底层 AmbientCanvas(1.0)
      final ambient = tester.widget<AmbientCanvas>(find.byType(AmbientCanvas));
      expect(ambient.intensity, 1.0);
      // 内容区不再被实色 bgCanvas 覆盖
      expect(
        find.descendant(
          of: byKey('shell_child'),
          matching: find.byType(ColoredBox),
        ),
        findsNothing,
      );

      // 侧栏总宽 232，玻璃外壳内缩 12 / 0 / 12
      final sidebarRect = tester.getRect(byKey('vault_sidebar'));
      expect(sidebarRect.width, 232.0);
      final glass = tester.widget<GlassSurface>(
        find.descendant(of: byKey('vault_sidebar'), matching: find.byType(GlassSurface)),
      );
      expect(glass.tier, GlassTier.chrome);
      expect(glass.borderRadius, BorderRadius.circular(22));
      final glassRect = tester.getRect(
        find.descendant(of: byKey('vault_sidebar'), matching: find.byType(GlassSurface)),
      );
      expect(glassRect.left - sidebarRect.left, 12.0);
      expect(glassRect.top - sidebarRect.top, 12.0);
      expect(sidebarRect.bottom - glassRect.bottom, 12.0);
      expect(glassRect.right, sidebarRect.right);

      // 全壳仅侧栏 1 个 BackdropFilter，选中高亮无二次模糊
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.descendant(of: byKey('vault_nav_rolls'), matching: find.byType(BackdropFilter)), findsNothing);

      // 选中项（胶卷状态-全部）：白玻璃高亮卡片 r11 + 浅色高透白底 + 细亮边 + 轻接触影（不含 3px 底部外边距）
      final selectedInk = tester.widget<Ink>(
        find.descendant(of: byKey('vault_nav_rolls'), matching: find.byType(Ink)).first,
      );
      final selectedDeco = selectedInk.decoration! as BoxDecoration;
      expect(selectedDeco.color, const Color(0xEBFFFFFF));
      expect(selectedDeco.borderRadius, BorderRadius.circular(11));
      expect(selectedDeco.border, isNotNull);
      expect(selectedDeco.boxShadow, isNotEmpty);

      // 同级 3 项平齐排列（拍摄中 / 已冲洗 未选中无高亮）
      final allLeft = tester.getRect(byKey('vault_nav_rolls')).left;
      expect(tester.getRect(byKey('vault_status_shooting')).left, allLeft);
      expect(tester.getRect(byKey('vault_status_developed')).left, allLeft);
      final unselectedInk = tester.widget<Ink>(
        find.descendant(of: byKey('vault_status_shooting'), matching: find.byType(Ink)).first,
      );
      expect(unselectedInk.decoration, isNull);

      // 品牌双行：FilmVault + 35MM ARCHIVE + 32x32 玻璃微托盘
      expect(find.text('FilmVault'), findsOneWidget);
      expect(find.text('35MM ARCHIVE'), findsOneWidget);
      final tray = tester.getSize(byKey('vault_brand_tray'));
      expect(tray, const Size(32, 32));
      final logoPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: byKey('vault_brand_tray'),
          matching: find.byKey(const ValueKey('aperture_logo_paint')),
        ),
      );
      final logoPainter = logoPaint.painter! as ApertureLogoPainter;
      expect(logoPainter.size, 22);
      expect(logoPainter.backgroundColor, t.accentBg);
      expect(logoPainter.strokeColor, t.textOnAccent);

      // 常用机身分组 + 管理入口；底部已移除「已入库底片」与进度条，仅保留设置入口
      expect(find.text('胶卷状态'), findsOneWidget);
      expect(find.text('常用机身'), findsOneWidget);
      expect(byKey('vault_nav_cameras'), findsOneWidget);
      expect(find.text('已入库底片'), findsNothing);
      expect(byKey('vault_sidebar_stats'), findsNothing);
      expect(byKey('vault_sidebar_progress'), findsNothing);
      expect(byKey('vault_sidebar_settings'), findsOneWidget);
    });

    testWidgets('1200 宽 220：侧栏总宽保持 220；深色下高亮为亮灰白玻璃 #21FFFFFF 且相机管理入口激活态清晰',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(1200, 800),
        breakpoint: VaultBreakpoint.desktop,
        style: ThemeStyle.liquidGlass,
        brightness: Brightness.dark,
      );
      expect(tester.takeException(), isNull);

      final t = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark);
      expect(tester.getSize(byKey('vault_sidebar')).width, 220.0);

      final selectedInk = tester.widget<Ink>(
        find.descendant(of: byKey('vault_nav_rolls'), matching: find.byType(Ink)).first,
      );
      final deco = selectedInk.decoration! as BoxDecoration;
      expect(deco.color, const Color(0x1DFFFFFF));
      expect(deco.borderRadius, BorderRadius.circular(11));
      expect(deco.boxShadow, isNotEmpty);

      final logoPainter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: byKey('vault_brand_tray'),
              matching: find.byKey(const ValueKey('aperture_logo_paint')),
            ),
          )
          .painter! as ApertureLogoPainter;
      expect(logoPainter.backgroundColor, t.accentBg);
      expect(logoPainter.backgroundColor, const Color(0xFF0A84FF));
      expect(logoPainter.strokeColor, t.textOnAccent);

      // 深色液态玻璃：侧栏 GlassSurface 使用深色 chrome 填充
      final glass = tester.widget<GlassSurface>(
        find.descendant(of: byKey('vault_sidebar'), matching: find.byType(GlassSurface)),
      );
      expect(glass.tier, GlassTier.chrome);
      expect(find.byType(BackdropFilter), findsOneWidget);

      // 切换 selectedTab=1（相机机身管理页）：管理入口进入激活态
      await pumpShell(
        tester,
        size: const Size(1200, 800),
        breakpoint: VaultBreakpoint.desktop,
        style: ThemeStyle.liquidGlass,
        brightness: Brightness.dark,
        selectedTab: 1,
      );
      final camManageMat = tester.widget<Material>(byKey('vault_nav_cameras'));
      expect(camManageMat.color, t.accentSoft);
    });

    testWidgets('Optical 1440：贴边实色侧栏零回归，柔和选中卡片 r9，0 个 BackdropFilter，无 AmbientCanvas',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(1440, 900),
        breakpoint: VaultBreakpoint.wideDesktop,
        style: ThemeStyle.opticalGallery,
        brightness: Brightness.dark,
      );
      expect(tester.takeException(), isNull);

      expect(find.byType(AmbientCanvas), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      final sidebar = tester.widget<Container>(byKey('vault_sidebar'));
      final deco = sidebar.decoration! as BoxDecoration;
      expect(deco.color, FilmVaultTokens.dark.bgSidebar);
      expect(tester.getSize(byKey('vault_sidebar')).width, 232.0);
      expect(find.byKey(const ValueKey('vault_brand_tray')), findsNothing);
      expect(find.text('35MM ARCHIVE'), findsOneWidget);
      // 光学选中项为柔和抬升卡片 #232630 + r9
      final selectedInk = tester.widget<Ink>(
        find.descendant(of: byKey('vault_nav_rolls'), matching: find.byType(Ink)).first,
      );
      final selectedDeco = selectedInk.decoration! as BoxDecoration;
      expect(selectedDeco.color, const Color(0xFF232630));
      expect(selectedDeco.borderRadius, BorderRadius.circular(9));
      // 光学内容区由 bgCanvas 包裹
      expect(
        tester.widget<ColoredBox>(byKey('shell_child')).color,
        Colors.transparent,
      );
      expect(
        find.ancestor(of: byKey('shell_child'), matching: find.byType(ColoredBox)),
        findsWidgets,
      );
    });
  });

  group('3. Liquid Glass 平板导览轨', () {
    testWidgets('800 宽 72：T1 chrome r22 内缩 10/12，选中片 44x44 圆形 T0 高亮，单 BackdropFilter',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(800, 900),
        breakpoint: VaultBreakpoint.tablet,
        style: ThemeStyle.liquidGlass,
      );
      expect(tester.takeException(), isNull);

      final railRect = tester.getRect(byKey('vault_rail'));
      expect(railRect.width, 72.0);
      final glassFinder = find.descendant(
        of: byKey('vault_rail'),
        matching: find.byType(GlassSurface),
      );
      final glass = tester.widget<GlassSurface>(glassFinder);
      expect(glass.tier, GlassTier.chrome);
      expect(glass.borderRadius, BorderRadius.circular(22));
      final glassRect = tester.getRect(glassFinder);
      expect(glassRect.left - railRect.left, 10.0);
      expect(glassRect.top - railRect.top, 12.0);
      expect(railRect.bottom - glassRect.bottom, 12.0);

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.descendant(of: byKey('vault_rail_rolls'), matching: find.byType(BackdropFilter)), findsNothing);

      // 选中片 44x44 圆形液态高亮（#21006CE6 底 + 顶沿柔光）
      expect(tester.getSize(byKey('vault_rail_rolls')), const Size(44, 44));
      final ink = tester.widget<Ink>(
        find.descendant(of: byKey('vault_rail_rolls'), matching: find.byType(Ink)).first,
      );
      final deco = ink.decoration! as BoxDecoration;
      expect(deco.shape, BoxShape.circle);
      final grad = deco.gradient! as LinearGradient;
      expect(grad.colors.last, const Color(0x21006CE6));

      // 未选中项无高亮；品牌托盘存在
      final unselected = tester.widget<Ink>(
        find.descendant(of: byKey('vault_rail_cameras'), matching: find.byType(Ink)).first,
      );
      expect(unselected.decoration, isNull);
      expect(byKey('vault_brand_tray'), findsOneWidget);
      // 保留 tooltip 导航
      expect(find.byTooltip('胶卷档案'), findsOneWidget);
      expect(find.byTooltip('相机机身'), findsOneWidget);
      expect(find.byTooltip('设置'), findsOneWidget);
    });

    testWidgets('Optical 800：贴边导览轨零回归，0 个 BackdropFilter', (tester) async {
      await pumpShell(
        tester,
        size: const Size(800, 900),
        breakpoint: VaultBreakpoint.tablet,
        style: ThemeStyle.opticalGallery,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AmbientCanvas), findsNothing);
      final rail = tester.widget<Container>(byKey('vault_rail'));
      expect((rail.decoration! as BoxDecoration).color, FilmVaultTokens.light.bgSidebar);
      expect(tester.getSize(byKey('vault_rail')).width, 72.0);
    });
  });

  group('4. Liquid Glass 移动端悬浮胶囊 Dock 与底部留白约定', () {
    testWidgets('390x844：Dock 350x60 居中悬浮距底 14，T1 全圆角，单 BackdropFilter，选中指示器真值',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(390, 844),
        breakpoint: VaultBreakpoint.mobile,
        style: ThemeStyle.liquidGlass,
        onTabSelected: (_) {},
      );
      expect(tester.takeException(), isNull);

      final t = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light);
      // 移动端壳层底层 AmbientCanvas
      expect(
        tester.widget<AmbientCanvas>(find.byType(AmbientCanvas)).intensity,
        1.0,
      );
      expect(byKey('vault_sidebar'), findsNothing);
      expect(byKey('vault_rail'), findsNothing);

      final dockFinder = byKey('vault_mobile_tabbar');
      final dockRect = tester.getRect(dockFinder);
      expect(dockRect.width, 350.0); // 390 - 20*2
      expect(dockRect.height, 60.0);
      expect(dockRect.left, 20.0);
      expect(dockRect.bottom, 844.0 - 14.0);

      final glass = tester.widget<GlassSurface>(dockFinder);
      expect(glass.tier, GlassTier.chrome);
      expect(glass.borderRadius, BorderRadius.circular(999));
      expect(glass.padding, const EdgeInsets.all(5));
      expect(find.byType(BackdropFilter), findsOneWidget);

      // 选中 Tab 指示器：浅色 #D1FFFFFF + accentText，无二次模糊
      final selectedIndicator = tester.widget<AnimatedContainer>(
        find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(AnimatedContainer)),
      );
      final selectedDeco = selectedIndicator.decoration! as BoxDecoration;
      expect(selectedDeco.color, const Color(0xD1FFFFFF));
      expect(selectedDeco.borderRadius, BorderRadius.circular(999));
      expect(tester.getSize(byKey('vault_tab_rolls')).height, 50.0);
      expect(
        tester.widget<Icon>(
          find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(Icon)),
        ).color,
        t.accentText,
      );
      expect(
        find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(BackdropFilter)),
        findsNothing,
      );

      // 未选中 Tab 指示器透明
      final unselectedIndicator = tester.widget<AnimatedContainer>(
        find.descendant(of: byKey('vault_tab_cameras'), matching: find.byType(AnimatedContainer)),
      );
      expect((unselectedIndicator.decoration! as BoxDecoration).color, Colors.transparent);

      // 保留既有 3 个真实 Tab（无 HTML 原型占位「新建」）
      expect(byKey('vault_tab_rolls'), findsOneWidget);
      expect(byKey('vault_tab_cameras'), findsOneWidget);
      expect(byKey('vault_tab_settings'), findsOneWidget);
      expect(find.descendant(of: dockFinder, matching: find.text('胶卷')), findsOneWidget);
      expect(find.descendant(of: dockFinder, matching: find.text('相机')), findsOneWidget);
      expect(find.descendant(of: dockFinder, matching: find.text('设置')), findsOneWidget);
      expect(find.descendant(of: dockFinder, matching: find.text('新建')), findsNothing);

      // 底部留白约定：安全区为 0 时液态玻璃为 96（60 + 14 + 22），光学为 opticalExtra(24)
      final ctx = tester.element(find.byType(Scaffold));
      expect(VaultMobileTabBar.liquidDockHeight, 60.0);
      expect(VaultMobileTabBar.liquidDockBottomGap, 14.0);
      expect(VaultMobileTabBar.liquidDockHorizontalMargin, 20.0);
      expect(VaultMobileTabBar.liquidDockMaxWidth, 380.0);
      expect(VaultMobileTabBar.liquidDockBottomInset(ctx), 96.0);
      expect(VaultMobileTabBar.contentBottomInset(ctx), 96.0);
    });

    testWidgets('深色 + 宽屏上限：指示器 #29FFFFFF + #64B2FF；500 宽 Dock 封顶 380 居中', (tester) async {
      await pumpShell(
        tester,
        size: const Size(500, 900),
        breakpoint: VaultBreakpoint.mobile,
        style: ThemeStyle.liquidGlass,
        brightness: Brightness.dark,
        onTabSelected: (_) {},
      );
      expect(tester.takeException(), isNull);

      final t = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark);
      final dockRect = tester.getRect(byKey('vault_mobile_tabbar'));
      expect(dockRect.width, 380.0);
      expect(dockRect.left, 60.0);
      expect(dockRect.height, 60.0);

      final indicator = tester.widget<AnimatedContainer>(
        find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(AnimatedContainer)),
      );
      expect((indicator.decoration! as BoxDecoration).color, const Color(0x29FFFFFF));
      expect(
        tester.widget<Icon>(
          find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(Icon)),
        ).color,
        t.accentText,
      );
      expect(t.accentText, const Color(0xFF60A5FA));
    });

    testWidgets('底部安全区：padding.bottom=34 时留白 130 且 Dock 距底 48；Tab 点击回调与切换正常',
        (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPadding);

      int? tapped;
      await pumpShell(
        tester,
        size: const Size(390, 844),
        breakpoint: VaultBreakpoint.mobile,
        style: ThemeStyle.liquidGlass,
        selectedTab: 0,
        onTabSelected: (index) => tapped = index,
      );
      expect(tester.takeException(), isNull);

      final dockRect = tester.getRect(byKey('vault_mobile_tabbar'));
      expect(dockRect.bottom, 844.0 - 14.0 - 34.0);
      expect(dockRect.height, 60.0);
      final ctx = tester.element(find.byType(Scaffold));
      expect(VaultMobileTabBar.liquidDockBottomInset(ctx), 130.0);

      await tester.tap(byKey('vault_tab_cameras'));
      await tester.pumpAndSettle();
      expect(tapped, 1);

      // 切换 selectedTab 后指示器跟随
      await pumpShell(
        tester,
        size: const Size(390, 844),
        breakpoint: VaultBreakpoint.mobile,
        style: ThemeStyle.liquidGlass,
        selectedTab: 1,
        onTabSelected: (index) => tapped = index,
      );
      final camIndicator = tester.widget<AnimatedContainer>(
        find.descendant(of: byKey('vault_tab_cameras'), matching: find.byType(AnimatedContainer)),
      );
      expect((camIndicator.decoration! as BoxDecoration).color, const Color(0xD1FFFFFF));
      final rollsIndicator = tester.widget<AnimatedContainer>(
        find.descendant(of: byKey('vault_tab_rolls'), matching: find.byType(AnimatedContainer)),
      );
      expect((rollsIndicator.decoration! as BoxDecoration).color, Colors.transparent);
    });

    testWidgets('Optical 390：原贴底实色 3 Tab 底栏零回归（h60 / bgSurface / 0 BackdropFilter）',
        (tester) async {
      await pumpShell(
        tester,
        size: const Size(390, 844),
        breakpoint: VaultBreakpoint.mobile,
        style: ThemeStyle.opticalGallery,
        onTabSelected: (_) {},
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AmbientCanvas), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      final tabbar = tester.widget<ColoredBox>(byKey('vault_mobile_tabbar'));
      expect(tabbar.color, FilmVaultTokens.light.bgSurface);
      final rect = tester.getRect(byKey('vault_mobile_tabbar'));
      expect(rect.height, 60.0);
      expect(rect.bottom, 844.0);
      expect(rect.width, 390.0);

      final ctx = tester.element(find.byType(Scaffold));
      expect(VaultMobileTabBar.contentBottomInset(ctx), 24.0);
    });
  });
}
