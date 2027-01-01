import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/film_vault_tokens.dart';
import 'film_image.dart';
import 'glass/glass_surface.dart';

/// 画幅机身铭牌图标：按画幅归类（120 中画幅 / 4×5 大画幅 / 135 默认）
IconData cameraFormatIcon(String? format) {
  final f = (format ?? '').trim().toLowerCase();
  if (f.contains('120') ||
      f.contains('中画幅') ||
      f.contains('6x') ||
      f.contains('6×')) {
    return Icons.crop_square_rounded;
  }
  if (f.contains('4×5') || f.contains('4x5') || f.contains('大画幅')) {
    return Icons.crop_landscape_rounded;
  }
  return Icons.photo_camera_outlined;
}

/// 相机机身铭牌卡（「光学画册 · 策展印样台」）
///
/// - 主区：画幅铭牌图标 + 品牌眉标 / 型号标题 / 画幅标签 + 快捷 `+ 装卷`
/// - 中段：统一中文统计「X 卷胶片 · Y 张底片」（等宽数字，tabularFigures）
/// - 底部：4 联等宽 4:3 缩略胶片条（最新胶卷前 4 张，不足用轻量虚线占位槽）
/// - 桌面端 Hover 信息区微操作 + 右键菜单；移动 / 平板端 `⋯` 底部操作单
class CameraCard extends StatefulWidget {
  final UserCamera camera;
  final int rollCount;
  final List<CameraPhotoItem> photoItems;
  final VoidCallback onTap;
  final VoidCallback onAddRollPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onImportPressed;

  /// 选中态：2px 强调外框（不缩放）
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

  /// 估算网格单元高度（首页相机库 SliverGrid 使用，与卡片内部排版同源）
  static double gridMainAxisExtent({
    required double cardWidth,
    required TextScaler textScaler,
    required bool desktop,
  }) {
    final scale = textScaler.scale(1.0);
    final inner = cardWidth - 2; // 1px 边框 × 2
    // 铭牌信息列：眉标 15 + 2 + 标题 20 + 2 + 画幅标签 (15 + 2)
    final infoHeight = 50.0 * scale + 6.0;
    final nameplate = 16 + math.max(44.0, infoHeight + 2) + 12;
    // 统计条：上下内距 + 操作热区（桌面 24 / 触控 44）+ 上下描边
    final strip = (desktop ? 12.0 : 8.0) +
        math.max(desktop ? 24.0 : 44.0, 16.0 * scale) +
        2;
    // 4 联 4:3 缩略条
    final slotWidth = math.max(0.0, (inner - 28 - 24) / 4);
    final filmstrip = 10 + slotWidth * 3 / 4 + 12;
    return nameplate + strip + filmstrip + 2;
  }

  @override
  State<CameraCard> createState() => _CameraCardState();
}

class _CameraCardState extends State<CameraCard> {
  static const Duration _hoverDuration = Duration(milliseconds: 180);
  static const Curve _hoverCurve = Cubic(0.22, 1, 0.36, 1);

  bool _hovered = false;

