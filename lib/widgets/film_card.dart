import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/film_roll.dart';
import '../theme/app_theme.dart';
import 'film_image.dart';
import 'film_sprocket_bar.dart';

class FilmCard extends StatelessWidget {
  final FilmRoll roll;
  final VoidCallback onTap;
  final VoidCallback onImportPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onEditPressed;

  const FilmCard({
    super.key,
    required this.roll,
    required this.onTap,
    required this.onImportPressed,
    required this.onDeletePressed,
    this.onEditPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final brandColor = AppTheme.getBrandColorForStock(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final hasCover = roll.coverPhotoPath != null && roll.coverPhotoPath!.isNotEmpty;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: colors.isDark ? Colors.black.withOpacity(0.35) : Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isBounded = constraints.hasBoundedHeight;

            final Widget content = Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: isBounded ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  // 顶部：胶卷型号与状态标签
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              roll.filmStock,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: brandColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: brandColor.withOpacity(0.4)),
                                  ),
                                  child: Text(
                                    roll.format.displayName,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: brandColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (roll.cameraModel.isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      '📷 ${roll.cameraModel}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // 更多操作（编辑、删除等）
                      Transform.translate(
                        offset: const Offset(6, -6),
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(Icons.more_vert, size: 20, color: colors.textMuted),
                          color: colors.surfaceVariant,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: colors.border),
                          ),
                          onSelected: (val) {
                            if (val == 'edit') {
                              onEditPressed?.call();
                            } else if (val == 'delete') {
                              onDeletePressed();
                            }
                          },
                          itemBuilder: (context) => [
                            if (onEditPressed != null)
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    const Icon(Icons.edit_outlined, size: 18, color: AppTheme.amberGold),
                                    const SizedBox(width: 8),
                                    Text('编辑该卷', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                                  ],
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                  SizedBox(width: 8),
                                  Text('删除该卷', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 照片封面与底片预览（如果已有照片） vs 未导入底片状态
                  if (hasCover)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          FilmImage(
                            path: roll.coverPhotoPath!,
                            height: 125,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            cacheWidth: 600,
                            quarterTurns: roll.photos
                                .where((p) => p.filePath == roll.coverPhotoPath)
                                .firstOrNull
                                ?.rotation ??
                                0,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            margin: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.75),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppTheme.amberGold.withOpacity(0.4),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              '${roll.photoCount} 张底片',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.amberGold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      height: 95,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.isDark ? colors.bg.withOpacity(0.55) : colors.surfaceVariant.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.border.withOpacity(0.6)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.photo_library_outlined,
                            size: 22,
                            color: brandColor.withOpacity(0.7),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '暂未导入照片底片',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '点击下方按钮添加底片扫描件',
                            style: TextStyle(
                              fontSize: 10,
                              color: colors.textMuted.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 10),

                  // 时间与地点信息
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 12, color: colors.textMuted),
                      const SizedBox(width: 4),
                      Text(
                        dateStr,
                        style: TextStyle(fontSize: 11, color: colors.textSecondary),
                      ),
                      const SizedBox(width: 12),
                      if (roll.endLocation.isNotEmpty) ...[
                        Icon(Icons.place_outlined, size: 12, color: colors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            roll.endLocation,
                            style: TextStyle(fontSize: 11, color: colors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),

                  if (roll.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      roll.notes,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textMuted,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  if (isBounded) const Spacer(),
                  if (!isBounded) const SizedBox(height: 10),

                  // 核心操作：导入照片按钮
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: OutlinedButton.icon(
                      onPressed: onImportPressed,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 16, color: AppTheme.amberGold),
                      label: const Text(
                        '导入照片',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.amberGold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppTheme.amberGold, width: 1.0),
                        backgroundColor: AppTheme.amberGold.withOpacity(colors.isDark ? 0.08 : 0.12),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
                // 顶部胶片齿孔条
                const FilmSprocketBar(holeCount: 14, height: 12),

                // 胶卷暗盒品牌条带
                Container(
                  height: 5,
                  color: brandColor,
                ),

                // 中间主体内容
                if (isBounded) Expanded(child: content) else content,

                // 底部胶片齿孔条 (稳稳贴紧卡片最底部，绝无任何冗余留白！)
                const FilmSprocketBar(holeCount: 14, height: 12),
              ],
            );
          },
        ),
      ),
    );
  }
}
