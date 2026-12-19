import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/film_card.dart';
import '../widgets/film_image.dart';
import '../widgets/import_source_dialog.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';
import 'roll_detail_screen.dart';

/// 相机详情与底片浏览页面
class CameraDetailScreen extends StatefulWidget {
  final UserCamera camera;

  const CameraDetailScreen({
    super.key,
    required this.camera,
  });

  @override
  State<CameraDetailScreen> createState() => _CameraDetailScreenState();
}

class _CameraDetailScreenState extends State<CameraDetailScreen> {
  static const Color _badgeTextColor = Color(0xFFEAEAEA);

  // 0: 底片, 1: 胶卷
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        final colors = AppTheme.of(context);
        // 获取最新相机数据（支持编辑后同步）
        final currentCamera = provider.cameras.firstWhere(
          (c) => c.id == widget.camera.id,
          orElse: () => widget.camera,
        );

        final rolls = provider.getRollsByCamera(
          currentCamera.name,
          fullName: currentCamera.fullName,
          cameraId: currentCamera.id,
        );
        final photoItems = provider.getPhotosByCamera(
          currentCamera.name,
          fullName: currentCamera.fullName,
          cameraId: currentCamera.id,
        );

        final width = MediaQuery.sizeOf(context).width;
        final compact = width < AppBreakpoints.compactMax;
        final expanded = width >= AppBreakpoints.expandedMin;
        final hPad = compact ? AppSpacing.lg : AppSpacing.xl;

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: compact ? 56 : 48,
            title: Text(
              currentCamera.fullName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.lg(desktop: !compact, color: colors.textPrimary),
            ),
            actions: [
              IconButton(
                tooltip: '编辑相机',
                onPressed: () =>
                    AddCameraDialog.show(context, camera: currentCamera),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  maximumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: colors.textPrimary,
                ),
              ),
              IconButton(
                tooltip: '删除相机',
                onPressed: () =>
                    _confirmDeleteCamera(context, provider, currentCamera),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  maximumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: colors.danger,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              // 1. 全宽平铺头部区
              SliverToBoxAdapter(
                child: _buildHeader(
                  context,
                  colors,
                  currentCamera,
                  rolls.length,
                  photoItems.length,
                  compact: compact,
                  hPad: hPad,
                ),
              ),

              // 2. 下划线式分段 Tab
              SliverToBoxAdapter(
                child: _buildTabBar(
                  context,
                  colors,
                  photoItems.length,
                  rolls.length,
                  compact: compact,
                  hPad: hPad,
                ),
              ),

              // 3. 内容区
              if (_selectedTab == 0)
                ..._buildPhotosSection(
                  context,
                  photoItems,
                  rolls,
                  currentCamera,
                  compact: compact,
                  expanded: expanded,
                  hPad: hPad,
                )
              else
                ..._buildRollsSection(
                  context,
                  provider,
                  rolls,
                  currentCamera,
                  compact: compact,
                  expanded: expanded,
                  hPad: hPad,
                ),

              SliverToBoxAdapter(
                child: SizedBox(height: compact ? AppSpacing.xl : AppSpacing.xxl),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 全宽平铺头部区（下沿 1px hairline，左 64×64 头像区 + 右机型名 / 色点 / 统计）
  // ---------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    AppColors colors,
    UserCamera camera,
    int rollCount,
    int photoCount, {
    required bool compact,
    required double hPad,
  }) {
    final format = camera.format?.trim() ?? '';
    final brand = camera.brand?.trim() ?? '';
    final subtitle = brand.isEmpty ? '相机机身' : brand;

    return Container(
      padding: EdgeInsets.fromLTRB(hPad, AppSpacing.lg, hPad, AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(
          bottom: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: colors.border,
                width: AppStroke.hairline,
              ),
            ),
            child: Icon(
              Icons.photo_camera_outlined,
              size: 28,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        camera.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.lg(
                          desktop: !compact,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (format.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: AppRadius.xsAll,
                          border: Border.all(
                            color: colors.border,
                            width: AppStroke.hairline,
                          ),
                        ),
                        child: Text(
                          format,
                          style: AppType.monoXs(color: colors.textSecondary),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.brandTextColorForStock(camera.fullName),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sm(
                          desktop: !compact,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '胶卷 $rollCount 卷',
                      style: AppType.monoSm(color: colors.textPrimary),
                    ),
                    Text(
                      '底片 $photoCount 张',
                      style: AppType.monoSm(color: colors.textMuted),
                    ),
                    TextButton.icon(
                      onPressed: () => NewRollSheet.show(
                        context,
                        initialCameraModel: camera.name,
                      ),
                      icon: Icon(Icons.add, size: 16, color: colors.accentText),
                      label: Text(
                        '为此机装卷',
                        style: AppType.sm(
                          desktop: !compact,
                          color: colors.accentText,
                          fontWeight: AppType.wMedium,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: Size(
                          compact ? 48 : 0,
                          compact ? 48 : 32,
                        ),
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 下划线式分段 Tab（高 40 指针 / 48 触控，选中 2px accent 下划线）
  // ---------------------------------------------------------------------------

  Widget _buildTabBar(
    BuildContext context,
    AppColors colors,
    int photoCount,
    int rollCount, {
    required bool compact,
    required double hPad,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(
          bottom: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: Row(
        children: [
          _buildTabItem(
            colors,
            label: '底片',
            count: photoCount,
            selected: _selectedTab == 0,
            compact: compact,
            onTap: () => setState(() => _selectedTab = 0),
          ),
          const SizedBox(width: AppSpacing.xs),
          _buildTabItem(
            colors,
            label: '胶卷',
            count: rollCount,
            selected: _selectedTab == 1,
            compact: compact,
            onTap: () => setState(() => _selectedTab = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(
    AppColors colors, {
    required String label,
    required int count,
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
  }) {
    final height = compact ? 48.0 : 40.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppType.base(
                        desktop: !compact,
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ).copyWith(
                        fontWeight: selected
                            ? AppType.wSemiBold
                            : AppType.wMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: AppType.monoSm(
                        color: selected
                            ? colors.textPrimary
                            : colors.textMuted,
                        fontWeight: selected
                            ? AppType.wMedium
                            : AppType.wRegular,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(height: 2, color: colors.accent),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 通用按钮样式
  // ---------------------------------------------------------------------------

  Widget _buildPrimaryAction(
    BuildContext context,
    AppColors colors, {
    required String label,
    required IconData icon,
    required bool compact,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: colors.onAccent),
      label: Text(label),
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
    );
  }

  Widget _buildSecondaryAction(
    BuildContext context,
    AppColors colors, {
    required String label,
    required IconData icon,
    required bool compact,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: colors.accentText),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.accentText,
        minimumSize: Size(0, compact ? AppBreakpoints.minTouch : 36),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        side: BorderSide(
          color: colors.accentText.withValues(alpha: 0.5),
          width: AppStroke.hairline,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: AppType.base(
          color: colors.accentText,
        ).copyWith(fontWeight: AppType.wMedium),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 底片网格（expanded 200 / medium 180 / compact 120，4:5，间距 8 / 4）
  // ---------------------------------------------------------------------------

  List<Widget> _buildPhotosSection(
    BuildContext context,
    List<CameraPhotoItem> items,
    List<FilmRoll> rolls,
    UserCamera camera, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
    final colors = AppTheme.of(context);
    if (items.isEmpty) {
      final hasRolls = rolls.isNotEmpty;
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 40),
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
                    hasRolls
                        ? '已记录 ${rolls.length} 卷胶卷，但尚未导入底片'
                        : '这台【${camera.name}】还没有记录任何底片',
                    style: AppType.lg(
                      desktop: !compact,
                      color: colors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    hasRolls
                        ? '您可以直接为现有胶卷导入底片照片，或为此机开启新卷'
                        : '为此相机开启第一卷胶卷并导入底片，开启光影档案',
                    textAlign: TextAlign.center,
                    style: AppType.base(
                      desktop: !compact,
                      color: colors.textMuted,
                    ).copyWith(height: 1.5),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.center,
                    children: [
                      if (hasRolls)
                        _buildPrimaryAction(
                          context,
                          colors,
                          label: '立即导入底片照片',
                          icon: Icons.add_photo_alternate_outlined,
                          compact: compact,
                          onTap: () => _handleImportForCamera(context, rolls),
                        ),
                      _buildSecondaryAction(
                        context,
                        colors,
                        label: '为此机开启新卷',
                        icon: Icons.add,
                        compact: compact,
                        onTap: () => NewRollSheet.show(
                          context,
                          initialCameraModel: camera.name,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    // 按底片序号从小到大升序排列（同卷内按 #01, #02... 递增，多卷时按最新卷优先）
    final sortedItems = List<CameraPhotoItem>.from(items)
      ..sort((a, b) {
        if (a.roll.id == b.roll.id) {
          final frameCompare =
              a.photo.frameNumber.compareTo(b.photo.frameNumber);
          if (frameCompare != 0) return frameCompare;
          final dateA = a.photo.captureDate ?? a.photo.importedAt;
          final dateB = b.photo.captureDate ?? b.photo.importedAt;
          return dateA.compareTo(dateB);
        }
        return b.roll.startDate.compareTo(a.roll.startDate);
      });

    final spacing = compact ? 4.0 : 8.0;
    final maxExtent = expanded ? 200.0 : (compact ? 120.0 : 180.0);

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, AppSpacing.md, hPad, 0),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxExtent,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 0.8,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) =>
                _buildPhotoTile(context, colors, sortedItems[index]),
            childCount: sortedItems.length,
          ),
        ),
      ),
    ];
  }

  Widget _buildPhotoTile(
    BuildContext context,
    AppColors colors,
    CameraPhotoItem item,
  ) {
    final photo = item.photo;
    final roll = item.roll;
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
          ),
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

            // 顶部：胶卷型号角标（纯色 #000@55%）
            Positioned(
              top: 6,
              left: 6,
              right: 6,
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: AppRadius.xsAll,
                  ),
                  child: Text(
                    roll.filmStock,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.monoXs(color: _badgeTextColor),
                  ),
                ),
              ),
            ),

            // 左下：帧号角标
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

            // 右下：旋转角度角标
            if (photo.rotation != 0)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: AppRadius.xsAll,
                  ),
                  child: Text(
                    '${photo.rotation * 90}°',
                    style: AppType.monoXs(color: _badgeTextColor),
                  ),
                ),
              ),

            // 顶层 1px 描边
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: colors.border,
                      width: AppStroke.hairline,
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
  // 胶卷区：expanded Grid 320 / medium Grid 300 / compact 单列 List（左右对称 16）
  // ---------------------------------------------------------------------------

  List<Widget> _buildRollsSection(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> rolls,
    UserCamera camera, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
    final colors = AppTheme.of(context);
    if (rolls.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 40),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.camera_roll_outlined,
                    size: 32,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '暂无使用【${camera.name}】拍摄的胶卷',
                    style: AppType.lg(
                      desktop: !compact,
                      color: colors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '为这台相机装填一卷胶卷，开始记录每次按动快门的光影',
                    textAlign: TextAlign.center,
                    style: AppType.base(
                      desktop: !compact,
                      color: colors.textMuted,
                    ).copyWith(height: 1.5),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _buildPrimaryAction(
                    context,
                    colors,
                    label: '装填新胶卷',
                    icon: Icons.add,
                    compact: compact,
                    onTap: () => NewRollSheet.show(
                      context,
                      initialCameraModel: camera.name,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    Widget buildCard(FilmRoll roll) {
      return FilmCard(
        roll: roll,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RollDetailScreen(rollId: roll.id),
            ),
          );
        },
        onImportPressed: () {
          ImportSourceDialog.show(context: context, roll: roll);
        },
        onEditPressed: () {
          NewRollSheet.show(context, roll: roll);
        },
        onStatusChanged: (nextStatus) {
          _changeRollStatus(context, provider, roll, nextStatus);
        },
        onDeletePressed: () {
          _confirmDeleteRoll(context, provider, roll);
        },
      );
    }

    if (compact) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, AppSpacing.md, hPad, 0),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: buildCard(rolls[index]),
              ),
              childCount: rolls.length,
            ),
          ),
        ),
      ];
    }

    final width = MediaQuery.sizeOf(context).width;
    final innerWidth = width - hPad * 2;
    final maxExtent = expanded ? 320.0 : 300.0;
    final columns = (innerWidth / (maxExtent + AppSpacing.md))
        .ceil()
        .clamp(1, 64)
        .toInt();
    final cardWidth =
        (innerWidth - AppSpacing.md * (columns - 1)) / columns;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final mainAxisExtent = _gridMainAxisExtent(
      cardWidth: cardWidth,
      textScale: textScale,
      desktop: true,
    );

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, AppSpacing.md, hPad, 0),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            mainAxisExtent: mainAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => buildCard(rolls[index]),
            childCount: rolls.length,
          ),
        ),
      ),
    ];
  }

