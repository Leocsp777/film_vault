import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 模糊作用域：标记当前子树是否已处于真 `BackdropFilter` 之内。
///
/// [GlassSurface] 通过 [hasBlurAncestorOf] 自动识别祖先是否已有真模糊，
/// 一旦处于模糊层内部即自动降级为无模糊 T0 表面，从结构上杜绝嵌套模糊。
class GlassBlurScope extends InheritedWidget {
  final bool hasBlurAncestor;

  const GlassBlurScope({
    super.key,
    required this.hasBlurAncestor,
    required super.child,
  });

  static bool hasBlurAncestorOf(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<GlassBlurScope>();
    return scope?.hasBlurAncestor ?? false;
  }

  @override
  bool updateShouldNotify(GlassBlurScope oldWidget) {
    return hasBlurAncestor != oldWidget.hasBlurAncestor;
  }
}

/// 135° 方向性镜面棱边高光绘制器（+ 浅色玻璃外暗廓）。
///
/// - 棱边：沿 `topLeft → bottomRight`（CSS 135deg）线性渐变，1px 内描边；
/// - 外暗廓：浅色玻璃额外叠加 0.5px~1px 冷暗轮廓 `rgba(15,23,42,.08)`，
///   避免白玻璃在浅灰底衬上边界融白；深色模式轮廓透明自动跳过。
class SpecularRimPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final List<Color> rimColors;
  final List<double> rimStops;
  final double rimWidth;
  final Color outlineColor;
  final double outlineWidth;

  const SpecularRimPainter({
    required this.borderRadius,
    required this.rimColors,
    required this.rimStops,
    this.rimWidth = 1.0,
    this.outlineColor = const Color(0x00000000),
    this.outlineWidth = 0.0,
  });

  static BorderRadius _deflate(BorderRadius br, double inset) {
    Radius shrink(Radius r) =>
        Radius.circular(math.max(0.0, r.x - inset));
    return BorderRadius.only(
      topLeft: shrink(br.topLeft),
      topRight: shrink(br.topRight),
      bottomLeft: shrink(br.bottomLeft),
      bottomRight: shrink(br.bottomRight),
    );
  }

  /// 计算 135° 镜面高光棱边严格内缩量（紧贴外暗廓内侧，不重叠不越界）。
  static double rimInsetFor({
    required double rimWidth,
    required double outlineWidth,
    required Color outlineColor,
  }) {
    final effectiveOutline =
        (outlineWidth > 0 && outlineColor.a > 0) ? outlineWidth : 0.0;
    return effectiveOutline + rimWidth / 2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. 外暗廓（最外圈，严格内缩在 ClipRRect 边界内）
    if (outlineWidth > 0 && outlineColor.a > 0) {
      final inset = outlineWidth / 2;
      final outlineRect = rect.deflate(inset);
      if (outlineRect.width > 0 && outlineRect.height > 0) {
        final outlinePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outlineWidth
          ..color = outlineColor;
        canvas.drawRRect(
          _deflate(borderRadius, inset).toRRect(outlineRect),
          outlinePaint,
        );
      }
    }

    // 2. 135° 镜面棱边（紧贴外暗廓内侧，严禁与外暗廓重叠）
    final hasRim = rimWidth > 0 &&
        rimColors.length >= 2 &&
        rimColors.any((c) => c.a > 0);
    if (hasRim) {
      final inset = rimInsetFor(
        rimWidth: rimWidth,
        outlineWidth: outlineWidth,
        outlineColor: outlineColor,
      );
      final rimRect = rect.deflate(inset);
      if (rimRect.width > 0 && rimRect.height > 0) {
        final rimPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rimWidth
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: rimColors,
            stops: rimStops.length == rimColors.length ? rimStops : null,
          ).createShader(rect);
        canvas.drawRRect(
          _deflate(borderRadius, inset).toRRect(rimRect),
          rimPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.rimWidth != rimWidth ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.outlineWidth != outlineWidth ||
        !listEquals(oldDelegate.rimColors, rimColors) ||
        !listEquals(oldDelegate.rimStops, rimStops);
  }
}

/// 单色圆角内描边绘制器（严格内缩 strokeWidth/2，用于 Optical 卡片、选中态与封面内廓）。
class SolidCardBorderPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final Color color;
  final double strokeWidth;

  const SolidCardBorderPainter({
    required this.borderRadius,
    required this.color,
    this.strokeWidth = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || strokeWidth <= 0 || color.a <= 0) return;
    final inset = strokeWidth / 2;
    final borderRect = (Offset.zero & size).deflate(inset);
    if (borderRect.width <= 0 || borderRect.height <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color;
    canvas.drawRRect(
      SpecularRimPainter._deflate(borderRadius, inset).toRRect(borderRect),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant SolidCardBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 卡片专用无溢角零模糊分层壳层（T0 伪玻璃 / Optical 实底通用）。
///
/// 图层顺序严格遵循 Designer 规范，杜绝 `Container` 1px 边框自动插入
/// `Padding(1.0)` 导致的内外曲率错位、双弧溢角与四角白晕：
/// 0. [AnimatedContainer]：仅承担 Hover 位移与外投影（无 color / border / clipBehavior）；
/// 1. [ClipRRect]：全卡唯一权威裁剪边界；
/// 2. [Stack]：
///    - Layer A：主体填充（Liquid 155° 渐变 / Optical 实底或暗色顶边微高光）
///    - Layer B：顶部内折射柔光（仅 Liquid，位于内容之下）
///    - Layer C：交互与内容体
///    - Layer D：前景统一描边（严格内缩，Liquid 用 [SpecularRimPainter]）
class CardGlassShell extends StatelessWidget {
  final Key? containerKey;
  final Key? fillKey;
  final Key? sheenKey;
  final Key? rimKey;
  final BorderRadius borderRadius;
  final Duration duration;
  final Curve curve;
  final bool hovered;
  final bool selected;
  final Widget child;

  const CardGlassShell({
    super.key,
    this.containerKey,
    this.fillKey,
    this.sheenKey,
    this.rimKey,
    required this.borderRadius,
    required this.duration,
    required this.curve,
    required this.hovered,
    this.selected = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;

    final List<BoxShadow>? shadows;
    final BoxDecoration fillDecoration;
    if (liquid) {
      shadows = hovered ? tokens.glass.cardHoverShadow : tokens.glass.cardShadow;
      fillDecoration = BoxDecoration(
        gradient: LinearGradient(
          begin: GlassMaterialTokens.cardGradientBegin,
          end: GlassMaterialTokens.cardGradientEnd,
          colors: [tokens.glass.cardFillStart, tokens.glass.cardFillEnd],
        ),
      );
    } else if (tokens.isDark) {
      shadows = null;
      final base = hovered ? tokens.bgSurfaceHover : tokens.bgSurface;
      final topTint = Color.alphaBlend(tokens.highlightTopEdge, base);
      fillDecoration = BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topTint, base, base],
          stops: const [0.0, 0.035, 1.0],
        ),
      );
    } else {
      shadows = hovered ? tokens.cardHoverShadow : tokens.cardShadow;
      fillDecoration = BoxDecoration(color: tokens.bgSurface);
    }

    final CustomPainter borderPainter;
    if (selected) {
      borderPainter = SolidCardBorderPainter(
        borderRadius: borderRadius,
        color: tokens.accentBg,
        strokeWidth: 2.0,
      );
    } else if (liquid) {
      borderPainter = SpecularRimPainter(
        borderRadius: borderRadius,
        rimColors: tokens.glass.rimColors,
        rimStops: tokens.glass.rimStops,
        rimWidth: tokens.glass.rimWidth,
        outlineColor: tokens.glass.outerOutlineColor,
        outlineWidth: tokens.glass.outerOutlineWidth,
      );
    } else {
      borderPainter = SolidCardBorderPainter(
        borderRadius: borderRadius,
        color: hovered ? tokens.borderCardHover : tokens.borderSubtle,
        strokeWidth: 1.0,
      );
    }

    return AnimatedContainer(
      key: containerKey,
      duration: duration,
      curve: curve,
      transform: Matrix4.translationValues(0, hovered ? -2 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  key: fillKey,
                  decoration: fillDecoration,
                ),
              ),
            ),
            if (liquid)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: sheenKey,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          tokens.glass.sheenColor,
                          tokens.glass.sheenColor.withValues(alpha: 0.0),
                          tokens.glass.sheenColor.withValues(alpha: 0.0),
                        ],
                        stops: [0.0, tokens.glass.sheenStop, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            child,
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: rimKey,
                  foregroundPainter: borderPainter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 统一玻璃表面原语（Apple Liquid Glass 4 档分层）。
///
/// - **光学画册 / 未启用玻璃**：不挂载任何 `BackdropFilter`，直接退化为普通容器
///   （提供 [opticalFallbackDecoration] 时作为其装饰，否则仅按 [padding] 透传 child）；
/// - **液态玻璃**：
///   - [GlassTier.cardOptical]（T0）、`enableBlur == false`、祖先已有真模糊
///     （[GlassBlurScope.hasBlurAncestorOf]）或系统高对比度
///     （`MediaQuery.highContrastOf`，同时填充 alpha +0.18）时，自动降级为无模糊表面；
///   - 否则按 `RepaintBoundary → DecoratedBox(shadow) → ClipRRect → BackdropFilter(σ,
///     TileMode.clamp) → 填充 → 顶沿 sheen → SpecularRimPainter →
///     GlassBlurScope(hasBlurAncestor: true) → child` 渲染。
///
/// 所有 `override*` 参数用于灯箱等需要按画布亮度独立配色/控制模糊预算的场景。
class GlassSurface extends StatelessWidget {
  final GlassTier tier;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool hovered;
  final bool enableBlur;
  final Color? overrideFill;
  final double? overrideBlurSigma;
  final Color? overrideBorderColor;
  final List<Color>? overrideRimColors;
  final List<double>? overrideRimStops;
  final List<BoxShadow>? overrideShadows;
  final Decoration? opticalFallbackDecoration;
  final Widget? child;

  const GlassSurface({
    super.key,
    this.tier = GlassTier.cardOptical,
    required this.borderRadius,
    this.padding,
    this.hovered = false,
    this.enableBlur = true,
    this.overrideFill,
    this.overrideBlurSigma,
    this.overrideBorderColor,
    this.overrideRimColors,
    this.overrideRimStops,
    this.overrideShadows,
    this.opticalFallbackDecoration,
    this.child,
  });

  /// 高对比度模式下的填充不透明度补偿
  static const double highContrastAlphaBoost = 0.18;

  static Color _boostAlpha(Color c, double delta) {
    if (delta <= 0) return c;
    return c.withValues(alpha: (c.a + delta).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final glass = tokens.glass;
    final content = child ?? const SizedBox.shrink();

    // 1. 光学画册 / 未启用：零 BackdropFilter，直接退化
    if (tokens.style == ThemeStyle.opticalGallery || !glass.enabled) {
      final fallback = opticalFallbackDecoration;
      if (fallback == null) {
        if (padding == null) return content;
        return Padding(padding: padding!, child: content);
      }
      return Container(
        decoration: fallback,
        padding: padding,
        child: content,
      );
    }

    // 2. 液态玻璃：判定是否允许真模糊（禁嵌套 / 高对比自动降级 / T0 恒无模糊）
    final highContrast = MediaQuery.highContrastOf(context);
    final hasBlurAncestor = GlassBlurScope.hasBlurAncestorOf(context);
    final sigma = overrideBlurSigma ?? glass.blurSigmaFor(tier);
    final useBlur = tier != GlassTier.cardOptical &&
        enableBlur &&
        sigma > 0 &&
        !hasBlurAncestor &&
        !highContrast;

    final boost = highContrast ? highContrastAlphaBoost : 0.0;

    // 3. 填充与边框
    final borderColor = overrideBorderColor ??
        (hovered ? tokens.borderCardHover : tokens.borderSubtle);

    final Decoration fillDecoration;
    if (overrideFill != null) {
      fillDecoration = BoxDecoration(
        color: _boostAlpha(overrideFill!, boost),
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
      );
    } else if (tier == GlassTier.cardOptical) {
      fillDecoration = BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
        gradient: LinearGradient(
          begin: GlassMaterialTokens.cardGradientBegin,
          end: GlassMaterialTokens.cardGradientEnd,
          colors: [
            _boostAlpha(glass.cardFillStart, boost),
            _boostAlpha(glass.cardFillEnd, boost),
          ],
        ),
      );
    } else {
      var fill = glass.fillFor(tier);
      if (hovered) {
        // 悬停提亮：叠加极淡高光
        fill = Color.alphaBlend(
          tokens.isDark ? const Color(0x0FFFFFFF) : const Color(0x40FFFFFF),
          fill,
        );
      }
      fill = _boostAlpha(fill, boost);
      fillDecoration = BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
      );
    }

    final shadows =
        overrideShadows ?? glass.shadowFor(tier, hovered: hovered);
    final rimColors = overrideRimColors ?? glass.rimColors;
    final rimStops = overrideRimStops ?? glass.rimStops;

    // 4. 顶沿 0%→42% 柔和 sheen + 前景镜面棱边
    Widget body = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _boostAlpha(glass.sheenColor, boost),
            glass.sheenColor.withValues(alpha: 0.0),
            glass.sheenColor.withValues(alpha: 0.0),
          ],
          stops: [0.0, glass.sheenStop, 1.0],
        ),
      ),
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: content,
      ),
    );
    body = CustomPaint(
      foregroundPainter: SpecularRimPainter(
        borderRadius: borderRadius,
        rimColors: rimColors,
        rimStops: rimStops,
        rimWidth: glass.rimWidth,
        outlineColor: glass.outerOutlineColor,
        outlineWidth: glass.outerOutlineWidth,
      ),
      child: body,
    );

    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: useBlur
            ? BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                  tileMode: TileMode.clamp,
                ),
                child: GlassBlurScope(
                  hasBlurAncestor: true,
                  child: DecoratedBox(
                    decoration: fillDecoration,
                    child: body,
                  ),
                ),
              )
            : DecoratedBox(
                decoration: fillDecoration,
                child: body,
              ),
      ),
    );

    return useBlur ? RepaintBoundary(child: surface) : surface;
  }
}

