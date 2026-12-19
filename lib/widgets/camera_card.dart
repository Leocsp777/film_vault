import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import 'film_image.dart';

/// 相机机身展示卡片（单层细线 · 零阴影 · 等宽数字）
class CameraCard extends StatefulWidget {
  final UserCamera camera;
  final int rollCount;
  final List<CameraPhotoItem> photoItems;
  final VoidCallback onTap;
  final VoidCallback onAddRollPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onImportPressed;

  /// 选中态：2px accent 外框（不缩放）
  final bool selected;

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
    this.selected = false,
  });

  @override
  State<CameraCard> createState() => _CameraCardState();
}

class _CameraCardState extends State<CameraCard> {
  static const Color _badgeTextColor = Color(0xFFEAEAEA);

  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final photoCount = widget.photoItems.length;
    // 按底片序号从 1 到最大序号升序排列（同卷内按 #01, #02... 递增，多卷时最新卷优先）
    final sortedPhotos = List<CameraPhotoItem>.from(widget.photoItems)
      ..sort((a, b) {
        if (a.roll.id == b.roll.id) {
          return a.photo.frameNumber.compareTo(b.photo.frameNumber);
        }
        return b.roll.startDate.compareTo(a.roll.startDate);
      });
    final dotColor = colors.brandTextColorForStock(widget.camera.fullName);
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
                  sortedPhotos,
                  isCompact,
                );
                final info = _buildInfo(
                  colors,
                  rollCount: widget.rollCount,
                  photoCount: photoCount,
                  dotColor: dotColor,
                  isCompact: isCompact,
                  menuExtent: menuExtent,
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
    List<CameraPhotoItem> sortedPhotos,
    bool isCompact,
  ) {
    final format = widget.camera.format?.trim() ?? '';

    if (sortedPhotos.isNotEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) {
          // 首屏最多呈现 4 张底片比例，少于 4 张时均分铺满，多出的支持横向滑动浏览
          final visibleCount =
              sortedPhotos.length < 4 ? sortedPhotos.length : 4;
          final itemWidth = constraints.maxWidth / visibleCount;
          return Stack(
            fit: StackFit.expand,
            children: [
              ScrollConfiguration(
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
                      onTap: widget.onTap,
                      child: Container(
                        width: itemWidth,
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          border: Border(
                            right: BorderSide(
                              color: index == sortedPhotos.length - 1
                                  ? Colors.transparent
                                  : colors.border,
                              width: AppStroke.hairline,
                            ),
                          ),
                        ),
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
                              bottom: AppSpacing.sm,
                              right: AppSpacing.sm,
                              child: _buildBadge(
                                child: Text(
                                  '#${photo.frameNumber.toString().padLeft(2, '0')}',
                                  style: AppType.monoXs(
                                    color: _badgeTextColor,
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
              ),
              if (format.isNotEmpty)
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.sm,
                  child: _buildBadge(
                    child: Text(
                      format,
                      style: AppType.monoXs(color: _badgeTextColor),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    // 无底片时的空封面占位（点击导入底片或为此机装卷）
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.rollCount > 0
            ? (widget.onImportPressed ?? widget.onTap)
            : widget.onAddRollPressed,
        child: Container(
          color: colors.surfaceVariant,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_camera_outlined,
                size: 32,
                color: colors.textSecondary,
              ),
              if (format.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  format,
                  style: AppType.monoSm(color: colors.textMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge({required Widget child}) {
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
    AppColors colors, {
    required int rollCount,
    required int photoCount,
    required Color dotColor,
    required bool isCompact,
    required double menuExtent,
  }) {
    final desktop = !isCompact;
    final subtitleParts = <String>[
      if ((widget.camera.brand ?? '').trim().isNotEmpty)
        widget.camera.brand!.trim(),
      if ((widget.camera.format ?? '').trim().isNotEmpty)
        widget.camera.format!.trim(),
    ];
    final subtitle =
        subtitleParts.isEmpty ? '相机机身' : subtitleParts.join(' · ');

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
                  widget.camera.fullName,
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
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  subtitle,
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
              Icon(
                Icons.photo_camera_outlined,
                size: 16,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                '$rollCount ROLLS',
                style: AppType.monoSm(color: colors.textSecondary),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                '$photoCount FRAMES',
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
        icon: Icon(Icons.more_vert, color: colors.textMuted, size: 20),
        tooltip: '相机操作',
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
          if (val == 'edit') widget.onEditPressed();
          if (val == 'add_roll') widget.onAddRollPressed();
          if (val == 'delete') widget.onDeletePressed();
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'add_roll',
            child: Row(
              children: [
                Icon(Icons.camera_roll, size: 16, color: colors.accent),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '为此机装卷',
                  style: AppType.base(color: colors.textPrimary),
                ),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '编辑信息',
                  style: AppType.base(color: colors.textPrimary),
                ),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 16, color: colors.danger),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '删除相机',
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
