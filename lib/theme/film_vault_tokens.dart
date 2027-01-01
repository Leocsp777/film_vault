import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'theme_style.dart';

export 'theme_style.dart';

/// 玻璃材质分层（严格按模糊预算分层，禁止嵌套模糊）。
enum GlassTier {
  /// T0 轻量化光学伪玻璃（卡片 / 内嵌控件）：零实时模糊
  cardOptical,

  /// T1 悬浮导航壳层（侧栏 / 导览轨 / 检视栏 / 移动 Dock）：blur σ=20
  chrome,

  /// T2 悬浮交互胶囊（搜索框 / 分段筛选轨 / 灯箱 HUD）：blur σ=18
  pill,

  /// T3 模态浮窗 / 抽屉 / 菜单：blur σ=26
  modal,
}

/// 静态冷银盐底衬的单处径向光斑参数。
class GlassAmbientSpot {
  /// 圆心（相对画布宽高的比例，0..1）
  final Offset center;

  /// 半径系数：以「圆心到最远角距离」为基准的比例（对齐 CSS radial-gradient circle 语义）
  final double radiusFactor;

  /// 光斑色（不透明，实际 alpha 由 [opacity] 控制）
  final Color color;

  /// 峰值不透明度（0..1）
  final double opacity;

  const GlassAmbientSpot({
    required this.center,
    required this.radiusFactor,
    required this.color,
    required this.opacity,
  });

  GlassAmbientSpot copyWith({
    Offset? center,
    double? radiusFactor,
    Color? color,
    double? opacity,
  }) {
    return GlassAmbientSpot(
      center: center ?? this.center,
      radiusFactor: radiusFactor ?? this.radiusFactor,
      color: color ?? this.color,
      opacity: opacity ?? this.opacity,
    );
  }

  static GlassAmbientSpot lerp(GlassAmbientSpot a, GlassAmbientSpot b, double t) {
    return GlassAmbientSpot(
      center: Offset.lerp(a.center, b.center, t) ?? b.center,
      radiusFactor: lerpDouble(a.radiusFactor, b.radiusFactor, t) ?? b.radiusFactor,
      color: Color.lerp(a.color, b.color, t) ?? b.color,
      opacity: lerpDouble(a.opacity, b.opacity, t) ?? b.opacity,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassAmbientSpot &&
            other.center == center &&
            other.radiusFactor == radiusFactor &&
            other.color == color &&
            other.opacity == opacity;
  }

  @override
  int get hashCode => Object.hash(center, radiusFactor, color, opacity);
}

/// Apple Liquid Glass 材质参数（唯一权威来源，随 [FilmVaultTokens.glass] 注入）。
///
/// 光学画册（Optical Gallery）下使用 [GlassMaterialTokens.disabled]，
/// 所有模糊为 0、光斑为空，保证零回归。
class GlassMaterialTokens {
  /// 是否启用液态玻璃材质（Optical 为 false）
  final bool enabled;

  // ---------------------------------------------------------------------------
  // 4 档填充（T0 为 155° 线性渐变起止色；T1/T2/T3 为玻璃主体填充色）
  // ---------------------------------------------------------------------------

  final Color cardFillStart;
  final Color cardFillEnd;
  final Color chromeFill;
  final Color pillFill;
  final Color modalFill;

  // ---------------------------------------------------------------------------
  // 4 档模糊 sigma（T0 恒为 0）
  // ---------------------------------------------------------------------------

  final double blurSigmaCard;
  final double blurSigmaChrome;
  final double blurSigmaPill;
  final double blurSigmaModal;

  // ---------------------------------------------------------------------------
  // 135° 方向性镜面棱边高光（1px 渐变描边）与浅色外暗廓
  // ---------------------------------------------------------------------------

  final Color rimStart;
  final Color rimMid;
  final Color rimEnd;
  final double rimMidStop;
  final double rimWidth;

  /// 浅色玻璃外圈 0.5px~1px 冷暗轮廓 rgba(15,23,42,.08)；深色为透明
  final Color outerOutlineColor;
  final double outerOutlineWidth;

  // ---------------------------------------------------------------------------
  // 顶沿 0%→42% 柔和内柔光（sheen）
  // ---------------------------------------------------------------------------

  final Color sheenColor;
  final double sheenStop;

  // ---------------------------------------------------------------------------
  // 静态冷银盐 3 光斑（Optical / 禁用时为空列表）
  // ---------------------------------------------------------------------------

  final List<GlassAmbientSpot> ambientSpots;

  // ---------------------------------------------------------------------------
  // 同心圆角阶梯与壳层内缩
  // ---------------------------------------------------------------------------

  final double radiusModal;
  final double radiusShell;
  final double radiusCard;
  final double radiusControl;
  final double radiusBadge;
  final double radiusNavItem;
  final double radiusPill;
  final double shellInset;

  // ---------------------------------------------------------------------------
  // 阴影（接触线 + 弥散浮影；inset 高光由棱边与 sheen 层承担）
  // ---------------------------------------------------------------------------

  final List<BoxShadow> cardShadow;
  final List<BoxShadow> cardHoverShadow;
  final List<BoxShadow> shellShadow;
  final List<BoxShadow> capsuleShadow;
  final List<BoxShadow> modalShadow;

  const GlassMaterialTokens({
    required this.enabled,
    required this.cardFillStart,
    required this.cardFillEnd,
    required this.chromeFill,
    required this.pillFill,
    required this.modalFill,
    required this.blurSigmaCard,
    required this.blurSigmaChrome,
    required this.blurSigmaPill,
    required this.blurSigmaModal,
    required this.rimStart,
    required this.rimMid,
    required this.rimEnd,
    required this.rimMidStop,
    required this.rimWidth,
    required this.outerOutlineColor,
    required this.outerOutlineWidth,
    required this.sheenColor,
    required this.sheenStop,
    required this.ambientSpots,
    required this.radiusModal,
    required this.radiusShell,
    required this.radiusCard,
    required this.radiusControl,
    required this.radiusBadge,
    required this.radiusNavItem,
    required this.radiusPill,
    required this.shellInset,
    required this.cardShadow,
    required this.cardHoverShadow,
    required this.shellShadow,
    required this.capsuleShadow,
    required this.modalShadow,
  });

  /// T0 卡片伪玻璃渐变方向：CSS `linear-gradient(155deg, ...)`
  static const Alignment cardGradientBegin = Alignment(-0.4226, -0.9063);
  static const Alignment cardGradientEnd = Alignment(0.4226, 0.9063);

  /// 光学画册（禁用液态玻璃）参数：零模糊、零光斑、沿用既有圆角。
  static const GlassMaterialTokens disabled = GlassMaterialTokens(
    enabled: false,
    cardFillStart: Color(0x00FFFFFF),
    cardFillEnd: Color(0x00FFFFFF),
    chromeFill: Color(0x00000000),
    pillFill: Color(0x00000000),
    modalFill: Color(0x00000000),
    blurSigmaCard: 0,
    blurSigmaChrome: 0,
    blurSigmaPill: 0,
    blurSigmaModal: 0,
    rimStart: Color(0x00FFFFFF),
    rimMid: Color(0x00FFFFFF),
    rimEnd: Color(0x00FFFFFF),
    rimMidStop: 0.5,
    rimWidth: 0,
    outerOutlineColor: Color(0x00000000),
    outerOutlineWidth: 0,
    sheenColor: Color(0x00FFFFFF),
    sheenStop: 0.42,
    ambientSpots: [],
    radiusModal: 20,
    radiusShell: 0,
    radiusCard: 14,
    radiusControl: 10,
    radiusBadge: 6,
    radiusNavItem: 10,
    radiusPill: 999,
    shellInset: 0,
    cardShadow: [],
    cardHoverShadow: [],
    shellShadow: [],
    capsuleShadow: [],
    modalShadow: [],
  );