/// 悬浮交互胶囊（T2 玻璃，全圆角）：封装 Hover 提亮、按压 0.97 / 110ms 缩放回弹
/// 与最小 44dp 触控热区；光学画册下自动退化为普通可点击容器。
class GlassPill extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final double? height;
  final double minHeight;
  final bool enableBlur;
  final Color? overrideFill;
  final Color? overrideBorderColor;
  final double? overrideBlurSigma;
  final List<Color>? overrideRimColors;
  final List<double>? overrideRimStops;
  final List<BoxShadow>? overrideShadows;
  final Decoration? opticalFallbackDecoration;
  final String? semanticLabel;

  const GlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.borderRadius,
    this.height,
    this.minHeight = FilmVaultSpacing.minTouch,
    this.enableBlur = true,
    this.overrideFill,
    this.overrideBorderColor,
    this.overrideBlurSigma,
    this.overrideRimColors,
    this.overrideRimStops,
    this.overrideShadows,
    this.opticalFallbackDecoration,
    this.semanticLabel,
  });

  @override
  State<GlassPill> createState() => _GlassPillState();
}

class _GlassPillState extends State<GlassPill> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final radius =
        widget.borderRadius ?? BorderRadius.circular(tokens.glass.radiusPill);
    final interactive = widget.onTap != null;
    final effectiveHeight = widget.height == null
        ? null
        : math.max(widget.height!, widget.minHeight);

    final surface = GlassSurface(
      tier: GlassTier.pill,
      borderRadius: radius,
      padding: widget.padding,
      hovered: _hovered,
      enableBlur: widget.enableBlur,
      overrideFill: widget.overrideFill,
      overrideBlurSigma: widget.overrideBlurSigma,
      overrideBorderColor: widget.overrideBorderColor,
      overrideRimColors: widget.overrideRimColors,
      overrideRimStops: widget.overrideRimStops,
      overrideShadows: widget.overrideShadows,
      opticalFallbackDecoration: widget.opticalFallbackDecoration,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: widget.minHeight,
          minWidth: widget.minHeight,
        ),
        child: SizedBox(
          height: effectiveHeight,
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: widget.child,
          ),
        ),
      ),
    );

    Widget result = AnimatedScale(
      scale: liquid && _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: surface,
    );

    if (interactive) {
      result = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: result,
        ),
      );
    }

    if (widget.semanticLabel != null) {
      result = Semantics(
        button: interactive,
        label: widget.semanticLabel,
        child: result,
      );
    }
    return result;
  }
}
