import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 类似 [Icons.add_a_photo] 风格的「胶卷 + 左上角加号」组合图标
/// 与「添加相机」的相机加号遥相呼应，专属于「打开新卷」操作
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
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 胶卷暗盒主体（居右下）
          Positioned(
            right: 0,
            bottom: 0,
            child: Icon(
              Icons.camera_roll,
              size: size * 0.88,
              color: effectiveColor,
            ),
          ),
          // 左上角加号徽标（与 Icons.add_a_photo 左上加号位置完全呼应，微调各向左上偏移 0.2px）
          Positioned(
            left: -0.2,
            top: -0.2,
            child: Icon(
              Icons.add,
              size: size * 0.58,
              color: effectiveColor,
            ),
          ),
        ],
      ),
    );
  }
}
