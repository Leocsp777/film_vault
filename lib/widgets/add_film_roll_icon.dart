import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 类似 [Icons.add_a_photo] 风格的「胶卷 + 左上角加号」专属组合图标
///
/// 专为「打开新卷」打造：左上角的加号与胶卷暗盒主体左上肩部自然部分融合（如同 [Icons.add_a_photo]
/// 中加号与相机左肩的融合），呈现浑然一体的现代暗房图标美学。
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

  const _AddFilmRollPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // 基于 24x24 基础网格进行等比缩放
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 实心图形集合（更具质感的加宽胶卷暗盒、片头、以及融合在左肩上的加号）
    final solidPath = Path();

    // 1. 胶卷暗盒圆柱体主体（适当加宽至 10.2，凸显 35mm 胶卷饱满厚实的金属暗盒质感）
    final canisterRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.2, 5.0, 10.2, 14.0),
      const Radius.circular(1.4),
    );
    solidPath.addRRect(canisterRect);

    // 2. 顶部与底部轴芯凸起 (Spool Knobs，随暗盒加宽居中自适应)
    final topKnob = RRect.fromRectAndRadius(
      const Rect.fromLTWH(7.0, 2.8, 4.6, 2.2),
      const Radius.circular(0.7),
    );
    solidPath.addRRect(topKnob);

    final bottomKnob = RRect.fromRectAndRadius(
      const Rect.fromLTWH(7.0, 19.0, 4.6, 2.2),
      const Radius.circular(0.7),
    );
    solidPath.addRRect(bottomKnob);

    // 3. 右侧拉出的底片片头 (Film Strip)
    final filmStrip = RRect.fromRectAndRadius(
      const Rect.fromLTWH(14.2, 7.5, 7.8, 9.0),
      const Radius.circular(1.0),
    );
    solidPath.addRRect(filmStrip);

    // 4. 左上角加号徽标（与 Icons.add_a_photo 融合设计完全一致）
    // 横杠：从 x=0.8 贯穿至 x=7.2（其中 4.2~7.2 深入暗盒主体融合，0.8~4.2 突出在外）
    final hBar = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.8, 3.8, 6.4, 2.0),
      const Radius.circular(0.4),
    );
    solidPath.addRRect(hBar);

    // 竖杠：从 y=1.6 贯穿至 y=8.0（其中 5.0~8.0 深入暗盒主体融合，1.6~5.0 突出在上）
    final vBar = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2.8, 1.6, 2.0, 6.4),
      const Radius.circular(0.4),
    );
    solidPath.addRRect(vBar);

    // 5. 底片齿孔镂空（穿透显示底层按钮背景色，例如琥珀金背景）
    final holesPath = Path();
    holesPath.addRRect(RRect.fromRectAndRadius(
      const Rect.fromLTWH(16.8, 9.0, 2.3, 2.3),
      const Radius.circular(0.4),
    ));
    holesPath.addRRect(RRect.fromRectAndRadius(
      const Rect.fromLTWH(16.8, 12.6, 2.3, 2.3),
      const Radius.circular(0.4),
    ));

    // 使用差集操作，将齿孔从整体胶卷轮廓中镂空
    final finalPath = Path.combine(PathOperation.difference, solidPath, holesPath);
    canvas.drawPath(finalPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AddFilmRollPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
