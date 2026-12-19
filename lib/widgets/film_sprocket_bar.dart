import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 仿胶片边缘齿孔装饰条
class FilmSprocketBar extends StatelessWidget {
  final int holeCount;
  final double height;

  /// 自定义条底色（默认取主题 colors.bg）
  final Color? backgroundColor;

  /// 自定义齿孔色（默认取主题 colors.borderStrong）
  final Color? holeColor;

  const FilmSprocketBar({
    super.key,
    this.holeCount = 20,
    this.height = 16,
    this.backgroundColor,
    this.holeColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final barBg = backgroundColor ?? colors.bg;
    final hole = holeColor ?? colors.borderStrong;

    return Container(
      height: height,
      color: barBg,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(
          holeCount,
          (index) => Container(
            width: 7,
            height: height * 0.6,
            decoration: BoxDecoration(
              color: hole,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
          ),
        ),
      ),
    );
  }
}