  /// 最新胶卷优先，同卷内按帧号升序取前 4 张
  List<CameraPhotoItem> _thumbs() {
    if (widget.photoItems.isEmpty) return const [];
    final sorted = List<CameraPhotoItem>.from(widget.photoItems)
      ..sort((a, b) {
        final rollCmp = b.roll.startDate.compareTo(a.roll.startDate);
        if (rollCmp != 0) return rollCmp;
        return a.photo.frameNumber.compareTo(b.photo.frameNumber);
      });
    return sorted.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= FilmVaultBreakpoints.desktopMin;
    final thumbs = _thumbs();
    final liquid = tokens.isLiquidGlass;
    final cardRadius = BorderRadius.circular(
      liquid ? tokens.glass.radiusCard : FilmVaultRadii.rMd,
    );
    final surface = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: cardRadius,
        onTap: widget.onTap,
        onSecondaryTapDown: isDesktop
            ? (details) => _showContextMenu(details.globalPosition)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildNameplate(tokens, isDesktop: isDesktop),
            _buildStatsStrip(tokens, isDesktop: isDesktop),
            _buildFilmstrip(tokens, thumbs, isDesktop: isDesktop),
          ],
        ),
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: CardGlassShell(
        containerKey: ValueKey('camera_card_${widget.camera.id}'),
        fillKey: ValueKey('camera_card_fill_${widget.camera.id}'),
        sheenKey: ValueKey('camera_card_sheen_${widget.camera.id}'),
        rimKey: ValueKey('camera_card_rim_${widget.camera.id}'),
        borderRadius: cardRadius,
        duration: liquid ? const Duration(milliseconds: 160) : _hoverDuration,
        curve: liquid ? Curves.easeOutCubic : _hoverCurve,
        hovered: _hovered,
        selected: widget.selected,
        child: surface,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 机身铭牌主区
  // ---------------------------------------------------------------------------

  Widget _buildNameplate(FilmVaultTokens tokens, {required bool isDesktop}) {
    final camera = widget.camera;
    final brand = (camera.brand ?? '').trim();
    final format = (camera.format ?? '').trim();
    final eyebrow = brand.isNotEmpty ? brand.toUpperCase() : '相机机身';
    final title = camera.name.trim().isEmpty ? camera.fullName : camera.name.trim();

    return Padding(
      key: ValueKey('camera_nameplate_${camera.id}'),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tokens.bgSurfaceSubtle,
              borderRadius: FilmVaultRadii.smAll,
              border: Border.all(color: tokens.borderSubtle, width: 1),
            ),
            child: Icon(
              cameraFormatIcon(format),
              size: 22,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.cardTitle(
                    desktop: isDesktop,
                    color: tokens.textPrimary,
                  ),
                ),
                if (format.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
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
          const SizedBox(width: 8),
          _buildAddRollButton(tokens, isDesktop: isDesktop),
        ],
      ),
    );
  }

  Widget _buildAddRollButton(
    FilmVaultTokens tokens, {
    required bool isDesktop,
  }) {
    return Tooltip(
      message: '为此机装卷',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('camera_add_roll_${widget.camera.id}'),
          onTap: widget.onAddRollPressed,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
          hoverColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: isDesktop ? 0 : FilmVaultSpacing.minTouch,
              minHeight: isDesktop ? 28 : FilmVaultSpacing.minTouch,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                height: isDesktop ? 26 : 30,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceSubtle,
                  borderRadius: FilmVaultRadii.xsAll,
                  border: Border.all(color: tokens.borderSubtle, width: 1),
                ),
                child: Text(
                  '+ 装卷',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 16 / 11.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                    fontFeatures: FilmVaultType.tabularFigures,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 统一中文统计条 + 操作区
  // ---------------------------------------------------------------------------

  Widget _buildStatsStrip(FilmVaultTokens tokens, {required bool isDesktop}) {
    final photoCount = widget.photoItems.length;
    final statsStyle = TextStyle(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      color: tokens.textSecondary,
      fontFeatures: FilmVaultType.tabularFigures,
    );
    final numStyle = statsStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: tokens.textPrimary,
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: isDesktop ? 6 : 4,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: tokens.borderSubtle, width: 1),
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: statsStyle,
                children: [
                  TextSpan(text: '${widget.rollCount}', style: numStyle),
                  const TextSpan(text: ' 卷胶片 · '),
                  TextSpan(text: '$photoCount', style: numStyle),
                  const TextSpan(text: ' 张底片'),
                ],
              ),
              key: ValueKey('camera_stats_${widget.camera.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isDesktop) ..._buildHoverActions(tokens) else _buildMoreButton(tokens),
          if (isDesktop)
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: tokens.textTertiary,
            ),
        ],
      ),
    );
  }

  List<Widget> _buildHoverActions(FilmVaultTokens tokens) {
    return [
      AnimatedOpacity(
        opacity: _hovered ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: IgnorePointer(
          ignoring: !_hovered,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CameraMicroAction(
                tooltip: '编辑信息',
                icon: Icons.edit_outlined,
                color: tokens.textSecondary,
                onTap: widget.onEditPressed,
              ),
              _CameraMicroAction(
                tooltip: '删除相机',
                icon: Icons.delete_outline,
                color: tokens.danger,
                onTap: widget.onDeletePressed,
              ),
              _buildMenuButton(tokens),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildMenuButton(FilmVaultTokens tokens) {
    return PopupMenuButton<String>(
      tooltip: '相机操作',
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      color: tokens.bgSurfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
        side: BorderSide(color: tokens.borderDefault, width: 1),
      ),
      onSelected: _dispatchMenuValue,
      itemBuilder: (context) => _buildMenuItems(tokens, height: 38),
      child: SizedBox(
        width: 24,
        height: 24,
        child: Icon(Icons.more_vert, size: 16, color: tokens.textSecondary),
      ),
    );
  }

  Widget _buildMoreButton(FilmVaultTokens tokens) {
    return Tooltip(
      message: '相机操作',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('camera_more_${widget.camera.id}'),
          onTap: _showActionSheet,
          customBorder: const CircleBorder(),
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            width: FilmVaultSpacing.minTouch,
            height: FilmVaultSpacing.minTouch,
            child: Icon(
              Icons.more_vert,
              size: 20,
              color: tokens.textTertiary,
            ),
          ),
        ),
      ),
    );
  }

  List<PopupMenuEntry<String>> _buildMenuItems(
    FilmVaultTokens tokens, {
    required double height,
  }) {
    return [
      PopupMenuItem<String>(
        value: 'add_roll',
        height: height,
        child: _menuRow(
          tokens,
          icon: Icons.add,
          color: tokens.accentText,
          label: '为此机装卷',
        ),
      ),
      PopupMenuItem<String>(
        value: 'edit',
        height: height,
        child: _menuRow(
          tokens,
          icon: Icons.edit_outlined,
          color: tokens.textSecondary,
          label: '编辑信息',
        ),
      ),
      const PopupMenuDivider(height: 9),
      PopupMenuItem<String>(
        value: 'delete',
        height: height,
        child: _menuRow(
          tokens,
          icon: Icons.delete_outline,
          color: tokens.danger,
          label: '删除相机',
          textColor: tokens.danger,
        ),
      ),
    ];
  }

  Widget _menuRow(
    FilmVaultTokens tokens, {
    required IconData icon,
    required Color color,
    required String label,
    Color? textColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            style: FilmVaultType.body(
              desktop: true,
              color: textColor ?? tokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  void _dispatchMenuValue(String value) {
    switch (value) {
      case 'add_roll':
        widget.onAddRollPressed();
        break;
      case 'edit':
        widget.onEditPressed();
        break;
      case 'delete':
        widget.onDeletePressed();
        break;
    }
  }

  Future<void> _showContextMenu(Offset globalPosition) async {
    final tokens = FilmVaultTokens.of(context);
    final screen = MediaQuery.sizeOf(context);
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        math.max(0, screen.width - globalPosition.dx),
        math.max(0, screen.height - globalPosition.dy),
      ),
      color: tokens.bgSurfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
        side: BorderSide(color: tokens.borderDefault, width: 1),
      ),
      items: _buildMenuItems(tokens, height: 40),
    );
    if (selected != null) _dispatchMenuValue(selected);
  }

  void _showActionSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (ctx) {
        final tokens = FilmVaultTokens.of(ctx);
        void close(VoidCallback action) {
          Navigator.of(ctx).pop();
          action();
        }

        final sheetBody = SafeArea(
          top: false,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tokens.borderDefault,
                      borderRadius: BorderRadius.circular(FilmVaultRadii.rFull),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                  child: Text(
                    '相机操作',
                    style: FilmVaultType.sectionTitle(color: tokens.textPrimary),
                  ),
                ),
                Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                _CameraSheetTile(
                  tokens: tokens,
                  icon: Icons.add,
                  color: tokens.accentText,
                  textColor: tokens.textPrimary,
                  label: '为此机装卷',
                  onTap: () => close(widget.onAddRollPressed),
                ),
                _CameraSheetTile(
                  tokens: tokens,
                  icon: Icons.edit_outlined,
                  color: tokens.textSecondary,
                  textColor: tokens.textPrimary,
                  label: '编辑信息',
                  onTap: () => close(widget.onEditPressed),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: tokens.borderSubtle,
                  ),
                ),
                _CameraSheetTile(
                  tokens: tokens,
                  icon: Icons.delete_outline,
                  color: tokens.danger,
                  textColor: tokens.danger,
                  label: '删除相机',
                  onTap: () => close(widget.onDeletePressed),
                ),
                const SizedBox(height: 10),
              ],
            ),
        );
        if (tokens.isLiquidGlass) {
          return GlassSurface(
            key: const ValueKey('camera_card_action_sheet'),
            tier: GlassTier.modal,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(tokens.glass.radiusModal),
            ),
            child: sheetBody,
          );
        }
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
          child: sheetBody,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 底部 4 联 4:3 缩略胶片条
  // ---------------------------------------------------------------------------

  Widget _buildFilmstrip(
    FilmVaultTokens tokens,
    List<CameraPhotoItem> thumbs, {
    required bool isDesktop,
  }) {
    return Padding(
      key: ValueKey('camera_filmstrip_${widget.camera.id}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: i < thumbs.length
                    ? _buildThumbSlot(tokens, thumbs[i], i)
                    : _buildEmptySlot(tokens, i),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildThumbSlot(
    FilmVaultTokens tokens,
    CameraPhotoItem item,
    int index,
  ) {
    return Container(
      key: ValueKey('camera_strip_slot_$index'),
      decoration: BoxDecoration(
        color: tokens.bgSurfaceSubtle,
        borderRadius: FilmVaultRadii.xsAll,
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: FilmImage(
        path: item.photo.filePath,
        fit: BoxFit.cover,
        cacheWidth: 200,
        quarterTurns: item.photo.rotation,
      ),
    );
  }

  Widget _buildEmptySlot(FilmVaultTokens tokens, int index) {
    return CustomPaint(
      key: ValueKey('camera_strip_slot_$index'),
      painter: _DashedRoundedRectPainter(
        color: tokens.borderDefault.withValues(alpha: 0.7),
        fillColor: tokens.bgSurfaceSubtle.withValues(alpha: 0.35),
        radius: FilmVaultRadii.rXs,
        strokeWidth: 1,
      ),
      child: const SizedBox.expand(),
    );
  }
}

// -----------------------------------------------------------------------------
// 添加相机引导卡（虚线占位）
// -----------------------------------------------------------------------------

/// 相机库末尾的「添加新相机机身」虚线引导卡
class CameraAddGuideCard extends StatefulWidget {
  final VoidCallback onTap;

  const CameraAddGuideCard({super.key, required this.onTap});

  @override
  State<CameraAddGuideCard> createState() => _CameraAddGuideCardState();
}

class _CameraAddGuideCardState extends State<CameraAddGuideCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final fg = _hovered ? tokens.accentText : tokens.textSecondary;
    final border = _hovered ? tokens.accentText : tokens.borderDefault;
    final bg = _hovered ? tokens.accentSoft : Colors.transparent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 210),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('camera_add_guide_card'),
            onTap: widget.onTap,
            customBorder: const RoundedRectangleBorder(
              borderRadius: FilmVaultRadii.mdAll,
            ),
            hoverColor: Colors.transparent,
            child: CustomPaint(
              painter: _DashedRoundedRectPainter(
                color: border,
                fillColor: bg,
                radius: FilmVaultRadii.rMd,
                strokeWidth: 1.5,
                dashLength: 6,
                gapLength: 5,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 22, color: fg),
                    const SizedBox(height: 8),
                    Text(
                      '添加新相机机身',
                      style: FilmVaultType.caption(color: fg),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 私有小组件 / 绘制
// -----------------------------------------------------------------------------

class _CameraMicroAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _CameraMicroAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            width: 24,
            height: 24,
            child: Icon(icon, size: 15, color: color),
          ),
        ),
      ),
    );
  }
}

class _CameraSheetTile extends StatelessWidget {
  final FilmVaultTokens tokens;
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  const _CameraSheetTile({
    required this.tokens,
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: tokens.bgSurfaceSubtle,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(icon, size: 19, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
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

/// 零依赖虚线圆角矩形（占位槽 / 添加相机引导卡）
class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final Color? fillColor;
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;

  const _DashedRoundedRectPainter({
    required this.color,
    this.fillColor,
    this.radius = 10,
    this.strokeWidth = 1,
    this.dashLength = 5,
    this.gapLength = 4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(strokeWidth / 2);
    if (fillColor != null) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = fillColor!
          ..style = PaintingStyle.fill,
      );
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashLength != dashLength ||
        oldDelegate.gapLength != gapLength;
  }
}
