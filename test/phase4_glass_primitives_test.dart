import 'dart:ui' show ImageFilter;

import 'package:film_vault/theme/app_theme.dart';
import 'package:film_vault/widgets/glass/ambient_canvas.dart';
import 'package:film_vault/widgets/glass/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  required ThemeStyle style,
  required Widget child,
  Brightness brightness = Brightness.light,
  bool highContrast = false,
}) {
  return MaterialApp(
    theme: AppTheme.themeFor(style, brightness),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(highContrast: highContrast),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('ThemeStyle 持久化映射', () {
    test('storageKeyValue 与安全解析', () {
      expect(ThemeStyle.opticalGallery.storageKeyValue, 'opticalGallery');
      expect(ThemeStyle.liquidGlass.storageKeyValue, 'liquidGlass');
      expect(ThemeStyle.fromStorage('opticalGallery'), ThemeStyle.opticalGallery);
      expect(ThemeStyle.fromStorage('liquidGlass'), ThemeStyle.liquidGlass);
      expect(ThemeStyle.fromStorage(null), ThemeStyle.opticalGallery);
      expect(ThemeStyle.fromStorage(''), ThemeStyle.opticalGallery);
      expect(ThemeStyle.fromStorage('liquid_glass'), ThemeStyle.opticalGallery);
      expect(ThemeStyle.fromStorage('unknown'), ThemeStyle.opticalGallery);
    });
  });

  group('FilmVaultTokens 光学画册零回归与液态玻璃真值', () {
    test('默认光学画册实例保持原值且 glass 禁用', () {
      expect(FilmVaultTokens.light.style, ThemeStyle.opticalGallery);
      expect(FilmVaultTokens.dark.style, ThemeStyle.opticalGallery);
      expect(FilmVaultTokens.light.glass.enabled, isFalse);
      expect(FilmVaultTokens.dark.glass, same(GlassMaterialTokens.disabled));
      expect(FilmVaultTokens.light.bgCanvas, const Color(0xFFF6F5F2));
      expect(FilmVaultTokens.dark.bgCanvas, const Color(0xFF121316));
      expect(FilmVaultTokens.resolve(ThemeStyle.opticalGallery, Brightness.light),
          same(FilmVaultTokens.light));
      expect(FilmVaultTokens.resolve(ThemeStyle.opticalGallery, Brightness.dark),
          same(FilmVaultTokens.dark));
      expect(AppTheme.lightTheme.extension<FilmVaultTokens>(),
          same(FilmVaultTokens.light));
      expect(AppTheme.darkTheme.extension<FilmVaultTokens>(),
          same(FilmVaultTokens.dark));
      expect(
        AppTheme.themeFor(ThemeStyle.opticalGallery, Brightness.light)
            .extension<FilmVaultTokens>(),
        same(FilmVaultTokens.light),
      );
    });

    test('Liquid Glass 浅/深色板、光斑、棱边与同心圆角对齐 HTML', () {
      final light = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.light);
      final dark = FilmVaultTokens.resolve(ThemeStyle.liquidGlass, Brightness.dark);
      expect(light, same(FilmVaultTokens.liquidGlassLight));
      expect(dark, same(FilmVaultTokens.liquidGlassDark));

      expect(light.bgCanvas, const Color(0xFFF3F5F8));
      expect(light.textPrimary, const Color(0xFF111827));
      expect(light.textSecondary, const Color(0xFF5B6475));
      expect(light.textTertiary, const Color(0xFF8A93A5));
      expect(light.accentBg, const Color(0xFF007AFF));
      expect(light.accentText, const Color(0xFF007AFF));
      expect(light.accentSoft, const Color(0x1F007AFF));
      expect(light.statusShooting, const Color(0xFFB45309));
      expect(light.statusShootingBg, const Color(0x1CF59E0B));
      expect(light.statusDeveloped, const Color(0xFF047857));
      expect(light.statusDevelopedBg, const Color(0x1C10B981));
      expect(light.bgScrim, const Color(0x470F172A));

      expect(dark.bgCanvas, const Color(0xFF0B0D12));
      expect(dark.textPrimary, const Color(0xFFF3F5F9));
      expect(dark.accentBg, const Color(0xFF0A84FF));
      expect(dark.accentText, const Color(0xFF60A5FA));
      expect(dark.accentSoft, const Color(0x260A84FF));
      expect(dark.statusShooting, const Color(0xFFFBBF24));
      expect(dark.statusShootingBg, const Color(0x26F59E0B));
      expect(dark.statusDeveloped, const Color(0xFF34D399));
      expect(dark.statusDevelopedBg, const Color(0x2610B981));
      expect(dark.bgScrim, const Color(0x9E000000));

      final gl = light.glass;
      expect(gl.enabled, isTrue);
      expect(gl.blurSigmaCard, 0);
      expect(gl.blurSigmaChrome, 24);
      expect(gl.blurSigmaPill, 18);
      expect(gl.blurSigmaModal, 28);
      expect(gl.cardFillStart, const Color(0xCCFFFFFF));
      expect(gl.cardFillEnd, const Color(0xBCFFFFFF));
      expect(gl.chromeFill, const Color(0xADFFFFFF));
      expect(gl.pillFill, const Color(0xA3FFFFFF));
      expect(gl.modalFill, const Color(0xE0FFFFFF));
      expect(gl.rimStart, const Color(0xF5FFFFFF));
      expect(gl.rimMid, const Color(0x2EFFFFFF));
      expect(gl.rimEnd, const Color(0x8AFFFFFF));
      expect(gl.rimMidStop, 0.46);
      expect(gl.sheenColor, const Color(0x75FFFFFF));
      expect(gl.sheenStop, 0.40);
      expect(gl.outerOutlineColor, const Color(0x110F172A));
      expect(gl.radiusModal, 26);
      expect(gl.radiusShell, 22);
      expect(gl.radiusCard, 19);
      expect(gl.radiusControl, 12);
      expect(gl.radiusBadge, 8);
      expect(gl.radiusNavItem, 11);
      expect(gl.radiusPill, 999);
      expect(gl.shellInset, 12);
      expect(gl.ambientSpots.length, 3);
      expect(gl.ambientSpots[0].center, const Offset(0.14, 0.12));
      expect(gl.ambientSpots[0].radiusFactor, 0.56);
      expect(gl.ambientSpots[0].color, const Color(0xFF007AFF));
      expect(gl.ambientSpots[0].opacity, 0.085);
      expect(gl.ambientSpots[1].center, const Offset(0.88, 0.10));
      expect(gl.ambientSpots[1].radiusFactor, 0.52);
      expect(gl.ambientSpots[1].color, const Color(0xFFFFC478));
      expect(gl.ambientSpots[1].opacity, 0.11);
      expect(gl.ambientSpots[2].center, const Offset(0.52, 0.94));
      expect(gl.ambientSpots[2].radiusFactor, 0.58);
      expect(gl.ambientSpots[2].color, const Color(0xFF8CB9FF));
      expect(gl.ambientSpots[2].opacity, 0.09);

      final gd = dark.glass;
      expect(gd.cardFillStart, const Color(0xC2181C26));
      expect(gd.cardFillEnd, const Color(0xB0151923));
      expect(gd.chromeFill, const Color(0xB8161A23));
      expect(gd.pillFill, const Color(0xB81A1F2A));
      expect(gd.modalFill, const Color(0xEB161A24));
      expect(gd.rimStart, const Color(0x3DFFFFFF));
      expect(gd.rimMid, const Color(0x0DFFFFFF));
      expect(gd.rimEnd, const Color(0x1FFFFFFF));
      expect(gd.rimMidStop, 0.48);
      expect(gd.sheenColor, const Color(0x14FFFFFF));
      expect(gd.outerOutlineColor, const Color(0x16FFFFFF));
      expect(gd.outerOutlineWidth, 0.5);
      expect(gd.ambientSpots[0].color, const Color(0xFF1E6EFF));
      expect(gd.ambientSpots[0].opacity, 0.11);
      expect(gd.ambientSpots[1].color, const Color(0xFFD9822B));
      expect(gd.ambientSpots[1].opacity, 0.075);
      expect(gd.ambientSpots[2].color, const Color(0xFF38BDF8));
      expect(gd.ambientSpots[2].opacity, 0.065);
    });

    test('cardDecoration：Optical 原样，Liquid 返回 T0 155° 渐变伪玻璃', () {
      final optical = FilmVaultTokens.light.cardDecoration();
      expect(optical.color, FilmVaultTokens.light.bgSurface);
      expect(optical.gradient, isNull);
      expect(optical.boxShadow, equals(FilmVaultTokens.light.cardShadow));

      const liquid = FilmVaultTokens.liquidGlassLight;
      final deco = liquid.cardDecoration();
      final gradient = deco.gradient! as LinearGradient;
      expect(gradient.colors, [liquid.glass.cardFillStart, liquid.glass.cardFillEnd]);
      expect(gradient.begin, GlassMaterialTokens.cardGradientBegin);
      expect(gradient.end, GlassMaterialTokens.cardGradientEnd);
      expect(deco.borderRadius, BorderRadius.circular(19));
      expect(deco.boxShadow, equals(liquid.glass.cardShadow));
      expect((deco.border! as Border).top.color, liquid.borderSubtle);

      final hovered = liquid.cardDecoration(hovered: true);
      expect(hovered.boxShadow, equals(liquid.glass.cardHoverShadow));
      expect((hovered.border! as Border).top.color, liquid.borderCardHover);

      final customRadius = liquid.cardDecoration(radius: 12);
      expect(customRadius.borderRadius, BorderRadius.circular(12));

      final elevated = liquid.cardDecoration(elevated: true);
      expect(elevated.color, liquid.bgSurfaceElevated);
    });

    test('copyWith / lerp 覆盖 style 与 glass 且不抛异常', () {
      const optical = FilmVaultTokens.light;
      const liquid = FilmVaultTokens.liquidGlassLight;
      final copied = optical.copyWith(
        style: ThemeStyle.liquidGlass,
        glass: GlassMaterialTokens.liquidLight,
      );
      expect(copied.style, ThemeStyle.liquidGlass);
      expect(copied.glass, GlassMaterialTokens.liquidLight);

      final mid = optical.lerp(liquid, 0.25);
      expect(mid.style, ThemeStyle.opticalGallery);
      expect(mid.bgCanvas, Color.lerp(optical.bgCanvas, liquid.bgCanvas, 0.25));
      expect(mid.glass.blurSigmaChrome, closeTo(6.0, 0.001));
      expect(mid.glass.enabled, isFalse);
      expect(mid.glass.ambientSpots, isEmpty);

      final late = optical.lerp(liquid, 0.75);
      expect(late.style, ThemeStyle.liquidGlass);
      expect(late.glass.blurSigmaChrome, closeTo(18.0, 0.001));
      expect(late.glass.enabled, isTrue);
      expect(late.glass.ambientSpots.length, 3);

      final liquidToDark = liquid.lerp(FilmVaultTokens.liquidGlassDark, 0.5);
      expect(liquidToDark.style, ThemeStyle.liquidGlass);
      expect(liquidToDark.glass.ambientSpots.length, 3);
      expect(liquidToDark.glass.ambientSpots[0].opacity, closeTo((0.085 + 0.11) / 2, 0.001));
      expect(liquidToDark.glass.ambientSpots[0].color, Color.lerp(const Color(0xFF007AFF), const Color(0xFF1E6EFF), 0.5));

      final roundTrip = liquid.lerp(optical, 0.0);
      expect(roundTrip.style, ThemeStyle.liquidGlass);
      expect(roundTrip.glass, GlassMaterialTokens.liquidLight);
    });
  });

  group('AmbientCanvas 静态底衬', () {
    testWidgets('Optical 零额外绘制；Liquid 绘制三光斑；intensity<=0 退化', (tester) async {
      AmbientCanvasPainter? findPainter(WidgetTester t) {
        final paints = t.widgetList<CustomPaint>(find.byType(CustomPaint));
        for (final p in paints) {
          if (p.painter is AmbientCanvasPainter) {
            return p.painter! as AmbientCanvasPainter;
          }
        }
        return null;
      }

      await tester.pumpWidget(_host(
        style: ThemeStyle.opticalGallery,
        child: const AmbientCanvas(child: SizedBox.expand()),
      ));
      expect(findPainter(tester), isNull);
      final opticalBox = tester.widget<ColoredBox>(
        find.descendant(of: find.byType(AmbientCanvas), matching: find.byType(ColoredBox)).first,
      );
      expect(opticalBox.color, FilmVaultTokens.light.bgCanvas);

      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: const AmbientCanvas(child: SizedBox.expand()),
      ));
      // 等待 MaterialApp 主题过渡动画结束（280ms 体系）
      await tester.pumpAndSettle();
      final painter = findPainter(tester);
      expect(painter, isNotNull);
      expect(painter!.spots.length, 3);
      expect(painter.intensity, 1.0);
      final ambientPaint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is AmbientCanvasPainter,
      );
      expect(ambientPaint, findsOneWidget);
      expect(
        find.ancestor(of: ambientPaint, matching: find.byType(RepaintBoundary)),
        findsWidgets,
      );

      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: const AmbientCanvas(intensity: 0.35, child: SizedBox.expand()),
      ));
      expect(findPainter(tester)!.intensity, closeTo(0.35, 0.0001));
      expect(findPainter(tester)!.shouldRepaint(painter), isTrue);
      expect(
        painter.shouldRepaint(AmbientCanvasPainter(
          spots: painter.spots,
          intensity: 1.0,
        )),
        isFalse,
      );

      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: const AmbientCanvas(intensity: 0, child: SizedBox.expand()),
      ));
      expect(findPainter(tester), isNull);
    });
  });

  group('GlassSurface / GlassBlurScope / GlassPill', () {
    testWidgets('Optical 下不挂载任何 BackdropFilter，按 fallback 退化', (tester) async {
      await tester.pumpWidget(_host(
        style: ThemeStyle.opticalGallery,
        child: GlassSurface(
          tier: GlassTier.modal,
          borderRadius: BorderRadius.circular(20),
          padding: const EdgeInsets.all(8),
          opticalFallbackDecoration: BoxDecoration(color: FilmVaultTokens.light.bgSurface),
          child: const Text('optical'),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(SpecularRimPainter), findsNothing);
      final container = tester.widget<Container>(
        find.descendant(of: find.byType(GlassSurface), matching: find.byType(Container)),
      );
      expect((container.decoration! as BoxDecoration).color, FilmVaultTokens.light.bgSurface);
    });

    testWidgets('Liquid 下 T1/T2/T3 挂载 1 个带 ClipRRect 的 BackdropFilter，T0 零模糊', (tester) async {
      for (final tier in [GlassTier.chrome, GlassTier.pill, GlassTier.modal]) {
        await tester.pumpWidget(_host(
          style: ThemeStyle.liquidGlass,
          child: GlassSurface(
            tier: tier,
            borderRadius: BorderRadius.circular(22),
            child: const SizedBox(width: 120, height: 48),
          ),
        ));
        expect(find.byType(BackdropFilter), findsOneWidget, reason: '$tier');
        final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
        expect(clip.borderRadius, BorderRadius.circular(22));
        final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter)).filter;
        expect(filter, isA<ImageFilter>());
        final repaint = find.ancestor(
          of: find.byType(BackdropFilter),
          matching: find.byType(RepaintBoundary),
        );
        expect(repaint, findsWidgets);
        final rim = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter is SpecularRimPainter,
        );
        expect(rim, findsOneWidget);
        final painter = tester
            .widget<CustomPaint>(rim)
            .foregroundPainter! as SpecularRimPainter;
        expect(painter.rimColors, FilmVaultTokens.liquidGlassLight.glass.rimColors);
        expect(painter.outlineColor, const Color(0x110F172A));
      }

      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: GlassSurface(
          tier: GlassTier.cardOptical,
          borderRadius: BorderRadius.circular(19),
          child: const SizedBox(width: 120, height: 48),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      final deco = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(GlassSurface),
              matching: find.byType(DecoratedBox),
            )
            .at(1),
      );
      final gradient = (deco.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [
        FilmVaultTokens.liquidGlassLight.glass.cardFillStart,
        FilmVaultTokens.liquidGlassLight.glass.cardFillEnd,
      ]);
    });

    testWidgets('禁止嵌套模糊：模糊层内的 GlassSurface 自动降级为无模糊', (tester) async {
      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: GlassSurface(
          tier: GlassTier.modal,
          borderRadius: BorderRadius.circular(26),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: GlassSurface(
              tier: GlassTier.pill,
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(width: 80, height: 44),
            ),
          ),
        ),
      ));
      expect(find.byType(BackdropFilter), findsOneWidget);
      final inner = tester.widget<GlassSurface>(
        find.byWidgetPredicate((w) => w is GlassSurface && w.tier == GlassTier.pill),
      );
      expect(inner.tier, GlassTier.pill);
      // 内层没有再次生成 BackdropFilter（全树仅 1 个）
      expect(find.byType(BackdropFilter, skipOffstage: false), findsOneWidget);
      // 内层通过 GlassBlurScope 感知到祖先模糊
      final innerElement = tester.element(
        find.byWidgetPredicate((w) => w is GlassSurface && w.tier == GlassTier.pill),
      );
      expect(GlassBlurScope.hasBlurAncestorOf(innerElement), isTrue);
    });

    testWidgets('enableBlur=false 与系统高对比度自动降级（并提升填充不透明度）', (tester) async {
      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: GlassSurface(
          tier: GlassTier.chrome,
          borderRadius: BorderRadius.circular(22),
          enableBlur: false,
          child: const SizedBox(width: 80, height: 44),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        highContrast: true,
        child: GlassSurface(
          tier: GlassTier.modal,
          borderRadius: BorderRadius.circular(26),
          child: const SizedBox(width: 80, height: 44),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      final deco = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(GlassSurface),
              matching: find.byType(DecoratedBox),
            )
            .at(1),
      );
      final fill = (deco.decoration as BoxDecoration).color!;
      expect(fill.a, closeTo(1.0, 0.001));
    });

    testWidgets('GlassPill 最小高度 >= 44、可点击且按压缩放 0.97', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(
        style: ThemeStyle.liquidGlass,
        child: Center(
          child: GlassPill(
            key: const ValueKey('test_pill'),
            onTap: () => taps++,
            child: const Text('新建'),
          ),
        ),
      ));
      final size = tester.getSize(find.byKey(const ValueKey('test_pill')));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.byType(BackdropFilter), findsOneWidget);

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('test_pill'))));
      await tester.pump(const Duration(milliseconds: 50));
      final scaleDown = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scaleDown.scale, 0.97);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);
    });

    testWidgets('GlassPill 在 Optical 下零 BackdropFilter、无缩放动效', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(
        style: ThemeStyle.opticalGallery,
        child: Center(
          child: GlassPill(
            key: const ValueKey('test_pill'),
            onTap: () => taps++,
            child: const Text('新建'),
          ),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.getSize(find.byKey(const ValueKey('test_pill'))).height,
          greaterThanOrEqualTo(44));
      await tester.tap(find.byKey(const ValueKey('test_pill')));
      expect(taps, 1);
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1.0);
    });
  });
}
