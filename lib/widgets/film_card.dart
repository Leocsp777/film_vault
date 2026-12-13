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
  final ValueChanged<RollStatus>? onStatusChanged;

  const FilmCard({
    super.key,
    required this.roll,
    required this.onTap,
    required this.onImportPressed,
    required this.onDeletePressed,
    this.onEditPressed,
    this.onStatusChanged,
  });

  Color _statusTextColor(AppColors colors, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return colors.accentText;
      case RollStatus.developed:
        return colors.portableGreenText;
      case RollStatus.archived:
        return colors.textSecondary;
    }
  }

  Color _statusBgColor(AppColors colors, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return AppTheme.amberGold.withValues(alpha: colors.isDark ? 0.14 : 0.12);
      case RollStatus.developed:
        return colors.portableGreenText.withValues(alpha: colors.isDark ? 0.15 : 0.12);
      case RollStatus.archived:
        return colors.surfaceVariant;
    }
  }

  IconData _statusIcon(RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return Icons.radio_button_checked_rounded;
      case RollStatus.developed:
        return Icons.check_circle_outline_rounded;
      case RollStatus.archived:
        return Icons.inventory_2_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final brandColor = AppTheme.getBrandColorForStock(roll.filmStock);
    final brandTextColor = colors.brandTextColorForStock(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final hasCover = roll.coverPhotoPath != null && roll.coverPhotoPath!.isNotEmpty;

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
              blurRadius: 10,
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
                                fontSize: AppFontSize.title,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: brandTextColor.withValues(alpha: 0.12),
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: brandTextColor.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    roll.format.displayName,
                                    style: TextStyle(
                                      fontSize: AppFontSize.badge,
                                      fontWeight: FontWeight.bold,
                                      color: brandTextColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs + 2),
                                // 独立胶卷状态徽章（拍摄中 / 已冲洗 / 已归档）
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _statusBgColor(colors, roll.status),
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(
                                      color: _statusTextColor(colors, roll.status)
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _statusIcon(roll.status),
                                        size: 11,
                                        color: _statusTextColor(colors, roll.status),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        roll.status.label,
                                        style: TextStyle(
                                          fontSize: AppFontSize.badge,
                                          fontWeight: FontWeight.w600,
                                          color: _statusTextColor(colors, roll.status),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                if (roll.cameraModel.isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      '📷 ${roll.cameraModel}',
                                      style: TextStyle(
                                        fontSize: AppFontSize.caption,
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
                            borderRadius: AppRadius.mdAll,
                            side: BorderSide(color: colors.border),
                          ),
                          onSelected: (val) {
                            if (val == 'edit') {
                              onEditPressed?.call();
                            } else if (val == 'delete') {
                              onDeletePressed();
                            } else if (val == 'status_shooting') {
                              onStatusChanged?.call(RollStatus.shooting);
                            } else if (val == 'status_developed') {
                              onStatusChanged?.call(RollStatus.developed);
                            } else if (val == 'status_archived') {
                              onStatusChanged?.call(RollStatus.archived);
                            }
                          },
                          itemBuilder: (context) => [
                            if (onEditPressed != null)
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18, color: colors.accentText),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      '编辑该卷',
                                      style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.body),
                                    ),
                                  ],
                                ),
                              ),
                            if (onStatusChanged != null) ...[
                              const PopupMenuDivider(height: 6),
                              for (final status in RollStatus.values)
                                PopupMenuItem<String>(
                                  value: 'status_${status.name}',
                                  enabled: roll.status != status,
                                  child: Row(
                                    children: [
                                      Icon(
                                        roll.status == status
                                            ? Icons.check_rounded
                                            : _statusIcon(status),
                                        size: 17,
                                        color: _statusTextColor(colors, status),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        roll.status == status
                                            ? '当前：${status.label}'
                                            : '标记为${status.label}',
                                        style: TextStyle(
                                          color: roll.status == status
                                              ? _statusTextColor(colors, status)
                                              : colors.textPrimary,
                                          fontWeight: roll.status == status
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          fontSize: AppFontSize.body,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const PopupMenuDivider(height: 6),
                            ],
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                  SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '删除该卷',
                                    style: TextStyle(color: Colors.redAccent, fontSize: AppFontSize.body),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // 照片封面与底片预览（如果已有照片） vs 未导入底片状态
                  if (hasCover)
                    ClipRRect(
                      borderRadius: AppRadius.lgAll,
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
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
                            margin: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: AppRadius.smAll,
                              border: Border.all(
                                color: AppTheme.amberGold.withValues(alpha: 0.4),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              '${roll.photoCount} 张底片',
                              style: const TextStyle(
                                fontSize: AppFontSize.badge,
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
                      height: 98,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.isDark ? colors.bg.withValues(alpha: 0.55) : colors.surfaceVariant.withValues(alpha: 0.6),
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.photo_library_outlined,
                            size: 22,
                            color: brandTextColor.withValues(alpha: 0.8),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '暂未导入照片底片',
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '点击下方按钮添加底片扫描件',
                            style: TextStyle(
                              fontSize: AppFontSize.badge,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: AppSpacing.md),

                  // 时间与地点信息
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 12, color: colors.textMuted),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        dateStr,
                        style: TextStyle(fontSize: AppFontSize.badge, color: colors.textSecondary),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      if (roll.endLocation.isNotEmpty) ...[
                        Icon(Icons.place_outlined, size: 12, color: colors.textMuted),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            roll.endLocation,
                            style: TextStyle(fontSize: AppFontSize.badge, color: colors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),

                  if (roll.notes.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      roll.notes,
                      style: TextStyle(
                        fontSize: AppFontSize.badge,
                        color: colors.textMuted,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  if (isBounded) const Spacer(),
                  if (!isBounded) const SizedBox(height: AppSpacing.md),

                  // 核心操作：导入照片按钮（满足移动端 >= 44dp 触控高度）
                  SizedBox(
                    width: double.infinity,
                    height: AppLayout.minTouchTarget,
                    child: OutlinedButton.icon(
                      onPressed: onImportPressed,
                      icon: Icon(Icons.add_photo_alternate_outlined, size: 17, color: colors.accentText),
                      label: Text(
                        '导入照片',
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
