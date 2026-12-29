import 'package:flutter/material.dart';

import 'film_vault_tokens.dart';

export 'film_vault_tokens.dart';

/// 应用全局主题入口（唯一权威 Token 来源为 [FilmVaultTokens]）。
class AppTheme {
  const AppTheme._();

  /// 深色主题配置（光学画册 · 夜）
  static ThemeData get darkTheme => _buildTheme(FilmVaultTokens.dark);

  /// 浅色主题配置（光学画册 · 昼）
  static ThemeData get lightTheme => _buildTheme(FilmVaultTokens.light);

  static ThemeData _buildTheme(FilmVaultTokens t) {
    final brightness = t.isDark ? Brightness.dark : Brightness.light;
    final baseScheme =
        t.isDark ? const ColorScheme.dark() : const ColorScheme.light();
    final inputBorder = OutlineInputBorder(
      borderRadius: FilmVaultRadii.smAll,
      borderSide: BorderSide(color: t.borderSubtle, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      splashFactory: NoSplash.splashFactory,
      scaffoldBackgroundColor: t.bgCanvas,
      canvasColor: t.bgCanvas,
      extensions: <ThemeExtension<dynamic>>[t],
      colorScheme: baseScheme.copyWith(
        primary: t.accentBg,
        onPrimary: t.textOnAccent,
        secondary: t.statusShooting,
        onSecondary: t.textOnAccent,
        error: t.danger,
        onError: t.textOnAccent,
        surface: t.bgSurface,
        onSurface: t.textPrimary,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: t.bgCanvas,
        foregroundColor: t.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: t.textPrimary),
        titleTextStyle: FilmVaultType.sectionTitle(color: t.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: t.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.mdAll,
          side: BorderSide(color: t.borderSubtle, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.bgSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.lgAll,
          side: BorderSide(color: t.borderDefault, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.bgSurfaceSubtle,
        hintStyle: FilmVaultType.body(desktop: false, color: t.textTertiary),
        labelStyle: FilmVaultType.body(desktop: false, color: t.textSecondary),
        errorStyle: FilmVaultType.caption(color: t.danger),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: FilmVaultRadii.smAll,
          borderSide: BorderSide(color: t.accentBg, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: FilmVaultRadii.smAll,
          borderSide: BorderSide(color: t.danger, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: FilmVaultRadii.smAll,
          borderSide: BorderSide(color: t.danger, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FilmVaultSpacing.x12,
          vertical: FilmVaultSpacing.x8,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.accentBg,
          foregroundColor: t.textOnAccent,
          elevation: 0,
          minimumSize: const Size(0, FilmVaultSpacing.minTouch),
          shape: const RoundedRectangleBorder(
            borderRadius: FilmVaultRadii.smAll,
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: FilmVaultSpacing.x16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.textPrimary,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(0, FilmVaultSpacing.minTouch),
          side: BorderSide(color: t.borderDefault, width: 1),
          shape: const RoundedRectangleBorder(
            borderRadius: FilmVaultRadii.smAll,
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: FilmVaultSpacing.x16),
        ),
      ),
      chipTheme: const ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: FilmVaultRadii.smAll),
      ),
      scrollbarTheme: const ScrollbarThemeData(
        thickness: WidgetStatePropertyAll<double?>(6.0),
        radius: Radius.circular(3.0),
      ),
    );
  }
}
