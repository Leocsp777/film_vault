import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum FilmIconOrientation { horizontal, vertical }

/// 专为暗房美学定制的 35mm 底片齿孔图标
///
/// 精准还原 35mm 胶片底片的外框、矩形齿孔与中央感光画幅。
class FilmNegativeIcon extends StatelessWidget {
  final double size;

  /// 未指定时默认使用当前主题的中性次级文字色（不再默认品牌色）
  final Color? color;
  final FilmIconOrientation orientation;

  const FilmNegativeIcon({
    super.key,
    this.size = 22,
    this.color,
    this.orientation = FilmIconOrientation.horizontal,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? FilmVaultTokens.of(context).textSecondary;
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: CustomPaint(
          size: orientation == FilmIconOrientation.horizontal
              ? Size(size, size * 0.85)
              : Size(size * 0.85, size),
          painter: _FilmNegativePainter(
            color: effectiveColor,
            orientation: orientation,
          ),
        ),
      ),
    );
  }
}

class _FilmNegativePainter extends CustomPainter {
  final Color color;
  final FilmIconOrientation orientation;

  _FilmNegativePainter({
    required this.color,
    required this.orientation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..isAntiAlias = true;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;

    if (orientation == FilmIconOrientation.horizontal) {
      // 1. 横向 35mm 底片外轮廓 (圆润微倒角)
      final outerRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0.65, 0.65, w - 1.3, h - 1.3),
        const Radius.circular(2.2),
      );
      canvas.drawRRect(outerRRect, strokePaint);

      // 2. 上下双轨齿孔 (每轨 3 个精制矩形齿孔，呼吸感充裕)
      const int holeCount = 3;
      final holeW = w * 0.15;
      final holeH = h * 0.125;
      final spacing = w / (holeCount + 1);

      for (int i = 0; i < holeCount; i++) {
        final x = spacing * (i + 1) - holeW / 2;

        // 顶部齿孔 (靠近边缘，留出充足中央画幅高度)
        final topHole = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 1.3, holeW, holeH),
          const Radius.circular(0.8),
        );
        canvas.drawRRect(topHole, fillPaint);

        // 底部齿孔
        final bottomHole = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, h - holeH - 1.3, holeW, holeH),
          const Radius.circular(0.8),
        );
        canvas.drawRRect(bottomHole, fillPaint);
      }

      // 3. 中央 35mm 负片曝光画幅 (舒展的 3:2 黄金画幅)
      final frameMarginX = w * 0.16;
      final frameTop = holeH + 2.6;
      final frameBottom = h - holeH - 2.6;
      final frameH = frameBottom - frameTop;
      final frameW = w - (frameMarginX * 2);

      final innerFrame = RRect.fromRectAndRadius(
        Rect.fromLTWH(frameMarginX, frameTop, frameW, frameH),
        const Radius.circular(1.2),
      );
      canvas.drawRRect(innerFrame, strokePaint);
    } else {
      // 纵向底片
      final outerRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0.65, 0.65, w - 1.3, h - 1.3),
        const Radius.circular(2.2),
      );
      canvas.drawRRect(outerRRect, strokePaint);

      const int holeCount = 3;
      final holeW = w * 0.125;
      final holeH = h * 0.15;
      final spacing = h / (holeCount + 1);

      for (int i = 0; i < holeCount; i++) {
        final y = spacing * (i + 1) - holeH / 2;

        final leftHole = RRect.fromRectAndRadius(
          Rect.fromLTWH(1.3, y, holeW, holeH),
          const Radius.circular(0.8),
        );
        canvas.drawRRect(leftHole, fillPaint);

        final rightHole = RRect.fromRectAndRadius(
          Rect.fromLTWH(w - holeW - 1.3, y, holeW, holeH),
          const Radius.circular(0.8),
        );
        canvas.drawRRect(rightHole, fillPaint);
      }

      final frameMarginY = h * 0.16;
      final frameLeft = holeW + 2.6;
      final frameRight = w - holeW - 2.6;
      final frameW = frameRight - frameLeft;
      final frameH = h - (frameMarginY * 2);

      final innerFrame = RRect.fromRectAndRadius(
        Rect.fromLTWH(frameLeft, frameMarginY, frameW, frameH),
        const Radius.circular(1.2),
      );
      canvas.drawRRect(innerFrame, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FilmNegativePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.orientation != orientation;
}