  /// Liquid Glass · 浅色（严格对齐 filmvault (1).html 与最新浅色截图真值）。
  static const GlassMaterialTokens liquidLight = GlassMaterialTokens(
    enabled: true,
    // --glass-card: rgba(255, 255, 255, 0.76)
    cardFillStart: Color(0xCCFFFFFF),
    cardFillEnd: Color(0xBCFFFFFF),
    // --glass-sidebar: rgba(255, 255, 255, 0.68) / --glass-control: rgba(255, 255, 255, 0.64)
    chromeFill: Color(0xADFFFFFF),
    pillFill: Color(0xA3FFFFFF),
    modalFill: Color(0xE0FFFFFF),
    blurSigmaCard: 0,
    blurSigmaChrome: 24,
    blurSigmaPill: 18,
    blurSigmaModal: 28,
    // 135° 镜面高光棱边：顶部高透白光 → 中段隐去 → 右下柔和反光
    rimStart: Color(0xF5FFFFFF),
    rimMid: Color(0x2EFFFFFF),
    rimEnd: Color(0x8AFFFFFF),
    rimMidStop: 0.46,
    rimWidth: 1.0,
    // --glass-card-border: rgba(15, 23, 42, 0.065)
    outerOutlineColor: Color(0x110F172A),
    outerOutlineWidth: 0.75,
    // inset 0 1px 0 rgba(255,255,255,0.9)
    sheenColor: Color(0x75FFFFFF),
    sheenStop: 0.40,
    // 环境光学背景光斑（HTML --bg-orb-1 / 2 / 3）
    ambientSpots: [
      GlassAmbientSpot(
        center: Offset(0.14, 0.12),
        radiusFactor: 0.56,
        color: Color(0xFF007AFF),
        opacity: 0.085,
      ),
      GlassAmbientSpot(
        center: Offset(0.88, 0.10),
        radiusFactor: 0.52,
        color: Color(0xFFFFC478),
        opacity: 0.11,
      ),
      GlassAmbientSpot(
        center: Offset(0.52, 0.94),
        radiusFactor: 0.58,
        color: Color(0xFF8CB9FF),
        opacity: 0.09,
      ),
    ],
    radiusModal: 26,
    radiusShell: 22,
    radiusCard: 19,
    radiusControl: 12,
    radiusBadge: 8,
    radiusNavItem: 11,
    radiusPill: 999,
    shellInset: 12,
    cardShadow: [
      BoxShadow(color: Color(0x0C0F172A), offset: Offset(0, 2), blurRadius: 10, spreadRadius: -2),
      BoxShadow(color: Color(0x080F172A), offset: Offset(0, 1), blurRadius: 2),
    ],
    cardHoverShadow: [
      BoxShadow(color: Color(0x170F172A), offset: Offset(0, 12), blurRadius: 28, spreadRadius: -8),
      BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 3), blurRadius: 8, spreadRadius: -2),
    ],
    shellShadow: [
      BoxShadow(color: Color(0x120F172A), offset: Offset(0, 12), blurRadius: 36, spreadRadius: -8),
      BoxShadow(color: Color(0x080F172A), offset: Offset(0, 2), blurRadius: 8),
    ],
    capsuleShadow: [
      BoxShadow(color: Color(0x120F172A), offset: Offset(0, 6), blurRadius: 20, spreadRadius: -6),
      BoxShadow(color: Color(0x080F172A), offset: Offset(0, 1), blurRadius: 3),
    ],
    modalShadow: [
      BoxShadow(color: Color(0x380F172A), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -12),
      BoxShadow(color: Color(0x120F172A), offset: Offset(0, 6), blurRadius: 18),
    ],
  );

  /// Liquid Glass · 深色（严格对齐 filmvault (1).html 与最新深色截图真值）。
  static const GlassMaterialTokens liquidDark = GlassMaterialTokens(
    enabled: true,
    // --glass-card: rgba(24, 28, 38, 0.72)
    cardFillStart: Color(0xC2181C26),
    cardFillEnd: Color(0xB0151923),
    // --glass-sidebar: rgba(22, 26, 35, 0.72) / --glass-control: rgba(26, 31, 42, 0.72)
    chromeFill: Color(0xB8161A23),
    pillFill: Color(0xB81A1F2A),
    modalFill: Color(0xEB161A24),
    blurSigmaCard: 0,
    blurSigmaChrome: 24,
    blurSigmaPill: 18,
    blurSigmaModal: 28,
    // 135° 镜面高光棱边
    rimStart: Color(0x3DFFFFFF),
    rimMid: Color(0x0DFFFFFF),
    rimEnd: Color(0x1FFFFFFF),
    rimMidStop: 0.48,
    rimWidth: 1.0,
    // --glass-card-border: rgba(255, 255, 255, 0.085)
    outerOutlineColor: Color(0x16FFFFFF),
    outerOutlineWidth: 0.5,
    sheenColor: Color(0x14FFFFFF),
    sheenStop: 0.40,
    // 深色环境光学背景光斑（HTML --bg-orb-1 / 2 / 3）
    ambientSpots: [
      GlassAmbientSpot(
        center: Offset(0.14, 0.12),
        radiusFactor: 0.56,
        color: Color(0xFF1E6EFF),
        opacity: 0.11,
      ),
      GlassAmbientSpot(
        center: Offset(0.88, 0.10),
        radiusFactor: 0.52,
        color: Color(0xFFD9822B),
        opacity: 0.075,
      ),
      GlassAmbientSpot(
        center: Offset(0.52, 0.94),
        radiusFactor: 0.58,
        color: Color(0xFF38BDF8),
        opacity: 0.065,
      ),
    ],
    radiusModal: 26,
    radiusShell: 22,
    radiusCard: 19,
    radiusControl: 12,
    radiusBadge: 8,
    radiusNavItem: 11,
    radiusPill: 999,
    shellInset: 12,
    cardShadow: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 16, spreadRadius: -4),
    ],
    cardHoverShadow: [
      BoxShadow(color: Color(0x99000000), offset: Offset(0, 16), blurRadius: 32, spreadRadius: -8),
    ],
    shellShadow: [
      BoxShadow(color: Color(0x8C000000), offset: Offset(0, 18), blurRadius: 42, spreadRadius: -10),
    ],
    capsuleShadow: [
      BoxShadow(color: Color(0x70000000), offset: Offset(0, 8), blurRadius: 24, spreadRadius: -8),
    ],
    modalShadow: [
      BoxShadow(color: Color(0xB8000000), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -12),
    ],
  );

  /// 135° 镜面棱边三段色
  List<Color> get rimColors => [rimStart, rimMid, rimEnd];

  /// 135° 镜面棱边三段 stops
  List<double> get rimStops => [0.0, rimMidStop, 1.0];

  /// 指定层级的模糊 sigma（T0 恒为 0）
  double blurSigmaFor(GlassTier tier) {
    switch (tier) {
      case GlassTier.cardOptical:
        return blurSigmaCard;
      case GlassTier.chrome:
        return blurSigmaChrome;
      case GlassTier.pill:
        return blurSigmaPill;
      case GlassTier.modal:
        return blurSigmaModal;
    }
  }

  /// 指定层级的默认填充色（T0 返回渐变止色，供无模糊降级使用）
  Color fillFor(GlassTier tier) {
    switch (tier) {
      case GlassTier.cardOptical:
        return cardFillEnd;
      case GlassTier.chrome:
        return chromeFill;
      case GlassTier.pill:
        return pillFill;
      case GlassTier.modal:
        return modalFill;
    }
  }

  /// 指定层级的浮影
  List<BoxShadow> shadowFor(GlassTier tier, {bool hovered = false}) {
    switch (tier) {
      case GlassTier.cardOptical:
        return hovered ? cardHoverShadow : cardShadow;
      case GlassTier.chrome:
        return shellShadow;
      case GlassTier.pill:
        return capsuleShadow;
      case GlassTier.modal:
        return modalShadow;
    }
  }

  GlassMaterialTokens copyWith({
    bool? enabled,
    Color? cardFillStart,
    Color? cardFillEnd,
    Color? chromeFill,
    Color? pillFill,
    Color? modalFill,
    double? blurSigmaCard,
    double? blurSigmaChrome,
    double? blurSigmaPill,
    double? blurSigmaModal,
    Color? rimStart,
    Color? rimMid,
    Color? rimEnd,
    double? rimMidStop,
    double? rimWidth,
    Color? outerOutlineColor,
    double? outerOutlineWidth,
    Color? sheenColor,
    double? sheenStop,
    List<GlassAmbientSpot>? ambientSpots,
    double? radiusModal,
    double? radiusShell,
    double? radiusCard,
    double? radiusControl,
    double? radiusBadge,
    double? radiusNavItem,
    double? radiusPill,
    double? shellInset,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? cardHoverShadow,
    List<BoxShadow>? shellShadow,
    List<BoxShadow>? capsuleShadow,
    List<BoxShadow>? modalShadow,
  }) {
    return GlassMaterialTokens(
      enabled: enabled ?? this.enabled,
      cardFillStart: cardFillStart ?? this.cardFillStart,
      cardFillEnd: cardFillEnd ?? this.cardFillEnd,
      chromeFill: chromeFill ?? this.chromeFill,
      pillFill: pillFill ?? this.pillFill,
      modalFill: modalFill ?? this.modalFill,
      blurSigmaCard: blurSigmaCard ?? this.blurSigmaCard,
      blurSigmaChrome: blurSigmaChrome ?? this.blurSigmaChrome,
      blurSigmaPill: blurSigmaPill ?? this.blurSigmaPill,
      blurSigmaModal: blurSigmaModal ?? this.blurSigmaModal,
      rimStart: rimStart ?? this.rimStart,
      rimMid: rimMid ?? this.rimMid,
      rimEnd: rimEnd ?? this.rimEnd,
      rimMidStop: rimMidStop ?? this.rimMidStop,
      rimWidth: rimWidth ?? this.rimWidth,
      outerOutlineColor: outerOutlineColor ?? this.outerOutlineColor,
      outerOutlineWidth: outerOutlineWidth ?? this.outerOutlineWidth,
      sheenColor: sheenColor ?? this.sheenColor,
      sheenStop: sheenStop ?? this.sheenStop,
      ambientSpots: ambientSpots ?? this.ambientSpots,
      radiusModal: radiusModal ?? this.radiusModal,
      radiusShell: radiusShell ?? this.radiusShell,
      radiusCard: radiusCard ?? this.radiusCard,
      radiusControl: radiusControl ?? this.radiusControl,
      radiusBadge: radiusBadge ?? this.radiusBadge,
      radiusNavItem: radiusNavItem ?? this.radiusNavItem,
      radiusPill: radiusPill ?? this.radiusPill,
      shellInset: shellInset ?? this.shellInset,
      cardShadow: cardShadow ?? this.cardShadow,
      cardHoverShadow: cardHoverShadow ?? this.cardHoverShadow,
      shellShadow: shellShadow ?? this.shellShadow,
      capsuleShadow: capsuleShadow ?? this.capsuleShadow,
      modalShadow: modalShadow ?? this.modalShadow,
    );
  }

  static GlassMaterialTokens lerp(GlassMaterialTokens a, GlassMaterialTokens b, double t) {
    if (identical(a, b)) return a;
    Color c(Color x, Color y) => Color.lerp(x, y, t) ?? y;
    double d(double x, double y) => lerpDouble(x, y, t) ?? y;
    List<BoxShadow> s(List<BoxShadow> x, List<BoxShadow> y) =>
        BoxShadow.lerpList(x, y, t) ?? y;
    final List<GlassAmbientSpot> spots;
    if (a.ambientSpots.length == b.ambientSpots.length) {
      spots = [
        for (var i = 0; i < a.ambientSpots.length; i++)
          GlassAmbientSpot.lerp(a.ambientSpots[i], b.ambientSpots[i], t),
      ];
    } else {
      spots = t < 0.5 ? a.ambientSpots : b.ambientSpots;
    }
    return GlassMaterialTokens(
      enabled: t < 0.5 ? a.enabled : b.enabled,
      cardFillStart: c(a.cardFillStart, b.cardFillStart),
      cardFillEnd: c(a.cardFillEnd, b.cardFillEnd),
      chromeFill: c(a.chromeFill, b.chromeFill),
      pillFill: c(a.pillFill, b.pillFill),
      modalFill: c(a.modalFill, b.modalFill),
      blurSigmaCard: d(a.blurSigmaCard, b.blurSigmaCard),
      blurSigmaChrome: d(a.blurSigmaChrome, b.blurSigmaChrome),
      blurSigmaPill: d(a.blurSigmaPill, b.blurSigmaPill),
      blurSigmaModal: d(a.blurSigmaModal, b.blurSigmaModal),
      rimStart: c(a.rimStart, b.rimStart),
      rimMid: c(a.rimMid, b.rimMid),
      rimEnd: c(a.rimEnd, b.rimEnd),
      rimMidStop: d(a.rimMidStop, b.rimMidStop),
      rimWidth: d(a.rimWidth, b.rimWidth),
      outerOutlineColor: c(a.outerOutlineColor, b.outerOutlineColor),
      outerOutlineWidth: d(a.outerOutlineWidth, b.outerOutlineWidth),
      sheenColor: c(a.sheenColor, b.sheenColor),
      sheenStop: d(a.sheenStop, b.sheenStop),
      ambientSpots: spots,
      radiusModal: d(a.radiusModal, b.radiusModal),
      radiusShell: d(a.radiusShell, b.radiusShell),
      radiusCard: d(a.radiusCard, b.radiusCard),
      radiusControl: d(a.radiusControl, b.radiusControl),
      radiusBadge: d(a.radiusBadge, b.radiusBadge),
      radiusNavItem: d(a.radiusNavItem, b.radiusNavItem),
      radiusPill: d(a.radiusPill, b.radiusPill),
      shellInset: d(a.shellInset, b.shellInset),
      cardShadow: s(a.cardShadow, b.cardShadow),
      cardHoverShadow: s(a.cardHoverShadow, b.cardHoverShadow),
      shellShadow: s(a.shellShadow, b.shellShadow),
      capsuleShadow: s(a.capsuleShadow, b.capsuleShadow),
      modalShadow: s(a.modalShadow, b.modalShadow),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassMaterialTokens &&
            other.enabled == enabled &&
            other.cardFillStart == cardFillStart &&
            other.cardFillEnd == cardFillEnd &&
            other.chromeFill == chromeFill &&
            other.pillFill == pillFill &&
            other.modalFill == modalFill &&
            other.blurSigmaCard == blurSigmaCard &&
            other.blurSigmaChrome == blurSigmaChrome &&
            other.blurSigmaPill == blurSigmaPill &&
            other.blurSigmaModal == blurSigmaModal &&
            other.rimStart == rimStart &&
            other.rimMid == rimMid &&
            other.rimEnd == rimEnd &&
            other.rimMidStop == rimMidStop &&
            other.rimWidth == rimWidth &&
            other.outerOutlineColor == outerOutlineColor &&
            other.outerOutlineWidth == outerOutlineWidth &&
            other.sheenColor == sheenColor &&
            other.sheenStop == sheenStop &&
            _listEquals(other.ambientSpots, ambientSpots) &&
            other.radiusModal == radiusModal &&
            other.radiusShell == radiusShell &&
            other.radiusCard == radiusCard &&
            other.radiusControl == radiusControl &&
            other.radiusBadge == radiusBadge &&
            other.radiusNavItem == radiusNavItem &&
            other.radiusPill == radiusPill &&
            other.shellInset == shellInset &&
            _listEquals(other.cardShadow, cardShadow) &&
            _listEquals(other.cardHoverShadow, cardHoverShadow) &&
            _listEquals(other.shellShadow, shellShadow) &&
            _listEquals(other.capsuleShadow, capsuleShadow) &&
            _listEquals(other.modalShadow, modalShadow);
  }

  @override
  int get hashCode => Object.hashAll([
        enabled,
        cardFillStart,
        cardFillEnd,
        chromeFill,
        pillFill,
        modalFill,
        blurSigmaCard,
        blurSigmaChrome,
        blurSigmaPill,
        blurSigmaModal,
        rimStart,
        rimMid,
        rimEnd,
        rimMidStop,
        rimWidth,
        outerOutlineColor,
        outerOutlineWidth,
        sheenColor,
        sheenStop,
        Object.hashAll(ambientSpots),
        radiusModal,
        radiusShell,
        radiusCard,
        radiusControl,
        radiusBadge,
        radiusNavItem,
        radiusPill,
        shellInset,
        Object.hashAll(cardShadow),
        Object.hashAll(cardHoverShadow),
        Object.hashAll(shellShadow),
        Object.hashAll(capsuleShadow),
        Object.hashAll(modalShadow),
      ]);

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// FilmVault「光学画册 · 策展印样台」全局 Design Token。
///
/// 标准 [ThemeExtension]，随 `AppTheme.lightTheme` / `AppTheme.darkTheme`
/// 注入 `ThemeData.extensions`，通过 [FilmVaultTokens.of] 读取。
/// 旧版暗房暖金/琥珀色板已彻底弃用，本文件为唯一权威色值来源。
/// 新增 Apple Liquid Glass 风格通过 [style] 与 [glass] 扩展，默认保持光学画册零回归。
class FilmVaultTokens extends ThemeExtension<FilmVaultTokens> {
  final bool isDark;

  /// 当前界面风格（默认 [ThemeStyle.opticalGallery]）
  final ThemeStyle style;

  /// 液态玻璃材质参数（光学画册下为 [GlassMaterialTokens.disabled]）
  final GlassMaterialTokens glass;

  // ---------------------------------------------------------------------------
  // 画布与表面
  // ---------------------------------------------------------------------------

  /// 页面画布底色：Light #F6F5F2 / Dark #121316
  final Color bgCanvas;

  /// 侧栏 / 导览轨底色：Light #EFECE6 / Dark #17191E
  final Color bgSidebar;

  /// 卡片 / 面板底色：Light #FFFFFF / Dark #1C1F26
  final Color bgSurface;

  /// 表面 Hover 提亮：Light #FFFFFF / Dark #232731
  final Color bgSurfaceHover;

  /// 抬升表面（弹窗 / 浮层 / 分段选中块）：Light #FFFFFF / Dark #242832
  final Color bgSurfaceElevated;

  /// 低对比凹槽（搜索框 kbd、分段轨道）：Light #ECEAE4 / Dark #22262F
  final Color bgSurfaceSubtle;

  /// 遮罩：Light rgba(18,19,22,0.36) / Dark rgba(0,0,0,0.64)
  final Color bgScrim;

  // ---------------------------------------------------------------------------
  // 描边与高光
  // ---------------------------------------------------------------------------

  /// 发丝描边：Light rgba(20,21,24,0.08) / Dark rgba(255,255,255,0.08)
  final Color borderSubtle;

  /// 默认描边：Light rgba(20,21,24,0.15) / Dark rgba(255,255,255,0.15)
  final Color borderDefault;

  /// 卡片 Hover 描边：Light rgba(20,21,24,0.15) / Dark rgba(255,255,255,0.16)
  final Color borderCardHover;

  /// 顶部微高光（Dark）：rgba(255,255,255,0.06)；Light 为透明
  final Color highlightTopEdge;

  // ---------------------------------------------------------------------------
  // 文本
  // ---------------------------------------------------------------------------

  /// Light #141518 / Dark #F2F4F8
  final Color textPrimary;

  /// Light #575B66 / Dark #A0A7B8
  final Color textSecondary;

  /// Light #8A8F9C / Dark #6C7385
  final Color textTertiary;

  // ---------------------------------------------------------------------------
  // 主交互（光学钴蓝）
  // ---------------------------------------------------------------------------

  /// 主按钮 / 选中强调底色：Light #2454D6 / Dark #2E61E6
  final Color accentBg;

  /// 主按钮 Hover：Light #1D46B8 / Dark #3F72F5
  final Color accentBgHover;

  /// 浅底上的强调文字色：Light #2454D6 / Dark #7AA5FF
  final Color accentText;

  /// 浅强调底：Light rgba(36,84,214,0.10) / Dark rgba(122,165,255,0.14)
  final Color accentSoft;

  /// 强调底上的前景色：#FFFFFF
  final Color textOnAccent;

  // ---------------------------------------------------------------------------
  // 两态解耦语义色（前景 / 浅底）
  // ---------------------------------------------------------------------------

  /// 拍摄中：Light #15803D / Dark #4ADE80
  final Color statusShooting;
  final Color statusShootingBg;

  /// 已冲洗：Light #2454D6 / Dark #7AA5FF
  final Color statusDeveloped;
  final Color statusDevelopedBg;

  /// 危险删除：Light #C81E1E / Dark #F87171
  final Color danger;
  final Color dangerBg;

  // ---------------------------------------------------------------------------
  // 胶片乳剂色码（仅用于片盒卡色条与胶卷库品牌点）
  // ---------------------------------------------------------------------------

  final Color emulsionKodak;
  final Color emulsionFuji;
  final Color emulsionBw;
  final Color emulsionCinema;
  final Color emulsionLomo;
  final Color emulsionDefault;

  // ---------------------------------------------------------------------------
  // 阴影（Light 柔和扩散；Dark 禁用黑影）
  // ---------------------------------------------------------------------------

  final List<BoxShadow> cardShadow;
  final List<BoxShadow> cardHoverShadow;
  final List<BoxShadow> modalShadow;

  const FilmVaultTokens({
    required this.isDark,
    required this.bgCanvas,
    required this.bgSidebar,
    required this.bgSurface,
    required this.bgSurfaceHover,
    required this.bgSurfaceElevated,
    required this.bgSurfaceSubtle,
    required this.bgScrim,
    required this.borderSubtle,
    required this.borderDefault,
    required this.borderCardHover,
    required this.highlightTopEdge,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accentBg,
    required this.accentBgHover,
    required this.accentText,
    required this.accentSoft,
    required this.textOnAccent,
    required this.statusShooting,
    required this.statusShootingBg,
    required this.statusDeveloped,
    required this.statusDevelopedBg,
    required this.danger,
    required this.dangerBg,
    required this.emulsionKodak,
    required this.emulsionFuji,
    required this.emulsionBw,
    required this.emulsionCinema,
    required this.emulsionLomo,
    required this.emulsionDefault,
    required this.cardShadow,
    required this.cardHoverShadow,
    required this.modalShadow,
    this.style = ThemeStyle.opticalGallery,
    this.glass = GlassMaterialTokens.disabled,
  });

  // ---------------------------------------------------------------------------
  // 看图灯箱 4 档画布背景常量
  // ---------------------------------------------------------------------------

  /// 暗墨（默认）
  static const Color lightboxInk = Color(0xFF0F1013);

  /// 18% 灰
  static const Color lightboxGray18 = Color(0xFF2C2E33);

  /// 纯黑
  static const Color lightboxPureBlack = Color(0xFF000000);

  /// 纸白
  static const Color lightboxPaperWhite = Color(0xFFF3F2EE);

  /// 4 档灯箱画布背景（顺序即切换顺序，首项为默认）
  static const List<({String label, Color color})> lightboxBackdrops = [
    (label: '暗墨', color: lightboxInk),
    (label: '18% 灰', color: lightboxGray18),
    (label: '纯黑', color: lightboxPureBlack),
    (label: '纸白', color: lightboxPaperWhite),
  ];

  // ---------------------------------------------------------------------------
  // Light / Dark 双主题实例
  // ---------------------------------------------------------------------------

  static const FilmVaultTokens light = FilmVaultTokens(
    isDark: false,
    bgCanvas: Color(0xFFF6F5F2),
    bgSidebar: Color(0xFFEFECE6),
    bgSurface: Color(0xFFFFFFFF),
    bgSurfaceHover: Color(0xFFFFFFFF),
    bgSurfaceElevated: Color(0xFFFFFFFF),
    bgSurfaceSubtle: Color(0xFFECEAE4),
    bgScrim: Color(0x5C121316), // rgba(18,19,22,0.36)
    borderSubtle: Color(0x14141518), // rgba(20,21,24,0.08)
    borderDefault: Color(0x26141518), // rgba(20,21,24,0.15)
    borderCardHover: Color(0x26141518), // rgba(20,21,24,0.15)
    highlightTopEdge: Color(0x00141518),
    textPrimary: Color(0xFF141518),
    textSecondary: Color(0xFF575B66),
    textTertiary: Color(0xFF8A8F9C),
    accentBg: Color(0xFF2454D6),
    accentBgHover: Color(0xFF1D46B8),
    accentText: Color(0xFF2454D6),
    accentSoft: Color(0x1A2454D6), // rgba(36,84,214,0.10)
    textOnAccent: Color(0xFFFFFFFF),
    statusShooting: Color(0xFF15803D),
    statusShootingBg: Color(0x1A15803D), // rgba(21,128,61,0.10)
    statusDeveloped: Color(0xFF2454D6),
    statusDevelopedBg: Color(0x1A2454D6), // rgba(36,84,214,0.10)
    danger: Color(0xFFC81E1E),
    dangerBg: Color(0x14C81E1E), // rgba(200,30,30,0.08)
    emulsionKodak: Color(0xFFE09F1F),
    emulsionFuji: Color(0xFF1E8E5A),
    emulsionBw: Color(0xFF525866),
    emulsionCinema: Color(0xFFD94826),
    emulsionLomo: Color(0xFF7C3AED),
    emulsionDefault: Color(0xFF8A8F9C),
    cardShadow: [
      BoxShadow(color: Color(0x0A141518), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x08141518), offset: Offset(0, 4), blurRadius: 12),
    ],
    cardHoverShadow: [
      BoxShadow(color: Color(0x14141518), offset: Offset(0, 6), blurRadius: 20),
    ],
    modalShadow: [
      BoxShadow(color: Color(0x2E141518), offset: Offset(0, 20), blurRadius: 56),
    ],
  );

  static const FilmVaultTokens dark = FilmVaultTokens(
    isDark: true,
    bgCanvas: Color(0xFF121316),
    bgSidebar: Color(0xFF17191E),
    bgSurface: Color(0xFF1C1F26),
    bgSurfaceHover: Color(0xFF232731),
    bgSurfaceElevated: Color(0xFF242832),
    bgSurfaceSubtle: Color(0xFF22262F),
    bgScrim: Color(0xA3000000), // rgba(0,0,0,0.64)
    borderSubtle: Color(0x14FFFFFF), // rgba(255,255,255,0.08)
    borderDefault: Color(0x26FFFFFF), // rgba(255,255,255,0.15)
    borderCardHover: Color(0x29FFFFFF), // rgba(255,255,255,0.16)
    highlightTopEdge: Color(0x0FFFFFFF), // rgba(255,255,255,0.06)
    textPrimary: Color(0xFFF2F4F8),
    textSecondary: Color(0xFFA0A7B8),
    textTertiary: Color(0xFF6C7385),
    accentBg: Color(0xFF2E61E6),
    accentBgHover: Color(0xFF3F72F5),
    accentText: Color(0xFF7AA5FF),
    accentSoft: Color(0x247AA5FF), // rgba(122,165,255,0.14)
    textOnAccent: Color(0xFFFFFFFF),
    statusShooting: Color(0xFF4ADE80),
    statusShootingBg: Color(0x244ADE80), // rgba(74,222,128,0.14)
    statusDeveloped: Color(0xFF7AA5FF),
    statusDevelopedBg: Color(0x247AA5FF), // rgba(122,165,255,0.14)
    danger: Color(0xFFF87171),
    dangerBg: Color(0x24F87171), // rgba(248,113,113,0.14)
    emulsionKodak: Color(0xFFE09F1F),
    emulsionFuji: Color(0xFF1E8E5A),
    emulsionBw: Color(0xFF9CA3AF),
    emulsionCinema: Color(0xFFD94826),
    emulsionLomo: Color(0xFF7C3AED),
    emulsionDefault: Color(0xFF8A8F9C),
    cardShadow: [],
    cardHoverShadow: [],
    modalShadow: [
      BoxShadow(color: Color(0x8C000000), offset: Offset(0, 24), blurRadius: 64),
    ],
  );

  // ---------------------------------------------------------------------------
  // Apple Liquid Glass 双主题实例（色板 / 光斑 / 棱边 / 圆角严格对齐 HTML 真值）
  // ---------------------------------------------------------------------------

  /// 液态玻璃 · 浅色（严格对齐 filmvault (1).html 与最新浅色截图真值）
  static const FilmVaultTokens liquidGlassLight = FilmVaultTokens(
    isDark: false,
    style: ThemeStyle.liquidGlass,
    glass: GlassMaterialTokens.liquidLight,
    bgCanvas: Color(0xFFF3F5F8),
    bgSidebar: Color(0xADFFFFFF),
    bgSurface: Color(0xC2FFFFFF),
    bgSurfaceHover: Color(0xEBFFFFFF),
    bgSurfaceElevated: Color(0xE6FFFFFF),
    bgSurfaceSubtle: Color(0x0E0F172A),
    bgScrim: Color(0x470F172A), // rgba(15,23,42,0.28)
    borderSubtle: Color(0x140F172A), // rgba(15,23,42,0.08)
    borderDefault: Color(0x110F172A), // rgba(15,23,42,0.065)
    borderCardHover: Color(0x1F0F172A), // rgba(15,23,42,0.12)
    highlightTopEdge: Color(0xE6FFFFFF), // rgba(255,255,255,0.90)
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF5B6475),
    textTertiary: Color(0xFF8A93A5),
    accentBg: Color(0xFF007AFF),
    accentBgHover: Color(0xFF0062D6),
    accentText: Color(0xFF007AFF),
    accentSoft: Color(0x1F007AFF),
    textOnAccent: Color(0xFFFFFFFF),
    // 暖琥珀「拍摄中」& 清雅翠绿「已冲洗」（1:1 对齐 HTML 与截图）
    statusShooting: Color(0xFFB45309),
    statusShootingBg: Color(0x1CF59E0B), // rgba(245,158,11,0.11)
    statusDeveloped: Color(0xFF047857),
    statusDevelopedBg: Color(0x1C10B981), // rgba(16,185,129,0.11)
    danger: Color(0xFFDC2626),
    dangerBg: Color(0x1AEF4444),
    emulsionKodak: Color(0xFFCA8A04),
    emulsionFuji: Color(0xFF1E8E5A),
    emulsionBw: Color(0xFF64748B),
    emulsionCinema: Color(0xFFD97706),
    emulsionLomo: Color(0xFF7C3AED),
    emulsionDefault: Color(0xFF6B7280),
    cardShadow: [
      BoxShadow(color: Color(0x0C0F172A), offset: Offset(0, 2), blurRadius: 10, spreadRadius: -2),
      BoxShadow(color: Color(0x080F172A), offset: Offset(0, 1), blurRadius: 2),
    ],
    cardHoverShadow: [
      BoxShadow(color: Color(0x170F172A), offset: Offset(0, 12), blurRadius: 28, spreadRadius: -8),
      BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 3), blurRadius: 8, spreadRadius: -2),
    ],
    modalShadow: [
      BoxShadow(color: Color(0x380F172A), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -12),
      BoxShadow(color: Color(0x120F172A), offset: Offset(0, 6), blurRadius: 18),
    ],
  );

  /// 液态玻璃 · 深色（严格对齐 filmvault (1).html 与最新深色截图真值）
  static const FilmVaultTokens liquidGlassDark = FilmVaultTokens(
    isDark: true,
    style: ThemeStyle.liquidGlass,
    glass: GlassMaterialTokens.liquidDark,
    bgCanvas: Color(0xFF0B0D12),
    bgSidebar: Color(0xB8161A23),
    bgSurface: Color(0xB8181C26),
    bgSurfaceHover: Color(0xE01F2430),
    bgSurfaceElevated: Color(0xEB1C212C),
    bgSurfaceSubtle: Color(0x11FFFFFF), // rgba(255,255,255,0.065)
    bgScrim: Color(0x9E000000), // rgba(0,0,0,0.62)
    borderSubtle: Color(0x14FFFFFF), // rgba(255,255,255,0.08)
    borderDefault: Color(0x16FFFFFF), // rgba(255,255,255,0.085)
    borderCardHover: Color(0x29FFFFFF), // rgba(255,255,255,0.16)
    highlightTopEdge: Color(0x24FFFFFF),
    textPrimary: Color(0xFFF3F5F9),
    textSecondary: Color(0xFF9CA6B8),
    textTertiary: Color(0xFF6C7689),
    accentBg: Color(0xFF0A84FF),
    accentBgHover: Color(0xFF2E96FF),
    accentText: Color(0xFF60A5FA),
    accentSoft: Color(0x260A84FF),
    textOnAccent: Color(0xFFFFFFFF),
    // 暖金琥珀「拍摄中」& 清透翠绿「已冲洗」（1:1 对齐深色截图与 HTML）
    statusShooting: Color(0xFFFBBF24),
    statusShootingBg: Color(0x26F59E0B), // rgba(245,158,11,0.15)
    statusDeveloped: Color(0xFF34D399),
    statusDevelopedBg: Color(0x2610B981), // rgba(16,185,129,0.15)
    danger: Color(0xFFF87171),
    dangerBg: Color(0x24EF4444),
    emulsionKodak: Color(0xFFCA8A04),
    emulsionFuji: Color(0xFF26A66B),
    emulsionBw: Color(0xFF64748B),
    emulsionCinema: Color(0xFFD97706),
    emulsionLomo: Color(0xFF7C3AED),
    emulsionDefault: Color(0xFF6B7280),
    cardShadow: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 16, spreadRadius: -4),
    ],
    cardHoverShadow: [
      BoxShadow(color: Color(0x99000000), offset: Offset(0, 16), blurRadius: 32, spreadRadius: -8),
    ],
    modalShadow: [
      BoxShadow(color: Color(0xB8000000), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -12),
    ],
  );

  /// 按界面风格与亮度解析唯一 Token 实例（光学画册直接返回既有静态单例）。
  static FilmVaultTokens resolve(ThemeStyle style, Brightness brightness) {
    if (style == ThemeStyle.opticalGallery) {
      return brightness == Brightness.dark ? dark : light;
    }
    return brightness == Brightness.dark ? liquidGlassDark : liquidGlassLight;
  }

  /// 当前是否为启用的液态玻璃风格。
  bool get isLiquidGlass =>
      style == ThemeStyle.liquidGlass && glass.enabled;

  /// 优先从当前 Theme 的 [ThemeExtension] 读取；未注册时按亮度回退到静态实例
  static FilmVaultTokens of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<FilmVaultTokens>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  // ---------------------------------------------------------------------------
  // 乳剂色码工具方法
  // ---------------------------------------------------------------------------

  static const List<String> _lomoKeys = ['lomo', 'lomography'];

  static const List<String> _cinemaKeys = [
    'vision3',
    'vision 3',
    'cinestill',
    'amber',
    '5203',
    '5213',
    '5207',
    '5219',
    '250d',
    '500t',
    '200t',
    '50d',
  ];

  static const List<String> _bwKeys = [
    'ilford',
    'hp5',
    'fp4',
    'delta',
    'sfx',
    'xp2',
    'ortho',
    'pan f',
    'pan 100',
    'pan 400',
    'tri-x',
    't-max',
    'tmax',
    'acros',
    'neopan',
    'kentmere',
    'fomapan',
    'bergger',
    'rollei',
    'retro',
    'double-x',
    'lucky shd',
    'black & white',
    'black and white',
    '黑白',
    '银盐',
  ];

  static const List<String> _fujiKeys = [
    'fuji',
    'provia',
    'velvia',
    'superia',
    'c200',
  ];

  static const List<String> _kodakKeys = [
    'kodak',
    'portra',
    'gold',
    'ultramax',
    'colorplus',
    'ektar',
    'ektachrome',
    'pro image',
  ];

  static bool _containsAny(String lower, List<String> keys) {
    for (final k in keys) {
      if (lower.contains(k)) return true;
    }
    return false;
  }

  /// 乳剂分类标签（仅用于片盒卡色条与胶卷库品牌点）
  String emulsionLabel(String stockName) {
    final lower = stockName.trim().toLowerCase();
    if (lower.isEmpty) return '默认';
    if (_containsAny(lower, _lomoKeys)) return 'Lomo';
    if (_containsAny(lower, _cinemaKeys)) return '电影卷';
    if (_containsAny(lower, _bwKeys)) return '黑白银盐';
    if (_containsAny(lower, _fujiKeys)) return 'Fuji';
    if (_containsAny(lower, _kodakKeys)) return 'Kodak';
    return '默认';
  }

  /// 根据胶卷型号返回对应乳剂色码
  Color emulsionColor(String stockName) {
    switch (emulsionLabel(stockName)) {
      case 'Lomo':
        return emulsionLomo;
      case '电影卷':
        return emulsionCinema;
      case '黑白银盐':
        return emulsionBw;
      case 'Fuji':
        return emulsionFuji;
      case 'Kodak':
        return emulsionKodak;
      default:
        return emulsionDefault;
    }
  }

  /// 光学片盒封套乳剂染色配色（严格对齐 filmvault (1).html `EMULSION_STYLES` 与浅/深截图真值）。
  ({
    Color dot,
    Color bar,
    Color label,
    Color bgStart,
    Color bgEnd,
    Color watermark,
  }) emulsionSleevePalette(String stockName) {
    final kind = emulsionLabel(stockName);
    if (!isLiquidGlass) {
      // Optical Gallery：保持克制画册实色底，仅叠加轻量乳剂色标与水印
      final c = emulsionColor(stockName);
      final bg = isDark ? const Color(0xFF181B22) : const Color(0xFFEFECE6);
      return (
        dot: c,
        bar: c,
        label: isDark ? const Color(0xD6F4F4F6) : const Color(0xC718181B),
        bgStart: bg,
        bgEnd: bg,
        watermark: c.withValues(alpha: isDark ? 0.14 : 0.10),
      );
    }
    switch (kind) {
      case '电影卷':
        return isDark
            ? (
                dot: const Color(0xFFD97706),
                bar: const Color(0xFFD97706),
                label: const Color(0xFFFBBF24),
                bgStart: const Color(0xFF252019),
                bgEnd: const Color(0xFF1C1814),
                watermark: const Color(0x17FBBF24), // rgba(251,191,36,0.09)
              )
            : (
                dot: const Color(0xFFD97706),
                bar: const Color(0xFFD97706),
                label: const Color(0xFFB45309),
                bgStart: const Color(0xFFFBF6EE),
                bgEnd: const Color(0xFFF4ECDF),
                watermark: const Color(0x16B45309), // rgba(180,83,9,0.085)
              );
      case '黑白银盐':
        return isDark
            ? (
                dot: const Color(0xFF64748B),
                bar: const Color(0xFF64748B),
                label: const Color(0xFFCBD5E1),
                bgStart: const Color(0xFF1E2128),
                bgEnd: const Color(0xFF16191F),
                watermark: const Color(0x16CBD5E1), // rgba(203,213,225,0.085)
              )
            : (
                dot: const Color(0xFF64748B),
                bar: const Color(0xFF64748B),
                label: const Color(0xFF475569),
                bgStart: const Color(0xFFF4F5F7),
                bgEnd: const Color(0xFFEAECEF),
                watermark: const Color(0x16475569), // rgba(71,85,105,0.085)
              );
      case 'Lomo':
        return isDark
            ? (
                dot: const Color(0xFF7C3AED),
                bar: const Color(0xFF7C3AED),
                label: const Color(0xFFC4B5FD),
                bgStart: const Color(0xFF211D2B),
                bgEnd: const Color(0xFF181521),
                watermark: const Color(0x16C4B5FD), // rgba(196,181,253,0.085)
              )
            : (
                dot: const Color(0xFF7C3AED),
                bar: const Color(0xFF7C3AED),
                label: const Color(0xFF6D28D9),
                bgStart: const Color(0xFFF6F3FB),
                bgEnd: const Color(0xFFEEEAF7),
                watermark: const Color(0x146D28D9), // rgba(109,40,217,0.08)
              );
      case 'Kodak':
        return isDark
            ? (
                dot: const Color(0xFFCA8A04),
                bar: const Color(0xFFEAB308),
                label: const Color(0xFFFDE047),
                bgStart: const Color(0xFF262216),
                bgEnd: const Color(0xFF1D1A12),
                watermark: const Color(0x16FDE047), // rgba(253,224,71,0.085)
              )
            : (
                dot: const Color(0xFFCA8A04),
                bar: const Color(0xFFEAB308),
                label: const Color(0xFFA16207),
                bgStart: const Color(0xFFFCF8EC),
                bgEnd: const Color(0xFFF6EED9),
                watermark: const Color(0x16A16207), // rgba(161,98,7,0.085)
              );
      case 'Fuji':
        return isDark
            ? (
                dot: const Color(0xFF26A66B),
                bar: const Color(0xFF26A66B),
                label: const Color(0xFF6EE7B7),
                bgStart: const Color(0xFF16231D),
                bgEnd: const Color(0xFF111C17),
                watermark: const Color(0x166EE7B7),
              )
            : (
                dot: const Color(0xFF1E8E5A),
                bar: const Color(0xFF1E8E5A),
                label: const Color(0xFF15803D),
                bgStart: const Color(0xFFF2FAF5),
                bgEnd: const Color(0xFFE6F4EC),
                watermark: const Color(0x1615803D),
              );
      default:
        return isDark
            ? (
                dot: const Color(0xFF6B7280),
                bar: const Color(0xFF94A3B8),
                label: const Color(0xFF94A3B8),
                bgStart: const Color(0xFF1D2129),
                bgEnd: const Color(0xFF151820),
                watermark: const Color(0x1694A3B8), // rgba(148,163,184,0.085)
              )
            : (
                dot: const Color(0xFF6B7280),
                bar: const Color(0xFF94A3B8),
                label: const Color(0xFF4B5563),
                bgStart: const Color(0xFFF3F5F8),
                bgEnd: const Color(0xFFE9EDF2),
                watermark: const Color(0x1464748B), // rgba(100,116,139,0.08)
              );
    }
  }

  // ---------------------------------------------------------------------------
  // 表面层次工具
  // ---------------------------------------------------------------------------

  /// 卡片 / 面板表面装饰：
  /// - Light：bgSurface + borderSubtle + 柔和扩散阴影（Hover 抬升阴影与描边）
  /// - Dark：禁用黑影，改用 1px 边框提亮 + 顶部微高光 + Hover 背景提亮至 #232731
  BoxDecoration cardDecoration({
    bool hovered = false,
    double? radius,
    bool elevated = false,
  }) {
    // Liquid Glass：T0 轻量化光学伪玻璃（零实时模糊，155° 渐变 + 边框 + 浮影）
    if (isLiquidGlass) {
      final r = radius ?? glass.radiusCard;
      final borderRadius = BorderRadius.circular(r);
      final borderColor = hovered ? borderCardHover : borderSubtle;
      if (elevated) {
        return BoxDecoration(
          color: bgSurfaceElevated,
          borderRadius: borderRadius,
          border: Border.all(color: borderColor, width: 1),
          boxShadow: glass.modalShadow,
        );
      }
      return BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
        gradient: LinearGradient(
          begin: GlassMaterialTokens.cardGradientBegin,
          end: GlassMaterialTokens.cardGradientEnd,
          colors: [glass.cardFillStart, glass.cardFillEnd],
        ),
        boxShadow: hovered ? glass.cardHoverShadow : glass.cardShadow,
      );
    }
    // 光学画册：原实现 100% 保留
    final resolvedRadius = radius ?? FilmVaultRadii.rMd;
    final borderRadius = BorderRadius.circular(resolvedRadius);
    final base = elevated
        ? bgSurfaceElevated
        : (hovered && isDark ? bgSurfaceHover : bgSurface);
    final borderColor = hovered ? borderCardHover : borderSubtle;
    if (isDark) {
      final topTint = Color.alphaBlend(highlightTopEdge, base);
      return BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topTint, base, base],
          stops: const [0.0, 0.035, 1.0],
        ),
      );
    }
    return BoxDecoration(
      color: base,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor, width: 1),
      boxShadow: hovered ? cardHoverShadow : cardShadow,
    );
  }

  @override
  FilmVaultTokens copyWith({
    bool? isDark,
    ThemeStyle? style,
    GlassMaterialTokens? glass,
    Color? bgCanvas,
    Color? bgSidebar,
    Color? bgSurface,
    Color? bgSurfaceHover,
    Color? bgSurfaceElevated,
    Color? bgSurfaceSubtle,
    Color? bgScrim,
    Color? borderSubtle,
    Color? borderDefault,
    Color? borderCardHover,
    Color? highlightTopEdge,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accentBg,
    Color? accentBgHover,
    Color? accentText,
    Color? accentSoft,
    Color? textOnAccent,
    Color? statusShooting,
    Color? statusShootingBg,
    Color? statusDeveloped,
    Color? statusDevelopedBg,
    Color? danger,
    Color? dangerBg,
    Color? emulsionKodak,
    Color? emulsionFuji,
    Color? emulsionBw,
    Color? emulsionCinema,
    Color? emulsionLomo,
    Color? emulsionDefault,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? cardHoverShadow,
    List<BoxShadow>? modalShadow,
  }) {
    return FilmVaultTokens(
      isDark: isDark ?? this.isDark,
      style: style ?? this.style,
      glass: glass ?? this.glass,
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSidebar: bgSidebar ?? this.bgSidebar,
      bgSurface: bgSurface ?? this.bgSurface,
      bgSurfaceHover: bgSurfaceHover ?? this.bgSurfaceHover,
      bgSurfaceElevated: bgSurfaceElevated ?? this.bgSurfaceElevated,
      bgSurfaceSubtle: bgSurfaceSubtle ?? this.bgSurfaceSubtle,
      bgScrim: bgScrim ?? this.bgScrim,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderDefault: borderDefault ?? this.borderDefault,
      borderCardHover: borderCardHover ?? this.borderCardHover,
      highlightTopEdge: highlightTopEdge ?? this.highlightTopEdge,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accentBg: accentBg ?? this.accentBg,
      accentBgHover: accentBgHover ?? this.accentBgHover,
      accentText: accentText ?? this.accentText,
      accentSoft: accentSoft ?? this.accentSoft,
      textOnAccent: textOnAccent ?? this.textOnAccent,
      statusShooting: statusShooting ?? this.statusShooting,
      statusShootingBg: statusShootingBg ?? this.statusShootingBg,
      statusDeveloped: statusDeveloped ?? this.statusDeveloped,
      statusDevelopedBg: statusDevelopedBg ?? this.statusDevelopedBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      emulsionKodak: emulsionKodak ?? this.emulsionKodak,
      emulsionFuji: emulsionFuji ?? this.emulsionFuji,
      emulsionBw: emulsionBw ?? this.emulsionBw,
      emulsionCinema: emulsionCinema ?? this.emulsionCinema,
      emulsionLomo: emulsionLomo ?? this.emulsionLomo,
      emulsionDefault: emulsionDefault ?? this.emulsionDefault,
      cardShadow: cardShadow ?? this.cardShadow,
      cardHoverShadow: cardHoverShadow ?? this.cardHoverShadow,
      modalShadow: modalShadow ?? this.modalShadow,
    );
  }

  @override
  FilmVaultTokens lerp(ThemeExtension<FilmVaultTokens>? other, double t) {
    if (other is! FilmVaultTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t) ?? b;
    List<BoxShadow> s(List<BoxShadow> a, List<BoxShadow> b) =>
        BoxShadow.lerpList(a, b, t) ?? b;
    return FilmVaultTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      style: t < 0.5 ? style : other.style,
      glass: GlassMaterialTokens.lerp(glass, other.glass, t),
      bgCanvas: c(bgCanvas, other.bgCanvas),
      bgSidebar: c(bgSidebar, other.bgSidebar),
      bgSurface: c(bgSurface, other.bgSurface),
      bgSurfaceHover: c(bgSurfaceHover, other.bgSurfaceHover),
      bgSurfaceElevated: c(bgSurfaceElevated, other.bgSurfaceElevated),
      bgSurfaceSubtle: c(bgSurfaceSubtle, other.bgSurfaceSubtle),
      bgScrim: c(bgScrim, other.bgScrim),
      borderSubtle: c(borderSubtle, other.borderSubtle),
      borderDefault: c(borderDefault, other.borderDefault),
      borderCardHover: c(borderCardHover, other.borderCardHover),
      highlightTopEdge: c(highlightTopEdge, other.highlightTopEdge),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      accentBg: c(accentBg, other.accentBg),
      accentBgHover: c(accentBgHover, other.accentBgHover),
      accentText: c(accentText, other.accentText),
      accentSoft: c(accentSoft, other.accentSoft),
      textOnAccent: c(textOnAccent, other.textOnAccent),
      statusShooting: c(statusShooting, other.statusShooting),
      statusShootingBg: c(statusShootingBg, other.statusShootingBg),
      statusDeveloped: c(statusDeveloped, other.statusDeveloped),
      statusDevelopedBg: c(statusDevelopedBg, other.statusDevelopedBg),
      danger: c(danger, other.danger),
      dangerBg: c(dangerBg, other.dangerBg),
      emulsionKodak: c(emulsionKodak, other.emulsionKodak),
      emulsionFuji: c(emulsionFuji, other.emulsionFuji),
      emulsionBw: c(emulsionBw, other.emulsionBw),
      emulsionCinema: c(emulsionCinema, other.emulsionCinema),
      emulsionLomo: c(emulsionLomo, other.emulsionLomo),
      emulsionDefault: c(emulsionDefault, other.emulsionDefault),
      cardShadow: s(cardShadow, other.cardShadow),
      cardHoverShadow: s(cardHoverShadow, other.cardHoverShadow),
      modalShadow: s(modalShadow, other.modalShadow),
    );
  }
}

