import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 类似 [Icons.add_a_photo] 风格的「胶卷 + 左上角加号」紧凑组合图标
///
/// 比例与普通相机图标完全一致（1:1 正方形），加号与胶卷紧凑重合交叠，
/// 同时通过微弧形负空间剪裁（Scoop Cutout）保证重合处加号十字形态依然锐利清晰，绝不粘连发糊。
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

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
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
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round;

    // 1. 左上角加号 (+) 几何参数
    final plusCenterX = 4.2 * s;
    final plusCenterY = 4.2 * s;
    final plusArm = 2.4 * s;

    // 2. 构建胶卷暗盒全集路径（与加号紧凑交叠）
    final canisterPath = Path();

    // 2.1 顶部卷轴小帽
    canisterPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(7.0 * s, 2.0 * s, 9.8 * s, 3.6 * s),
      Radius.circular(0.8 * s),
    ));

    // 2.2 底部卷轴底座
    canisterPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(7.2 * s, 15.6 * s, 9.6 * s, 17.0 * s),
      Radius.circular(0.6 * s),
    ));

    // 2.3 暗盒金属圆柱筒身 (在左上角与加号自然紧凑交叠)
    canisterPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(5.4 * s, 3.6 * s, 11.6 * s, 15.8 * s),
      Radius.circular(1.6 * s),
    ));

    // 2.4 伸出的胶片带
    canisterPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(11.2 * s, 5.6 * s, 17.2 * s, 13.8 * s),
      Radius.circular(1.2 * s),
    ));

    // 3. 镂空齿孔 (4个规整小孔)
    final holesPath = Path();
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(12.2 * s, 6.6 * s, 13.8 * s, 8.0 * s),
      Radius.circular(0.4 * s),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(15.0 * s, 6.6 * s, 16.6 * s, 8.0 * s),
      Radius.circular(0.4 * s),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(12.2 * s, 11.4 * s, 13.8 * s, 12.8 * s),
      Radius.circular(0.4 * s),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(15.0 * s, 11.4 * s, 16.6 * s, 12.8 * s),
      Radius.circular(0.4 * s),
    ));

    // 4. 加号周围的微弧形负空间剪裁圈 (保证重叠时加号十字形态依然锐利清晰，绝不粘连发糊)
    final cutoutMask = Path()
      ..addOval(Rect.fromCircle(
        center: Offset(plusCenterX, plusCenterY),
        radius: plusArm + 1.5 * s,
      ));

    // 从胶卷路径中差集减去齿孔
    Path finalCanister = Path.combine(PathOperation.difference, canisterPath, holesPath);
    // 再差集减去加号周围的微雕负空间（产生类似现代图标徽章的精致咬合感）
    finalCanister = Path.combine(PathOperation.difference, finalCanister, cutoutMask);

    // 绘制暗盒与胶卷
    canvas.drawPath(finalCanister, fillPaint);

    // 5. 绘制左上角加号 (+)
    canvas.drawLine(
      Offset(plusCenterX - plusArm, plusCenterY),
      Offset(plusCenterX + plusArm, plusCenterY),
      strokePaint,
    );
    canvas.drawLine(
      Offset(plusCenterX, plusCenterY - plusArm),
      Offset(plusCenterX, plusCenterY + plusArm),
      strokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AddFilmRollPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
