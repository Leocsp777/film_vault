import 'package:flutter/material.dart';
import 'app_tokens.dart';

export 'app_tokens.dart';

/// 主题感知语义色板（零色偏中性灰阶 + 语义色）
class AppColors {
  final bool isDark;

  /// 画布底色（surfaceCanvas）
  final Color bg;

  /// 面板 / 卡片底色（surfacePanel）
  final Color surface;

  /// 抬升面板 / 弹窗底色
  final Color surfaceElevated;

  /// 凹槽底色（recessed：输入框、凹槽容器）
  final Color surfaceVariant;

  /// 发丝描边（hairline）
  final Color border;

  /// 强描边（选中、外框）
  final Color borderStrong;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// 旧字段名保留，映射到当前主题的 accent
  final Color amberGold;

  /// 主题强调色（Dark #E59A2B / Light #C47A14）
  final Color accent;

  /// 浅底小字高对比强调文字色（Dark #E59A2B / Light #9A5B00）
  final Color accentText;

  /// 强调色底上的前景色（#111112）
  final Color onAccent;

  final Color danger;
  final Color success;
  final Color warning;
  final Color info;

  /// 仅浮层使用的柔和投影
  final BoxShadow shadowFloat;

  // 旧品牌前景文字字段保留（批次 2 存量页面替换前确保 0 编译错误）
  final Color ilfordText;
  final Color portableGreenText;
  final Color fujiGreenText;
  final Color kodakRedText;

  const AppColors({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceVariant,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.amberGold,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.danger,
    required this.success,
    required this.warning,
    required this.info,
    required this.shadowFloat,
    required this.ilfordText,
    required this.portableGreenText,
    required this.fujiGreenText,
    required this.kodakRedText,
  });

  /// 根据胶卷型号返回 6px 分类色点色：
  /// Kodak/默认 = accent；Fuji = success 绿；Ilford = 中性银灰；乐凯 = danger 红。
  Color brandTextColorForStock(String stockName) {
    final lower = stockName.toLowerCase();
    if (lower.contains('fuji') ||
        lower.contains('provia') ||
        lower.contains('velvia') ||
        lower.contains('superia') ||
        lower.contains('c200')) {
      return fujiGreenText;
    }
    if (lower.contains('ilford') ||
        lower.contains('hp5') ||
        lower.contains('fp4') ||
        lower.contains('pan')) {
      return ilfordText;
    }
    if (lower.contains('lucky') || lower.contains('乐凯')) {
      return kodakRedText;
    }
    return accent;
  }
}

class AppTheme {
  // 品牌与强调色（暗色基准；浅色主题通过 AppColors 语义色提供）
  static const Color darkAccent = Color(0xFFE59A2B);
  static const Color lightAccent = Color(0xFFC47A14);

  /// 旧常量名保留，映射到新琥珀强调色
  static const Color amberGold = darkAccent;
  static const Color kodakRed = Color(0xFFE05252);
  static const Color fujiGreen = Color(0xFF3FB96B);
  static const Color ilfordSilver = Color(0xFFA0A0A5);
  static const Color portableGreenDark = Color(0xFF3FB96B);

  // 浅色模式专用高对比度前景文字色
  static const Color lightAccentText = Color(0xFF9A5B00);
  static const Color lightIlfordText = Color(0xFF8A8A90);
  static const Color lightPortableGreenText = Color(0xFF1F8847);
  static const Color lightFujiGreenText = Color(0xFF1F8847);
  static const Color lightKodakRedText = Color(0xFFC93636);

  // 1. 深色模式基准色彩（零色偏中性灰阶 · 暗房）
  static const Color darkBg = Color(0xFF111112);
  static const Color darkSurface = Color(0xFF18181A);
  static const Color darkSurfaceElevated = Color(0xFF202023);
  static const Color darkSurfaceVariant = Color(0xFF0D0D0E);
  static final Color darkBorder = Colors.white.withValues(alpha: 0.08);
  static final Color darkBorderStrong = Colors.white.withValues(alpha: 0.16);
  static const Color textPrimary = Color(0xFFEAEAEA);
  static const Color textSecondary = Color(0xFFA0A0A5);
  static const Color textMuted = Color(0xFF6E6E75);

