import 'package:flutter/material.dart';
import 'app_tokens.dart';

export 'app_tokens.dart';

class AppColors {
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceVariant;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color amberGold;
  final Color accentText;
  final Color ilfordText;
  final Color portableGreenText;
  final Color fujiGreenText;
  final Color kodakRedText;

  const AppColors({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    this.amberGold = AppTheme.amberGold,
    required this.accentText,
    required this.ilfordText,
    required this.portableGreenText,
    required this.fujiGreenText,
    required this.kodakRedText,
  });

  /// 根据当前亮暗主题返回满足 WCAG AA 对比度的胶卷品牌前景文字色
  Color brandTextColorForStock(String stockName) {
    final base = AppTheme.getBrandColorForStock(stockName);
    if (isDark) return base;
    if (base == AppTheme.amberGold) return accentText;
    if (base == AppTheme.ilfordSilver) return ilfordText;
    if (base == AppTheme.fujiGreen) return fujiGreenText;
    if (base == AppTheme.kodakRed) return kodakRedText;
    return accentText;
  }
}

class AppTheme {
  // 品牌胶片色调 (用于色带、填充背景、图标等)
  static const Color amberGold = Color(0xFFF39C12);    // 柯达金 / 琥珀暖色
  static const Color kodakRed = Color(0xFFE74C3C);     // 柯达红
  static const Color fujiGreen = Color(0xFF27AE60);    // 富士绿
  static const Color ilfordSilver = Color(0xFFBDC3C7); // 伊尔福黑白银
  static const Color portableGreenDark = Color(0xFF34D399);

  // 浅色模式专用高对比度前景文字色 (WCAG AA >= 4.5:1 on white)
  static const Color lightAccentText = Color(0xFFB45309);
  static const Color lightIlfordText = Color(0xFF4B5563);
  static const Color lightPortableGreenText = Color(0xFF047857);
  static const Color lightFujiGreenText = Color(0xFF15803D);
  static const Color lightKodakRedText = Color(0xFFB91C1C);

  // 1. 深色模式基准色彩 (经典暗房风格 · 沉浸护眼)
  static const Color darkBg = Color(0xFF111113);
  static const Color darkSurface = Color(0xFF1B1B1F);
  static const Color darkSurfaceVariant = Color(0xFF26262D);
  static const Color darkBorder = Color(0xFF32323B);
  static const Color textPrimary = Color(0xFFEEEEF0);
  static const Color textSecondary = Color(0xFF9E9EA8);
  static const Color textMuted = Color(0xFF6E6E78);

  // 2. 浅色模式基准色彩 (典雅胶片画廊白 · 细腻纸质灰阶)
  static const Color lightBg = Color(0xFFF6F6F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEEF0F4);
  static const Color lightBorder = Color(0xFFE0E0E8);
  static const Color lightTextPrimary = Color(0xFF18181C);
  static const Color lightTextSecondary = Color(0xFF5F5F6B);
  static const Color lightTextMuted = Color(0xFF686875);

  // 上下文感知便捷辅助方法
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) =>
      isDark(context) ? darkBg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurface;

  static Color surfaceVariantOf(BuildContext context) =>
      isDark(context) ? darkSurfaceVariant : lightSurfaceVariant;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? textPrimary : lightTextPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? textSecondary : lightTextSecondary;

  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? textMuted : lightTextMuted;

  static const AppColors darkColors = AppColors(
    isDark: true,
    bg: darkBg,
    surface: darkSurface,
    surfaceVariant: darkSurfaceVariant,
    border: darkBorder,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textMuted: textMuted,
    accentText: amberGold,
    ilfordText: ilfordSilver,
    portableGreenText: portableGreenDark,
    fujiGreenText: fujiGreen,
    kodakRedText: kodakRed,
  );

  static const AppColors lightColors = AppColors(
    isDark: false,
    bg: lightBg,
    surface: lightSurface,
    surfaceVariant: lightSurfaceVariant,
    border: lightBorder,
    textPrimary: lightTextPrimary,
    textSecondary: lightTextSecondary,
    textMuted: lightTextMuted,
    accentText: lightAccentText,
    ilfordText: lightIlfordText,
    portableGreenText: lightPortableGreenText,
    fujiGreenText: lightFujiGreenText,
    kodakRedText: lightKodakRedText,
  );

  static AppColors of(BuildContext context) =>
      isDark(context) ? darkColors : lightColors;

  static AppColors colors(BuildContext context) => of(context);

  /// 深色主题配置
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: const ColorScheme.dark(
        primary: amberGold,
        secondary: fujiGreen,
        surface: darkSurface,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: darkBorder, width: 1),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: darkSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceVariant,
        hintStyle: const TextStyle(color: textMuted, fontSize: AppFontSize.body),
        labelStyle: const TextStyle(color: textSecondary, fontSize: AppFontSize.body),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
          borderSide: BorderSide(color: amberGold, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: amberGold,
          foregroundColor: Colors.black,
          elevation: 0,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: AppFontSize.section,
            fontWeight: FontWeight.bold,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          side: const BorderSide(color: darkBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
        ),
      ),
    );
  }

  /// 浅色主题配置
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      colorScheme: const ColorScheme.light(
        primary: amberGold,
        secondary: fujiGreen,
        surface: lightSurface,
        onSurface: lightTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: lightTextPrimary),
        titleTextStyle: TextStyle(
          color: lightTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: lightBorder, width: 1),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: lightSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurfaceVariant,
        hintStyle: const TextStyle(color: lightTextMuted, fontSize: AppFontSize.body),
        labelStyle: const TextStyle(color: lightTextSecondary, fontSize: AppFontSize.body),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: lightBorder),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
          borderSide: BorderSide(color: amberGold, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: amberGold,
          foregroundColor: Colors.black,
          elevation: 0,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: AppFontSize.section,
            fontWeight: FontWeight.bold,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: lightTextPrimary,
          minimumSize: const Size(0, AppLayout.minTouchTarget),
          side: const BorderSide(color: lightBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
        ),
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