  /// 网格卡片高度：封面 4:3 + 信息区（随系统字号缩放自适应，避免 1.3x 溢出）
  double _gridMainAxisExtent({
    required double cardWidth,
    required double textScale,
    required bool desktop,
  }) {
    final coverHeight = cardWidth * 3 / 4;
    final baseSize = desktop ? AppType.baseDesktop : AppType.baseMobile;
    final smSize = desktop ? AppType.smDesktop : AppType.smMobile;
    final row1 = desktop
        ? (baseSize * 1.45 * textScale > 32.0
            ? baseSize * 1.45 * textScale
            : 32.0)
        : baseSize * 1.45 * textScale;
    final row2 = smSize * 1.3 * textScale;
    final row3 = AppType.smMobile * 1.3 * textScale;
    final infoHeight =
        AppSpacing.md * 2 + row1 + row2 + AppSpacing.sm + row3 + 6.0;
    return coverHeight + AppStroke.hairline + infoHeight;
  }

  // ---------------------------------------------------------------------------
  // 多卷选择弹窗：compact BottomSheet（顶圆角 12）/ >=720 Dialog（宽 320 圆角 8）
  // ---------------------------------------------------------------------------

  void _handleImportForCamera(BuildContext context, List<FilmRoll> rolls) {
    if (rolls.isEmpty) return;
    if (rolls.length == 1) {
      ImportSourceDialog.show(context: context, roll: rolls.first);
      return;
    }
    _showRollPicker(context, rolls);
  }

