import 'package:flutter/material.dart';

/// 仿胶片边缘齿孔装饰条
class FilmSprocketBar extends StatelessWidget {
  final int holeCount;
  final double height;

  const FilmSprocketBar({
    super.key,
    this.holeCount = 12,
    this.height = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: const Color(0xFF161619),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(
          holeCount,
          (index) => Container(
            width: 7,
            height: height * 0.6,
            decoration: BoxDecoration(
              color: const Color(0xFF2E2E36),
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        ),
      ),
    );
  }
}
