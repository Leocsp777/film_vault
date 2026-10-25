import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 专为「打开新卷」定制的矢量图标组件：胶卷 + 左上角加号
///
/// 相比传统字体图标重合黏连的问题，采用定制 CustomPainter 精准矢量绘制：
/// 1. 左上角清晰独立的加号（+），笔画饱满、位置分明；
/// 2. 右侧完整的 35mm 胶卷暗盒（含顶部/底部轴心帽及带齿孔的胶片片头）；
/// 3. 加号与胶卷之间保留充足的负空间，绝不黏连模糊，在任何背景和分辨率下均保持锐利。
class AddFilmRollIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const AddFilmRollIcon({
    super.key,
    this.size = 18,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color ?? AppTheme.amberGold;
    final width = size * 1.22;
    final height = size;

    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        size: Size(width, height),
        painter: _AddFilmRollPainter(color: effectiveColor),
      ),
    );
  }
}

class _AddFilmRollPainter extends CustomPainter {
  final Color color;

  _AddFilmRollPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 18.0;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round;

    // 1. 左上角：清晰高辨识度加号 (+)
    final plusCenterX = 4.2 * s;
    final plusCenterY = 4.8 * s;
    final plusRadius = 3.0 * s;

    // 横线
    canvas.drawLine(
      Offset(plusCenterX - plusRadius, plusCenterY),
      Offset(plusCenterX + plusRadius, plusCenterY),
      strokePaint,
    );
    // 竖线
    canvas.drawLine(
      Offset(plusCenterX, plusCenterY - plusRadius),
      Offset(plusCenterX, plusCenterY + plusRadius),
      strokePaint,
    );

    // 2. 右侧：35mm 胶卷暗盒主体（与左侧加号完全分离，留出呼吸空间）
    // 2.1 顶部卷轴小帽子 (Spool Cap)
    final topCap = RRect.fromRectAndRadius(
      Rect.fromLTRB(10.2 * s, 2.2 * s, 13.0 * s, 4.4 * s),
      Radius.circular(0.8 * s),
    );
    canvas.drawRRect(topCap, fillPaint);

    // 2.2 底部卷轴底座
    final bottomCap = RRect.fromRectAndRadius(
      Rect.fromLTRB(10.4 * s, 16.0 * s, 12.8 * s, 17.5 * s),
      Radius.circular(0.8 * s),
    );
    canvas.drawRRect(bottomCap, fillPaint);

    // 2.3 暗盒金属圆柱筒身 (Canister Body)
    final canister = RRect.fromRectAndRadius(
      Rect.fromLTRB(8.8 * s, 4.2 * s, 14.6 * s, 16.2 * s),
      Radius.circular(1.6 * s),
    );
    canvas.drawRRect(canister, fillPaint);

    // 3. 右侧伸出的胶片片头（带标准矩形齿孔）
    // 胶片片头外廓
    final filmTongueRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(14.0 * s, 6.6 * s, 21.2 * s, 13.8 * s),
      Radius.circular(1.2 * s),
    );
    final tonguePath = Path()..addRRect(filmTongueRect);

    // 齿孔 (Sprocket holes)
    final holesPath = Path();
    // 上排两个齿孔
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(15.2 * s, 7.6 * s, 17.0 * s, 9.2 * s),
      Radius.circular(0.4 * s),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(18.4 * s, 7.6 * s, 20.2 * s, 9.2 * s),
      Radius.circular(0.4 * s),
    ));
    // 下排两个齿孔
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(15.2 * s, 11.2 * s, 17.0 * s, 12.8 * s),
      Radius.circular(0.4 * s),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(18.4 * s, 11.2 * s, 20.2 * s, 12.8 * s),
      Radius.circular(0.4 * s),
    ));

    // 使用差集切除镂空齿孔（实现真正的透明镂空，底色自然透出）
    final finalFilmPath = Path.combine(PathOperation.difference, tonguePath, holesPath);
    canvas.drawPath(finalFilmPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _AddFilmRollPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