  // 2. 浅色模式基准色彩（零色偏中性灰阶 · 画廊白）
  static const Color lightBg = Color(0xFFF5F5F4);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFECECEA);
  static final Color lightBorder = Colors.black.withValues(alpha: 0.08);
  static final Color lightBorderStrong = Colors.black.withValues(alpha: 0.16);
  static const Color lightTextPrimary = Color(0xFF18181A);
  static const Color lightTextSecondary = Color(0xFF5A5A60);
  static const Color lightTextMuted = Color(0xFF8A8A90);

  // 3. 语义色
  static const Color onAccent = Color(0xFF111112);
  static const Color darkDanger = Color(0xFFE05252);
  static const Color lightDanger = Color(0xFFC93636);
  static const Color darkSuccess = Color(0xFF3FB96B);
  static const Color lightSuccess = Color(0xFF1F8847);
  static const Color darkWarning = Color(0xFFE09F3E);
  static const Color lightWarning = Color(0xFFB76E00);
  static const Color darkInfo = Color(0xFF5B8DEF);
  static const Color lightInfo = Color(0xFF2F66D0);

  // 4. 浮层投影（仅浮层使用）
  static final BoxShadow darkShadowFloat = BoxShadow(
    offset: const Offset(0, 8),
    blurRadius: 24,
    color: Colors.black.withValues(alpha: 0.48),
  );
  static final BoxShadow lightShadowFloat = BoxShadow(
    offset: const Offset(0, 6),
    blurRadius: 20,
    color: Colors.black.withValues(alpha: 0.08),
  );

  // 上下文感知便捷辅助方法
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) =>
      isDark(context) ? darkBg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurface;

  static Color surfaceElevatedOf(BuildContext context) =>
      isDark(context) ? darkSurfaceElevated : lightSurfaceElevated;

  static Color surfaceVariantOf(BuildContext context) =>
      isDark(context) ? darkSurfaceVariant : lightSurfaceVariant;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;

  static Color borderStrongOf(BuildContext context) =>
      isDark(context) ? darkBorderStrong : lightBorderStrong;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? textPrimary : lightTextPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? textSecondary : lightTextSecondary;

  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? textMuted : lightTextMuted;

  static final AppColors darkColors = AppColors(
    isDark: true,
    bg: darkBg,
    surface: darkSurface,
    surfaceElevated: darkSurfaceElevated,
    surfaceVariant: darkSurfaceVariant,
    border: darkBorder,
    borderStrong: darkBorderStrong,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textMuted: textMuted,
    amberGold: darkAccent,
    accent: darkAccent,
    accentText: darkAccent,
    onAccent: onAccent,
    danger: darkDanger,
    success: darkSuccess,
    warning: darkWarning,
    info: darkInfo,
    shadowFloat: darkShadowFloat,
    ilfordText: ilfordSilver,
    portableGreenText: portableGreenDark,
    fujiGreenText: fujiGreen,
    kodakRedText: kodakRed,
  );

  static final AppColors lightColors = AppColors(
    isDark: false,
    bg: lightBg,
    surface: lightSurface,
    surfaceElevated: lightSurfaceElevated,
    surfaceVariant: lightSurfaceVariant,
    border: lightBorder,
    borderStrong: lightBorderStrong,
    textPrimary: lightTextPrimary,
    textSecondary: lightTextSecondary,
    textMuted: lightTextMuted,
    amberGold: lightAccent,
    accent: lightAccent,
    accentText: lightAccentText,
    onAccent: onAccent,
    danger: lightDanger,
    success: lightSuccess,
    warning: lightWarning,
    info: lightInfo,
    shadowFloat: lightShadowFloat,
    ilfordText: lightIlfordText,
    portableGreenText: lightPortableGreenText,
    fujiGreenText: lightFujiGreenText,
    kodakRedText: lightKodakRedText,
  );

  static AppColors of(BuildContext context) =>
      isDark(context) ? darkColors : lightColors;

  static AppColors colors(BuildContext context) => of(context);

  /// 深色主题配置
  static ThemeData get darkTheme => _buildTheme(darkColors);

  /// 浅色主题配置
  static ThemeData get lightTheme => _buildTheme(lightColors);

  static ThemeData _buildTheme(AppColors c) {
    final brightness = c.isDark ? Brightness.dark : Brightness.light;
    final baseScheme =
        c.isDark ? const ColorScheme.dark() : const ColorScheme.light();
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      borderSide: BorderSide(color: c.border, width: AppStroke.hairline),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      splashFactory: NoSplash.splashFactory,
      scaffoldBackgroundColor: c.bg,
      colorScheme: baseScheme.copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        secondary: c.success,
        onSecondary: c.onAccent,
        error: c.danger,
        onError: c.onAccent,
        surface: c.surface,
        onSurface: c.textPrimary,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: c.textPrimary),
        titleTextStyle: TextStyle(
          color: c.textPrimary,
          fontSize: AppType.lgDesktop,
          fontWeight: AppType.wSemiBold,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: c.border, width: AppStroke.hairline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: c.borderStrong, width: AppStroke.hairline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceVariant,
        hintStyle: TextStyle(color: c.textMuted, fontSize: AppFontSize.body),
        labelStyle: TextStyle(
          color: c.textSecondary,
          fontSize: AppFontSize.body,
        ),
        errorStyle: TextStyle(color: c.danger, fontSize: AppFontSize.caption),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: c.danger, width: AppStroke.hairline),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: c.danger, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          elevation: 0,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: const TextStyle(
            fontSize: AppFontSize.body,
            fontWeight: AppType.wMedium,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          side: BorderSide(color: c.borderStrong, width: AppStroke.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: const TextStyle(
            fontSize: AppFontSize.body,
            fontWeight: AppType.wMedium,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      chipTheme: const ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
        ),
      ),
      scrollbarTheme: const ScrollbarThemeData(
        thickness: WidgetStatePropertyAll<double?>(4.0),
        radius: Radius.circular(2.0),
      ),
    );
  }

  /// 根据胶卷型号名称自动匹配其品牌主色
  static Color getBrandColorForStock(String stockName) {
    final lower = stockName.toLowerCase();
    if (lower.contains('kodak') || lower.contains('portra') || lower.contains('gold') || lower.contains('ultramax') || lower.contains('colorplus') || lower.contains('tri-x')) {
      return amberGold;
    }
    if (lower.contains('fuji') || lower.contains('provia') || lower.contains('velvia') || lower.contains('superia') || lower.contains('c200')) {
      return fujiGreen;
    }
    if (lower.contains('ilford') || lower.contains('hp5') || lower.contains('fp4') || lower.contains('pan')) {
      return ilfordSilver;
    }
    if (lower.contains('lucky') || lower.contains('乐凯')) {
      return kodakRed;
    }
    return amberGold;
  }
}
