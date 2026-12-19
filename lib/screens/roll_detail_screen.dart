import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/film_image.dart';
import '../widgets/import_source_dialog.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';

class RollDetailScreen extends StatefulWidget {
  final String rollId;

  const RollDetailScreen({
    super.key,
    required this.rollId,
  });

  @override
  State<RollDetailScreen> createState() => _RollDetailScreenState();
}

class _RollDetailScreenState extends State<RollDetailScreen> {
  static const Color _badgeTextColor = Color(0xFFEAEAEA);

  /// expanded：右检查器栏显隐（默认显示）
  bool _inspectorVisible = true;

  /// medium：右侧滑出抽屉
  bool _drawerOpen = false;

  /// 当前上下文菜单选中的底片（选中态 2px accent 外框）
  String? _selectedPhotoId;

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        final roll = provider.getRollById(widget.rollId);
        final colors = AppTheme.of(context);

        if (roll == null) {
          return Scaffold(
            backgroundColor: colors.bg,
            appBar: AppBar(
              backgroundColor: colors.bg,
              title: Text(
                '胶卷详情',
                style: AppType.lg(desktop: true, color: colors.textPrimary),
              ),
            ),
            body: Center(
              child: Text(
                '该胶卷不存在或已被删除',
                style: AppType.base(desktop: true, color: colors.textSecondary),
              ),
            ),
          );
        }

        final width = MediaQuery.sizeOf(context).width;
        final compact = width < AppBreakpoints.compactMax;
        final expanded = width >= AppBreakpoints.expandedMin;
        final hPad = compact ? AppSpacing.lg : AppSpacing.xl;

