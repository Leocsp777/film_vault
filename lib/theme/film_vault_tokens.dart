import 'package:flutter/material.dart';

/// FilmVault「光学画册 · 策展印样台」全局 Design Token。
///
/// 标准 [ThemeExtension]，随 `AppTheme.lightTheme` / `AppTheme.darkTheme`
/// 注入 `ThemeData.extensions`，通过 [FilmVaultTokens.of] 读取。
/// 旧版暗房暖金/琥珀色板已彻底弃用，本文件为唯一权威色值来源。
class FilmVaultTokens extends ThemeExtension<FilmVaultTokens> {
  final bool isDark;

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
  // 四态解耦语义色（前景 / 浅底）
  // ---------------------------------------------------------------------------

  /// 拍摄中：Light #15803D / Dark #4ADE80
  final Color statusShooting;
  final Color statusShootingBg;

  /// 已冲洗：Light #2454D6 / Dark #7AA5FF
  final Color statusDeveloped;
  final Color statusDevelopedBg;

  /// 已归档：Light #575B66 / Dark #9CA3AF
  final Color statusArchived;
  final Color statusArchivedBg;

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
    required this.statusArchived,
    required this.statusArchivedBg,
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
    statusArchived: Color(0xFF575B66),
    statusArchivedBg: Color(0x1A575B66), // rgba(87,91,102,0.10)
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
    statusArchived: Color(0xFF9CA3AF),
    statusArchivedBg: Color(0x249CA3AF), // rgba(156,163,175,0.14)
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

  // ---------------------------------------------------------------------------
  // 表面层次工具
  // ---------------------------------------------------------------------------

  /// 卡片 / 面板表面装饰：
  /// - Light：bgSurface + borderSubtle + 柔和扩散阴影（Hover 抬升阴影与描边）
  /// - Dark：禁用黑影，改用 1px 边框提亮 + 顶部微高光 + Hover 背景提亮至 #232731
  BoxDecoration cardDecoration({
    bool hovered = false,
    double radius = FilmVaultRadii.rMd,
    bool elevated = false,
  }) {
    final borderRadius = BorderRadius.circular(radius);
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
    Color? statusArchived,
    Color? statusArchivedBg,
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
      statusArchived: statusArchived ?? this.statusArchived,
      statusArchivedBg: statusArchivedBg ?? this.statusArchivedBg,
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
      statusArchived: c(statusArchived, other.statusArchived),
      statusArchivedBg: c(statusArchivedBg, other.statusArchivedBg),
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

/// 排版字阶：平台原生无衬线 + 等宽数字（全站数值开启 tabularFigures）
class FilmVaultType {
  const FilmVaultType._();

  static const String monoFamily = 'monospace';
  static const List<String> monoFallback = [
    'SF Mono',
    'JetBrains Mono',
    'Consolas',
    'Menlo',
    'Roboto Mono',
  ];
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// displayTitle：Desktop 24 / Mobile 20，w700
  static TextStyle displayTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontSize: desktop ? 24.0 : 20.0,
        fontWeight: FontWeight.w700,
        height: desktop ? 32.0 / 24.0 : 28.0 / 20.0,
        letterSpacing: -0.4,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// pageTitle：Desktop 19 / Mobile 18，w600
  static TextStyle pageTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontSize: desktop ? 19.0 : 18.0,
        fontWeight: FontWeight.w600,
        height: desktop ? 26.0 / 19.0 : 24.0 / 18.0,
        letterSpacing: -0.2,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// sectionTitle：15.5，w600
  static TextStyle sectionTitle({Color? color}) => TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        height: 22.0 / 15.5,
        letterSpacing: -0.1,
        color: color,
      );

  /// cardTitle：Desktop 14.5 / Mobile 15，w600
  static TextStyle cardTitle({required bool desktop, Color? color}) =>
      TextStyle(
        fontSize: desktop ? 14.5 : 15.0,
        fontWeight: FontWeight.w600,
        height: desktop ? 20.0 / 14.5 : 20.0 / 15.0,
        color: color,
      );

  /// body：Desktop 13.5 / Mobile 14，w400
  static TextStyle body({required bool desktop, Color? color}) => TextStyle(
        fontSize: desktop ? 13.5 : 14.0,
        fontWeight: FontWeight.w400,
        height: desktop ? 20.0 / 13.5 : 21.0 / 14.0,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// caption：12.5，w500
  static TextStyle caption({Color? color}) => TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        height: 18.0 / 12.5,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// microMono：11，w500，等宽
  static TextStyle microMono({Color? color, double letterSpacing = 0.3}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontFamilyFallback: monoFallback,
        fontSize: 11.0,
        fontWeight: FontWeight.w500,
        height: 15.0 / 11.0,
        letterSpacing: letterSpacing,
        color: color,
        fontFeatures: tabularFigures,
      );

  /// 通用等宽样式（帧号 / 日期 / 路径 / 计数）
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
