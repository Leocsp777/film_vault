import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 静态冷银盐氛围底衬（仅 Apple Liquid Glass 生效）。
///
/// - 光学画册（[ThemeStyle.opticalGallery]）、未启用玻璃或 [intensity] <= 0 时，
///   直接返回 `ColoredBox(color: tokens.bgCanvas, child: child)`，零额外绘制；
/// - 液态玻璃下使用 `RepaintBoundary + CustomPaint` 一次静态绘制三处低饱和径向光斑，
///   严格静止无动画；[intensity] 用于按页面衰减（首页 1.0 / 印样台 0.35 / 灯箱 0）。
class AmbientCanvas extends StatelessWidget {
  final Widget child;

  /// 光斑强度系数（0..1）
  final double intensity;

  const AmbientCanvas({
    super.key,
    required this.child,
    this.intensity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final glass = tokens.glass;
    if (tokens.style == ThemeStyle.opticalGallery ||
        !glass.enabled ||
        intensity <= 0 ||
        glass.ambientSpots.isEmpty) {
      return ColoredBox(color: tokens.bgCanvas, child: child);
    }
    return ColoredBox(
      color: tokens.bgCanvas,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: AmbientCanvasPainter(
            spots: glass.ambientSpots,
            intensity: intensity.clamp(0.0, 1.0),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 静态光斑绘制器：每处光斑以圆心到最远角的距离 × radiusFactor 为半径，
/// 颜色 alpha = 峰值 opacity × intensity，中心到边缘线性衰减至 0。
class AmbientCanvasPainter extends CustomPainter {
  final List<GlassAmbientSpot> spots;
  final double intensity;

  const AmbientCanvasPainter({
    required this.spots,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || intensity <= 0) return;
    for (final spot in spots) {
      final center = Offset(
        size.width * spot.center.dx,
        size.height * spot.center.dy,
      );
      final farthestX = spot.center.dx < 0.5 ? size.width : 0.0;
      final farthestY = spot.center.dy < 0.5 ? size.height : 0.0;
      final farthest = (Offset(farthestX, farthestY) - center).distance;
      final radius = farthest * spot.radiusFactor;
      final peakAlpha = (spot.opacity * intensity).clamp(0.0, 1.0);
      if (radius <= 0 || peakAlpha <= 0) continue;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            spot.color.withValues(alpha: peakAlpha),
            spot.color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawRect(Offset.zero & size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant AmbientCanvasPainter oldDelegate) {
    return oldDelegate.intensity != intensity ||
        !listEquals(oldDelegate.spots, spots);
  }
}