        final photos = List<FilmPhoto>.from(roll.photos)
          ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));

        final mainCanvas = _buildMainCanvas(
          context,
          provider,
          roll,
          photos,
          compact: compact,
          expanded: expanded,
          hPad: hPad,
        );

        Widget body;
        if (expanded) {
          body = Row(
            children: [
              Expanded(child: mainCanvas),
              if (_inspectorVisible)
                _buildInspectorPanel(context, colors, roll),
            ],
          );
        } else if (compact) {
          body = mainCanvas;
        } else {
          body = Stack(
            children: [
              Positioned.fill(child: mainCanvas),
              if (_drawerOpen)
                Positioned.fill(
                  child: _buildMediumDrawerOverlay(context, colors, roll),
                ),
            ],
          );
        }

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: compact ? 56 : 48,
            title: Text(
              roll.filmStock,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.lg(desktop: !compact, color: colors.textPrimary),
            ),
            actions: [
              IconButton(
                tooltip: expanded
                    ? (_inspectorVisible ? '隐藏胶卷信息' : '显示胶卷信息')
                    : '查看胶卷信息',
                onPressed: () {
                  if (expanded) {
                    setState(() => _inspectorVisible = !_inspectorVisible);
                  } else if (compact) {
                    _showCompactInfoSheet(context, roll);
                  } else {
                    setState(() => _drawerOpen = !_drawerOpen);
                  }
                },
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  maximumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.info_outline,
                  size: 20,
                  color: expanded && _inspectorVisible
                      ? colors.accentText
                      : colors.textPrimary,
                ),
              ),
              IconButton(
                tooltip: '编辑胶卷档案',
                onPressed: () => NewRollSheet.show(context, roll: roll),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  maximumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.edit_outlined, size: 20, color: colors.textPrimary),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          body: body,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 主画布：照片网格（expanded 200 / medium 180 / compact 120，4:5，间距 8 / 4）
  // ---------------------------------------------------------------------------

  Widget _buildMainCanvas(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    List<FilmPhoto> photos, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
    final colors = AppTheme.of(context);
    final spacing = compact ? 4.0 : 8.0;
    final maxExtent = expanded ? 200.0 : (compact ? 120.0 : 180.0);
    final brandTextColor = colors.brandTextColorForStock(roll.filmStock);

    return CustomScrollView(
      slivers: [
        if (compact)
          SliverToBoxAdapter(
            child: _buildCompactHeader(context, colors, roll, brandTextColor, hPad),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              hPad,
              compact ? AppSpacing.sm : AppSpacing.md,
              hPad,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.grid_view_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '底片夹',
                  style: AppType.lg(desktop: !compact, color: colors.textPrimary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${photos.length} 张',
                  style: AppType.monoSm(color: colors.textMuted),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    ImportSourceDialog.show(context: context, roll: roll);
                  },
                  icon: Icon(Icons.add, size: 16, color: colors.accentText),
                  label: Text(
                    '导入更多',
                    style: AppType.sm(
                      desktop: !compact,
                      color: colors.accentText,
                      fontWeight: AppType.wMedium,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: Size(compact ? 48 : 0, compact ? 48 : 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.smAll,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (photos.isEmpty)
          SliverToBoxAdapter(
            child: _buildEmptyPhotos(
              context,
              colors,
              roll,
              compact: compact,
              hPad: hPad,
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: maxExtent,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: 0.8,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildPhotoTile(
                  context,
                  provider,
                  roll,
                  photos[index],
                  compact: compact,
                ),
                childCount: photos.length,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: compact ? AppSpacing.xl : AppSpacing.xxl),
        ),
      ],
    );
  }

  Widget _buildCompactHeader(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    Color brandTextColor,
    double hPad,
  ) {
    final coverPath = roll.coverPhotoPath;
    final hasCover = coverPath != null && coverPath.isNotEmpty;
    final coverPhoto = hasCover
        ? roll.photos.where((p) => p.filePath == coverPath).firstOrNull
        : null;
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final statusLine = '${roll.status.label} · ${roll.photoCount}/${roll.format.defaultFrames} 张';
    final metaParts = <String>[
      dateStr,
      if (roll.cameraModel.trim().isNotEmpty) roll.cameraModel.trim(),
    ];

    return Container(
      padding: EdgeInsets.fromLTRB(hPad, AppSpacing.md, hPad, AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(
          bottom: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: AppRadius.smAll,
            child: SizedBox(
              width: 96,
              height: 72,
              child: hasCover
                  ? FilmImage(
                      path: coverPath,
                      fit: BoxFit.cover,
                      cacheWidth: 300,
                      quarterTurns: coverPhoto?.rotation ?? 0,
                    )
                  : Container(
                      color: colors.surfaceVariant,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.photo_camera_outlined,
                        size: 28,
                        color: colors.textSecondary,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        roll.filmStock,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.lg(color: colors.textPrimary),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _buildFormatBadge(
                      colors,
                      roll.format.displayName,
                      brandTextColor,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: brandTextColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        statusLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.monoSm(color: colors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  metaParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.monoSm(color: colors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatBadge(AppColors colors, String label, Color brandColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: brandColor.withValues(alpha: 0.14),
        borderRadius: AppRadius.xsAll,
        border: Border.all(
          color: brandColor.withValues(alpha: 0.4),
          width: AppStroke.hairline,
        ),
      ),
      child: Text(
        label,
        style: AppType.monoXs(color: brandColor, fontWeight: AppType.wMedium),
      ),
    );
  }

  Widget _buildEmptyPhotos(
    BuildContext context,
    AppColors colors,
    FilmRoll roll, {
    required bool compact,
    required double hPad,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 32,
              color: colors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '这一卷还没有导入任何照片',
              textAlign: TextAlign.center,
              style: AppType.base(
                desktop: !compact,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              onPressed: () {
                ImportSourceDialog.show(context: context, roll: roll);
              },
              icon: Icon(Icons.add, size: 16, color: colors.onAccent),
              label: const Text('立即导入底片照片'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                elevation: 0,
                minimumSize: Size(0, compact ? AppBreakpoints.minTouch : 36),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                textStyle: AppType.base(
                  color: colors.onAccent,
                ).copyWith(fontWeight: AppType.wMedium),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoTile(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    FilmPhoto photo, {
    required bool compact,
  }) {
    final colors = AppTheme.of(context);
    final isCover = roll.coverPhotoPath == photo.filePath;
    final selected = isCover || _selectedPhotoId == photo.id;
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    Offset tapPosition = Offset.zero;

    return InkWell(
      onTapDown: (details) => tapPosition = details.globalPosition,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
          ),
        );
      },
      onSecondaryTapDown: (details) {
        _showPhotoContextMenu(
          context: context,
          globalPosition: details.globalPosition,
          roll: roll,
          photo: photo,
          isCover: isCover,
          compact: compact,
        );
      },
      onLongPress: () {
        _showPhotoContextMenu(
          context: context,
          globalPosition: tapPosition,
          roll: roll,
          photo: photo,
          isCover: isCover,
          compact: compact,
        );
      },
      borderRadius: AppRadius.smAll,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.smAll,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FilmImage(
              path: photo.filePath,
              fit: BoxFit.cover,
              cacheWidth: 400,
              quarterTurns: photo.rotation,
            ),
            // 帧号角标（左下）
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: AppRadius.xsAll,
                ),
                child: Text(
                  frameStr,
                  style: AppType.monoXs(color: _badgeTextColor),
                ),
              ),
            ),
            if (isCover)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: AppRadius.xsAll,
                  ),
                  child: Text(
                    '封面',
                    style: AppType.monoXs(color: colors.onAccent),
                  ),
                ),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: selected ? colors.accent : colors.border,
                      width: selected
                          ? AppStroke.selectStroke
                          : AppStroke.hairline,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 卷信息检查器（expanded 内联 280 / medium 滑出抽屉 300 / compact BottomSheet）
  // ---------------------------------------------------------------------------

  Widget _buildInspectorRow(
    AppColors colors,
    String label,
    String value, {
    required bool desktop,
  }) {
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          Text(
            label,
            style: AppType.xs(desktop: desktop, color: colors.textSecondary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.monoSm(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspectorContent(
    AppColors colors,
    FilmRoll roll, {
    required bool desktop,
  }) {
    final rows = <(String, String)>[
      ('胶卷型号', roll.filmStock),
      ('画幅规格', roll.format.displayName),
      ('使用相机', roll.cameraModel.trim().isEmpty ? '—' : roll.cameraModel.trim()),
      ('开始拍摄', DateFormat('yyyy-MM-dd').format(roll.startDate)),
      ('拍摄地点', roll.endLocation.trim().isEmpty ? '—' : roll.endLocation.trim()),
      ('扫描仪', roll.scanner.trim().isEmpty ? '—' : roll.scanner.trim()),
      ('冲洗暗房', roll.filmLab.trim().isEmpty ? '—' : roll.filmLab.trim()),
      ('底片张数', '${roll.photoCount} / ${roll.format.defaultFrames}'),
      ('状态', roll.status.label),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          _buildInspectorRow(colors, row.$1, row.$2, desktop: desktop),
        if (roll.notes.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: AppSpacing.md),
          Text(
            '备注',
            style: AppType.xs(desktop: desktop, color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            roll.notes.trim(),
            style: AppType.sm(
              desktop: desktop,
              color: colors.textSecondary,
            ).copyWith(height: 1.5),
          ),
        ],
      ],
    );
  }

  Widget _buildInspectorPanel(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
  ) {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          left: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '胶卷信息',
              style: AppType.base(desktop: true, color: colors.textPrimary)
                  .copyWith(fontWeight: AppType.wSemiBold),
            ),
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, thickness: 1, color: colors.border),
            const SizedBox(height: AppSpacing.sm),
            _buildInspectorContent(colors, roll, desktop: true),
          ],
        ),
      ),
    );
  }

  Widget _buildMediumDrawerOverlay(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
  ) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _drawerOpen = false),
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.35)),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: 300,
            height: double.infinity,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              border: Border(
                left: BorderSide(
                  color: colors.borderStrong,
                  width: AppStroke.hairline,
                ),
              ),
              boxShadow: [colors.shadowFloat],
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.xs,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '胶卷信息',
                            style: AppType.base(
                              desktop: true,
                              color: colors.textPrimary,
                            ).copyWith(fontWeight: AppType.wSemiBold),
                          ),
                        ),
                        IconButton(
                          tooltip: '关闭胶卷信息',
                          onPressed: () => setState(() => _drawerOpen = false),
                          style: IconButton.styleFrom(
                            minimumSize: const Size.square(
                              AppBreakpoints.minTouch,
                            ),
                            maximumSize: const Size.square(
                              AppBreakpoints.minTouch,
                            ),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(
                            Icons.close,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.border),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: _buildInspectorContent(colors, roll, desktop: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showCompactInfoSheet(BuildContext context, FilmRoll roll) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheetTop),
            ),
            border: Border(
              top: BorderSide(
                color: colors.borderStrong,
                width: AppStroke.hairline,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: screenHeight * 0.72),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.borderStrong,
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: Text(
                      '胶卷信息',
                      style: AppType.lg(color: colors.textPrimary),
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.border),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      child: _buildInspectorContent(
                        colors,
                        roll,
                        desktop: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 右键 / 长按菜单（圆角 6、1px borderStrong、shadowFloat、项高 32 / 48）
  // ---------------------------------------------------------------------------

  Widget _buildContextMenuItem(
    BuildContext dialogCtx,
    AppColors colors, {
    required IconData icon,
    required String label,
    required Color iconColor,
    required Color textColor,
    required bool enabled,
    required double height,
    required String value,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? () => Navigator.of(dialogCtx).pop(value) : null,
        hoverColor: colors.isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04),
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.base(color: textColor)
                        .copyWith(fontWeight: AppType.wMedium),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPhotoContextMenu({
    required BuildContext context,
    required Offset globalPosition,
    required FilmRoll roll,
    required FilmPhoto photo,
    required bool isCover,
    required bool compact,
  }) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final overlaySize = overlay?.size ?? MediaQuery.sizeOf(context);
    const menuWidth = 208.0;
    final itemHeight = compact ? AppBreakpoints.minTouch : 32.0;
    final menuHeight = AppSpacing.xs * 2 + itemHeight * 3 + 9 + 2;

    Offset target = globalPosition;
    if (target == Offset.zero) {
      target = Offset(overlaySize.width / 2, overlaySize.height / 2);
    }
    final maxLeft = (overlaySize.width - menuWidth - 8).clamp(8.0, double.infinity);
    final left = target.dx < 8.0 ? 8.0 : (target.dx > maxLeft ? maxLeft : target.dx);
    final maxTop = (overlaySize.height - menuHeight - 8).clamp(8.0, double.infinity);
    final top = target.dy < 8.0 ? 8.0 : (target.dy > maxTop ? maxTop : target.dy);

    setState(() => _selectedPhotoId = photo.id);

    final selected = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭底片操作菜单',
      barrierColor: Colors.transparent,
      transitionDuration: AppMotion.micro,
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        final colors = AppTheme.of(ctx);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(ctx).pop(),
          onSecondaryTapDown: (_) => Navigator.of(ctx).pop(),
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    width: menuWidth,
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: colors.borderStrong,
                        width: AppStroke.hairline,
                      ),
                      boxShadow: [colors.shadowFloat],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildContextMenuItem(
                            ctx,
                            colors,
                            icon: isCover
                                ? Icons.bookmark
                                : Icons.bookmark_add_outlined,
                            label: isCover ? '已是胶卷封面' : '设为胶卷封面',
                            iconColor:
                                isCover ? colors.textMuted : colors.accentText,
                            textColor:
                                isCover ? colors.textMuted : colors.textPrimary,
                            enabled: !isCover,
                            height: itemHeight,
                            value: 'set_cover',
                          ),
                          Container(
                            height: 1,
                            margin: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            color: colors.border,
                          ),
                          _buildContextMenuItem(
                            ctx,
                            colors,
                            icon: Icons.fullscreen_outlined,
                            label: '全屏查看底片',
                            iconColor: colors.textSecondary,
                            textColor: colors.textPrimary,
                            enabled: true,
                            height: itemHeight,
                            value: 'view',
                          ),
                          _buildContextMenuItem(
                            ctx,
                            colors,
                            icon: Icons.delete_outline,
                            label: '删除此底片',
                            iconColor: colors.danger,
                            textColor: colors.danger,
                            enabled: true,
                            height: itemHeight,
                            value: 'delete',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted) return;
    setState(() => _selectedPhotoId = null);
    if (selected == null || !context.mounted) return;

    final provider = context.read<VaultProvider>();
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    if (selected == 'set_cover') {
      try {
        await provider.setCoverPhoto(rollId: roll.id, photoPath: photo.filePath);
        if (context.mounted) {
          _showSnack(
            context,
            message: '已将 $frameStr 设为胶卷封面，将在主页卡片呈现',
            duration: const Duration(seconds: 2),
          );
        }
      } catch (e) {
        if (context.mounted) {
          _showSnack(context, message: '设置封面失败: $e', isError: true);
        }
      }
    } else if (selected == 'view') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
        ),
      );
    } else if (selected == 'delete') {
      _confirmDeletePhoto(context, provider, roll, photo);
    }
  }

  // ---------------------------------------------------------------------------
  // 删除确认弹窗与 SnackBar
  // ---------------------------------------------------------------------------

  Future<void> _confirmDeletePhoto(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    FilmPhoto photo,
  ) async {
    final compact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final buttonHeight = compact ? AppBreakpoints.minTouch : 32.0;
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
        final dangerFg =
            colors.isDark ? const Color(0xFF111112) : const Color(0xFFFFFFFF);
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xl,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 360,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: AppRadius.lgAll,
                border: Border.all(
                  color: colors.borderStrong,
                  width: AppStroke.hairline,
                ),
                boxShadow: [colors.shadowFloat],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.delete_outline, size: 20, color: colors.danger),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              '确认删除此底片？',
                              style: AppType.lg(color: colors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text.rich(
                        TextSpan(
                          style: AppType.base(color: colors.textSecondary)
                              .copyWith(height: 1.5),
                          children: [
                            const TextSpan(text: '将从本卷中删除 '),
                            TextSpan(
                              text: frameStr,
                              style: AppType.monoBase(
                                color: colors.textPrimary,
                                fontWeight: AppType.wMedium,
                              ),
                            ),
                            const TextSpan(text: ' 底片。\n此操作不可撤销。'),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              side: BorderSide(
                                color: colors.borderStrong,
                                width: AppStroke.hairline,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.smAll,
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: AppType.base(color: colors.textPrimary)
                                  .copyWith(fontWeight: AppType.wMedium),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.danger,
                              foregroundColor: dangerFg,
                              elevation: 0,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.smAll,
                              ),
                            ),
                            child: Text(
                              '删除',
                              style: AppType.base(color: dangerFg)
                                  .copyWith(fontWeight: AppType.wMedium),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await provider.deletePhoto(rollId: roll.id, photoId: photo.id);
      if (context.mounted) {
        _showSnack(
          context,
          message: '已删除底片 $frameStr',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, message: '删除底片失败: $e', isError: true);
      }
    }
  }

  void _showSnack(
    BuildContext context, {
    required String message,
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final colors = AppTheme.of(context);
    final barColor = isError ? colors.danger : colors.accent;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: colors.surfaceElevated,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: colors.borderStrong,
            width: AppStroke.hairline,
          ),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: barColor, width: 2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                size: 16,
                color: barColor,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: AppType.base(color: colors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
