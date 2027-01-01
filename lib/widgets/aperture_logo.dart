import 'package:flutter/material.dart';

/// 6 叶片光学光圈 Logo（零依赖 CustomPainter）。
///
/// 几何取自 `/Users/leo/Downloads/gemini-code-1798294945438.svg`：
/// - SVG 基准 40×40 viewBox：圆角矩形底（rx=10）+ 居中圆（r=10）+ 6 条叶片直线；
/// - 本组件按 32dp 设计基准绘制：圆角半径 8、光圈直径 18（r=9）、描边 2px，
///   其余尺寸按 `size / 32` 等比缩放，矢量绘制保证任意缩放下清晰锐利。
/// - Light：`#1A1C20` 底 + `#FFFFFF` 描边；
///   Dark：反转为 `#F2F4F8` 底 + `#121316` 描边。
class ApertureLogo extends StatelessWidget {
  /// 边长（dp），默认 32
  final double size;

  /// 显式指定反色模式；为 null 时跟随当前 Theme 亮度
  final bool? darkOverride;

  /// 可选自定义底色（如液态玻璃侧栏传入 `tokens.accentBg`）；
  /// 为 null 时沿用默认 Light `#1A1C20` / Dark `#F2F4F8`。
  final Color? backgroundColor;

  /// 可选自定义描边色（如液态玻璃侧栏传入 `tokens.textOnAccent`）；
  /// 为 null 时沿用默认 Light `#FFFFFF` / Dark `#121316`。
  final Color? strokeColor;

  const ApertureLogo({
    super.key,
    this.size = 32,
    this.darkOverride,
    this.backgroundColor,
    this.strokeColor,
  });

  static const Color lightBackground = Color(0xFF1A1C20);
  static const Color lightStroke = Color(0xFFFFFFFF);
  static const Color darkBackground = Color(0xFFF2F4F8);
  static const Color darkStroke = Color(0xFF121316);

  @override
  Widget build(BuildContext context) {
    final isDark =
        darkOverride ?? (Theme.of(context).brightness == Brightness.dark);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        key: const ValueKey('aperture_logo_paint'),
        painter: ApertureLogoPainter(
          isDark: isDark,
          size: size,
          customBackgroundColor: backgroundColor,
          customStrokeColor: strokeColor,
        ),
      ),
    );
  }
}

class ApertureLogoPainter extends CustomPainter {
  final bool isDark;
  final double size;

  /// 可选自定义配色；为 null 时按 [isDark] 取默认反色
  final Color? customBackgroundColor;
  final Color? customStrokeColor;

  const ApertureLogoPainter({
    required this.isDark,
    required this.size,
    this.customBackgroundColor,
    this.customStrokeColor,
  });

  /// 6 条叶片直线：以光圈圆心为原点、按半径 10 归一化后的 (起点, 终点) 偏移量。
  ///
  /// 对应 SVG `<g transform="translate(8, 8)">` 内以 (12,12) 为圆心、r=10 的坐标：
  /// (14.31,8)→(20.05,17.94)、(9.69,8)→(21.17,8)、(7.38,12)→(13.12,2.06)、
  /// (9.69,16)→(3.95,6.06)、(14.31,16)→(2.83,16)、(16.62,12)→(10.88,21.94)。
  static const List<Offset> bladeSegments = [
    Offset(0.231, -0.4), Offset(0.805, 0.594),
    Offset(-0.231, -0.4), Offset(0.917, -0.4),
    Offset(-0.462, 0.0), Offset(0.112, -0.994),
    Offset(-0.231, 0.4), Offset(-0.805, -0.594),
    Offset(0.231, 0.4), Offset(-0.917, 0.4),
    Offset(0.462, 0.0), Offset(-0.112, 0.994),
  ];

  Color get backgroundColor =>
      customBackgroundColor ??
      (isDark ? ApertureLogo.darkBackground : ApertureLogo.lightBackground);

  Color get strokeColor =>
      customStrokeColor ??
      (isDark ? ApertureLogo.darkStroke : ApertureLogo.lightStroke);

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final side = size;
    final scale = side / 32.0;
    final center = Offset(side / 2, side / 2);
    final radius = 9.0 * scale;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, side, side),
        Radius.circular(8.0 * scale),
      ),
      bgPaint,
    );

    final strokePaint = Paint()
      ..color = strokeColor
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(center, radius, strokePaint);

    for (var i = 0; i < bladeSegments.length; i += 2) {
      final start = center + bladeSegments[i] * radius;
      final end = center + bladeSegments[i + 1] * radius;
      canvas.drawLine(start, end, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant ApertureLogoPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.size != size ||
        oldDelegate.customBackgroundColor != customBackgroundColor ||
        oldDelegate.customStrokeColor != customStrokeColor;
  }
}