/// 5 档圆角阶梯：6 / 10 / 14 / 20 / 999
class FilmVaultRadii {
  const FilmVaultRadii._();

  static const double rXs = 6.0;
  static const double rSm = 10.0;
  static const double rMd = 14.0;
  static const double rLg = 20.0;
  static const double rFull = 999.0;

  static const BorderRadius xsAll = BorderRadius.all(Radius.circular(rXs));
  static const BorderRadius smAll = BorderRadius.all(Radius.circular(rSm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(rMd));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(rLg));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(rFull));
}

/// 4dp 基准间距与触控热区
class FilmVaultSpacing {
  const FilmVaultSpacing._();

  static const double x4 = 4.0;
  static const double x8 = 8.0;
  static const double x12 = 12.0;
  static const double x16 = 16.0;
  static const double x20 = 20.0;
  static const double x24 = 24.0;
  static const double x32 = 32.0;

  /// 移动端最小触控热区
  static const double minTouch = 44.0;
}

/// 4 档响应式壳层尺寸常量
class FilmVaultBreakpoints {
  const FilmVaultBreakpoints._();

  /// Wide Desktop（>=1440）：左固定侧栏 232
  static const double wideDesktopMin = 1440.0;

  /// Desktop（1024–1439）：左固定侧栏 220
  static const double desktopMin = 1024.0;

