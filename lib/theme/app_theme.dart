import 'package:flutter/material.dart';

class AppTheme {
  // 品牌胶片色调 (在深色与浅色模式下均通用且耀眼)
  static const Color amberGold = Color(0xFFF39C12);    // 柯达金 / 琥珀暖色
  static const Color kodakRed = Color(0xFFE74C3C);     // 柯达红
  static const Color fujiGreen = Color(0xFF27AE60);    // 富士绿
  static const Color ilfordSilver = Color(0xFFBDC3C7); // 伊尔福黑白银

  // 1. 深色模式基准色彩 (暗房暗调 · 沉浸护眼)
  static const Color darkBgBase = Color(0xFF111113);
  static const Color darkSurfaceBase = Color(0xFF1B1B1F);
  static const Color darkSurfaceVariantBase = Color(0xFF26262D);
  static const Color darkBorderBase = Color(0xFF32323B);
  static const Color darkTextPrimaryBase = Color(0xFFEEEEF0);
  static const Color darkTextSecondaryBase = Color(0xFF9E9EA8);
  static const Color darkTextMutedBase = Color(0xFF6E6E78);

  // 2. 浅色模式基准色彩 (典雅胶片画廊白 · 细腻纸质灰阶)
  static const Color lightBgBase = Color(0xFFF6F6F9);
  static const Color lightSurfaceBase = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariantBase = Color(0xFFEEF0F4);
  static const Color lightBorderBase = Color(0xFFE0E0E8);
  static const Color lightTextPrimaryBase = Color(0xFF18181C);
  static const Color lightTextSecondaryBase = Color(0xFF5F5F6B);
  static const Color lightTextMutedBase = Color(0xFF8C8C98);

  // 当前全局主题激活状态 (由 MaterialApp builder 实时感应更新)
  static bool _isDark = true;
  static bool get isDark => _isDark;
  static void updateMode(bool isDark) {
    _isDark = isDark;
  }

  // 动态感应色彩：自动根据当前激活主题模式返回对应深色或浅色
  static Color get darkBg => _isDark ? darkBgBase : lightBgBase;
  static Color get darkSurface => _isDark ? darkSurfaceBase : lightSurfaceBase;
  static Color get darkSurfaceVariant => _isDark ? darkSurfaceVariantBase : lightSurfaceVariantBase;
  static Color get darkBorder => _isDark ? darkBorderBase : lightBorderBase;
  static Color get textPrimary => _isDark ? darkTextPrimaryBase : lightTextPrimaryBase;
  static Color get textSecondary => _isDark ? darkTextSecondaryBase : lightTextSecondaryBase;
  static Color get textMuted => _isDark ? darkTextMutedBase : lightTextMutedBase;

  // 语义化通用别名
  static Color get bg => darkBg;
  static Color get surface => darkSurface;
  static Color get surfaceVariant => darkSurfaceVariant;
  static Color get border => darkBorder;

  /// 深色主题配置
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBgBase,
      colorScheme: const ColorScheme.dark(
        primary: amberGold,
        secondary: fujiGreen,
        surface: darkSurfaceBase,
        onSurface: darkTextPrimaryBase,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBgBase,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: darkTextPrimaryBase),
        titleTextStyle: TextStyle(
          color: darkTextPrimaryBase,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurfaceBase,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: darkBorderBase, width: 1),
        ),
      ),
      dialogTheme: const DialogTheme(
        backgroundColor: darkSurfaceBase,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceVariantBase,
        hintStyle: const TextStyle(color: darkTextMutedBase, fontSize: 14),
        labelStyle: const TextStyle(color: darkTextSecondaryBase, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorderBase),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorderBase),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: amberGold, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: amberGold,
          foregroundColor: Colors.black,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkTextPrimaryBase,
          side: const BorderSide(color: darkBorderBase),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  /// 浅色主题配置
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBgBase,
      colorScheme: const ColorScheme.light(
        primary: amberGold,
        secondary: fujiGreen,
        surface: lightSurfaceBase,
        onSurface: lightTextPrimaryBase,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBgBase,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: lightTextPrimaryBase),
        titleTextStyle: TextStyle(
          color: lightTextPrimaryBase,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightSurfaceBase,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: lightBorderBase, width: 1),
        ),
      ),
      dialogTheme: const DialogTheme(
        backgroundColor: lightSurfaceBase,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurfaceVariantBase,
        hintStyle: const TextStyle(color: lightTextMutedBase, fontSize: 14),
        labelStyle: const TextStyle(color: lightTextSecondaryBase, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: lightBorderBase),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: lightBorderBase),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: amberGold, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: amberGold,
          foregroundColor: Colors.black,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: lightTextPrimaryBase,
          side: const BorderSide(color: lightBorderBase),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