  void _showRollPicker(BuildContext context, List<FilmRoll> rolls) {
    final compact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final screenHeight = MediaQuery.sizeOf(context).height;

    void pick(BuildContext dialogCtx, FilmRoll roll) {
      Navigator.of(dialogCtx).pop();
      ImportSourceDialog.show(context: context, roll: roll);
    }

    if (compact) {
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
                constraints: BoxConstraints(maxHeight: screenHeight * 0.6),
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
                        '选择要导入底片的胶卷',
                        style: AppType.lg(color: colors.textPrimary),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: colors.border),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.border,
                        ),
                        itemBuilder: (_, index) => _CameraRollPickerRow(
                          roll: rolls[index],
                          compact: true,
                          onTap: () => pick(ctx, rolls[index]),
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
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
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
            constraints: const BoxConstraints(maxWidth: 320),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: AppType.lg(color: colors.textPrimary),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: colors.border),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.border,
                        ),
                        itemBuilder: (_, index) => _CameraRollPickerRow(
                          roll: rolls[index],
                          compact: false,
                          onTap: () => pick(ctx, rolls[index]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 业务逻辑
  // ---------------------------------------------------------------------------

  Future<void> _changeRollStatus(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    RollStatus nextStatus,
  ) async {
    if (roll.status == nextStatus) return;
    try {
      await provider.updateRoll(roll.copyWith(status: nextStatus));
      if (context.mounted) {
        _showSnack(
          context,
          message: '已将【${roll.filmStock}】标记为${nextStatus.label}',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, message: '更新胶卷状态失败: $e', isError: true);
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

  // ---------------------------------------------------------------------------
  // 通用删除确认弹窗（宽 360 桌面 / 视口-48 移动，圆角 8，内距 16）
  // ---------------------------------------------------------------------------

  Future<bool?> _showDangerConfirmDialog(
    BuildContext context, {
    required String title,
    required Widget Function(AppColors colors) bodyBuilder,
    required String confirmLabel,
  }) {
    final compact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final buttonHeight = compact ? AppBreakpoints.minTouch : 32.0;
    return showDialog<bool>(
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
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: colors.danger,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              title,
                              style: AppType.lg(color: colors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      bodyBuilder(colors),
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
                              confirmLabel,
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
  }

  Future<void> _confirmDeleteCamera(
    BuildContext context,
    VaultProvider provider,
    UserCamera camera,
  ) async {
    final confirmed = await _showDangerConfirmDialog(
      context,
      title: '确认删除该相机？',
      confirmLabel: '确认删除',
      bodyBuilder: (colors) => Text(
        '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
        style: AppType.base(color: colors.textSecondary).copyWith(height: 1.5),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await provider.deleteCamera(camera.id);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, message: '删除相机失败: $e', isError: true);
      }
    }
  }

  Future<void> _confirmDeleteRoll(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
  ) async {
    final confirmed = await _showDangerConfirmDialog(
      context,
      title: '确认删除该卷？',
      confirmLabel: '确认删除',
      bodyBuilder: (colors) {
        final base = AppType.base(color: colors.textSecondary).copyWith(
          height: 1.5,
        );
        return Text.rich(
          TextSpan(
            style: base,
            children: [
              const TextSpan(text: '删除【'),
              TextSpan(
                text: roll.filmStock,
                style: base.copyWith(
                  color: colors.textPrimary,
                  fontWeight: AppType.wMedium,
                ),
              ),
              const TextSpan(text: '】将移除该胶卷及内部关联的 '),
              TextSpan(
                text: '${roll.photoCount}',
                style: AppType.monoBase(
                  color: colors.textPrimary,
                  fontWeight: AppType.wMedium,
                ),
              ),
              const TextSpan(text: ' 张底片记录。'),
            ],
          ),
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await provider.deleteRoll(roll.id);
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, message: '删除胶卷失败: $e', isError: true);
      }
    }
  }
}

/// 多卷选择弹窗中的单行选项（左 6px 分类色点 + 右等宽日期与张数 + 悬停左侧 2px accent 竖条）
class _CameraRollPickerRow extends StatefulWidget {
  final FilmRoll roll;
  final bool compact;
  final VoidCallback onTap;

  const _CameraRollPickerRow({
    required this.roll,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_CameraRollPickerRow> createState() => _CameraRollPickerRowState();
}

class _CameraRollPickerRowState extends State<_CameraRollPickerRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final roll = widget.roll;
    final dotColor = colors.brandTextColorForStock(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final height = widget.compact ? 48.0 : 36.0;
    final hoverTint = colors.isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? hoverTint : Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: SizedBox(
            height: height,
            child: Stack(
              children: [
                if (_hovered)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: colors.accent),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact
                        ? AppSpacing.lg
                        : AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          roll.filmStock,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.base(
                            desktop: !widget.compact,
                            color: colors.textPrimary,
                          ).copyWith(fontWeight: AppType.wMedium),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '$dateStr · ${roll.photoCount} 张',
                        style: AppType.monoSm(color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
