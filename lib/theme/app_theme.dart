import 'package:flutter/material.dart';

class AppTheme {
  // 胶片美学配色 (暗房暗调 + 琥珀金与底片红绿)
  static const Color darkBg = Color(0xFF111113);
  static const Color darkSurface = Color(0xFF1B1B1F);
  static const Color darkSurfaceVariant = Color(0xFF26262D);
  static const Color darkBorder = Color(0xFF32323B);

  // 品牌胶片色调
  static const Color amberGold = Color(0xFFF39C12);    // 柯达金 / 琥珀暖色
  static const Color kodakRed = Color(0xFFE74C3C);     // 柯达红
  static const Color fujiGreen = Color(0xFF27AE60);    // 富士绿
  static const Color ilfordSilver = Color(0xFFBDC3C7); // 伊尔福黑白银

  static const Color textPrimary = Color(0xFFEEEEF0);
  static const Color textSecondary = Color(0xFF9E9EA8);
  static const Color textMuted = Color(0xFF6E6E78);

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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: darkBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceVariant,
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: amberGold, width: 1.5),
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
          foregroundColor: textPrimary,
          side: const BorderSide(color: darkBorder),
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