  /// Tablet（600–1023）：左导览轨 72
  static const double tabletMin = 600.0;

  static const double sidebarWideWidth = 232.0;
  static const double sidebarDesktopWidth = 220.0;
  static const double railWidth = 72.0;

  /// 移动端底部导航高度（不含 SafeArea）
  static const double mobileTabBarHeight = 60.0;
}

/// 排版字阶：与原型 HTML（filmvault.html）1:1 对齐的字体体系
///
/// - 无衬线主字体 [sansFamily]：内嵌 Inter（对应 HTML `--font-sans` 首位），中文缺字回退
///   到各平台系统原生字体（macOS/iOS SF Pro + PingFang SC、Windows 微软雅黑、Android/Linux Noto CJK）；
/// - 等宽主字体 [monoFamily]：内嵌 JetBrains Mono（对应 HTML `--font-mono` 首位），回退到
///   SF Mono / Menlo / Consolas 等真实清晰等宽字体，彻底告别粗黑机械回退；
/// - 全站数值开启 [tabularFigures]，等宽字重保持轻盈（常规 w400 / 强调 w500–w600，绝不无差别粗黑）。
class FilmVaultType {
  const FilmVaultType._();

  /// 无衬线主字体（assets/fonts/Inter-*.ttf）
  static const String sansFamily = 'Inter';

