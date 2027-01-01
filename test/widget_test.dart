import 'dart:io';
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
import 'package:film_vault/screens/home_screen.dart';
import 'package:film_vault/screens/photo_viewer_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/film_date_picker_dialog.dart';
import 'package:film_vault/widgets/storage_settings_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_widget_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return tempRoot.path;
      },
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

  testWidgets('HomeScreen displays Open New Roll button and opens NewRollSheet', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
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
          theme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('打开新卷'), findsWidgets);
    expect(find.text('还没有开启任何胶卷'), findsOneWidget);

    await tester.tap(find.text('打开新卷').first);
    await tester.pumpAndSettle();

    expect(find.text('胶卷型号 *'), findsOneWidget);
    expect(find.text('画幅规格 *'), findsOneWidget);
    expect(find.text('开始拍摄时间 *'), findsOneWidget);
    expect(find.text('相机型号 *'), findsOneWidget);
    expect(find.text('拍摄地点'), findsOneWidget);
    expect(find.text('备注栏'), findsOneWidget);
  });

  testWidgets('FilmDatePickerDialog uses single-column layout on 360px mobile without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    DateTime? pickedResult;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  pickedResult = await FilmDatePickerDialog.show(
                    context: context,
                    initialDate: DateTime(2026, 5, 20),
                    firstDate: DateTime(2000, 1, 1),
                    lastDate: DateTime(2030, 12, 31),
                  );
                },
                child: const Text('打开日期'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开日期'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final confirmFinder = find.widgetWithText(ElevatedButton, '确定');
    final cancelFinder = find.widgetWithText(TextButton, '取消');
    expect(confirmFinder, findsOneWidget);
    expect(cancelFinder, findsOneWidget);

    // 验证「确定」按钮位于 360px 屏幕可视范围内并可正常点击返回日期
    final rect = tester.getRect(confirmFinder);
    expect(rect.right, lessThanOrEqualTo(360));
    await tester.tap(confirmFinder);
    await tester.pumpAndSettle();
    expect(pickedResult, equals(DateTime(2026, 5, 20)));
  });

  testWidgets('PhotoViewerScreen locks darkTheme, sorts by frameNumber, and wraps bottom bar on mobile', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    // 故意乱序存入 photos（#02 在前，#01 在后）
    final p2 = FilmPhoto(
      id: 'p2',
      rollId: 'r1',
      filePath: '',
      fileName: 'f2.jpg',
      frameNumber: 2,
      importedAt: now,
    );
    final p1 = FilmPhoto(
      id: 'p1',
      rollId: 'r1',
      filePath: '',
      fileName: 'f1.jpg',
      frameNumber: 1,
      importedAt: now,
    );
    final roll = FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Portra 400',
      formatId: '135_full',
      startDate: now,
      endLocation: '东京',
      cameraModel: 'Canon AE-1 Program',
      scanner: 'Fuji Frontier SP-3000',
      filmLab: '菲林暗房冲扫',
      createdAt: now,
      updatedAt: now,
      photos: [p2, p1],
    );

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls([roll]);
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
          theme: AppTheme.lightTheme, // 外层是浅色主题
          home: PhotoViewerScreen(roll: roll, photo: p1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 无窄屏溢出
    expect(tester.takeException(), isNull);
    // 强制按 frameNumber 排序：p1 排在第 1 位 (1 / 2)
    expect(find.text('#01 · Kodak Portra 400'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    // 默认画布为暗墨 #0F1013
    final scaffold = tester.widget<Scaffold>(find.byKey(const ValueKey('lightbox_scaffold')));
    expect(scaffold.backgroundColor, FilmVaultTokens.lightboxInk);
    // 移动端元信息收进底部半屏 Sheet，空字段隐藏不渲染孤立短横线
    await tester.tap(find.byTooltip('查看元信息'));
    await tester.pumpAndSettle();
    expect(find.text('导入时间'), findsOneWidget);
    expect(find.text('菲林暗房冲扫'), findsOneWidget);
    expect(find.text('-'), findsNothing);
    expect(find.text('—'), findsNothing);
    await tester.tap(find.byTooltip('关闭信息面板'));
    await tester.pumpAndSettle();
    // 移动端封面/旋转/画布背景操作收进 ⋯ 菜单，展开后左右旋转图标尺寸和颜色对称
    await tester.tap(find.byTooltip('更多操作'));
    await tester.pumpAndSettle();
    final leftIcon = tester.widget<Icon>(find.byIcon(Icons.rotate_left_rounded));
    final rightIcon = tester.widget<Icon>(find.byIcon(Icons.rotate_right_rounded));
    expect(leftIcon.size, equals(rightIcon.size));
    expect(leftIcon.color, equals(rightIcon.color));
    await tester.tapAt(const Offset(8, 300));
    await tester.pumpAndSettle();
    // 校验内部默认为深色主题
    final scaffoldCtx = tester.element(find.byKey(const ValueKey('lightbox_scaffold')));
    expect(Theme.of(scaffoldCtx).brightness, equals(Brightness.dark));
  });

  testWidgets('StorageSettingsDialog hides desktop storage options on non-desktop platform', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mobileStorage = StorageService(
      overrideDefaultRootDir: p.join(tempRoot.path, 'mobile_vault'),
      overrideSupportsDesktopStorage: false,
    );
    final settings = SettingsProvider(storageService: mobileStorage);
    final provider = VaultProvider(
      storageService: mobileStorage,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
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
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: StorageSettingsDialog()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('外观主题风格'), findsOneWidget);
    expect(find.text('本地底片库存储'), findsOneWidget);
    expect(find.text('数据备份与恢复'), findsOneWidget);
    expect(find.text('导出全库备份 (.zip)'), findsOneWidget);
    expect(find.text('从备份恢复'), findsOneWidget);
    expect(find.text('一键开启便携模式'), findsNothing);
    expect(find.text('自定义存储文件夹...'), findsNothing);
    expect(find.text('在访达中打开'), findsNothing);
    expect(find.text('在资源管理器中打开'), findsNothing);

    // 点击「从备份恢复」必须弹出危险操作二次确认警告弹窗
    await tester.tap(find.text('从备份恢复'));
    await tester.pumpAndSettle();
    expect(find.text('确认从备份覆盖恢复？'), findsOneWidget);
    expect(find.text('确认覆盖恢复'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('确认从备份覆盖恢复？'), findsNothing);
  });

  testWidgets('MaterialApp ThemeMode Selector ignores VaultProvider data mutations', (tester) async {
    final settings = SettingsProvider(storageService: storageService);
    final vault = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await settings.initialize();
      await vault.initialize();
    });

    int appThemeBuilds = 0;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: vault),
        ],
        child: Selector<SettingsProvider, ThemeMode>(
          selector: (_, s) => s.themeMode,
          builder: (context, themeMode, _) {
            appThemeBuilds++;
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeMode,
              home: const Scaffold(body: SizedBox.shrink()),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(appThemeBuilds, equals(1));

    // 新增胶卷仅更新 VaultProvider，不应引起 MaterialApp 重建
    await tester.runAsync(() async {
      await vault.createRoll(
        filmStock: 'Kodak Gold 200',
        formatId: '135_full',
        startDate: DateTime(2026, 6, 1),
        endLocation: '杭州',
        cameraModel: 'Canon AE-1',
      );
    });
    await tester.pumpAndSettle();
    expect(appThemeBuilds, equals(1));

    // 切换主题才触发重建
    await tester.runAsync(() => settings.setThemeMode(ThemeMode.dark));
    await tester.pumpAndSettle();
    expect(appThemeBuilds, equals(2));
  });

  testWidgets('HomeScreen mobile uses bottom nav and top-bar create button, filters by status and search', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final rollShooting = FilmRoll(
      id: 'r_shoot',
      filmStock: 'Kodak Gold 200',
      formatId: '135_full',
      startDate: now,
      endLocation: '东京',
      cameraModel: 'Canon AE-1',
      status: RollStatus.shooting,
      createdAt: now,
      updatedAt: now,
    );
    final rollDeveloped = FilmRoll(
      id: 'r_dev',
      filmStock: 'Ilford HP5 Plus 400',
      formatId: '135_full',
      startDate: now.subtract(const Duration(days: 5)),
      endLocation: '京都',
      cameraModel: 'Leica M6',
      status: RollStatus.developed,
      createdAt: now,
      updatedAt: now,
    );

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls([rollShooting, rollDeveloped]);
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
          theme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 窄屏下取消 FAB，创建入口上移至顶栏图标按钮（底部 3 项导航栏替代悬浮按钮）
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('打开新卷'), findsOneWidget);
    // 顶栏不再出现语义模糊的副创建按钮图标
    expect(find.byIcon(Icons.add_a_photo), findsNothing);

    // 初始两卷均可见；窄屏下分段控件不显示数量，仅在下方汇总行显示总卷数
    final segmentedFinder = find.byKey(const ValueKey('roll_status_segmented_control'));
    final segAll = find.descendant(of: segmentedFinder, matching: find.text('全部'));
    final segShooting = find.descendant(of: segmentedFinder, matching: find.text('拍摄中'));
    final segDeveloped = find.descendant(of: segmentedFinder, matching: find.text('已冲洗'));
    expect(segAll, findsOneWidget);
    expect(segShooting, findsOneWidget);
    expect(segDeveloped, findsOneWidget);
    expect(find.text('共 2 卷胶卷'), findsOneWidget);
    expect(find.text('Kodak Gold 200'), findsOneWidget);
    expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);

    // 验证三个分段按钮水平排在同一行而非竖排拉满
    final allRect = tester.getRect(segAll);
    final shootingRect = tester.getRect(segShooting);
    final developedRect = tester.getRect(segDeveloped);
    expect((allRect.center.dy - shootingRect.center.dy).abs(), lessThan(2.0));
    expect((shootingRect.center.dy - developedRect.center.dy).abs(), lessThan(2.0));

    // 按状态筛选：已冲洗
    await tester.tap(segDeveloped);
    await tester.pumpAndSettle();
    expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
    expect(find.text('Kodak Gold 200'), findsNothing);
    expect(find.text('共 1 卷胶卷'), findsOneWidget);

    // 按状态筛选：拍摄中
    await tester.tap(segShooting);
    await tester.pumpAndSettle();
    expect(find.text('Kodak Gold 200'), findsOneWidget);
    expect(find.text('Ilford HP5 Plus 400'), findsNothing);

    // 通过卡片三点菜单快捷切换状态为「已冲洗」（两态互切，无「已归档」），并实时刷新首页筛选结果
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('标记为已归档'), findsNothing);
    await tester.tap(find.text('标记为已冲洗'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();
    // 原在「拍摄中」筛选视图下，该卷变为「已冲洗」后实时消失
    expect(find.text('Kodak Gold 200'), findsNothing);
    // 分段控件仅保留两态，无「已归档」选项
    expect(find.descendant(of: segmentedFinder, matching: find.text('已归档')), findsNothing);
    await tester.tap(segDeveloped);
    await tester.pumpAndSettle();
    expect(find.text('Kodak Gold 200'), findsOneWidget);

    // 切回全部并测试搜索栏
    await tester.tap(segAll);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('搜索胶卷或相机'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '京都');
    await tester.pumpAndSettle();
    expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
    expect(find.text('Kodak Gold 200'), findsNothing);

    // 无匹配结果空态 + 重置筛选
    await tester.enterText(find.byType(TextField), '不存在的胶卷');
    await tester.pumpAndSettle();
    expect(find.text('没有符合当前筛选或搜索条件的胶卷'), findsOneWidget);
    await tester.tap(find.text('清除筛选条件'));
    await tester.pumpAndSettle();
    expect(find.text('Kodak Gold 200'), findsOneWidget);
    expect(find.text('Ilford HP5 Plus 400'), findsOneWidget);
  });

  testWidgets('HomeScreen wide desktop shows segmented status counts alongside sort button', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final rollShooting = FilmRoll(
      id: 'r_w1',
      filmStock: 'Kodak Gold 200',
      formatId: '135_full',
      startDate: now,
      endLocation: '东京',
      cameraModel: 'Canon AE-1',
      status: RollStatus.shooting,
      createdAt: now,
      updatedAt: now,
    );
    final rollDeveloped = FilmRoll(
      id: 'r_w2',
      filmStock: 'Ilford HP5 Plus 400',
      formatId: '135_full',
      startDate: now.subtract(const Duration(days: 2)),
      endLocation: '京都',
      cameraModel: 'Leica M6',
      status: RollStatus.developed,
      createdAt: now,
      updatedAt: now,
    );

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
      await storageService.saveRolls([rollShooting, rollDeveloped]);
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
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 宽屏下显示分段标签与对应数量（不带括号），且与排序按钮位于同一行
    final segmentedFinder = find.byKey(const ValueKey('roll_status_segmented_control'));
    expect(find.descendant(of: segmentedFinder, matching: find.text('全部')), findsOneWidget);
    expect(find.descendant(of: segmentedFinder, matching: find.text('拍摄中')), findsOneWidget);
    expect(find.descendant(of: segmentedFinder, matching: find.text('已冲洗')), findsOneWidget);
    expect(find.descendant(of: segmentedFinder, matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: segmentedFinder, matching: find.text('1')), findsNWidgets(2));
    expect(find.text('共 2 卷胶卷'), findsNothing);

    final allRect = tester.getRect(find.descendant(of: segmentedFinder, matching: find.text('全部')));
    final sortRect = tester.getRect(find.text(provider.rollSortOrderLabel));
    expect((allRect.center.dy - sortRect.center.dy).abs(), lessThan(4.0));
  });

  testWidgets('NewRollSheet has sticky submit footer, live clear button, and searchable stock picker', (tester) async {
    tester.view.physicalSize = const Size(400, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider(storageService: storageService);
    final provider = VaultProvider(
      storageService: storageService,
      settingsProvider: settings,
    );
    await tester.runAsync(() async {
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
          theme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('打开新卷'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 主操作按钮吸底可见，无需滚动到底部即可点击
    final submitFinder = find.text('确认开启新卷');
    expect(submitFinder, findsOneWidget);
    expect(tester.getRect(submitFinder).bottom, lessThanOrEqualTo(740));

    // 输入胶卷型号后 ValueListenableBuilder 实时显示清除按钮
    expect(find.byTooltip('清空胶卷型号'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'Cinestill');
    await tester.pumpAndSettle();
    expect(find.byTooltip('清空胶卷型号'), findsOneWidget);

    // 打开带搜索过滤的懒加载胶卷选择器并检索选取
    await tester.tap(find.byTooltip('从胶卷库搜索选取'));
    await tester.pumpAndSettle();
    expect(find.textContaining('选择胶卷型号'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Portra 400');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kodak Portra 400').first);
    await tester.pumpAndSettle();
    expect(find.text('Kodak Portra 400'), findsOneWidget);
  });
}
