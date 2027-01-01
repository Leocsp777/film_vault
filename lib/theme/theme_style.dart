/// 界面风格（与亮暗 [ThemeMode] 正交，独立持久化）。
///
/// - [opticalGallery]：光学画册 · 策展印样台（默认，零回归）
/// - [liquidGlass]：Apple Liquid Glass · 液态玻璃
enum ThemeStyle {
  opticalGallery,
  liquidGlass;

  /// 持久化到 SharedPreferences 的稳定字符串值。
  String get storageKeyValue => name;

  /// 当前是否为液态玻璃风格。
  bool get isLiquidGlass => this == ThemeStyle.liquidGlass;

  /// 安全解析持久化值：null 或任何非法值一律回退默认 [ThemeStyle.opticalGallery]。
  static ThemeStyle fromStorage(String? raw) {
    if (raw == null) return ThemeStyle.opticalGallery;
    for (final style in ThemeStyle.values) {
      if (style.storageKeyValue == raw) return style;
    }
    return ThemeStyle.opticalGallery;
  }
}
