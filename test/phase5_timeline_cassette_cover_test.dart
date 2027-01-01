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
import 'package:film_vault/widgets/film_card.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';

/// 第二步专项自测：时间轴无图卡「光学片盒封套」× 有图画册卡混排
/// - 7 张无图封套 + 3 张画册卡在 4 主题组合 × 1.0x/1.3x 下零溢出、同排四线齐平
/// - 封套无贴顶彩条 / 无重复胶卷名与画幅 / 乳剂胶囊 3.5×13 / 双同心细环 / 水印
/// - Liquid 6px 内缩 + r13 同心裁剪 + 0.5px 内轮廓；Optical 满出血
/// - 「+ 导入底片」悬浮胶囊三态过渡、按下 0.96 缩放与点击回调
/// - 底栏 Hover 160ms 分段切换：任意采样时刻日期与微操作绝不同时可见（零重影）
/// - 所有卡片子树 0 个 BackdropFilter
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late StorageService storageService;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('film_vault_phase5_cover_test_');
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

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder inKey(String key, Finder matching) =>
      find.descendant(of: byKey(key), matching: matching);

  FilmRoll buildRoll(
    String id, {
    required String stock,
    required int dayOffset,
    RollStatus status = RollStatus.shooting,
    String cameraModel = 'Nikon F3HP',
    int photos = 0,
    String formatId = '135_full',
  }) {
    final date = now.subtract(Duration(days: dayOffset));
    return FilmRoll(
      id: id,
      filmStock: stock,
      formatId: formatId,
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

  /// 时间轴混排数据集：7 张无图（含超长名称 `Lomography Fantôme Kino B&W 8`）
  /// + 3 张已成片画册，按日期降序排列后第一行即为「画册 / 封套 / 画册 / 封套」混排。
  List<FilmRoll> mixedTimelineRolls() => [
        buildRoll('r_zero1', stock: 'Amber 400', dayOffset: 1, cameraModel: 'AL-1'),
        buildRoll(
          'r_zero2',
          stock: 'Kodak T-Max P3200',
          dayOffset: 3,
          cameraModel: 'Ft-b 434859',
        ),
        buildRoll(
          'r_zero3',
          stock: 'Lomography Fantôme Kino B&W 8',
          dayOffset: 5,
          cameraModel: 'AL-1',
        ),
        buildRoll(
          'r_zero4',
          stock: 'Ilford Pan 100',
          dayOffset: 6,
          cameraModel: 'AL-1',
        ),
        buildRoll(
          'r_zero5',
          stock: 'Kodak Gold 200',
          dayOffset: 7,
          cameraModel: 'AL-1',
        ),
        buildRoll(
          'r_zero6',
          stock: 'Amber 800',
          dayOffset: 8,
          cameraModel: 'Ft-b 434859',
        ),
        buildRoll(
          'r_zero7',
          stock: 'Adox Silvermax 100',
          dayOffset: 9,
          cameraModel: 'AL-1',
        ),
        buildRoll(
          'r_album1',
          stock: 'Kodak Vision3 200T (5213)',
          dayOffset: 0,
          status: RollStatus.developed,
          cameraModel: 'Ft-b 434859',
          photos: 2,
        ),
        buildRoll(
          'r_album2',
          stock: 'Kodak Vision3 250D (5207)',
          dayOffset: 2,
          status: RollStatus.shooting,
          cameraModel: 'AL-1',
          photos: 3,
        ),
        buildRoll(
          'r_album3',
          stock: 'Kodak ColorPlus 200',
          dayOffset: 4,
          status: RollStatus.developed,
          cameraModel: 'AL-1',
          photos: 2,
        ),
      ];

  const zeroIds = [
    'r_zero1',
    'r_zero2',
    'r_zero3',
    'r_zero4',
    'r_zero5',
    'r_zero6',
    'r_zero7',
  ];
  const albumIds = ['r_album1', 'r_album2', 'r_album3'];

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    required ThemeStyle style,
    bool dark = false,
    double textScale = 1.0,
    required List<FilmRoll> rolls,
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
      await storageService.saveRolls(rolls);
      await storageService.saveCameras(const <UserCamera>[]);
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

  Future<void> openTimeline(WidgetTester tester) async {
    await tester.tap(byKey('roll_view_mode_timeline'));
    await tester.pumpAndSettle();
  }

  int backdropFiltersInCard(WidgetTester tester, String id) {
    return inKey('film_card_$id', find.byType(BackdropFilter))
        .evaluate()
        .length;
  }

  // ===========================================================================
  // 1. 4 主题组合 × 1.0x / 1.3x：7 封套 + 3 画册混排零溢出 + 同排四线齐平
  // ===========================================================================
  group('1. 时间轴混排：四主题 × 1.0x/1.3x 零溢出、四线齐平、封套 1:1 复刻', () {
    for (final style in const [ThemeStyle.liquidGlass, ThemeStyle.opticalGallery]) {
      for (final dark in const [false, true]) {
        for (final scale in const [1.0, 1.3]) {
          final liquid = style == ThemeStyle.liquidGlass;
          final label = '${liquid ? 'Liquid' : 'Optical'} ${dark ? 'Dark' : 'Light'} @ ${scale}x';

          testWidgets('1440 时间轴 7 封套 + 3 画册：$label', (tester) async {
            final rolls = mixedTimelineRolls();
            await pumpHome(
              tester,
              size: const Size(1440, 1700),
              style: style,
              dark: dark,
              textScale: scale,
              rolls: rolls,
            );
            expect(tester.takeException(), isNull, reason: '$label 首页渲染溢出');
            await openTimeline(tester);
            expect(tester.takeException(), isNull, reason: '$label 时间轴切换溢出');

            final tokens = FilmVaultTokens.resolve(
              style,
              dark ? Brightness.dark : Brightness.light,
            );

            // 全部 10 张卡片可见，7 张无图 → 光学片盒封套，3 张 → 画册卡
            for (final id in zeroIds) {
              expect(byKey('film_card_$id'), findsOneWidget);
              expect(byKey('film_card_typo_cover_$id'), findsOneWidget, reason: '$id 应为封套卡');
              expect(byKey('film_card_cover_$id'), findsNothing);
            }
            for (final id in albumIds) {
              expect(byKey('film_card_$id'), findsOneWidget);
              expect(byKey('film_card_cover_$id'), findsOneWidget, reason: '$id 应为画册卡');
              expect(byKey('film_card_typo_cover_$id'), findsNothing);
            }

            // 全卡子树零 BackdropFilter
            for (final id in [...zeroIds, ...albumIds]) {
              expect(
                backdropFiltersInCard(tester, id),
                0,
                reason: '$id 卡片内不得出现 BackdropFilter',
              );
            }

            // 第一行（画册 / 封套 / 画册 / 封套）四线严丝合缝：
            // 外框顶线 / 封面底线 / 标题顶线 / 底栏底线
            const rowPairs = [
              ('r_zero1', 'r_album1'),
              ('r_zero2', 'r_album2'),
              ('r_zero1', 'r_album2'),
              ('r_zero2', 'r_album1'),
            ];
            final cardWidth = tester.getSize(byKey('film_card_r_album1')).width;
            for (final (zeroId, albumId) in rowPairs) {
              final zeroCard = tester.getRect(byKey('film_card_$zeroId'));
              final albumCard = tester.getRect(byKey('film_card_$albumId'));
              final typoCover = tester.getRect(byKey('film_card_typo_cover_$zeroId'));
              final albumCover = tester.getRect(byKey('film_card_cover_$albumId'));
              final typoTitle = tester.getRect(byKey('film_card_title_$zeroId'));
              final albumTitle = tester.getRect(byKey('film_card_title_$albumId'));
              final typoFooter = tester.getRect(byKey('film_card_footer_$zeroId'));
              final albumFooter = tester.getRect(byKey('film_card_footer_$albumId'));

              // 1) 外框顶线
              expect(zeroCard.top, closeTo(albumCard.top, 0.01), reason: '$label 外框顶线');
              expect(zeroCard.height, closeTo(albumCard.height, 0.01), reason: '$label 等宽等高');
              expect(zeroCard.width, closeTo(cardWidth, 0.01));
              // 2) 封面底线（且严格 3:2、与画册封面等宽等高）
              expect(typoCover.bottom, closeTo(albumCover.bottom, 0.01), reason: '$label 封面底线');
              expect(typoCover.width, closeTo(albumCover.width, 0.01));
              expect(typoCover.height, closeTo(albumCover.height, 0.01));
              expect(typoCover.width / typoCover.height, closeTo(1.5, 0.01));
              // 3) 标题顶线（封面底线 + 10px 内边距；徽章与标题垂直居中对齐）
              expect(typoTitle.top, closeTo(albumTitle.top, 0.01), reason: '$label 标题顶线');
              expect(typoTitle.top - typoCover.bottom, closeTo(10.0, 0.5));
              final statusRect = tester.getRect(byKey('film_card_status_$albumId'));
              expect(statusRect.center.dy, closeTo(albumTitle.center.dy, 0.5), reason: '$label 徽章居中对齐');
              // 4) 底栏底线（卡片底边 - 10px 内边距）
              expect(typoFooter.bottom, closeTo(albumFooter.bottom, 0.01), reason: '$label 底栏底线');
              expect(zeroCard.bottom - typoFooter.bottom, closeTo(10.0, 2.5));
              expect(zeroCard.bottom - albumFooter.bottom, closeTo(10.0, 2.5));
            }

            // 第二行（3 封套 + 1 画册）同样等高、封面同尺寸
            final row2 = ['r_album3', 'r_zero3', 'r_zero4', 'r_zero5'];
            final row2Top = tester.getRect(byKey('film_card_${row2.first}')).top;
            final row2CoverBottom =
                tester.getRect(byKey('film_card_cover_r_album3')).bottom;
            for (final id in row2) {
              final rect = tester.getRect(byKey('film_card_$id'));
              expect(rect.top, closeTo(row2Top, 0.01), reason: '$id 第二行顶线');
              expect(rect.height, closeTo(tester.getRect(byKey('film_card_r_album3')).height, 0.01));
            }
            for (final id in const ['r_zero3', 'r_zero4', 'r_zero5']) {
              expect(
                tester.getRect(byKey('film_card_typo_cover_$id')).bottom,
                closeTo(row2CoverBottom, 0.01),
                reason: '$id 第二行封面底线',
              );
            }

            // 封套 3:2 容器几何：Liquid 6px 同心内缩 + r13 裁剪 + 0.5px 内轮廓；Optical 满出血
            final zeroCardRect = tester.getRect(byKey('film_card_r_zero1'));
            final typoCoverRect = tester.getRect(byKey('film_card_typo_cover_r_zero1'));
            if (liquid) {
              // Padding 盒覆盖整卡宽（含 6px 内缩留白），其子封面四边各内缩 6px / 顶 6px
              final insetRect = tester.getRect(byKey('film_card_cover_inset_r_zero1'));
              expect(insetRect.left, closeTo(zeroCardRect.left, 0.01));
              expect(insetRect.top, closeTo(zeroCardRect.top, 0.01));
              expect(insetRect.right, closeTo(zeroCardRect.right, 0.01));
              expect(insetRect.bottom, closeTo(typoCoverRect.bottom, 0.01));
              final inset = tester.widget<Padding>(byKey('film_card_cover_inset_r_zero1'));
              expect(inset.padding, const EdgeInsets.fromLTRB(6, 6, 6, 0));
              final clip = tester.widget<ClipRRect>(byKey('film_card_cover_clip_r_zero1'));
              expect(clip.borderRadius, BorderRadius.circular(13));
              final rim = tester
                  .widget<CustomPaint>(byKey('film_card_cover_rim_r_zero1'))
                  .foregroundPainter! as SolidCardBorderPainter;
              expect(rim.borderRadius, BorderRadius.circular(13));
              expect(rim.strokeWidth, 0.5);
              expect(rim.color, dark ? const Color(0x14FFFFFF) : const Color(0x100F172A));
              final outer = tester
                  .widget<AnimatedContainer>(byKey('film_card_r_zero1'))
                  .decoration! as BoxDecoration;
              expect(outer.borderRadius, BorderRadius.circular(19)); // 19 - 6 = 13 同心
              expect(typoCoverRect.width, closeTo(cardWidth - 12, 0.01));
              expect(typoCoverRect.top, closeTo(zeroCardRect.top + 6, 0.01));
              // 画册卡同款 Liquid 封面容器
              expect(byKey('film_card_cover_clip_r_album1'), findsOneWidget);
              expect(byKey('film_card_cover_rim_r_album1'), findsOneWidget);
            } else {
              expect(byKey('film_card_cover_inset_r_zero1'), findsNothing);
              expect(byKey('film_card_cover_clip_r_zero1'), findsNothing);
              expect(byKey('film_card_cover_rim_r_zero1'), findsNothing);
              expect(typoCoverRect.width, closeTo(cardWidth, 0.01));
              expect(typoCoverRect.left, closeTo(zeroCardRect.left, 0.01));
              expect(typoCoverRect.right, closeTo(zeroCardRect.right, 0.01));
              expect(typoCoverRect.top, closeTo(zeroCardRect.top, 0.01));
            }

            // 封套柔和渐变底色 / 双同心取景环（外 104 实线 + 内 74 虚线）/ 水印：四主题真值
            final palette = tokens.emulsionSleevePalette('Amber 400');
            final expectedRing = dark
                ? const Color(0x1AFFFFFF)
                : const Color(0x160F172A);
            expect(tokens.emulsionLabel('Amber 400'), '电影卷');

            final sleeveDeco = tester
                .widget<DecoratedBox>(byKey('film_card_typo_sleeve_r_zero1'))
                .decoration as BoxDecoration;
            final sleeveGrad = sleeveDeco.gradient! as LinearGradient;
            expect(sleeveGrad.colors, [palette.bgStart, palette.bgEnd]);

            final ringsFinder = byKey('film_card_typo_rings_r_zero1');
            final painter = tester.widget<CustomPaint>(ringsFinder).painter!;
            expect(painter, isA<ViewfinderRingsPainter>());
            final rings = painter as ViewfinderRingsPainter;
            expect(rings.color, expectedRing);
            expect(rings.strokeWidth, 1.0);
            expect(rings.outerDiameter, 104.0);
            expect(rings.innerDiameter, 74.0);
            expect(rings.dashedInner, isTrue);
            expect(
              tester.getRect(ringsFinder).center,
              tester.getRect(byKey('film_card_typo_cover_r_zero1')).center,
            );

            final watermark = tester.widget<Text>(byKey('film_card_typo_watermark_r_zero1'));
            expect(watermark.data, '36');
            expect(watermark.style!.fontSize, 40);
            expect(watermark.style!.fontWeight, FontWeight.w600);
            expect(watermark.style!.fontFamily, FilmVaultType.monoFamily);
            expect(watermark.style!.color, palette.watermark);

            // 品系短签 / 规格印记
            final labelText = tester.widget<Text>(byKey('film_card_typo_label_r_zero1'));
            expect(labelText.data, '电影卷');
            expect(labelText.style!.fontSize, 11.0);
            expect(labelText.style!.fontWeight, FontWeight.w500);
            expect(labelText.style!.fontFamily, FilmVaultType.monoFamily);
            expect(labelText.style!.color, palette.label);
            final specText = tester.widget<Text>(byKey('film_card_typo_spec_r_zero1'));
            expect(specText.data, '135 · 36 EXP');
            expect(specText.style!.fontSize, 10);
            expect(specText.style!.fontWeight, FontWeight.w500);
            expect(specText.style!.fontFamily, FilmVaultType.monoFamily);

            // 3.5×13 竖向乳剂胶囊（非贴顶 4px 硬彩条）
            final capsuleFinder = byKey('film_card_emulsion_r_zero1');
            expect(tester.getSize(capsuleFinder), const Size(3.5, 13));
            final capsuleDeco = tester.widget<Container>(capsuleFinder).decoration! as BoxDecoration;
            expect(capsuleDeco.color, palette.bar);
            expect(capsuleDeco.borderRadius, FilmVaultRadii.fullAll);
            expect(
              tester.getRect(capsuleFinder).left,
              closeTo(typoCoverRect.left + 10, 0.01),
            );
            expect(
              tester.getRect(capsuleFinder).top,
              closeTo(typoCoverRect.top + 10, 0.6),
            );

            // 长名称封套（Lomo）：品系短签 Lomo、水印 36
            expect(
              tester.widget<Text>(byKey('film_card_typo_label_r_zero3')).data,
              'Lomo',
            );

            // 封面严禁重复胶卷名 /「135 全画幅」，且无贴顶 4px 硬彩条
            for (final id in zeroIds) {
              final coverFinder = byKey('film_card_typo_cover_$id');
              final stock = rolls.firstWhere((r) => r.id == id).filmStock;
              expect(
                find.descendant(of: coverFinder, matching: find.text(stock)),
                findsNothing,
                reason: '$id 封套区不得重复胶卷名',
              );
              expect(
                find.descendant(
                  of: coverFinder,
                  matching: find.textContaining('全画幅'),
                ),
                findsNothing,
                reason: '$id 封套区不得出现「135 全画幅」',
              );
              for (final container in tester.widgetList<Container>(
                find.descendant(of: coverFinder, matching: find.byType(Container)),
              )) {
                final size = tester.getSize(find.byWidget(container));
                expect(size.height, isNot(4.0), reason: '$id 封套区不得出现 4px 硬彩条');
              }
            }

            // 「+ 导入底片」悬浮胶囊：视觉居中、桌面高 32、水平内边距 14
            final importFinder = byKey('film_card_typo_import_r_zero1');
            expect(importFinder, findsOneWidget);
            expect(
              inKey('film_card_typo_import_r_zero1', find.text('导入底片')),
              findsOneWidget,
            );
            expect(
              tester.getCenter(importFinder).dx,
              closeTo(typoCoverRect.center.dx, 0.5),
            );
            expect(
              tester.getCenter(importFinder).dy,
              closeTo(typoCoverRect.center.dy, 0.5),
            );
            final capsuleVisual = inKey(
              'film_card_typo_import_r_zero1',
              find.byType(AnimatedContainer),
            );
            expect(tester.getSize(capsuleVisual).height, 32);
            expect(
              tester.widget<AnimatedContainer>(capsuleVisual).padding,
              const EdgeInsets.symmetric(horizontal: 14),
            );
            final capsuleBox =
                tester.widget<AnimatedContainer>(capsuleVisual).decoration! as BoxDecoration;
            expect(
              capsuleBox.borderRadius,
              liquid ? FilmVaultRadii.fullAll : const BorderRadius.all(Radius.circular(10)),
            );
            expect(
              tester.widget<Text>(
                inKey('film_card_typo_import_r_zero1', find.text('导入底片')),
              ).style!.fontSize,
              12,
            );
            expect(
              tester.widget<Text>(
                inKey('film_card_typo_import_r_zero1', find.text('导入底片')),
              ).style!.fontWeight,
              FontWeight.w600,
            );

            // 无任何渲染溢出（含 1.3x 字号 + 超长标题）
            expect(tester.takeException(), isNull, reason: '$label 存在溢出');
          });
        }
      }
    }
  });

  // ===========================================================================
  // 2. Liquid 封套几何 + 双环 Hover 放大 + 「+ 导入底片」胶囊三态与点击
  // ===========================================================================
  group('2. 光学片盒封套细节与三态悬浮胶囊', () {
    Future<void> pumpSingleCard(
      WidgetTester tester, {
      required ThemeStyle style,
      bool dark = false,
      required FilmRoll roll,
      required VoidCallback onTap,
      required VoidCallback onImport,
    }) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.themeFor(
            style,
            dark ? Brightness.dark : Brightness.light,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: FilmCard(
                  roll: roll,
                  variant: FilmCardVariant.typographicCover,
                  onTap: onTap,
                  onImportPressed: onImport,
                  onDeletePressed: () {},
                  onEditPressed: () {},
                  onStatusChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Liquid 浅色：封套层叠、双环居中、胶囊三态（常态 / 整卡 Hover / 按钮 Hover）与按下缩放',
        (tester) async {
      const tokens = FilmVaultTokens.liquidGlassLight;
      final roll = buildRoll('z1', stock: 'Kodak Gold 200', dayOffset: 0);
      var taps = 0;
      var imports = 0;
      await pumpSingleCard(
        tester,
        style: ThemeStyle.liquidGlass,
        roll: roll,
        onTap: () => taps++,
        onImport: () => imports++,
      );
      expect(tester.takeException(), isNull);
      expect(backdropFiltersInCard(tester, 'z1'), 0);

      final coverRect = tester.getRect(byKey('film_card_typo_cover_z1'));
      final cardRect = tester.getRect(byKey('film_card_z1'));

      // Liquid 外壳 r19 + 6px 内缩 + r13 同心裁剪 + 0.5px 内轮廓
      final outer = tester.widget<AnimatedContainer>(byKey('film_card_z1')).decoration! as BoxDecoration;
      expect(outer.borderRadius, BorderRadius.circular(19));
      expect(
        tester.widget<Padding>(byKey('film_card_cover_inset_z1')).padding,
        const EdgeInsets.fromLTRB(6, 6, 6, 0),
      );
      expect(
        tester.widget<ClipRRect>(byKey('film_card_cover_clip_z1')).borderRadius,
        BorderRadius.circular(13),
      );
      final rim = tester
          .widget<CustomPaint>(byKey('film_card_cover_rim_z1'))
          .foregroundPainter! as SolidCardBorderPainter;
      expect(rim.borderRadius, BorderRadius.circular(13));
      expect(rim.strokeWidth, 0.5);
      expect(rim.color, const Color(0x100F172A));
      expect(coverRect.width, closeTo(300 - 12, 0.01));
      expect(coverRect.height, closeTo((300 - 12) * 2 / 3, 0.01));

      // 水印右下角（R10 B0）、规格印记右上角（R10 T10）
      final watermarkRect = tester.getRect(byKey('film_card_typo_watermark_z1'));
      expect(watermarkRect.right, closeTo(coverRect.right - 10, 0.01));
      expect(watermarkRect.bottom, closeTo(coverRect.bottom, 0.01));
      final specRect = tester.getRect(byKey('film_card_typo_spec_z1'));
      expect(specRect.right, closeTo(coverRect.right - 10, 0.01));
      expect(specRect.top, closeTo(coverRect.top + 10, 0.01));

      // 胶囊常态：rgba(255,255,255,0.87) + 细亮边轻影 + 深墨字
      Finder capsuleVisual() => inKey(
            'film_card_typo_import_z1',
            find.byType(AnimatedContainer),
          );
      BoxDecoration capsuleDeco() =>
          tester.widget<AnimatedContainer>(capsuleVisual()).decoration! as BoxDecoration;
      Color capsuleTextColor() => tester
          .widget<Text>(
            inKey('film_card_typo_import_z1', find.text('导入底片')),
          )
          .style!
          .color!;
      final capsuleCenter = tester.getCenter(byKey('film_card_typo_import_z1'));

      expect(capsuleDeco().color, const Color(0xB8FFFFFF));
      expect(capsuleDeco().border!.top.color, const Color(0x140F172A));
      expect(capsuleDeco().border!.top.width, 1);
      expect(capsuleDeco().boxShadow, isNotNull);
      expect(capsuleDeco().boxShadow!.length, 1);
      expect(capsuleTextColor(), tokens.textPrimary);
      expect(
        tester
            .widget<Icon>(
              inKey('film_card_typo_import_z1', find.byIcon(Icons.add)),
            )
            .color,
        tokens.textPrimary,
      );

      // 整卡 Hover（指针落在封套左上方，避开胶囊）：柔和苹果蓝底 + 苹果蓝字 + 28% 蓝边
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(Offset(coverRect.center.dx, coverRect.top + 40));
      await tester.pumpAndSettle();
      expect(capsuleDeco().color, tokens.accentSoft);
      expect(capsuleDeco().border!.top.color, tokens.accentBg.withValues(alpha: 0.28));
      expect(capsuleDeco().boxShadow, isNull);
      expect(capsuleTextColor(), tokens.accentText);

      // 整卡 Hover 时取景双环 240ms 缓动放大至 1.04
      final ringsScale = tester.widget<AnimatedScale>(
        byKey('film_card_typo_rings_scale_z1'),
      );
      expect(ringsScale.scale, 1.04);
      expect(ringsScale.duration, const Duration(milliseconds: 240));

      // 按钮直接 Hover：实色苹果蓝 #007AFF + 纯白字 + 柔和蓝光晕
      await mouse.moveTo(capsuleCenter);
      await tester.pumpAndSettle();
      expect(capsuleDeco().color, const Color(0xFF007AFF));
      expect(capsuleDeco().border!.top.color, const Color(0xFF007AFF));
      expect(capsuleTextColor(), const Color(0xFFFFFFFF));
      expect(
        capsuleDeco().boxShadow,
        [
          BoxShadow(
            color: const Color(0xFF007AFF).withValues(alpha: 0.34),
            offset: const Offset(0, 4),
            blurRadius: 14,
          ),
        ],
      );

      // 按下：110ms 缩放至 0.96
      await mouse.down(capsuleCenter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.widget<AnimatedScale>(
          inKey('film_card_typo_import_z1', find.byType(AnimatedScale)),
        ).scale,
        0.96,
      );
      expect(
        tester
            .widget<AnimatedScale>(
              inKey('film_card_typo_import_z1', find.byType(AnimatedScale)),
            )
            .duration,
        const Duration(milliseconds: 110),
      );

      // 松开：仅触发导入回调，不触发卡片本体 onTap；缩放回弹
      await mouse.up();
      await tester.pumpAndSettle();
      expect(imports, 1);
      expect(taps, 0);
      expect(
        tester
            .widget<AnimatedScale>(
              inKey('film_card_typo_import_z1', find.byType(AnimatedScale)),
            )
            .scale,
        1.0,
      );

      // 离开整卡：恢复常态（封套双环回到 1.0）
      await mouse.moveTo(const Offset(5, 5));
      await tester.pumpAndSettle();
      await mouse.removePointer();
      await tester.pump();
      expect(capsuleDeco().color, const Color(0xB8FFFFFF));
      expect(capsuleTextColor(), tokens.textPrimary);
      expect(
        tester.widget<AnimatedScale>(byKey('film_card_typo_rings_scale_z1')).scale,
        1.0,
      );
      expect(cardRect.width, 300);
    });

    testWidgets('Liquid 深色与 Optical 双色：封套渐变 / 水印 / 胶囊常态色准确', (tester) async {
      final cases = <({ThemeStyle style, bool dark, Color text})>[
        (
          style: ThemeStyle.liquidGlass,
          dark: true,
          text: const Color(0xFFF3F5F9),
        ),
        (
          style: ThemeStyle.opticalGallery,
          dark: false,
          text: const Color(0xFF141518),
        ),
        (
          style: ThemeStyle.opticalGallery,
          dark: true,
          text: const Color(0xFFF2F4F8),
        ),
      ];

      for (final c in cases) {
        final roll = buildRoll('z1', stock: 'Kodak Gold 200', dayOffset: 0);
        await pumpSingleCard(
          tester,
          style: c.style,
          dark: c.dark,
          roll: roll,
          onTap: () {},
          onImport: () {},
        );
        expect(tester.takeException(), isNull);
        final tokens = FilmVaultTokens.resolve(
          c.style,
          c.dark ? Brightness.dark : Brightness.light,
        );
        final palette = tokens.emulsionSleevePalette('Kodak Gold 200');

        final sleeveGrad = (tester
                .widget<DecoratedBox>(byKey('film_card_typo_sleeve_z1'))
                .decoration as BoxDecoration)
            .gradient! as LinearGradient;
        expect(sleeveGrad.colors, [palette.bgStart, palette.bgEnd]);
        expect(
          tester.widget<Text>(byKey('film_card_typo_watermark_z1')).style!.color,
          palette.watermark,
        );
        final capsuleBox = tester
            .widget<AnimatedContainer>(
              inKey('film_card_typo_import_z1', find.byType(AnimatedContainer)),
            )
            .decoration! as BoxDecoration;
        if (c.style == ThemeStyle.liquidGlass) {
          expect(capsuleBox.color, const Color(0x14FFFFFF));
          expect(capsuleBox.border!.top.color, const Color(0x21FFFFFF));
        } else {
          expect(capsuleBox.color, tokens.bgSurface);
          expect(capsuleBox.border!.top.color, tokens.borderDefault);
        }
        expect(
          tester
              .widget<Text>(
                inKey('film_card_typo_import_z1', find.text('导入底片')),
              )
              .style!
              .color,
          c.text,
        );
        // 胶囊圆角：Liquid 全圆角 / Optical 10
        expect(
          capsuleBox.borderRadius,
          c.style == ThemeStyle.liquidGlass
              ? FilmVaultRadii.fullAll
              : const BorderRadius.all(Radius.circular(10)),
        );
        // 双环：深色 10% 白 / 浅色 8.5% 墨黑，内环虚线
        final rings = tester
            .widget<CustomPaint>(byKey('film_card_typo_rings_z1'))
            .painter! as ViewfinderRingsPainter;
        expect(
          rings.color,
          c.dark ? const Color(0x1AFFFFFF) : const Color(0x160F172A),
        );
        expect(rings.dashedInner, isTrue);
      }
    });
    testWidgets('方案一省略标题 300ms 轻玻璃 Tooltip：短标题不弹，超长截断标题 150ms 未弹、满 300ms 弹出并移出消失', (tester) async {
      final shortRoll = buildRoll('s1', stock: 'Amber 400', dayOffset: 0);
      final longRoll = buildRoll(
        'l1',
        stock: 'Lomography Fantôme Kino B&W 8 Tungsten Super Long Edition',
        dayOffset: 1,
      );

      // 短标题：悬停 400ms 不弹 Tooltip
      await pumpSingleCard(
        tester,
        style: ThemeStyle.liquidGlass,
        dark: false,
        roll: shortRoll,
        onTap: () {},
        onImport: () {},
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(byKey('film_card_title_s1')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(byKey('ellipsis_glass_tooltip'), findsNothing);
      await mouse.moveTo(Offset.zero);
      await tester.pump();

      // 长标题（被单行省略）：150ms 未弹、满 300ms 弹出轻玻璃气泡、移出即消失
      await pumpSingleCard(
        tester,
        style: ThemeStyle.liquidGlass,
        dark: false,
        roll: longRoll,
        onTap: () {},
        onImport: () {},
      );
      await mouse.moveTo(tester.getCenter(byKey('film_card_title_l1')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(byKey('ellipsis_glass_tooltip'), findsNothing);

      await tester.pump(const Duration(milliseconds: 180));
      await tester.pumpAndSettle();
      expect(byKey('ellipsis_glass_tooltip'), findsOneWidget);
      expect(
        find.descendant(
          of: byKey('ellipsis_glass_tooltip'),
          matching: find.text(longRoll.filmStock),
        ),
        findsOneWidget,
      );
      final tooltipDeco = tester
          .widget<Container>(byKey('ellipsis_glass_tooltip'))
          .decoration! as BoxDecoration;
      expect(tooltipDeco.color, const Color(0xE6FFFFFF));
      expect(tooltipDeco.borderRadius, BorderRadius.circular(9));
      // 气泡本身零 BackdropFilter
      expect(
        find.descendant(
          of: byKey('ellipsis_glass_tooltip'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // 移出后立刻清理 OverlayEntry
      await mouse.moveTo(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(byKey('ellipsis_glass_tooltip'), findsNothing);
      await mouse.removePointer();
    });

    testWidgets('Liquid 浅/深两态徽章：暖琥珀「拍摄中」与清雅翠绿「已冲洗」精确色值、无内圆点', (tester) async {
      for (final dark in [false, true]) {
        final tokens = FilmVaultTokens.resolve(
          ThemeStyle.liquidGlass,
          dark ? Brightness.dark : Brightness.light,
        );
        final shooting = buildRoll('sh', stock: 'Amber 400', dayOffset: 0, status: RollStatus.shooting);
        final developed = buildRoll('dv', stock: 'Kodak Gold 200', dayOffset: 1, status: RollStatus.developed);

        await pumpSingleCard(
          tester,
          style: ThemeStyle.liquidGlass,
          dark: dark,
          roll: shooting,
          onTap: () {},
          onImport: () {},
        );
        final shBadge = tester.widget<Container>(
          inKey('film_card_status_sh', find.byType(Container)),
        );
        final shDeco = shBadge.decoration! as BoxDecoration;
        expect(shDeco.color, tokens.statusShootingBg);
        expect(
          tester
              .widget<Text>(inKey('film_card_status_sh', find.text('拍摄中')))
              .style!
              .color,
          dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        );

        await pumpSingleCard(
          tester,
          style: ThemeStyle.liquidGlass,
          dark: dark,
          roll: developed,
          onTap: () {},
          onImport: () {},
        );
        final dvBadge = tester.widget<Container>(
          inKey('film_card_status_dv', find.byType(Container)),
        );
        final dvDeco = dvBadge.decoration! as BoxDecoration;
        expect(dvDeco.color, tokens.statusDevelopedBg);
        expect(
          tester
              .widget<Text>(inKey('film_card_status_dv', find.text('已冲洗')))
              .style!
              .color,
          dark ? const Color(0xFF34D399) : const Color(0xFF047857),
        );
      }
    });
  });

  // ===========================================================================
  // 3. 底栏 Hover 零重影分段切换（160ms：0→45% 退出、55→100% 进入）
  // ===========================================================================
  group('3. 底栏 Hover 零重影分段切换', () {
    double dateOpacity(WidgetTester tester, String id) => tester
        .widget<FadeTransition>(byKey('film_card_date_fade_$id'))
        .opacity
        .value;
    double actionsOpacity(WidgetTester tester, String id) => tester
        .widget<FadeTransition>(byKey('film_card_actions_fade_$id'))
        .opacity
        .value;

    Future<void> verifyZeroGhosting(
      WidgetTester tester, {
      required String id,
      required Offset hoverAt,
    }) async {
      // 初始：日期可见、微操作隐藏
      expect(dateOpacity(tester, id), 1.0, reason: '$id 初始日期应可见');
      expect(actionsOpacity(tester, id), 0.0, reason: '$id 初始微操作应隐藏');
      final progressBefore = tester.getRect(byKey('film_card_progress_$id'));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(hoverAt);
      await tester.pump(); // 动画起点 t=0

      // Hover IN：每 10ms 采样，任意时刻日期与微操作不得同时可见；50%（80ms）双方均为 0
      var sawDateFading = false;
      var sawActionsFadingIn = false;
      for (var step = 1; step <= 16; step++) {
        await tester.pump(const Duration(milliseconds: 10));
        final d = dateOpacity(tester, id);
        final a = actionsOpacity(tester, id);
        expect(
          d == 0.0 || a == 0.0,
          isTrue,
          reason: '$id Hover IN ${step * 10}ms 出现叠字重影：date=$d actions=$a',
        );
        if (d > 0 && d < 1) sawDateFading = true;
        if (a > 0 && a < 1) sawActionsFadingIn = true;
        if (step == 8) {
          expect(d, 0.0, reason: '$id Hover IN 50% 时刻日期应完全淡出');
          expect(a, 0.0, reason: '$id Hover IN 50% 时刻微操作尚未出现（零重影死区）');
        }
      }
      await tester.pumpAndSettle();
      expect(sawDateFading, isTrue, reason: '$id 日期应有 0%→45% 淡出过程');
      expect(sawActionsFadingIn, isTrue, reason: '$id 微操作应有 55%→100% 淡入过程');
      expect(dateOpacity(tester, id), 0.0);
      expect(actionsOpacity(tester, id), 1.0);
      // 右侧计数始终静止（Hover 时整卡上浮 2px 只影响纵向，横向与高度不变）
      final progressAfter = tester.getRect(byKey('film_card_progress_$id'));
      expect(progressAfter.left, closeTo(progressBefore.left, 0.01));
      expect(progressAfter.right, closeTo(progressBefore.right, 0.01));
      expect(progressAfter.height, closeTo(progressBefore.height, 0.01));

      // Hover OUT：微操作 0%→45% 淡出、日期 55%→100% 淡入，全程同样零重叠
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump(); // 反向起点
      var sawActionsFadingOut = false;
      var sawDateFadingIn = false;
      for (var step = 1; step <= 16; step++) {
        await tester.pump(const Duration(milliseconds: 10));
        final d = dateOpacity(tester, id);
        final a = actionsOpacity(tester, id);
        expect(
          d == 0.0 || a == 0.0,
          isTrue,
          reason: '$id Hover OUT ${step * 10}ms 出现叠字重影：date=$d actions=$a',
        );
        if (a > 0 && a < 1) sawActionsFadingOut = true;
        if (d > 0 && d < 1) sawDateFadingIn = true;
        if (step == 8) {
          expect(d, 0.0, reason: '$id Hover OUT 50% 时刻日期尚未出现');
          expect(a, 0.0, reason: '$id Hover OUT 50% 时刻微操作应完全淡出');
        }
      }
      await tester.pumpAndSettle();
      expect(sawActionsFadingOut, isTrue, reason: '$id 微操作应有淡出过程');
      expect(sawDateFadingIn, isTrue, reason: '$id 日期应有淡入过程');
      expect(dateOpacity(tester, id), 1.0);
      expect(actionsOpacity(tester, id), 0.0);

      await mouse.removePointer();
      await tester.pump();
    }

    testWidgets('Liquid 1440 时间轴：无图封套卡与画册卡底栏均零重影（160ms 分段）', (tester) async {
      final rolls = [
        buildRoll('r_album1', stock: 'Kodak Vision3 200T (5213)', dayOffset: 0, photos: 2),
        buildRoll('r_zero1', stock: 'Amber 400', dayOffset: 1),
      ];
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.liquidGlass,
        rolls: rolls,
      );
      expect(tester.takeException(), isNull);
      await openTimeline(tester);

      for (final id in const ['r_zero1', 'r_album1']) {
        final center = tester.getCenter(byKey('film_card_$id'));
        await verifyZeroGhosting(tester, id: id, hoverAt: center);
      }
    });

    testWidgets('Optical 1440 画册分组：片盒卡底栏同样零重影', (tester) async {
      final rolls = [
        buildRoll('r_zero1', stock: 'Amber 400', dayOffset: 0),
        buildRoll(
          'r_album1',
          stock: 'Kodak Vision3 200T (5213)',
          dayOffset: 1,
          status: RollStatus.developed,
          photos: 2,
        ),
      ];
      await pumpHome(
        tester,
        size: const Size(1440, 900),
        style: ThemeStyle.opticalGallery,
        rolls: rolls,
      );
      expect(tester.takeException(), isNull);
      expect(byKey('film_card_typo_cover_r_zero1'), findsNothing); // 分组视图为片盒卡
      final center = tester.getCenter(byKey('film_card_r_zero1'));
      await verifyZeroGhosting(tester, id: 'r_zero1', hoverAt: center);
    });
  });

  // ===========================================================================
  // 4. 移动端 390x844：封套满出血 3:2、胶囊高 36、无溢出
  // ===========================================================================
  group('4. 移动端时间轴封套与画册卡', () {
    for (final style in const [ThemeStyle.opticalGallery, ThemeStyle.liquidGlass]) {
      testWidgets('390x844 ${style.name} 时间轴：封套 3:2 满宽、胶囊高 36、与画册卡无溢出', (tester) async {
        final rolls = [
          buildRoll('r_zero1', stock: 'Amber 400', dayOffset: 0, cameraModel: 'AL-1'),
          buildRoll(
            'r_album1',
            stock: 'Kodak Vision3 200T (5213)',
            dayOffset: 1,
            status: RollStatus.developed,
            photos: 2,
          ),
        ];
        await pumpHome(
          tester,
          size: const Size(390, 844),
          style: style,
          rolls: rolls,
        );
        expect(tester.takeException(), isNull);
        await openTimeline(tester);
        expect(tester.takeException(), isNull);

        final coverFinder = byKey('film_card_typo_cover_r_zero1');
        expect(coverFinder, findsOneWidget);
        expect(byKey('film_card_cover_r_zero1'), findsNothing);
        final coverRect = tester.getRect(coverFinder);
        final cardRect = tester.getRect(byKey('film_card_r_zero1'));
        // Liquid 6px 内缩同心裁剪；Optical 满出血贴边
        expect(
          coverRect.width,
          closeTo(style == ThemeStyle.liquidGlass ? 358 - 12 : 358, 0.5),
        );
        expect(coverRect.top, closeTo(cardRect.top + (style == ThemeStyle.liquidGlass ? 6 : 0), 0.5));
        expect(coverRect.width / coverRect.height, closeTo(1.5, 0.01));
        expect(backdropFiltersInCard(tester, 'r_zero1'), 0);

        // 移动端胶囊视觉高 36、命中高 44
        final importFinder = byKey('film_card_typo_import_r_zero1');
        expect(importFinder, findsOneWidget);
        final visual = inKey(
          'film_card_typo_import_r_zero1',
          find.byType(AnimatedContainer),
        );
        expect(tester.getSize(visual).height, 36);
        expect(tester.getSize(importFinder).height, 44);
        expect(
          inKey('film_card_typo_import_r_zero1', find.text('导入底片')),
          findsOneWidget,
        );

        // 封套渐变底色 / 水印在移动端一致
        final tokens = FilmVaultTokens.resolve(style, Brightness.light);
        final palette = tokens.emulsionSleevePalette('Amber 400');
        final sleeveGrad = (tester
                .widget<DecoratedBox>(byKey('film_card_typo_sleeve_r_zero1'))
                .decoration as BoxDecoration)
            .gradient! as LinearGradient;
        expect(sleeveGrad.colors, [palette.bgStart, palette.bgEnd]);
        expect(
          tester.widget<Text>(byKey('film_card_typo_watermark_r_zero1')).style!.color,
          palette.watermark,
        );

        // 下滑后画册卡可见且无溢出
        await tester.drag(byKey('rolls_view_timeline'), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(byKey('film_card_cover_r_album1'), findsOneWidget);
        expect(backdropFiltersInCard(tester, 'r_album1'), 0);
      });
    }
  });
}