  /// 无衬线回退链：系统原生 SF Pro / PingFang SC → Windows 微软雅黑 → Android/Linux Noto CJK
  static const List<String> sansFallback = [
    'SF Pro Text',
    'SF Pro Display',
    'PingFang SC',
    'Hiragino Sans GB',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
    'Roboto',
    'sans-serif',
  ];

  /// 等宽主字体（assets/fonts/JetBrainsMono-*.ttf）
  static const String monoFamily = 'JetBrains Mono';

  /// 等宽回退链：优先各平台真实清晰等宽字体，末尾补齐原生 CJK 回退，
  /// 确保混排中文标签（电影卷 / 黑白银盐 / 默认 / 卷 / 张底片）在全平台均不缺字或回退为粗黑字体。
  static const List<String> monoFallback = [
    'SF Mono',
    'Menlo',
    'Consolas',
    'Roboto Mono',
    'PingFang SC',
    'Hiragino Sans GB',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
    'monospace',
  ];

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// displayTitle：Desktop 24 / Mobile 20，w700
  static TextStyle displayTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: desktop ? 24.0 : 20.0,
        fontWeight: FontWeight.w700,
        height: desktop ? 32.0 / 24.0 : 28.0 / 20.0,
        letterSpacing: -0.4,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// pageTitle：Desktop 15 / Mobile 16，w700（对齐 HTML 页面主标题 h1 15px bold tracking-tight）
  static TextStyle pageTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: desktop ? 15.0 : 16.0,
        fontWeight: FontWeight.w700,
        height: desktop ? 22.0 / 15.0 : 24.0 / 16.0,
        letterSpacing: -0.3,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// sectionTitle：15，w700（对齐 HTML 分组/弹窗标题 15px bold）
  static TextStyle sectionTitle({Color? color}) => TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 15.0,
        fontWeight: FontWeight.w700,
        height: 22.0 / 15.0,
        letterSpacing: -0.1,
        color: color,
      );

  /// cardTitle：Desktop 14.5 / Mobile 15，w700，行高 20（对齐 HTML 卡片主标题 14.5px bold / 1.32）
  static TextStyle cardTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: desktop ? 14.5 : 15.0,
        fontWeight: FontWeight.w700,
        height: desktop ? 20.0 / 14.5 : 20.0 / 15.0,
        letterSpacing: -0.17,
        color: color,
      );

  /// body：Desktop 13.5 / Mobile 14，w400
  static TextStyle body({required bool desktop, Color? color}) => TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: desktop ? 13.5 : 14.0,
        fontWeight: FontWeight.w400,
        height: desktop ? 20.0 / 13.5 : 21.0 / 14.0,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// caption：12.5，w500
  static TextStyle caption({Color? color}) => TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        height: 18.0 / 12.5,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// 搜索框输入 / 提示专用：12.5（移动 13.5），w400，紧凑对称行高 + even 行距分布。
  ///
  /// 行高取 1.25（12.5 → 15.625px）：光标清瘦（与 HTML `line-height: 1` 的输入光标比例一致），
  /// 且 even 行距分布让 PingFang SC（CJK）与 Inter（Latin）字形视觉中线都严格落在行盒中心
  /// （偏差 < 0.25px），配合 [searchStrut] 彻底消除中文提示偏下问题。
  static TextStyle searchInput({required bool compact, Color? color}) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: compact ? 13.5 : 12.5,
        fontWeight: FontWeight.w400,
        height: 1.25,
        leadingDistribution: TextLeadingDistribution.even,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// 搜索框 TextField 的强制行盒（与 [searchInput] 同源，避免 EditableText 自动派生 strut 偏差）
  static StrutStyle searchStrut({required bool compact}) => StrutStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: sansFallback,
        fontSize: compact ? 13.5 : 12.5,
        height: 1.25,
        leadingDistribution: TextLeadingDistribution.even,
        forceStrutHeight: true,
      );

  /// microMono：11，w400（对齐 HTML `.font-mono-tech` 常规等宽数字），等宽
  static TextStyle microMono({Color? color, double letterSpacing = 0.3}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontFamilyFallback: monoFallback,
        fontSize: 11.0,
        fontWeight: FontWeight.w400,
        height: 15.0 / 11.0,
        letterSpacing: letterSpacing,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// 通用等宽样式（帧号 / 日期 / 路径 / 计数），默认 w500 轻盈强调
  static TextStyle mono({
    double fontSize = 12.0,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? height,
    double letterSpacing = 0.2,
  }) =>
      TextStyle(
        fontFamily: monoFamily,
        fontFamilyFallback: monoFallback,
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
        fontFeatures: tabularFigures,
      );
}
