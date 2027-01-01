import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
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
import 'package:film_vault/services/photo_import_service.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/film_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase3a_test_');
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

  // ---------------------------------------------------------------------------
  // 测试数据与工具
  // ---------------------------------------------------------------------------

  final baseDate = DateTime(2026, 12, 20);
  final createdDate = DateTime(2026, 12, 21, 9, 30);
  const light = FilmVaultTokens.light;
  const dark = FilmVaultTokens.dark;

  const fieldKeys = <String>[
    'roll_field_filmStock',
    'roll_field_format',
    'roll_field_startDate',
    'roll_field_location',
    'roll_field_camera',
    'roll_field_filmLab',
    'roll_field_scanner',
    'roll_field_progress',
    'roll_field_notes',
    'roll_field_createdAt',
  ];

  FilmPhoto photo(String id, String rollId, int frame, {int rotation = 0}) {
    return FilmPhoto(
      id: id,
      rollId: rollId,
      filePath: '/tmp/$id.jpg',
      fileName: '$id.jpg',
      frameNumber: frame,
      importedAt: baseDate,
      rotation: rotation,
    );
  }

  FilmRoll richRoll() {
    return FilmRoll(
      id: 'r1',
      filmStock: 'Kodak Portra 400',
      formatId: '135_full',
      startDate: baseDate,
      endLocation: '东京 · 代官山',
      cameraId: 'cam1',
      cameraModel: 'Nikon F3HP',
      scanner: 'Noritsu HS-1800',
      filmLab: '白塔暗房',
      notes: '室温 20°C，C-41 标准冲洗 3:15',
      status: RollStatus.developed,
      coverPhotoPath: '/tmp/p1.jpg',
      createdAt: createdDate,
      updatedAt: createdDate,
      photos: [
        photo('p1', 'r1', 1),
        photo('p2', 'r1', 2, rotation: 1),
        photo('p3', 'r1', 3),
      ],
    );
  }

  FilmRoll emptyRoll() {
    return FilmRoll(
      id: 'r_empty',
      filmStock: 'Kodak Gold 200',
      formatId: '135_full',
      startDate: baseDate,
      endLocation: '',
      cameraModel: '',
      scanner: '',
      filmLab: '',
      notes: '',
      status: RollStatus.shooting,
      createdAt: createdDate,
      updatedAt: createdDate,
    );
  }

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder inKey(String key, Finder matching) =>
      find.descendant(of: byKey(key), matching: matching);

  String textOf(WidgetTester tester, String key) {
    final text = tester.widget<Text>(byKey(key));
    return text.data ?? text.textSpan?.toPlainText() ?? '';
  }

  String textIn(WidgetTester tester, String key) {
    final text = tester.widget<Text>(inKey(key, find.byType(Text)).first);
    return text.data ?? text.textSpan?.toPlainText() ?? '';
  }

  Color? materialColor(WidgetTester tester, String key) =>
      tester.widget<Material>(byKey(key)).color;

  Color? optionTextColor(WidgetTester tester, String key) =>
      tester.widget<Text>(inKey(key, find.byType(Text)).first).style?.color;

  Color? boxColor(WidgetTester tester, String key) {
    final container = tester.widget<Container>(byKey(key));
    return (container.decoration as BoxDecoration?)?.color;
  }

  /// 真实异步 IO（文件落盘 / 元数据持久化）与 FakeAsync 微任务交替推进，
  /// 确保多跳异步链（write → rotate → rename → notify/pop/snack）全部完成。
  Future<void> settleRealAsync(WidgetTester tester, [int ms = 120]) async {
    final rounds = (ms / 5).ceil().clamp(40, 120);
    for (var i = 0; i < rounds; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<FilmRoll?> reloadRoll(WidgetTester tester, String id) async {
    FilmRoll? found;
    await tester.runAsync(() async {
      final snapshot = await storageService.loadVaultData();
      for (final roll in snapshot.rolls) {
        if (roll.id == id) found = roll;
      }
    });
    return found;
  }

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

  Future<void> sendDesktopDropEvent(String method, Object? arguments) async {
    const codec = StandardMethodCodec();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      'desktop_drop',
      codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
  }

  Future<VaultProvider> pumpRollDetail(
    WidgetTester tester, {
    required Size size,
    List<FilmRoll>? rolls,
    String rollId = 'r1',
    bool darkTheme = false,
    double textScale = 1.0,
    bool pushFromLauncher = false,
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
    final data = rolls ?? [richRoll()];
    await tester.runAsync(() async {
      await storageService.saveRolls(data);
      await settings.initialize();
      await provider.initialize();
    });

    final Widget home;
    if (pushFromLauncher) {
      home = Builder(
        builder: (context) => Scaffold(
          backgroundColor: FilmVaultTokens.of(context).bgCanvas,
          body: Center(
            child: TextButton(
              key: const ValueKey('open_roll_detail'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RollDetailScreen(rollId: rollId),
                ),
              ),
              child: const Text('打开胶卷详情'),
            ),
          ),
        ),
      );
    } else {
      home = RollDetailScreen(rollId: rollId);
    }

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
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  // ===========================================================================
  // 1. 桌面端 1440x900：312px 档案检视栏默认常显
  // ===========================================================================

  group('1. 桌面端 1440x900 档案检视栏（默认常显 312px）', () {
    testWidgets('默认常显 312px 检视栏（无需点击 i）、完整 10 字段分组清晰可见', (tester) async {
      await pumpRollDetail(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);

      // 未点击任何按钮，检视栏已直接展开
      final panelFinder = byKey('roll_inspector_panel');
      expect(panelFinder, findsOneWidget);
      final panelRect = tester.getRect(panelFinder);
      expect(panelRect.width, 312);
      expect(panelRect.right, closeTo(1440, 0.01));
      expect(panelRect.left, closeTo(1440 - 312, 0.01));
      expect(panelRect.top, greaterThanOrEqualTo(56));

      final panel = tester.widget<Container>(panelFinder);
      final panelDeco = panel.decoration! as BoxDecoration;
      expect(panelDeco.color, light.bgSurface);
      final panelBorder = panelDeco.border! as Border;
      expect(panelBorder.left.width, 1);
      expect(panelBorder.left.color, light.borderSubtle);

      // 检视栏标题与 3 态分段条
      expect(textOf(tester, 'roll_inspector_title'), '档案检视');
      expect(byKey('roll_status_segment_inspector'), findsOneWidget);

      // 3 个字段分组标题
      expect(inKey('roll_field_group_basic', find.text('基础信息')), findsOneWidget);
      expect(inKey('roll_field_group_process', find.text('拍摄与冲洗')), findsOneWidget);
      expect(inKey('roll_field_group_notes', find.text('备注与记录')), findsOneWidget);

      // 完整 10 字段取值
      const expected = <String, String>{
        'roll_field_filmStock': 'Kodak Portra 400',
        'roll_field_format': '135 全画幅',
        'roll_field_startDate': '2026-12-20',
        'roll_field_location': '东京 · 代官山',
        'roll_field_camera': 'Nikon F3HP',
        'roll_field_filmLab': '白塔暗房',
        'roll_field_scanner': 'Noritsu HS-1800',
        'roll_field_progress': '3 / 36 张',
        'roll_field_notes': '室温 20°C，C-41 标准冲洗 3:15',
        'roll_field_createdAt': '2026-12-21',
      };
      for (final entry in expected.entries) {
        expect(byKey(entry.key), findsOneWidget, reason: entry.key);
        expect(textOf(tester, entry.key), entry.value, reason: entry.key);
        final rect = tester.getRect(byKey(entry.key));
        expect(rect.left, greaterThanOrEqualTo(panelRect.left));
        expect(rect.right, lessThanOrEqualTo(panelRect.right + 0.01));
      }
      // 10 个字段标签全部存在
      for (final label in [
        '胶卷型号',
        '画幅规格',
        '拍摄日期',
        '拍摄地点',
        '使用相机',
        '冲洗店',
        '扫描仪',
        '底片进度',
        '备注/冲洗配方',
        '录入日期',
      ]) {
        expect(inKey('roll_inspector_panel', find.text(label)), findsOneWidget, reason: label);
      }

      // 底部操作区：编辑档案 + 删除胶卷
      expect(byKey('roll_inspector_edit_button'), findsOneWidget);
      expect(inKey('roll_inspector_edit_button', find.text('编辑档案')), findsOneWidget);
      expect(byKey('roll_inspector_delete_button'), findsOneWidget);
      expect(inKey('roll_inspector_delete_button', find.text('删除胶卷')), findsOneWidget);
      final deleteText = tester.widget<Text>(inKey('roll_inspector_delete_button', find.text('删除胶卷')));
      expect(deleteText.style!.color, light.danger);
    });

    testWidgets('两态分段条即点即切并实时持久化（两态解耦语义色，无「已归档」）', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);

      // 初始：已冲洗选中；分段条仅「拍摄中 / 已冲洗」两态
      expect(materialColor(tester, 'roll_status_option_developed_inspector'), light.statusDevelopedBg);
      expect(optionTextColor(tester, 'roll_status_option_developed_inspector'), light.statusDeveloped);
      expect(materialColor(tester, 'roll_status_option_shooting_inspector'), Colors.transparent);
      expect(optionTextColor(tester, 'roll_status_option_shooting_inspector'), light.textSecondary);
      expect(byKey('roll_status_option_archived_inspector'), findsNothing);
      expect(inKey('roll_status_segment_inspector', find.text('已归档')), findsNothing);
      expect(textOf(tester, 'roll_detail_subtitle'), '已冲洗 · 3 张底片');
      expect(boxColor(tester, 'roll_detail_status_dot'), light.statusDeveloped);

      // 点「拍摄中」
      await tester.tap(byKey('roll_status_option_shooting_inspector'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.status, RollStatus.shooting);
      expect(materialColor(tester, 'roll_status_option_shooting_inspector'), light.statusShootingBg);
      expect(optionTextColor(tester, 'roll_status_option_shooting_inspector'), light.statusShooting);
      expect(materialColor(tester, 'roll_status_option_developed_inspector'), Colors.transparent);
      expect(textOf(tester, 'roll_detail_subtitle'), '拍摄中 · 3 张底片');
      expect(boxColor(tester, 'roll_detail_status_dot'), light.statusShooting);
      expect(find.textContaining('状态已切换为「拍摄中」'), findsOneWidget);
      expect((await reloadRoll(tester, 'r1'))!.status, RollStatus.shooting);

      // 两态互切：点回「已冲洗」
      await tester.tap(byKey('roll_status_option_developed_inspector'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.status, RollStatus.developed);
      expect(materialColor(tester, 'roll_status_option_developed_inspector'), light.statusDevelopedBg);
      expect(optionTextColor(tester, 'roll_status_option_developed_inspector'), light.statusDeveloped);
      expect(materialColor(tester, 'roll_status_option_shooting_inspector'), Colors.transparent);
      expect(textOf(tester, 'roll_detail_subtitle'), '已冲洗 · 3 张底片');
      expect(boxColor(tester, 'roll_detail_status_dot'), light.statusDeveloped);
      expect((await reloadRoll(tester, 'r1'))!.status, RollStatus.developed);
    });

    testWidgets('工具栏：返回 / 标题 + 状态点 + 张数副信息 / 原比例｜方形 / 钴蓝导入底片 / 检视栏折叠展开', (tester) async {
      await pumpRollDetail(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);

      expect(byKey('roll_detail_back'), findsOneWidget);
      expect(find.byTooltip('返回'), findsOneWidget);
      expect(textOf(tester, 'roll_detail_title'), 'Kodak Portra 400');
      expect(boxColor(tester, 'roll_detail_status_dot'), light.statusDeveloped);
      expect(textOf(tester, 'roll_detail_subtitle'), '已冲洗 · 3 张底片');

      // 视图切换分段：默认「原比例」
      expect(byKey('roll_grid_mode_switch'), findsOneWidget);
      expect(inKey('roll_grid_mode_contain', find.text('原比例')), findsOneWidget);
      expect(inKey('roll_grid_mode_square', find.text('方形')), findsOneWidget);
      expect(materialColor(tester, 'roll_grid_mode_contain'), light.bgSurfaceElevated);
      expect(materialColor(tester, 'roll_grid_mode_square'), Colors.transparent);

      // 钴蓝「+ 导入底片」按钮
      final importBtn = tester.widget<ElevatedButton>(byKey('roll_import_button'));
      expect(importBtn.style!.backgroundColor!.resolve(<WidgetState>{}), light.accentBg);
      expect(importBtn.style!.foregroundColor!.resolve(<WidgetState>{}), light.textOnAccent);
      expect(inKey('roll_import_button', find.text('导入底片')), findsOneWidget);
      expect(inKey('roll_import_button', find.byIcon(Icons.add)), findsOneWidget);
      expect(tester.getSize(byKey('roll_import_button')).height, greaterThanOrEqualTo(36));

      // 检视栏默认展开 → 画布宽度 = 1440 - 312
      expect(find.byTooltip('折叠档案检视栏'), findsOneWidget);
      expect(tester.getRect(byKey('roll_photos_scroll')).width, closeTo(1440 - 312, 0.5));

      // 折叠
      await tester.tap(byKey('roll_inspector_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_inspector_panel'), findsNothing);
      expect(find.byTooltip('展开档案检视栏'), findsOneWidget);
      expect(tester.getRect(byKey('roll_photos_scroll')).width, closeTo(1440, 0.5));

      // 展开
      await tester.tap(byKey('roll_inspector_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_inspector_panel'), findsOneWidget);
      expect(find.byTooltip('折叠档案检视栏'), findsOneWidget);
      expect(tester.getRect(byKey('roll_photos_scroll')).width, closeTo(1440 - 312, 0.5));

      // 导入底片按钮 → 打开导入来源弹窗
      await tester.tap(byKey('roll_import_button'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsOneWidget);
      expect(find.text('从本地相册导入'), findsOneWidget);
      expect(find.text('从文件管理导入'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsNothing);
    });

    testWidgets('编辑档案打开 NewRollSheet(roll) 预填；删除胶卷走高危确认弹窗（取消 / 确认并返回上一页）', (tester) async {
      final provider = await pumpRollDetail(
        tester,
        size: const Size(1440, 900),
        pushFromLauncher: true,
      );
      expect(find.text('打开胶卷详情'), findsOneWidget);
      await tester.tap(byKey('open_roll_detail'));
      await tester.pumpAndSettle();
      expect(find.byType(RollDetailScreen), findsOneWidget);

      // 编辑档案 → NewRollSheet 预填当前胶卷
      await tester.tap(byKey('roll_inspector_edit_button'));
      await tester.pumpAndSettle();
      expect(find.text('编辑胶卷档案'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
      expect(find.text('Kodak Portra 400'), findsWidgets);
      expect(find.text('Nikon F3HP'), findsWidgets);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('保存修改'), findsNothing);

      // 删除胶卷 → 取消
      await tester.tap(byKey('roll_inspector_delete_button'));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该卷？');
      expect(textOf(tester, 'danger_dialog_message'), contains('Kodak Portra 400'));
      expect(textOf(tester, 'danger_dialog_message'), contains('3 张底片'));
      final confirmBtn = tester.widget<ElevatedButton>(byKey('danger_dialog_confirm'));
      expect(confirmBtn.style!.backgroundColor!.resolve(<WidgetState>{}), light.danger);
      final confirmText = tester.widget<Text>(inKey('danger_dialog_confirm', find.byType(Text)));
      expect(confirmText.style!.color, light.textOnAccent);
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(byKey('danger_dialog_title'), findsNothing);
      expect(provider.rolls.length, 1);
      expect(find.byType(RollDetailScreen), findsOneWidget);

      // 删除胶卷 → 确认
      await tester.tap(byKey('roll_inspector_delete_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('danger_dialog_confirm'));
      await settleRealAsync(tester);
      expect(find.byType(RollDetailScreen), findsNothing);
      expect(byKey('open_roll_detail'), findsOneWidget);
      expect(provider.rolls, isEmpty);
      expect(find.textContaining('已删除胶卷「Kodak Portra 400」'), findsOneWidget);
      await tester.runAsync(() async {
        final snapshot = await storageService.loadVaultData();
        expect(snapshot.rolls, isEmpty);
      });
    });
  });

  // ===========================================================================
  // 2. 平板 800x1024 与移动 390x844：2 行摘要头 + Bottom Sheet 完整档案
  // ===========================================================================

  group('2. 平板 800x1024 与移动 390x844：2 行摘要头 + 完整档案 Bottom Sheet', () {
    testWidgets('平板 800x1024：2 行摘要头（卷名/状态胶囊/查看档案 + 精炼信息）、可折叠、Bottom Sheet 完整档案与 3 态即点即切', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(800, 1024));
      expect(tester.takeException(), isNull);

      // 平板不显示桌面检视栏
      expect(byKey('roll_inspector_panel'), findsNothing);
      expect(byKey('roll_summary_header'), findsOneWidget);
      expect(textOf(tester, 'roll_summary_title'), 'Kodak Portra 400');
      expect(textIn(tester, 'roll_summary_status'), '已冲洗');
      expect(inKey('roll_summary_archive_button', find.text('查看档案')), findsOneWidget);
      expect(textOf(tester, 'roll_summary_meta'), '135 全画幅 · Nikon F3HP · 2026-12-20 · 3/36 张');

      // 2 行布局：第 1 行标题/胶囊/按钮在上，第 2 行精炼信息在下
      final headerRect = tester.getRect(byKey('roll_summary_header'));
      final titleRect = tester.getRect(byKey('roll_summary_title'));
      final metaRect = tester.getRect(byKey('roll_summary_meta'));
      expect(titleRect.bottom, lessThanOrEqualTo(metaRect.top));
      expect(metaRect.bottom, lessThanOrEqualTo(headerRect.bottom + 0.01));
      expect(headerRect.width, 800);

      // 折叠 / 展开
      expect(find.byTooltip('收起摘要'), findsOneWidget);
      await tester.tap(byKey('roll_summary_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_summary_meta'), findsNothing);
      expect(find.byTooltip('展开摘要'), findsOneWidget);
      expect(tester.getRect(byKey('roll_summary_header')).height, lessThan(headerRect.height));
      await tester.tap(byKey('roll_summary_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_summary_meta'), findsOneWidget);
      expect(find.byTooltip('收起摘要'), findsOneWidget);

      // 点击「查看档案」→ 完整档案 Bottom Sheet
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsOneWidget);
      expect(textOf(tester, 'roll_archive_sheet_title'), '完整档案');
      expect(byKey('roll_status_segment_sheet'), findsOneWidget);
      for (final key in fieldKeys) {
        expect(byKey(key), findsOneWidget, reason: key);
      }
      expect(textOf(tester, 'roll_field_notes'), '室温 20°C，C-41 标准冲洗 3:15');
      expect(byKey('roll_archive_edit_button'), findsOneWidget);
      expect(byKey('roll_archive_delete_button'), findsOneWidget);

      // 3 态即点即切
      await tester.tap(byKey('roll_status_option_shooting_sheet'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.status, RollStatus.shooting);
      expect(materialColor(tester, 'roll_status_option_shooting_sheet'), light.statusShootingBg);
      expect(optionTextColor(tester, 'roll_status_option_shooting_sheet'), light.statusShooting);
      expect((await reloadRoll(tester, 'r1'))!.status, RollStatus.shooting);

      // 关闭 Sheet 后摘要头状态胶囊同步更新
      await tester.tap(byKey('roll_archive_sheet_close'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);
      expect(textIn(tester, 'roll_summary_status'), '拍摄中');

      // 再开 Sheet → 编辑档案（关闭 Sheet 并打开 NewRollSheet）
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_archive_edit_button'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);
      expect(find.text('编辑胶卷档案'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('编辑胶卷档案'), findsNothing);

      // 再开 Sheet → 删除胶卷（关闭 Sheet 并弹出高危确认）
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_archive_delete_button'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该卷？');
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(provider.rolls.length, 1);
    });

    testWidgets('移动 390x844：2 行摘要头、热区 ≥44dp、Bottom Sheet 完整档案（10 字段 + 状态切换 + 操作入口）', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);

      expect(byKey('roll_inspector_panel'), findsNothing);
      expect(byKey('roll_summary_header'), findsOneWidget);
      expect(textOf(tester, 'roll_summary_title'), 'Kodak Portra 400');
      expect(textIn(tester, 'roll_summary_status'), '已冲洗');
      expect(textOf(tester, 'roll_summary_meta'), '135 全画幅 · Nikon F3HP · 2026-12-20 · 3/36 张');

      final headerRect = tester.getRect(byKey('roll_summary_header'));
      expect(headerRect.width, 390);
      final titleRect = tester.getRect(byKey('roll_summary_title'));
      final metaRect = tester.getRect(byKey('roll_summary_meta'));
      expect(titleRect.bottom, lessThanOrEqualTo(metaRect.top));
      expect(metaRect.right, lessThanOrEqualTo(390));
      expect(tester.getRect(byKey('roll_summary_archive_button')).right, lessThanOrEqualTo(390));
      expect(tester.getRect(byKey('roll_summary_toggle')).right, lessThanOrEqualTo(390));

      // 移动端可点击控件热区 ≥ 44dp
      for (final key in [
        'roll_detail_back',
        'roll_summary_archive_button',
        'roll_summary_toggle',
        'roll_import_button',
      ]) {
        final size = tester.getSize(byKey(key));
        expect(size.height, greaterThanOrEqualTo(44), reason: '$key height');
        expect(size.width, greaterThanOrEqualTo(44), reason: '$key width');
      }
      expect(tester.getSize(byKey('roll_grid_mode_switch')).height, greaterThanOrEqualTo(44));

      // 折叠 / 展开
      await tester.tap(byKey('roll_summary_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_summary_meta'), findsNothing);
      expect(find.byTooltip('展开摘要'), findsOneWidget);
      await tester.tap(byKey('roll_summary_toggle'));
      await tester.pumpAndSettle();
      expect(byKey('roll_summary_meta'), findsOneWidget);

      // 查看档案 → Bottom Sheet
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('roll_archive_sheet'), findsOneWidget);
      final sheetRect = tester.getRect(byKey('roll_archive_sheet'));
      expect(sheetRect.width, 390);
      expect(sheetRect.bottom, lessThanOrEqualTo(844.5));
      expect(textOf(tester, 'roll_archive_sheet_title'), '完整档案');
      expect(tester.getSize(byKey('roll_archive_sheet_close')), const Size(44, 44));

      // 完整 10 字段 + 分组
      for (final key in fieldKeys) {
        expect(byKey(key), findsOneWidget, reason: key);
      }
      expect(inKey('roll_field_group_basic', find.text('基础信息')), findsOneWidget);
      expect(inKey('roll_field_group_process', find.text('拍摄与冲洗')), findsOneWidget);
      expect(inKey('roll_field_group_notes', find.text('备注与记录')), findsOneWidget);

      // Sheet 内状态分段条触控高度 ≥ 44dp（仅两态，无「已归档」）
      expect(tester.getSize(byKey('roll_status_option_developed_sheet')).height, greaterThanOrEqualTo(44));
      expect(byKey('roll_status_option_archived_sheet'), findsNothing);
      await tester.tap(byKey('roll_status_option_shooting_sheet'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.status, RollStatus.shooting);
      expect(materialColor(tester, 'roll_status_option_shooting_sheet'), light.statusShootingBg);
      expect((await reloadRoll(tester, 'r1'))!.status, RollStatus.shooting);

      // 滚动到 Sheet 底部操作区：编辑 / 删除
      await tester.ensureVisible(byKey('roll_archive_delete_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final deleteRect = tester.getRect(byKey('roll_archive_delete_button'));
      expect(deleteRect.bottom, lessThanOrEqualTo(sheetRect.bottom + 0.5));
      expect(tester.getSize(byKey('roll_archive_delete_button')).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(byKey('roll_archive_edit_button')).height, greaterThanOrEqualTo(44));
      await tester.ensureVisible(byKey('roll_archive_edit_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 删除入口 → 高危确认弹窗（取消）
      await tester.ensureVisible(byKey('roll_archive_delete_button'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_archive_delete_button'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该卷？');
      expect(textOf(tester, 'danger_dialog_message'), contains('Kodak Portra 400'));
      expect(tester.getSize(byKey('danger_dialog_confirm')).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(byKey('danger_dialog_cancel')).height, greaterThanOrEqualTo(44));
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(provider.rolls.length, 1);
      expect(textIn(tester, 'roll_summary_status'), '拍摄中');
    });
  });

  // ===========================================================================
  // 3. 原比例印样网格（默认）+ 方形网格：帧号 / 封面星标零遮挡
  // ===========================================================================

  group('3. 原比例印样网格（默认）与方形网格：帧号/封面星标零遮挡', () {
    testWidgets('桌面 1440x900 默认原比例：BoxFit.contain + 统一画布底衬，帧号与封面星标严格位于照片容器下方', (tester) async {
      await pumpRollDetail(tester, size: const Size(1440, 900));
      expect(tester.takeException(), isNull);

      // 默认「原比例」选中
      expect(materialColor(tester, 'roll_grid_mode_contain'), light.bgSurfaceElevated);
      expect(materialColor(tester, 'roll_grid_mode_square'), Colors.transparent);

      final frames = <String, Rect>{};
      for (final id in ['p1', 'p2', 'p3']) {
        // 图片严格 BoxFit.contain（保留旋转角）
        final image = tester.widget<FilmImage>(byKey('roll_photo_image_$id'));
        expect(image.fit, BoxFit.contain, reason: id);
        if (id == 'p2') {
          expect(image.quarterTurns, 1);
        } else {
          expect(image.quarterTurns, 0);
        }

        // 统一柔和画布底衬：bgSurfaceSubtle + 1px borderSubtle
        final canvas = tester.widget<Container>(byKey('roll_photo_canvas_$id'));
        final deco = canvas.decoration! as BoxDecoration;
        expect(deco.color, light.bgSurfaceSubtle, reason: id);
        expect(deco.borderRadius, BorderRadius.circular(FilmVaultRadii.rSm));
        final border = deco.border! as Border;
        expect(border.top.color, light.borderSubtle);
        expect(border.top.width, 1);

        final frameRect = tester.getRect(byKey('roll_photo_frame_$id'));
        frames[id] = frameRect;
        // 4:3 印样画布，3 张等高
        expect(frameRect.height, closeTo(frameRect.width * 0.75, 0.6), reason: id);

        // 照片画面完整落在画布容器内部
        final imgRect = tester.getRect(byKey('roll_photo_image_$id'));
        expect(imgRect.left, greaterThanOrEqualTo(frameRect.left));
        expect(imgRect.top, greaterThanOrEqualTo(frameRect.top));
        expect(imgRect.right, lessThanOrEqualTo(frameRect.right + 0.01));
        expect(imgRect.bottom, lessThanOrEqualTo(frameRect.bottom + 0.01));

        // 信息底条在照片容器之外的正下方（非后代、无重叠）
        final infoRect = tester.getRect(byKey('roll_photo_info_$id'));
        expect(infoRect.top, greaterThanOrEqualTo(frameRect.bottom - 0.01), reason: id);
        expect(inKey('roll_photo_frame_$id', byKey('roll_photo_info_$id')), findsNothing);
        expect(inKey('roll_photo_info_$id', byKey('roll_photo_frame_$id')), findsNothing);

        // 帧号：位于照片容器 Rect.bottom 之下，等宽 + tabularFigures
        final labelFinder = byKey('roll_photo_frame_label_$id');
        final labelRect = tester.getRect(labelFinder);
        expect(labelRect.top, greaterThanOrEqualTo(frameRect.bottom - 0.01), reason: id);
        expect(labelRect.bottom, lessThanOrEqualTo(infoRect.bottom + 0.01), reason: id);
        expect(inKey('roll_photo_info_$id', labelFinder), findsOneWidget);
        final label = tester.widget<Text>(labelFinder);
        expect(label.data, '#0${id.substring(1)}');
        expect(label.style!.fontFamily, FilmVaultType.monoFamily);
        expect(label.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
      // 同一行等高对齐
      expect(frames['p1']!.top, closeTo(frames['p2']!.top, 0.01));
      expect(frames['p2']!.top, closeTo(frames['p3']!.top, 0.01));
      expect(frames['p1']!.height, closeTo(frames['p3']!.height, 0.01));
      expect(frames['p2']!.left, greaterThan(frames['p1']!.right));
      // 1128 画布宽 → 5 列网格（203.2px/列）
      expect(frames['p1']!.width, closeTo((1080 - 16 * 4) / 5, 0.6));

      // 封面星标：仅当前封面 p1 拥有，位于照片容器之外正下方，光学钴蓝
      expect(byKey('roll_photo_cover_star_p1'), findsOneWidget);
      expect(byKey('roll_photo_cover_star_p2'), findsNothing);
      expect(byKey('roll_photo_cover_star_p3'), findsNothing);
      expect(inKey('roll_photo_info_p1', byKey('roll_photo_cover_star_p1')), findsOneWidget);
      final starRect = tester.getRect(byKey('roll_photo_cover_star_p1'));
      expect(starRect.top, greaterThanOrEqualTo(frames['p1']!.bottom - 0.01));
      expect(starRect.bottom, lessThanOrEqualTo(tester.getRect(byKey('roll_photo_info_p1')).bottom + 0.01));
      final starIcon = tester.widget<Icon>(inKey('roll_photo_cover_star_p1', find.byType(Icon)));
      expect(starIcon.icon, Icons.star_rounded);
      expect(starIcon.color, light.accentText);
      final starText = tester.widget<Text>(inKey('roll_photo_cover_star_p1', find.text('封面')));
      expect(starText.style!.color, light.accentText);
      expect(find.byTooltip('当前封面'), findsOneWidget);
    });

    testWidgets('桌面 1440x900 切换「方形」：1:1 AspectRatio + BoxFit.cover，帧号与封面星标仍在照片容器下方', (tester) async {
      await pumpRollDetail(tester, size: const Size(1440, 900));

      await tester.tap(byKey('roll_grid_mode_square'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(materialColor(tester, 'roll_grid_mode_square'), light.bgSurfaceElevated);
      expect(materialColor(tester, 'roll_grid_mode_contain'), Colors.transparent);

      for (final id in ['p1', 'p2', 'p3']) {
        expect(tester.widget<FilmImage>(byKey('roll_photo_image_$id')).fit, BoxFit.cover, reason: id);
        final frameRect = tester.getRect(byKey('roll_photo_frame_$id'));
        // 1:1 方形
        expect(frameRect.width, closeTo(frameRect.height, 0.6), reason: id);
        expect(frameRect.width, closeTo((1080 - 16 * 4) / 5, 0.6), reason: id);

        final labelRect = tester.getRect(byKey('roll_photo_frame_label_$id'));
        expect(labelRect.top, greaterThanOrEqualTo(frameRect.bottom - 0.01), reason: id);
        final infoRect = tester.getRect(byKey('roll_photo_info_$id'));
        expect(infoRect.top, greaterThanOrEqualTo(frameRect.bottom - 0.01), reason: id);
        expect(inKey('roll_photo_frame_$id', byKey('roll_photo_frame_label_$id')), findsNothing);
      }
      final p1Frame = tester.getRect(byKey('roll_photo_frame_p1'));
      final starRect = tester.getRect(byKey('roll_photo_cover_star_p1'));
      expect(starRect.top, greaterThanOrEqualTo(p1Frame.bottom - 0.01));

      // 切回原比例
      await tester.tap(byKey('roll_grid_mode_contain'));
      await tester.pumpAndSettle();
      expect(materialColor(tester, 'roll_grid_mode_contain'), light.bgSurfaceElevated);
      expect(tester.widget<FilmImage>(byKey('roll_photo_image_p1')).fit, BoxFit.contain);
      final backFrame = tester.getRect(byKey('roll_photo_frame_p1'));
      expect(backFrame.height, closeTo(backFrame.width * 0.75, 0.6));
    });

    testWidgets('移动 390x844：2 列原比例 contain → 方形 cover 无溢出，帧号/封面星标位于画面外下方', (tester) async {
      await pumpRollDetail(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);

      final f1 = tester.getRect(byKey('roll_photo_frame_p1'));
      final f2 = tester.getRect(byKey('roll_photo_frame_p2'));
      final f3 = tester.getRect(byKey('roll_photo_frame_p3'));
      expect(f1.top, closeTo(f2.top, 0.01));
      expect(f1.width, closeTo(f2.width, 0.01));
      expect(f1.width, closeTo((358 - 10) / 2, 0.6));
      expect(f1.height, closeTo(f1.width * 0.75, 0.6));
      expect(f3.top, greaterThan(f1.bottom));
      expect(f3.left, closeTo(f1.left, 0.01));

      for (final id in ['p1', 'p2', 'p3']) {
        expect(tester.widget<FilmImage>(byKey('roll_photo_image_$id')).fit, BoxFit.contain, reason: id);
        final frame = tester.getRect(byKey('roll_photo_frame_$id'));
        final label = tester.getRect(byKey('roll_photo_frame_label_$id'));
        expect(label.top, greaterThanOrEqualTo(frame.bottom - 0.01), reason: id);
        expect(label.bottom, lessThanOrEqualTo(844), reason: id);
        expect(inKey('roll_photo_info_$id', byKey('roll_photo_frame_label_$id')), findsOneWidget);
      }
      final star = tester.getRect(byKey('roll_photo_cover_star_p1'));
      expect(star.top, greaterThanOrEqualTo(f1.bottom - 0.01));
      expect(byKey('roll_photo_cover_star_p2'), findsNothing);

      // 切方形
      await tester.tap(byKey('roll_grid_mode_square'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final s1 = tester.getRect(byKey('roll_photo_frame_p1'));
      expect(s1.width, closeTo(s1.height, 0.6));
      expect(s1.width, closeTo((358 - 10) / 2, 0.6));
      expect(tester.widget<FilmImage>(byKey('roll_photo_image_p1')).fit, BoxFit.cover);
      expect(tester.getRect(byKey('roll_photo_frame_label_p1')).top, greaterThanOrEqualTo(s1.bottom - 0.01));
      expect(tester.getRect(byKey('roll_photo_cover_star_p1')).top, greaterThanOrEqualTo(s1.bottom - 0.01));
    });

    testWidgets('空底片态：优雅导入引导（无大灰块），桌面提示可拖拽，移动不提示拖拽，导入入口可用', (tester) async {
      // 桌面
      await pumpRollDetail(
        tester,
        size: const Size(1440, 900),
        rolls: [emptyRoll()],
        rollId: 'r_empty',
      );
      expect(tester.takeException(), isNull);
      expect(byKey('roll_empty_photos'), findsOneWidget);
      expect(find.text('这一卷还没有导入底片'), findsOneWidget);
      expect(textOf(tester, 'roll_empty_drop_hint'), '支持直接拖拽照片文件到此处');
      expect(byKey('roll_empty_import_button'), findsOneWidget);
      expect(inKey('roll_empty_photos', find.byType(FilmImage)), findsNothing);
      expect(inKey('roll_empty_photos', find.text('导入底片')), findsOneWidget);

      // 检视栏空字段用柔和「未填写」，无孤立横杠（地点/相机/冲洗店/扫描仪/备注共 5 项）
      expect(inKey('roll_inspector_panel', find.text('未填写')), findsNWidgets(5));
      expect(inKey('roll_inspector_panel', find.text('—')), findsNothing);
      expect(inKey('roll_inspector_panel', find.text('-')), findsNothing);
      expect(textOf(tester, 'roll_field_filmStock'), 'Kodak Gold 200');
      expect(textOf(tester, 'roll_field_format'), '135 全画幅');
      expect(textOf(tester, 'roll_field_progress'), '0 / 36 张');
      expect(textOf(tester, 'roll_field_location'), '未填写');
      expect(textOf(tester, 'roll_field_filmLab'), '未填写');
      expect(textOf(tester, 'roll_field_scanner'), '未填写');
      expect(textOf(tester, 'roll_field_notes'), '未填写');
      final emptyValueText = tester.widget<Text>(byKey('roll_field_location'));
      expect(emptyValueText.style!.color, light.textTertiary);

      // 导入引导按钮 → 弹窗
      await tester.tap(byKey('roll_empty_import_button'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsOneWidget);
      expect(find.text('从本地相册导入'), findsOneWidget);
      expect(find.text('从文件管理导入'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsNothing);

      // 移动
      await pumpRollDetail(
        tester,
        size: const Size(390, 844),
        rolls: [emptyRoll()],
        rollId: 'r_empty',
      );
      expect(tester.takeException(), isNull);
      expect(byKey('roll_empty_photos'), findsOneWidget);
      expect(byKey('roll_empty_drop_hint'), findsNothing);
      expect(find.textContaining('拖拽'), findsNothing);
      expect(tester.getSize(byKey('roll_empty_import_button')).height, greaterThanOrEqualTo(44));
      await tester.tap(byKey('roll_empty_import_button'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('导入底片照片'), findsNothing);
    });
  });

  // ===========================================================================
  // 4. 单张照片交互：桌面右键 + Hover 底条、移动长按 Bottom Sheet
  // ===========================================================================

  group('4. 单张底片交互：桌面右键 + Hover 底条、移动长按 Bottom Sheet', () {
    testWidgets('桌面右键菜单：设为封面 / 当前封面禁用 / 全屏查看 / 删除底片（二次确认 + 持久化）', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(1440, 900));

      // 右键 p2
      await tester.tapAt(
        tester.getCenter(byKey('roll_photo_frame_p2')),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_menu_cover'), findsOneWidget);
      expect(inKey('roll_photo_menu_cover', find.text('设为封面')), findsOneWidget);
      expect(inKey('roll_photo_menu_view', find.text('全屏查看')), findsOneWidget);
      expect(inKey('roll_photo_menu_delete', find.text('删除底片')), findsOneWidget);
      final deleteText = tester.widget<Text>(inKey('roll_photo_menu_delete', find.text('删除底片')));
      expect(deleteText.style!.color, light.danger);
      expect(tester.widget<PopupMenuItem<String>>(byKey('roll_photo_menu_cover')).enabled, isTrue);

      // 设为封面
      await tester.tap(byKey('roll_photo_menu_cover'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p2.jpg');
      expect(byKey('roll_photo_cover_star_p2'), findsOneWidget);
      expect(byKey('roll_photo_cover_star_p1'), findsNothing);
      expect(find.textContaining('已将 #02 设为胶卷封面'), findsOneWidget);
      expect((await reloadRoll(tester, 'r1'))!.coverPhotoPath, '/tmp/p2.jpg');

      // 再次右键 p2：当前封面清晰标示且禁用
      await tester.tapAt(
        tester.getCenter(byKey('roll_photo_frame_p2')),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<PopupMenuItem<String>>(byKey('roll_photo_menu_cover')).enabled, isFalse);
      expect(inKey('roll_photo_menu_cover', find.text('当前封面')), findsOneWidget);
      await tester.tap(byKey('roll_photo_menu_cover'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_menu_view'), findsOneWidget);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p2.jpg');

      // 全屏查看 → PhotoViewerScreen
      await tester.tap(byKey('roll_photo_menu_view'));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(PhotoViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(byKey('roll_detail_toolbar'), findsOneWidget);

      // 右键 p3 → 删除底片 → 取消
      await tester.tapAt(
        tester.getCenter(byKey('roll_photo_frame_p3')),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_photo_menu_delete'));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该底片？');
      expect(textOf(tester, 'danger_dialog_message'), contains('#03'));
      final confirmBtn = tester.widget<ElevatedButton>(byKey('danger_dialog_confirm'));
      expect(confirmBtn.style!.backgroundColor!.resolve(<WidgetState>{}), light.danger);
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(provider.rolls.first.photos.length, 3);
      expect(byKey('roll_photo_frame_p3'), findsOneWidget);

      // 再删除 → 确认
      await tester.tapAt(
        tester.getCenter(byKey('roll_photo_frame_p3')),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_photo_menu_delete'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('danger_dialog_confirm'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.photos.length, 2);
      expect(byKey('roll_photo_frame_p3'), findsNothing);
      expect(byKey('roll_photo_frame_p2'), findsOneWidget);
      expect(find.textContaining('已删除底片 #03'), findsOneWidget);
      expect((await reloadRoll(tester, 'r1'))!.photos.length, 2);
    });

    testWidgets('桌面 Hover：底条轻量操作显现且不压盖照片画面，设为封面 / 全屏查看 / 删除底片', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(1440, 900));

      final p2Frame = tester.getRect(byKey('roll_photo_frame_p2'));
      final actionsFinder = byKey('roll_photo_hover_actions_p2');
      expect(actionsFinder, findsOneWidget);
      expect(tester.widget<AnimatedOpacity>(actionsFinder).opacity, 0);
      final ignoreFinder = inKey('roll_photo_hover_actions_p2', find.byType(IgnorePointer)).first;
      expect(tester.widget<IgnorePointer>(ignoreFinder).ignoring, isTrue);

      final mouse = await hoverAt(tester, p2Frame.center);
      expect(tester.widget<AnimatedOpacity>(actionsFinder).opacity, 1);
      expect(tester.widget<IgnorePointer>(ignoreFinder).ignoring, isFalse);

      // 底条微操作全部位于照片容器 Rect.bottom 之下（绝不压盖照片画面）
      for (final key in [
        'roll_photo_action_cover_p2',
        'roll_photo_action_view_p2',
        'roll_photo_action_delete_p2',
      ]) {
        final rect = tester.getRect(byKey(key));
        expect(rect.top, greaterThanOrEqualTo(p2Frame.bottom - 0.01), reason: key);
        expect(inKey('roll_photo_info_p2', byKey(key)), findsOneWidget, reason: key);
      }
      expect(inKey('roll_photo_hover_actions_p2', find.byTooltip('设为封面')), findsOneWidget);
      expect(inKey('roll_photo_hover_actions_p2', find.byTooltip('全屏查看')), findsOneWidget);
      expect(inKey('roll_photo_hover_actions_p2', find.byTooltip('删除底片')), findsOneWidget);

      // 点击「设为封面」
      await tester.tap(byKey('roll_photo_action_cover_p2'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p2.jpg');
      expect(byKey('roll_photo_cover_star_p2'), findsOneWidget);
      expect(byKey('roll_photo_cover_star_p1'), findsNothing);
      // 已成为封面 → 底条不再提供「设为封面」
      expect(byKey('roll_photo_action_cover_p2'), findsNothing);
      expect(tester.widget<AnimatedOpacity>(actionsFinder).opacity, 1);

      // 全屏查看
      await tester.tap(byKey('roll_photo_action_view_p2'));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(PhotoViewerScreen))).pop();
      await tester.pumpAndSettle();
      await leaveHover(tester, mouse);
      expect(tester.widget<AnimatedOpacity>(actionsFinder).opacity, 0);

      // Hover p3 → 删除底片
      final p3Frame = tester.getRect(byKey('roll_photo_frame_p3'));
      final mouse2 = await hoverAt(tester, p3Frame.center);
      expect(tester.widget<AnimatedOpacity>(byKey('roll_photo_hover_actions_p3')).opacity, 1);
      await tester.tap(byKey('roll_photo_action_delete_p3'));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该底片？');
      await tester.tap(byKey('danger_dialog_confirm'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.photos.length, 2);
      expect(byKey('roll_photo_frame_p3'), findsNothing);
      await leaveHover(tester, mouse2);
    });

    testWidgets('移动长按：触觉反馈 + Bottom Sheet 菜单（设为封面 / 当前封面禁用 / 全屏查看 / 删除底片二次确认）', (tester) async {
      final provider = await pumpRollDetail(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);

      // 移动端不渲染桌面 Hover 微操作
      expect(byKey('roll_photo_hover_actions_p2'), findsNothing);
      expect(find.byTooltip('设为封面'), findsNothing);

      // 长按 p2 → 菜单
      await tester.longPress(byKey('roll_photo_frame_p2'));
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_action_sheet'), findsOneWidget);
      expect(textOf(tester, 'roll_photo_sheet_frame'), '#02');
      expect(inKey('roll_photo_sheet_cover', find.text('设为封面')), findsOneWidget);
      expect(inKey('roll_photo_sheet_view', find.text('全屏查看')), findsOneWidget);
      expect(inKey('roll_photo_sheet_delete', find.text('删除底片')), findsOneWidget);
      expect(tester.getSize(byKey('roll_photo_sheet_cover')).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(byKey('roll_photo_sheet_view')).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(byKey('roll_photo_sheet_delete')).height, greaterThanOrEqualTo(44));

      // 设为封面
      await tester.tap(byKey('roll_photo_sheet_cover'));
      await settleRealAsync(tester);
      expect(byKey('roll_photo_action_sheet'), findsNothing);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p2.jpg');
      expect(byKey('roll_photo_cover_star_p2'), findsOneWidget);
      expect(byKey('roll_photo_cover_star_p1'), findsNothing);
      expect(find.textContaining('已将 #02 设为胶卷封面'), findsOneWidget);

      // 再次长按 p2：当前封面禁用（点击不关闭、不重复设置）
      await tester.longPress(byKey('roll_photo_frame_p2'));
      await tester.pumpAndSettle();
      expect(inKey('roll_photo_sheet_cover', find.text('当前封面')), findsOneWidget);
      await tester.tap(byKey('roll_photo_sheet_cover'));
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_action_sheet'), findsOneWidget);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p2.jpg');

      // 全屏查看
      await tester.tap(byKey('roll_photo_sheet_view'));
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_action_sheet'), findsNothing);
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(PhotoViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(byKey('roll_detail_toolbar'), findsOneWidget);

      // 长按 p3 → 删除底片 → 取消
      await tester.longPress(byKey('roll_photo_frame_p3'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_photo_sheet_delete'));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'danger_dialog_title'), '确认删除该底片？');
      expect(textOf(tester, 'danger_dialog_message'), contains('#03'));
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(provider.rolls.first.photos.length, 3);

      // 长按 p3 → 删除底片 → 确认
      await tester.longPress(byKey('roll_photo_frame_p3'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_photo_sheet_delete'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('danger_dialog_confirm'));
      await settleRealAsync(tester);
      expect(provider.rolls.first.photos.length, 2);
      expect(byKey('roll_photo_frame_p3'), findsNothing);
      expect(find.textContaining('已删除底片 #03'), findsOneWidget);
      expect((await reloadRoll(tester, 'r1'))!.photos.length, 2);
    });
  });

  // ===========================================================================
  // 5. importPhotosFromPaths 单元测试 + 桌面拖拽导入
  // ===========================================================================

  group('5. importPhotosFromPaths 单元测试 + 桌面拖拽导入', () {
    testWidgets('PhotoImportService：9 种图片扩展名（大小写不敏感）、过滤非图片/目录/空路径、帧号顺延、空列表安全', (tester) async {
      late ImportFromPathsResult result;
      late ImportFromPathsResult emptyRes;
      late ImportFromPathsResult allSkipped;
      late String rollDirPath;

      await tester.runAsync(() async {
        final srcDir = Directory(p.join(tempRoot.path, 'svc_src'))
          ..createSync(recursive: true);
        const names = [
          'A.JPG',
          'B.Jpeg',
          'C.PNG',
          'D.WeBp',
          'E.TIF',
          'F.tIFF',
          'G.HEIC',
          'H.heif',
          'I.Bmp',
        ];
        final imagePaths = <String>[];
        for (final name in names) {
          final file = File(p.join(srcDir.path, name))
            ..writeAsBytesSync([1, 2, 3, name.length]);
          imagePaths.add(file.path);
        }
        final txt = File(p.join(srcDir.path, 'notes.txt'))..writeAsStringSync('x');
        final zip = File(p.join(srcDir.path, 'archive.zip'))..writeAsBytesSync([9]);
        final noExt = File(p.join(srcDir.path, 'README'))..writeAsStringSync('x');
        final dirWithImageExt = Directory(p.join(srcDir.path, 'folder.jpg'))..createSync();

        final service = PhotoImportService(storageService: storageService);
        emptyRes = await service.importPhotosFromPaths('roll_svc', const []);
        allSkipped = await service.importPhotosFromPaths(
          'roll_svc',
          [txt.path, dirWithImageExt.path, ''],
        );
        result = await service.importPhotosFromPaths(
          'roll_svc',
          [
            ...imagePaths,
            txt.path,
            zip.path,
            noExt.path,
            dirWithImageExt.path,
            '   ',
          ],
          startingFrameNumber: 7,
        );
        final effectiveDir = await storageService.getEffectiveStoragePath();
        rollDirPath = p.join(effectiveDir, 'roll_svc');
      });

      // 空列表安全
      expect(emptyRes.isEmpty, isTrue);
      expect(emptyRes.importedCount, 0);

      // 全部被跳过：不落盘、不报错
      expect(allSkipped.importedCount, 0);
      expect(allSkipped.skippedCount, 3);
      expect(allSkipped.failedCount, 0);

      // 9 种图片扩展名全部导入（大小写不敏感），5 个非图片/目录/空白被跳过
      expect(result.importedCount, 9);
      expect(result.skippedCount, 5);
      expect(result.failedCount, 0);
      expect(result.hasFailures, isFalse);
      expect(
        result.importedPhotos.map((p) => p.frameNumber).toList(),
        [7, 8, 9, 10, 11, 12, 13, 14, 15],
      );
      expect(
        result.importedPhotos.map((p) => p.fileName).toList(),
        ['A.JPG', 'B.Jpeg', 'C.PNG', 'D.WeBp', 'E.TIF', 'F.tIFF', 'G.HEIC', 'H.heif', 'I.Bmp'],
      );
      for (final imported in result.importedPhotos) {
        expect(imported.rollId, 'roll_svc');
        expect(p.isWithin(rollDirPath, imported.filePath), isTrue);
        expect(p.basename(imported.filePath), startsWith('frame_${imported.frameNumber}_'));
        expect(File(imported.filePath).existsSync(), isTrue);
      }

      // 扩展名过滤工具
      expect(PhotoImportService.isSupportedImagePath('/a/B.JPEG'), isTrue);
      expect(PhotoImportService.isSupportedImagePath('/a/b.bmp'), isTrue);
      expect(PhotoImportService.isSupportedImagePath('/a/b.gif'), isFalse);
      expect(PhotoImportService.isSupportedImagePath('/a/b.raw'), isFalse);
      expect(PhotoImportService.isSupportedImagePath('/a/b'), isFalse);
      expect(PhotoImportService.isSupportedImagePath(''), isFalse);
    });

    testWidgets('VaultProvider.importPhotosFromPaths：帧号顺延、首张自动封面、状态升级、原子持久化与安全边界', (tester) async {
      late VaultProvider provider;
      late ImportFromPathsResult result;
      late String rollDirPath;
      final missingPath = p.join(tempRoot.path, 'prov_src', 'missing.jpg');

      await tester.runAsync(() async {
        final srcDir = Directory(p.join(tempRoot.path, 'prov_src'))
          ..createSync(recursive: true);
        final img1 = File(p.join(srcDir.path, 'frame_a.jpg'))..writeAsBytesSync([1, 2, 3]);
        final img2 = File(p.join(srcDir.path, 'frame_b.png'))..writeAsBytesSync([4, 5, 6]);
        final txt = File(p.join(srcDir.path, 'skip.txt'))..writeAsStringSync('x');
        final dirNamedJpg = Directory(p.join(srcDir.path, 'dir.jpg'))..createSync();

        final existing = FilmPhoto(
          id: 'old2',
          rollId: 'r_imp',
          filePath: '/tmp/old2.jpg',
          fileName: 'old2.jpg',
          frameNumber: 2,
          importedAt: baseDate,
        );
        final roll = FilmRoll(
          id: 'r_imp',
          filmStock: 'Kodak Gold 200',
          formatId: '135_full',
          startDate: baseDate,
          endLocation: '',
          cameraModel: '',
          status: RollStatus.shooting,
          createdAt: createdDate,
          updatedAt: createdDate,
          photos: [existing],
        );
        final settings = SettingsProvider(storageService: storageService);
        provider = VaultProvider(
          storageService: storageService,
          settingsProvider: settings,
        );
        await storageService.saveRolls([roll]);
        await settings.initialize();
        await provider.initialize();

        // 空列表 / 不存在胶卷安全
        final emptyRes = await provider.importPhotosFromPaths('r_imp', const []);
        expect(emptyRes.isEmpty, isTrue);
        final missingRollRes = await provider.importPhotosFromPaths('no_such_roll', [img1.path]);
        expect(missingRollRes.isEmpty, isTrue);
        expect(provider.getRollById('r_imp')!.photos.length, 1);

        final effectiveDir = await storageService.getEffectiveStoragePath();
        rollDirPath = p.join(effectiveDir, 'r_imp');

        result = await provider.importPhotosFromPaths('r_imp', [
          img1.path,
          txt.path,
          img2.path,
          dirNamedJpg.path,
          missingPath,
        ]);
      });

      expect(result.importedCount, 2);
      expect(result.skippedCount, 2);
      expect(result.failedCount, 1);
      expect(result.failedPaths, [missingPath]);

      final updated = provider.getRollById('r_imp')!;
      // 帧号从已有最大帧号 2 之后顺延：3、4
      expect(updated.photos.map((p) => p.frameNumber).toList(), [2, 3, 4]);
      expect(updated.photos.map((p) => p.fileName).toList(), ['old2.jpg', 'frame_a.jpg', 'frame_b.png']);
      // 无封面时自动取当前卷首张底片作为封面（已有 old2 在首位）
      expect(updated.coverPhotoPath, updated.photos.first.filePath);
      // 拍摄中 → 已冲洗
      expect(updated.status, RollStatus.developed);
      for (final imported in updated.photos.skip(1)) {
        expect(p.isWithin(rollDirPath, imported.filePath), isTrue);
        expect(File(imported.filePath).existsSync(), isTrue);
      }

      // 原子持久化：重新从磁盘加载结果一致
      late FilmRoll persisted;
      await tester.runAsync(() async {
        final snapshot = await storageService.loadVaultData();
        persisted = snapshot.rolls.firstWhere((r) => r.id == 'r_imp');
      });
      expect(persisted.photos.length, 3);
      expect(persisted.photos.map((p) => p.frameNumber).toList(), [2, 3, 4]);
      expect(persisted.coverPhotoPath, updated.coverPhotoPath);
      expect(persisted.status, RollStatus.developed);
    });

    testWidgets('桌面拖拽：悬停显示钴蓝虚线提示层与文案、退出消失；松手导入底片并提示结果', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        late String imgPath;
        late String txtPath;
        late String dirPath;
        await tester.runAsync(() async {
          final srcDir = Directory(p.join(tempRoot.path, 'drop_src'))
            ..createSync(recursive: true);
          imgPath = (File(p.join(srcDir.path, 'DSC001.jpg'))
                ..writeAsBytesSync([1, 2, 3, 4]))
              .path;
          txtPath = (File(p.join(srcDir.path, 'readme.txt'))..writeAsStringSync('x')).path;
          dirPath = (Directory(p.join(srcDir.path, 'album'))..createSync()).path;
        });

        final provider = await pumpRollDetail(
          tester,
          size: const Size(1440, 900),
          rolls: [emptyRoll()],
          rollId: 'r_empty',
        );
        expect(tester.takeException(), isNull);
        expect(byKey('roll_drop_target'), findsOneWidget);
        expect(tester.widget<DropTarget>(byKey('roll_drop_target')).enable, isTrue);

        // 拖入悬停 → 钴蓝虚线边框 + 毛玻璃提示层
        await sendDesktopDropEvent('entered', <double>[500.0, 320.0]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(byKey('roll_drop_overlay'), findsOneWidget);
        final overlay = tester.widget<RollDropHintOverlay>(byKey('roll_drop_overlay'));
        expect(overlay.borderColor, light.accentBg);
        expect(overlay.foregroundColor, light.accentText);
        expect(find.text(RollDropHintOverlay.hintText), findsOneWidget);
        expect(find.text('松开即可导入底片到本卷'), findsOneWidget);
        final overlayPaint = tester.widget<CustomPaint>(
          inKey('roll_drop_overlay', find.byType(CustomPaint)).first,
        );
        expect(overlayPaint.foregroundPainter, isNotNull);
        final overlayRect = tester.getRect(byKey('roll_drop_overlay'));
        expect(overlayRect.top, greaterThanOrEqualTo(56));
        expect(overlayRect.width, closeTo(1440 - 48, 0.5));
        expect(tester.takeException(), isNull);

        // 拖出 → 提示层消失
        await sendDesktopDropEvent('exited', null);
        await tester.pump();
        expect(byKey('roll_drop_overlay'), findsNothing);

        // 再次拖入并松手：1 张合法图片 + 1 个非图片 + 1 个目录
        await sendDesktopDropEvent('entered', <double>[500.0, 320.0]);
        await tester.pump();
        expect(byKey('roll_drop_overlay'), findsOneWidget);
        await sendDesktopDropEvent('performOperation', <String>[imgPath, txtPath, dirPath]);
        await settleRealAsync(tester, 260);
        expect(byKey('roll_drop_overlay'), findsNothing);
        expect(byKey('roll_drop_importing_pill'), findsNothing);
        expect(tester.takeException(), isNull);

        final roll = provider.getRollById('r_empty')!;
        expect(roll.photos.length, 1);
        final imported = roll.photos.single;
        expect(imported.fileName, 'DSC001.jpg');
        expect(imported.frameNumber, 1);
        expect(File(imported.filePath).existsSync(), isTrue);
        expect(roll.coverPhotoPath, imported.filePath);
        expect(roll.status, RollStatus.developed);
        expect(find.textContaining('已导入 1 张底片，跳过 2 个非图片文件'), findsOneWidget);
        expect(byKey('roll_photo_frame_${imported.id}'), findsOneWidget);
        expect(byKey('roll_photo_cover_star_${imported.id}'), findsOneWidget);
        expect(byKey('roll_empty_photos'), findsNothing);

        // 仅拖入非图片：不新增底片并提示跳过
        await sendDesktopDropEvent('entered', <double>[500.0, 320.0]);
        await tester.pump();
        await sendDesktopDropEvent('performOperation', <String>[txtPath]);
        await settleRealAsync(tester, 200);
        expect(provider.getRollById('r_empty')!.photos.length, 1);
        expect(find.textContaining('未导入：已跳过 1 个非图片文件'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('移动端（非桌面）不启用 DropTarget：安全透传 child 正常渲染', (tester) async {
      await pumpRollDetail(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      expect(byKey('roll_drop_target'), findsNothing);
      expect(find.byType(DropTarget), findsNothing);
      expect(byKey('roll_summary_header'), findsOneWidget);
      expect(byKey('roll_photo_frame_p1'), findsOneWidget);
    });
  });

  // ===========================================================================
  // 6. Light / Dark 双主题与 1.3x 字号无溢出
  // ===========================================================================

  group('6. Light / Dark 双主题与 1.3x 字号无溢出', () {
    testWidgets('Dark 桌面 1440x900：检视栏 / 印样画布 / 工具栏 / 删除弹窗使用 Dark tokens 且无溢出', (tester) async {
      final provider = await pumpRollDetail(
        tester,
        size: const Size(1440, 900),
        darkTheme: true,
      );
      expect(tester.takeException(), isNull);

      final panel = tester.widget<Container>(byKey('roll_inspector_panel'));
      final panelDeco = panel.decoration! as BoxDecoration;
      expect(panelDeco.color, dark.bgSurface);
      final panelBorder = panelDeco.border! as Border;
      expect(panelBorder.left.color, dark.borderSubtle);
      expect(panelBorder.left.width, 1);

      final toolbar = tester.widget<Container>(byKey('roll_detail_toolbar'));
      expect((toolbar.decoration! as BoxDecoration).color, dark.bgCanvas);

      final canvas = tester.widget<Container>(byKey('roll_photo_canvas_p1'));
      final canvasDeco = canvas.decoration! as BoxDecoration;
      expect(canvasDeco.color, dark.bgSurfaceSubtle);
      expect((canvasDeco.border! as Border).top.color, dark.borderSubtle);

      expect(materialColor(tester, 'roll_status_option_developed_inspector'), dark.statusDevelopedBg);
      expect(optionTextColor(tester, 'roll_status_option_developed_inspector'), dark.statusDeveloped);

      // 删除弹窗 Dark tokens（danger 前景 = bgCanvas）
      await tester.tapAt(
        tester.getCenter(byKey('roll_photo_frame_p3')),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(byKey('roll_photo_menu_delete'));
      await tester.pumpAndSettle();
      final dialogContainers = tester.widgetList<Container>(
        find.descendant(of: find.byType(Dialog), matching: find.byType(Container)),
      );
      expect(
        dialogContainers.any(
          (c) =>
              c.decoration is BoxDecoration &&
              (c.decoration! as BoxDecoration).color == dark.bgSurfaceElevated,
        ),
        isTrue,
      );
      final confirmText = tester.widget<Text>(inKey('danger_dialog_confirm', find.byType(Text)));
      expect(confirmText.style!.color, dark.bgCanvas);
      final confirmBtn = tester.widget<ElevatedButton>(byKey('danger_dialog_confirm'));
      expect(confirmBtn.style!.backgroundColor!.resolve(<WidgetState>{}), dark.danger);
      await tester.tap(byKey('danger_dialog_cancel'));
      await tester.pumpAndSettle();
      expect(provider.rolls.first.photos.length, 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dark 移动 390x844：摘要头 / 状态胶囊 / 长按 Bottom Sheet 使用 Dark tokens 且无溢出', (tester) async {
      final provider = await pumpRollDetail(
        tester,
        size: const Size(390, 844),
        darkTheme: true,
      );
      expect(tester.takeException(), isNull);

      final header = tester.widget<Container>(byKey('roll_summary_header'));
      expect((header.decoration! as BoxDecoration).color, dark.bgSurface);
      final pillContainer = tester.widget<Container>(
        inKey('roll_summary_status', find.byType(Container)).first,
      );
      expect((pillContainer.decoration! as BoxDecoration).color, dark.statusDevelopedBg);
      final pillText = tester.widget<Text>(inKey('roll_summary_status', find.byType(Text)).first);
      expect(pillText.data, '已冲洗');
      expect(pillText.style!.color, dark.statusDeveloped);

      final canvas = tester.widget<Container>(byKey('roll_photo_canvas_p1'));
      expect((canvas.decoration! as BoxDecoration).color, dark.bgSurfaceSubtle);

      // 长按 p1（当前封面）→ Bottom Sheet
      await tester.longPress(byKey('roll_photo_frame_p1'));
      await tester.pumpAndSettle();
      final sheet = tester.widget<Container>(byKey('roll_photo_action_sheet'));
      expect((sheet.decoration! as BoxDecoration).color, dark.bgSurfaceElevated);
      expect(inKey('roll_photo_sheet_cover', find.text('当前封面')), findsOneWidget);
      final coverText = tester.widget<Text>(inKey('roll_photo_sheet_cover', find.text('当前封面')));
      expect(coverText.style!.color, dark.accentText);
      final deleteText = tester.widget<Text>(inKey('roll_photo_sheet_delete', find.text('删除底片')));
      expect(deleteText.style!.color, dark.danger);

      // 点击遮罩关闭
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(byKey('roll_photo_action_sheet'), findsNothing);
      expect(provider.rolls.first.coverPhotoPath, '/tmp/p1.jpg');
      expect(tester.takeException(), isNull);
    });

    testWidgets('1.3x 字号：1440 / 800 / 390 三断点详情页（检视栏、摘要头、档案 Sheet、网格、空态）无溢出', (tester) async {
      // 1440 桌面
      await pumpRollDetail(tester, size: const Size(1440, 900), textScale: 1.3);
      expect(tester.takeException(), isNull);
      for (final key in fieldKeys) {
        expect(byKey(key), findsOneWidget, reason: '1440 $key');
      }
      for (final id in ['p1', 'p2', 'p3']) {
        final frame = tester.getRect(byKey('roll_photo_frame_$id'));
        expect(
          tester.getRect(byKey('roll_photo_frame_label_$id')).top,
          greaterThanOrEqualTo(frame.bottom - 0.01),
          reason: '1440 $id',
        );
      }
      await tester.tap(byKey('roll_status_option_shooting_inspector'));
      await settleRealAsync(tester);
      expect(tester.takeException(), isNull);

      // 800 平板
      await pumpRollDetail(tester, size: const Size(800, 1024), textScale: 1.3);
      expect(tester.takeException(), isNull);
      expect(byKey('roll_summary_header'), findsOneWidget);
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final key in fieldKeys) {
        expect(byKey(key), findsOneWidget, reason: '800 $key');
      }
      await tester.ensureVisible(byKey('roll_archive_delete_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('roll_archive_sheet_close'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);

      // 390 移动
      await pumpRollDetail(tester, size: const Size(390, 844), textScale: 1.3);
      expect(tester.takeException(), isNull);
      expect(byKey('roll_summary_header'), findsOneWidget);
      await tester.tap(byKey('roll_grid_mode_square'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('roll_grid_mode_contain'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('roll_summary_archive_button'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(byKey('roll_archive_sheet_close'));
      await tester.pumpAndSettle();
      expect(byKey('roll_archive_sheet'), findsNothing);
      await tester.longPress(byKey('roll_photo_frame_p1'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(byKey('roll_photo_action_sheet'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 空态：390 与 1440
      await pumpRollDetail(
        tester,
        size: const Size(390, 844),
        textScale: 1.3,
        rolls: [emptyRoll()],
        rollId: 'r_empty',
      );
      expect(tester.takeException(), isNull);
      expect(byKey('roll_empty_photos'), findsOneWidget);
      await pumpRollDetail(
        tester,
        size: const Size(1440, 900),
        textScale: 1.3,
        rolls: [emptyRoll()],
        rollId: 'r_empty',
      );
      expect(tester.takeException(), isNull);
      expect(byKey('roll_empty_photos'), findsOneWidget);
      expect(byKey('roll_empty_drop_hint'), findsOneWidget);
    });
  });
}
