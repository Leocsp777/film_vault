import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../models/user_camera.dart';
import '../providers/film_vault_provider.dart';
import '../theme/app_theme.dart';
import 'film_image.dart';

/// 暗房机库风格的相机展示卡片
class CameraCard extends StatelessWidget {
  final UserCamera camera;
  final int rollCount;
  final List<CameraPhotoItem> photoItems;
  final VoidCallback onTap;
  final VoidCallback onAddRollPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onImportPressed;

  const CameraCard({
    super.key,
    required this.camera,
    required this.rollCount,
    required this.photoItems,
    required this.onTap,
    required this.onAddRollPressed,
    required this.onEditPressed,
    required this.onDeletePressed,
    this.onImportPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final photoCount = photoItems.length;
    // 按底片序号从 1 到最大序号升序排列（同卷内按 #01, #02... 递增，多卷时最新卷优先）
    final sortedPhotos = List<CameraPhotoItem>.from(photoItems)
      ..sort((a, b) {
        if (a.roll.id == b.roll.id) {
          return a.photo.frameNumber.compareTo(b.photo.frameNumber);
        }
        return b.roll.startDate.compareTo(a.roll.startDate);
      });

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.xlAll,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.xlAll,
          boxShadow: [
            BoxShadow(
              color: colors.isDark ? Colors.black.withValues(alpha: 0.35) : Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: colors.border, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isBounded = constraints.hasBoundedHeight;

            final Widget content = Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: isBounded ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  // 顶部：相机型号名称、品牌与操作
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: AppLayout.minTouchTarget,
                        height: AppLayout.minTouchTarget,
                        decoration: BoxDecoration(
                          color: AppTheme.amberGold.withValues(alpha: 0.12),
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: AppTheme.amberGold.withValues(alpha: 0.35), width: 1.2),
                        ),
                        child: Icon(Icons.camera_alt, color: colors.accentText, size: 22),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              camera.fullName,
                              style: TextStyle(
                                fontSize: AppFontSize.title,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (camera.format != null && camera.format!.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.amberGold.withValues(alpha: 0.14),
                                  borderRadius: AppRadius.smAll,
                                  border: Border.all(color: colors.accentText.withValues(alpha: 0.35)),
                                ),
                                child: Text(
                                  camera.format!,
                                  style: TextStyle(
                                    fontSize: AppFontSize.badge,
                                    fontWeight: FontWeight.bold,
                                    color: colors.accentText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(Icons.more_vert, color: colors.textMuted, size: 20),
                        tooltip: '相机操作',
                        color: colors.surfaceVariant,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: colors.border),
                        ),
                        onSelected: (val) {
                          if (val == 'edit') onEditPressed();
                          if (val == 'add_roll') onAddRollPressed();
                          if (val == 'delete') onDeletePressed();
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'add_roll',
                            child: Row(
                              children: [
                                const Icon(Icons.camera_roll, size: 16, color: AppTheme.amberGold),
                                const SizedBox(width: 8),
                                Text('为此机装卷', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 16, color: colors.textSecondary),
                                const SizedBox(width: 8),
                                Text('编辑信息', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                                SizedBox(width: 8),
                                Text('删除相机', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 中间：从 1 到最大序号的底片缩略条 OR 暗房取景窗待装卷插槽
                  if (sortedPhotos.isNotEmpty) ...[
                    SizedBox(
                      height: 110,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // 首屏呈现 4 张底片比例，多出的底片支持横向平滑滑动浏览至最大序号
                          final itemWidth = constraints.maxWidth / 4;
                          return ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(
                              dragDevices: {
                                PointerDeviceKind.touch,
                                PointerDeviceKind.mouse,
                                PointerDeviceKind.trackpad,
                                PointerDeviceKind.stylus,
                              },
                            ),
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: sortedPhotos.length,
                              itemBuilder: (context, index) {
                                final item = sortedPhotos[index];
                                final photo = item.photo;
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onTap,
                                  child: Container(
                                    width: itemWidth - 6,
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    decoration: BoxDecoration(
                                      color: colors.isDark ? colors.bg : colors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: colors.border),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        FilmImage(
                                          path: photo.filePath,
                                          fit: BoxFit.cover,
                                          cacheWidth: 200,
                                          quarterTurns: photo.rotation,
                                        ),
                                        Positioned(
                                          bottom: 3,
                                          right: 3,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.75),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(
                                                color: AppTheme.amberGold.withValues(alpha: 0.4),
                                                width: 0.5,
                                              ),
                                            ),
                                            child: Text(
                                              '#${photo.frameNumber.toString().padLeft(2, '0')}',
                                              style: const TextStyle(
                                                color: AppTheme.amberGold,
                                                fontSize: AppFontSize.badge,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ] else ...[
                    // 无底片时的「暗房取景窗待装卷 / 待导入底片插槽」
                    InkWell(
                      onTap: rollCount > 0
                          ? (onImportPressed ?? onTap)
                          : onAddRollPressed,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 110,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: colors.isDark ? colors.bg.withValues(alpha: 0.55) : colors.surfaceVariant.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(64, 64),
                              painter: _ViewfinderCrossPainter(
                                color: AppTheme.amberGold.withValues(alpha: 0.12),
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  rollCount > 0
                                      ? Icons.add_photo_alternate_outlined
                                      : Icons.center_focus_weak,
                                  size: 24,
                                  color: AppTheme.amberGold.withValues(alpha: 0.75),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  rollCount > 0
                                      ? '拍摄中 · 点击导入底片'
                                      : '机身待命 · 点击装填新卷',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  rollCount > 0
                                      ? '为此相机导入底片，记录珍贵瞬间'
                                      : '为此相机开启首卷，记录每次光影曝光',
                                  style: TextStyle(
                                    fontSize: AppFontSize.badge,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  if (isBounded) const Spacer(),
                  if (!isBounded) const SizedBox(height: 10),

                  // 统计数据与状态条
                  Row(
                    children: [
                      _buildChip(colors, Icons.camera_roll_outlined, '$rollCount 卷拍摄'),
                      const SizedBox(width: 8),
                      _buildChip(colors, Icons.photo_library_outlined, '$photoCount 张底片'),
                      const Spacer(),
                      Text(
                        '📷 经典在库',
                        style: TextStyle(fontSize: 11, color: colors.textMuted),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 底部核心操作：为此机装卷（与胶卷卡片一致，满足 >= 44dp 触控规范）
                  SizedBox(
                    width: double.infinity,
                    height: AppLayout.minTouchTarget,
                    child: OutlinedButton.icon(
                      onPressed: onAddRollPressed,
                      icon: Icon(Icons.add_circle_outline, size: 17, color: colors.accentText),
                      label: Text(
                        '为此相机装填新卷',
                        style: TextStyle(
                          fontSize: AppFontSize.body,
                          fontWeight: FontWeight.bold,
                          color: colors.accentText,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, AppLayout.minTouchTarget),
                        side: BorderSide(color: colors.accentText, width: 1.0),
                        backgroundColor: AppTheme.amberGold.withValues(alpha: colors.isDark ? 0.08 : 0.10),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mdAll,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: isBounded ? MainAxisSize.max : MainAxisSize.min,
              children: [
                // 顶部：精制金属拉丝金边饰条（呼应复古相机黄铜/钛金机顶盖）
                Container(
                  height: 5,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFFB8780A),
                        AppTheme.amberGold,
                        Color(0xFFFFD56B),
                        AppTheme.amberGold,
                        Color(0xFFB8780A),
                      ],
                    ),
                  ),
                ),

                // 主体内容
                if (isBounded) Expanded(child: content) else content,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildChip(AppColors colors, IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colors.textMuted),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, color: colors.textSecondary)),
        ],
      ),
    );
  }
}

/// 暗房取景对焦准星背景画笔
class _ViewfinderCrossPainter extends CustomPainter {
  final Color color;

  const _ViewfinderCrossPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final cx = size.width / 2;
    final cy = size.height / 2;
    const r = 16.0;

    // 圆形对焦准星
    canvas.drawCircle(Offset(cx, cy), r, paint);

    // 十字刻度线
    canvas.drawLine(Offset(cx - 24, cy), Offset(cx - r + 3, cy), paint);
    canvas.drawLine(Offset(cx + r - 3, cy), Offset(cx + 24, cy), paint);
    canvas.drawLine(Offset(cx, cy - 24), Offset(cx, cy - r + 3), paint);
    canvas.drawLine(Offset(cx, cy + r - 3), Offset(cx, cy + 24), paint);
  }

  @override
  bool shouldRepaint(covariant _ViewfinderCrossPainter oldDelegate) =>
      oldDelegate.color != color;
}
