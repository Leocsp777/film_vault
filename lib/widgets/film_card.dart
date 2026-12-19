import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/film_roll.dart';
import '../theme/app_theme.dart';
import 'film_image.dart';

/// 胶卷档案卡片（单层细线 · 零阴影 · 等宽数字）
class FilmCard extends StatefulWidget {
  final FilmRoll roll;
  final VoidCallback onTap;
  final VoidCallback onImportPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onEditPressed;
  final ValueChanged<RollStatus>? onStatusChanged;

  /// 选中态：2px accent 外框（不缩放）
  final bool selected;

  const FilmCard({
    super.key,
    required this.roll,
    required this.onTap,
    required this.onImportPressed,
    required this.onDeletePressed,
    this.onEditPressed,
    this.onStatusChanged,
    this.selected = false,
  });

  @override
  State<FilmCard> createState() => _FilmCardState();
}

class _FilmCardState extends State<FilmCard> {
  static const Color _badgeTextColor = Color(0xFFEAEAEA);

  bool _hovered = false;

  Color _statusColor(AppColors colors, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return colors.accent;
      case RollStatus.developed:
        return colors.success;
      case RollStatus.archived:
        return colors.textMuted;
    }
  }

  /// 叠在暗色角标上的状态点色（固定亮色，保证黑底可读）
  Color _badgeStatusColor(RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return const Color(0xFFE59A2B);
      case RollStatus.developed:
        return const Color(0xFF3FB96B);
      case RollStatus.archived:
        return const Color(0xFFA0A0A5);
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
    final roll = widget.roll;
    final brandDot = colors.brandTextColorForStock(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final hasCover =
        roll.coverPhotoPath != null && roll.coverPhotoPath!.isNotEmpty;
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final menuExtent = isCompact ? AppBreakpoints.minTouch : 32.0;

    final borderColor = widget.selected
        ? colors.accent
        : (_hovered ? colors.borderStrong : colors.border);
    final borderWidth =
        widget.selected ? AppStroke.selectStroke : AppStroke.hairline;
    final hoverOverlay = _hovered
        ? (colors.isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04))
        : Colors.transparent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AppMotion.micro,
        curve: AppMotion.curve,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        foregroundDecoration: BoxDecoration(
          color: hoverOverlay,
          borderRadius: AppRadius.mdAll,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: AppRadius.mdAll,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isBounded = constraints.hasBoundedHeight;
                final cover = _buildCover(
                  context,
                  colors,
                  roll,
                  hasCover,
                  isCompact,
                );
                final info = _buildInfo(
                  colors,
                  roll,
                  brandDot,
                  dateStr,
                  isCompact,
                  menuExtent,
                );

                if (isBounded) {
                  return Column(
                    children: [
                      Expanded(child: cover),
                      Container(
                        height: AppStroke.hairline,
                        color: colors.border,
                      ),
                      info,
                    ],
                  );
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(aspectRatio: 4 / 3, child: cover),
                    Container(
                      height: AppStroke.hairline,
                      color: colors.border,
                    ),
                    info,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCover(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    bool hasCover,
    bool isCompact,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasCover)
          FilmImage(
            path: roll.coverPhotoPath!,
            fit: BoxFit.cover,
            cacheWidth: 600,
            quarterTurns: roll.photos
                    .where((p) => p.filePath == roll.coverPhotoPath)
                    .firstOrNull
                    ?.rotation ??
                0,
          )
        else
          Container(
            color: colors.surfaceVariant,
            alignment: Alignment.center,
            child: Icon(
              Icons.photo_camera_outlined,
              size: 32,
              color: colors.textSecondary,
            ),
          ),
        Positioned(
          left: AppSpacing.sm,
          right: AppSpacing.sm,
          bottom: AppSpacing.sm,
          child: Row(
            children: [
              _buildCoverBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: _badgeStatusColor(roll.status),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      roll.status.label,
                      style: AppType.monoXs(color: _badgeTextColor),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              _buildCoverBadge(
                child: Text(
                  '${roll.photoCount} / ${roll.format.defaultFrames}',
                  style: AppType.monoXs(color: _badgeTextColor),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCoverBadge({required Widget child}) {
    return Container(
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: AppRadius.xsAll,
      ),
      child: child,
    );
  }

  Widget _buildInfo(
    AppColors colors,
    FilmRoll roll,
    Color brandDot,
    String dateStr,
    bool isCompact,
    double menuExtent,
  ) {
    final desktop = !isCompact;
    final secondaryParts = <String>[
      if (roll.cameraModel.trim().isNotEmpty) roll.cameraModel.trim(),
      roll.format.displayName,
    ];
    final secondary = secondaryParts.join(' · ');

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  roll.filmStock,
                  style: AppType.base(
                    desktop: desktop,
                    color: colors.textPrimary,
                  ).copyWith(fontWeight: AppType.wMedium),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _buildMenu(colors, menuExtent),
            ],
          ),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: brandDot,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  secondary,
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Text(
                dateStr,
                style: AppType.monoSm(color: colors.textSecondary),
              ),
              const Spacer(),
              Text(
                '${roll.photoCount} 张',
                style: AppType.monoSm(color: colors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenu(AppColors colors, double extent) {
    return SizedBox(
      width: extent,
      height: extent,
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        constraints: BoxConstraints(minWidth: extent, minHeight: extent),
        tooltip: '胶卷操作',
        icon: Icon(Icons.more_vert, size: 20, color: colors.textMuted),
        color: colors.surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: colors.borderStrong,
            width: AppStroke.hairline,
          ),
        ),
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size.square(extent),
          maximumSize: Size.square(extent),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onSelected: (val) {
          if (val == 'import') {
            widget.onImportPressed();
          } else if (val == 'edit') {
            widget.onEditPressed?.call();
          } else if (val == 'delete') {
            widget.onDeletePressed();
          } else if (val == 'status_shooting') {
            widget.onStatusChanged?.call(RollStatus.shooting);
          } else if (val == 'status_developed') {
            widget.onStatusChanged?.call(RollStatus.developed);
          } else if (val == 'status_archived') {
            widget.onStatusChanged?.call(RollStatus.archived);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'import',
            child: Row(
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 18,
                  color: colors.accent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '导入照片',
                  style: AppType.base(color: colors.textPrimary),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(height: 6),
          if (widget.onEditPressed != null)
            PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 18, color: colors.accent),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '编辑该卷',
                    style: AppType.base(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          if (widget.onStatusChanged != null) ...[
            const PopupMenuDivider(height: 6),
            for (final status in RollStatus.values)
              PopupMenuItem<String>(
                value: 'status_${status.name}',
                enabled: widget.roll.status != status,
                child: Row(
                  children: [
                    Icon(
                      widget.roll.status == status
                          ? Icons.check_rounded
                          : _statusIcon(status),
                      size: 17,
                      color: _statusColor(colors, status),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      widget.roll.status == status
                          ? '当前：${status.label}'
                          : '标记为${status.label}',
                      style: AppType.base(
                        color: widget.roll.status == status
                            ? _statusColor(colors, status)
                            : colors.textPrimary,
                      ).copyWith(
                        fontWeight: widget.roll.status == status
                            ? AppType.wMedium
                            : AppType.wRegular,
                      ),
                    ),
                  ],
                ),
              ),
            const PopupMenuDivider(height: 6),
          ],
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 18, color: colors.danger),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '删除该卷',
                  style: AppType.base(color: colors.danger),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
