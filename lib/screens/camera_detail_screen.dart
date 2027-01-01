import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/camera_card.dart' show cameraFormatIcon;
import '../widgets/film_card.dart';
import '../widgets/film_image.dart';
import '../widgets/import_source_dialog.dart';
import '../widgets/vault_shell.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';
import 'roll_detail_screen.dart';

/// 相机详情页（「光学画册 · 策展印样台」）
///
/// - 顶部 Hero 头部：画幅铭牌图标 + 品牌眉标 / 型号 / 画幅标签
///   + 双 KPI（卷胶片 / 张底片，中文 + 等宽数字）+ 钴蓝主按钮「+ 为此机装卷」+ 编辑 / 删除
/// - 2 段视图「底片」｜「胶卷」（带计数）：底片网格点开灯箱；胶卷复用双形态胶卷卡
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
  // 0: 底片, 1: 胶卷
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        final tokens = FilmVaultTokens.of(context);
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
        final bp = VaultBreakpoint.fromWidth(width);
        final compact = bp.isMobile;
        final desktop = width >= FilmVaultBreakpoints.desktopMin;
        final hPad = bp.pagePadding;

        return Scaffold(
          backgroundColor: tokens.bgCanvas,
          body: SafeArea(
            top: true,
            bottom: false,
            child: Column(
              children: [
                _buildTopBar(
                  context,
                  tokens,
                  provider,
                  currentCamera,
                  compact: compact,
                  desktop: desktop,
                  hPad: hPad,
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          compact ? 4 : 8,
                          hPad,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _buildHero(
                            context,
                            tokens,
                            currentCamera,
                            rolls.length,
                            photoItems.length,
                            compact: compact,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          compact ? 14 : 18,
                          hPad,
                          compact ? 12 : 14,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _buildSegmented(
                            tokens,
                            photoCount: photoItems.length,
                            rollCount: rolls.length,
                            compact: compact,
                          ),
                        ),
                      ),
                      if (_selectedTab == 0)
                        ..._buildPhotosSection(
                          context,
                          tokens,
                          photoItems,
                          rolls,
                          currentCamera,
                          compact: compact,
                          expanded: bp.isSidebar,
                          hPad: hPad,
                        )
                      else
                        ..._buildRollsSection(
                          context,
                          tokens,
                          provider,
                          rolls,
                          currentCamera,
                          compact: compact,
                          desktop: desktop,
                          hPad: hPad,
                          width: width,
                        ),
                      SliverToBoxAdapter(
                        child: SizedBox(height: compact ? 24 : 32),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 顶栏：返回 + 页面标题 + 编辑 / 删除
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(
    BuildContext context,
    FilmVaultTokens tokens,
    VaultProvider provider,
    UserCamera camera, {
    required bool compact,
    required bool desktop,
    required double hPad,
  }) {
    final inset = (hPad - 8).clamp(4.0, double.infinity);
    return SizedBox(
      height: 56,
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: '返回',
              onPressed: () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(44),
                maximumSize: const Size.square(44),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                Icons.arrow_back_rounded,
                size: 20,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '相机详情',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.sectionTitle(color: tokens.textSecondary),
              ),
            ),
            if (desktop)
              Tooltip(
                message: '编辑相机',
                child: OutlinedButton.icon(
                  onPressed: () =>
                      AddCameraDialog.show(context, camera: camera),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: tokens.textSecondary,
                  ),
                  label: Text(
                    '编辑相机',
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: tokens.bgSurface,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(color: tokens.borderDefault, width: 1),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(FilmVaultRadii.rSm),
                    ),
                  ),
                ),
              )
            else
              IconButton(
                tooltip: '编辑相机',
                onPressed: () =>
                    AddCameraDialog.show(context, camera: camera),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  maximumSize: const Size.square(44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: tokens.textPrimary,
                ),
              ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: '删除相机',
              onPressed: () =>
                  _confirmDeleteCamera(context, provider, camera),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(44),
                maximumSize: const Size.square(44),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                Icons.delete_outline,
                size: 20,
                color: tokens.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Hero 头部
  // ---------------------------------------------------------------------------

  Widget _buildHero(
    BuildContext context,
    FilmVaultTokens tokens,
    UserCamera camera,
    int rollCount,
    int photoCount, {
    required bool compact,
  }) {
    final brand = (camera.brand ?? '').trim();
    final format = (camera.format ?? '').trim();
    final eyebrow = brand.isNotEmpty ? brand.toUpperCase() : '相机机身';
    final title = camera.name.trim().isEmpty ? camera.fullName : camera.name.trim();

    final identity = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: tokens.bgSurfaceSubtle,
            borderRadius: FilmVaultRadii.mdAll,
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Icon(
            cameraFormatIcon(format),
            size: 26,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.microMono(
                  color: tokens.textTertiary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.displayTitle(
                  desktop: !compact,
                  color: tokens.textPrimary,
                ),
              ),
              if (format.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgSurfaceSubtle,
                    borderRadius: FilmVaultRadii.xsAll,
                  ),
                  child: Text(
                    format,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 15 / 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    Widget kpi(String keyName, int value, String label) {
      return Column(
        key: ValueKey(keyName),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$value',
            maxLines: 1,
            style: FilmVaultType.mono(
              fontSize: 22,
              height: 28 / 22,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontWeight: FontWeight.w500,
              color: tokens.textTertiary,
            ),
          ),
        ],
      );
    }

    final kpis = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        kpi('camera_detail_kpi_rolls', rollCount, '卷胶片'),
        const SizedBox(width: 28),
        kpi('camera_detail_kpi_photos', photoCount, '张底片'),
      ],
    );

    final primary = ElevatedButton.icon(
      key: const ValueKey('camera_detail_add_roll_button'),
      onPressed: () => NewRollSheet.show(
        context,
        initialCameraModel: camera.name,
      ),
      icon: Icon(Icons.add, size: 16, color: tokens.textOnAccent),
      label: const Text('为此机装卷'),
      style: ElevatedButton.styleFrom(
        backgroundColor: tokens.accentBg,
        foregroundColor: tokens.textOnAccent,
        elevation: 0,
        minimumSize: Size(0, compact ? 44 : 38),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Container(
      key: const ValueKey('camera_detail_hero'),
      decoration: tokens.cardDecoration(radius: FilmVaultRadii.rMd),
      padding: EdgeInsets.all(compact ? 16 : 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                identity,
                const SizedBox(height: 14),
                Row(children: [kpis]),
                const SizedBox(height: 16),
                SizedBox(width: double.infinity, child: primary),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: identity),
              const SizedBox(width: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: tokens.borderSubtle, width: 1),
                    right: BorderSide(color: tokens.borderSubtle, width: 1),
                  ),
                ),
                child: kpis,
              ),
              const SizedBox(width: 20),
              primary,
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2 段视图切换：「底片」｜「胶卷」（带计数）
  // ---------------------------------------------------------------------------

  Widget _buildSegmented(
    FilmVaultTokens tokens, {
    required int photoCount,
    required int rollCount,
    required bool compact,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: tokens.bgSurfaceSubtle,
            borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSegmentButton(
                tokens,
                buttonKey: const ValueKey('camera_detail_tab_photos'),
                label: '底片',
                count: photoCount,
                selected: _selectedTab == 0,
                compact: compact,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              const SizedBox(width: 2),
              _buildSegmentButton(
                tokens,
                buttonKey: const ValueKey('camera_detail_tab_rolls'),
                label: '胶卷',
                count: rollCount,
                selected: _selectedTab == 1,
                compact: compact,
                onTap: () => setState(() => _selectedTab = 1),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentButton(
    FilmVaultTokens tokens, {
    required Key buttonKey,
    required String label,
    required int count,
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
  }) {
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: buttonKey,
        color: selected ? tokens.bgSurfaceElevated : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceHover,
          child: SizedBox(
            height: compact ? 44 : 34,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? tokens.textPrimary
                          : tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    maxLines: 1,
                    style: FilmVaultType.mono(
                      fontSize: 11.5,
                      height: 16 / 11.5,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? tokens.textPrimary
                          : tokens.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 通用按钮样式
  // ---------------------------------------------------------------------------

  Widget _buildPrimaryAction(
    FilmVaultTokens tokens, {
    required String label,
    required IconData icon,
    required bool compact,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: tokens.textOnAccent),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: tokens.accentBg,
        foregroundColor: tokens.textOnAccent,
        elevation: 0,
        minimumSize: Size(0, compact ? 44 : 38),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildSecondaryAction(
    FilmVaultTokens tokens, {
    required String label,
    required IconData icon,
    required bool compact,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: tokens.accentText),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.accentText,
        minimumSize: Size(0, compact ? 44 : 38),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: BorderSide(
          color: tokens.accentText.withValues(alpha: 0.45),
          width: 1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 底片网格（expanded 200 / medium 180 / compact 120，4:5，间距 8 / 4）
  // ---------------------------------------------------------------------------

  List<Widget> _buildPhotosSection(
    BuildContext context,
    FilmVaultTokens tokens,
    List<CameraPhotoItem> items,
    List<FilmRoll> rolls,
    UserCamera camera, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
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
                    color: tokens.textTertiary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    hasRolls
                        ? '已记录 ${rolls.length} 卷胶卷，但尚未导入底片'
                        : '这台【${camera.name}】还没有记录任何底片',
                    textAlign: TextAlign.center,
                    style: FilmVaultType.sectionTitle(
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasRolls
                        ? '您可以直接为现有胶卷导入底片照片，或为此机开启新卷'
                        : '为此相机开启第一卷胶卷并导入底片，开启光影档案',
                    textAlign: TextAlign.center,
                    style: FilmVaultType.body(
                      desktop: !compact,
                      color: tokens.textSecondary,
                    ).copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (hasRolls)
                        _buildPrimaryAction(
                          tokens,
                          label: '立即导入底片照片',
                          icon: Icons.add_photo_alternate_outlined,
                          compact: compact,
                          onTap: () => _handleImportForCamera(context, rolls),
                        ),
                      _buildSecondaryAction(
                        tokens,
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
        padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 0),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxExtent,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 0.8,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) =>
                _buildPhotoTile(context, tokens, sortedItems[index]),
            childCount: sortedItems.length,
          ),
        ),
      ),
    ];
  }

  Widget _buildPhotoTile(
    BuildContext context,
    FilmVaultTokens tokens,
    CameraPhotoItem item,
  ) {
    final photo = item.photo;
    final roll = item.roll;
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
            ),
          );
        },
        borderRadius: FilmVaultRadii.smAll,
        hoverColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceSubtle,
                  borderRadius: FilmVaultRadii.smAll,
                  border: Border.all(color: tokens.borderSubtle, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: FilmImage(
                  path: photo.filePath,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  quarterTurns: photo.rotation,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Text(
                  frameStr,
                  maxLines: 1,
                  style: FilmVaultType.mono(
                    fontSize: 11,
                    height: 15 / 11,
                    color: tokens.textTertiary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    roll.filmStock,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.caption(color: tokens.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 胶卷区：复用双形态胶卷卡（0 张 → 片盒卡；≥1 张 → 3:2 画册卡）
  // ---------------------------------------------------------------------------

  List<Widget> _buildRollsSection(
    BuildContext context,
    FilmVaultTokens tokens,
    VaultProvider provider,
    List<FilmRoll> rolls,
    UserCamera camera, {
    required bool compact,
    required bool desktop,
    required double hPad,
    required double width,
  }) {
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
                    color: tokens.textTertiary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '暂无使用【${camera.name}】拍摄的胶卷',
                    textAlign: TextAlign.center,
                    style: FilmVaultType.sectionTitle(
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '为这台相机装填一卷胶卷，开始记录每次按动快门的光影',
                    textAlign: TextAlign.center,
                    style: FilmVaultType.body(
                      desktop: !compact,
                      color: tokens.textSecondary,
                    ).copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  _buildPrimaryAction(
                    tokens,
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

    final zeroRolls = rolls.where((r) => r.photoCount == 0).toList();
    final albumRolls = rolls.where((r) => r.photoCount > 0).toList();
    final textScaler = MediaQuery.textScalerOf(context);
    final innerWidth = (width - hPad * 2).clamp(0.0, double.infinity);
    final gap = compact ? 8.0 : 12.0;
    final maxExtent = desktop ? 320.0 : 300.0;
    final columns = compact
        ? 1
        : (innerWidth / (maxExtent + gap)).ceil().clamp(1, 64).toInt();
    final cardWidth = compact
        ? innerWidth
        : (innerWidth - gap * (columns - 1)) / columns;

    Widget buildCard(FilmRoll roll, FilmCardVariant variant) {
      return FilmCard(
        roll: roll,
        variant: variant,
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

    Widget sliverFor(
      List<FilmRoll> items,
      FilmCardVariant variant,
      double topPadding,
    ) {
      if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
      final extent = compact
          ? null
          : FilmCard.gridMainAxisExtent(
              variant: variant,
              cardWidth: cardWidth,
              textScaler: textScaler,
              rolls: items,
              desktop: desktop,
              baseStyle: DefaultTextStyle.of(context).style,
              isLiquid: FilmVaultTokens.of(context).isLiquidGlass,
            );
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(hPad, topPadding, hPad, 0),
        sliver: compact
            ? SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: EdgeInsets.only(bottom: gap),
                    child: buildCard(items[index], variant),
                  ),
                  childCount: items.length,
                ),
              )
            : SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: gap,
                  mainAxisSpacing: gap,
                  mainAxisExtent: extent,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => buildCard(items[index], variant),
                  childCount: items.length,
                ),
              ),
      );
    }

    final betweenGap =
        (zeroRolls.isNotEmpty && albumRolls.isNotEmpty) ? (compact ? 4.0 : 12.0) : 0.0;

    return [
      sliverFor(zeroRolls, FilmCardVariant.cassette, 0),
      sliverFor(albumRolls, FilmCardVariant.album, betweenGap),
    ];
  }

  // ---------------------------------------------------------------------------
  // 多卷选择弹窗：compact BottomSheet / >=600 Dialog（宽 320 圆角 14）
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
        MediaQuery.sizeOf(context).width < FilmVaultBreakpoints.tabletMin;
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
          final tokens = FilmVaultTokens.of(ctx);
          return Container(
            decoration: BoxDecoration(
              color: tokens.bgSurfaceElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FilmVaultRadii.rLg),
              ),
              border: Border(
                top: BorderSide(color: tokens.borderDefault, width: 1),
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
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: tokens.borderDefault,
                          borderRadius:
                              BorderRadius.circular(FilmVaultRadii.rFull),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: FilmVaultType.sectionTitle(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: tokens.borderSubtle,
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
        final tokens = FilmVaultTokens.of(ctx);
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: FilmVaultRadii.lgAll,
                border: Border.all(color: tokens.borderDefault, width: 1),
                boxShadow: tokens.modalShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: FilmVaultType.sectionTitle(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: tokens.borderSubtle,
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
    final tokens = FilmVaultTokens.of(context);
    final barColor = isError ? tokens.danger : tokens.accentBg;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: tokens.bgSurfaceElevated,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
          side: BorderSide(color: tokens.borderDefault, width: 1),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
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
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: FilmVaultType.body(
                    desktop: true,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 通用删除确认弹窗（宽 360 桌面 / 视口-48 移动）
  // ---------------------------------------------------------------------------

  Future<bool?> _showDangerConfirmDialog(
    BuildContext context, {
    required String title,
    required Widget Function(FilmVaultTokens tokens) bodyBuilder,
    required String confirmLabel,
  }) {
    final compact =
        MediaQuery.sizeOf(context).width < FilmVaultBreakpoints.tabletMin;
    final buttonHeight = compact ? 44.0 : 34.0;
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final tokens = FilmVaultTokens.of(ctx);
        // 危险按钮前景：Dark 用画布深墨压在浅红 danger 上，Light 用白字压在深红上
        final dangerFg = tokens.isDark ? tokens.bgCanvas : tokens.textOnAccent;
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 360,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: FilmVaultRadii.lgAll,
                border: Border.all(color: tokens.borderDefault, width: 1),
                boxShadow: tokens.modalShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: tokens.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: FilmVaultType.pageTitle(
                                desktop: true,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      bodyBuilder(tokens),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: tokens.textPrimary,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              side: BorderSide(
                                color: tokens.borderDefault,
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FilmVaultRadii.rSm),
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                fontWeight: FontWeight.w500,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: tokens.danger,
                              foregroundColor: dangerFg,
                              elevation: 0,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FilmVaultRadii.rSm),
                              ),
                            ),
                            child: Text(
                              confirmLabel,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                fontWeight: FontWeight.w600,
                                color: dangerFg,
                              ),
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
      bodyBuilder: (tokens) => Text(
        '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
        style: FilmVaultType.body(
          desktop: true,
          color: tokens.textSecondary,
        ).copyWith(height: 1.5),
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
      bodyBuilder: (tokens) {
        final base = FilmVaultType.body(
          desktop: true,
          color: tokens.textSecondary,
        ).copyWith(height: 1.5);
        return Text.rich(
          TextSpan(
            style: base,
            children: [
              const TextSpan(text: '删除【'),
              TextSpan(
                text: roll.filmStock,
                style: base.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const TextSpan(text: '】将移除该胶卷及内部关联的 '),
              TextSpan(
                text: '${roll.photoCount}',
                style: FilmVaultType.mono(
                  fontSize: 13.5,
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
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

/// 多卷选择弹窗中的单行选项（左 6px 乳剂色点 + 右等宽日期与张数 + 悬停左侧 2px 强调竖条）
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
    final tokens = FilmVaultTokens.of(context);
    final roll = widget.roll;
    final dotColor = tokens.emulsionColor(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final height = widget.compact ? 48.0 : 40.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? tokens.bgSurfaceSubtle : Colors.transparent,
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
                    child: Container(width: 2, color: tokens.accentBg),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 20 : 16,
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
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          roll.filmStock,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FilmVaultType.body(
                            desktop: !widget.compact,
                            color: tokens.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$dateStr · ${roll.photoCount} 张',
                        maxLines: 1,
                        style: FilmVaultType.mono(
                          fontSize: 11.5,
                          height: 16 / 11.5,
                          color: tokens.textTertiary,
                        ),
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
