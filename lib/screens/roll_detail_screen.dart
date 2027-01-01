import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../services/photo_import_service.dart';
import '../theme/app_theme.dart';
import '../widgets/film_image.dart';
import '../widgets/glass/ambient_canvas.dart';
import '../widgets/glass/glass_surface.dart';
import '../widgets/import_source_dialog.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';

/// 底片网格展示模式：原比例印样（BoxFit.contain）/ 方形（BoxFit.cover）
enum RollPhotoGridMode { contain, square }

/// 桌面拖拽悬停提示层：光学钴蓝虚线边框 + 柔和浅蓝毛玻璃提示。
///
/// 公开字段便于测试校验配色与文案。
class RollDropHintOverlay extends StatelessWidget {
  static const String hintText = '松开即可导入底片到本卷';

  final Color borderColor;
  final Color fillColor;
  final Color foregroundColor;
  final double radius;

  const RollDropHintOverlay({
    super.key,
    required this.borderColor,
    required this.fillColor,
    required this.foregroundColor,
    this.radius = FilmVaultRadii.rMd,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    if (tokens.isLiquidGlass) {
      // Liquid Glass：σ 6 → 14（TileMode.clamp）+ 中心 r24 无模糊提示卡 + 1.5px accentBg 描边
      const cardRadius = 24.0;
      return ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 14,
            sigmaY: 14,
            tileMode: TileMode.clamp,
          ),
          child: ColoredBox(
            color: fillColor,
            child: Center(
              child: Container(
                key: const ValueKey('roll_drop_hint_card'),
                margin: const EdgeInsets.all(16),
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: tokens.isDark
                      ? const Color(0xCC1C212C)
                      : const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(cardRadius),
                  border: Border.all(color: tokens.accentBg, width: 1.5),
                  boxShadow: tokens.glass.cardShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.file_download_outlined,
                      size: 34,
                      color: foregroundColor,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hintText,
                      textAlign: TextAlign.center,
                      style: FilmVaultType.sectionTitle(color: foregroundColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: CustomPaint(
          foregroundPainter: _DashedRRectPainter(
            color: borderColor,
            radius: radius,
            strokeWidth: 2,
          ),
          child: ColoredBox(
            color: fillColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.file_download_outlined,
                      size: 34,
                      color: foregroundColor,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hintText,
                      textAlign: TextAlign.center,
                      style: FilmVaultType.sectionTitle(color: foregroundColor),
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
  /// 桌面端右侧 312px 档案检视栏：默认常显
  bool _inspectorOpen = true;

  /// 平板 / 移动端 2 行摘要头：第 2 行可折叠
  bool _summaryExpanded = true;

  /// 底片网格模式：默认「原比例」印样网格
  RollPhotoGridMode _gridMode = RollPhotoGridMode.contain;

  /// 桌面拖拽悬停态
  bool _dragHovering = false;

  /// 拖拽导入进行中（非阻塞胶囊提示）
  bool _dropImporting = false;

  /// 桌面端当前 Hover 的底片（控制外侧底条微操作显现）
  String? _hoveredPhotoId;

  /// 仅桌面非 Web 环境启用拖放监听；其余平台安全透传 child
  bool get _supportsDesktopDrop {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  // ---------------------------------------------------------------------------
  // 语义色与格式化工具
  // ---------------------------------------------------------------------------

  Color _statusColor(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShooting;
      case RollStatus.developed:
        return tokens.statusDeveloped;
    }
  }

  Color _statusBgColor(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShootingBg;
      case RollStatus.developed:
        return tokens.statusDevelopedBg;
    }
  }

  String _frameLabel(int frameNumber) =>
      '#${frameNumber.toString().padLeft(2, '0')}';

  double _photoInfoBarHeight(BuildContext context, {required bool isDesktop}) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    return math.max(isDesktop ? 32.0 : 30.0, 20.0 * scale + 10.0);
  }

  // ---------------------------------------------------------------------------
  // 页面骨架
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, _) {
        final tokens = FilmVaultTokens.of(context);
        final roll = provider.getRollById(widget.rollId);
        if (roll == null) {
          return _buildMissingRoll(context, tokens);
        }

        final width = MediaQuery.sizeOf(context).width;
        final isDesktop = width >= FilmVaultBreakpoints.desktopMin;
        final isCompact = width < FilmVaultBreakpoints.tabletMin;
        final hPad = isDesktop ? 24.0 : (isCompact ? 16.0 : 20.0);

        final photos = List<FilmPhoto>.from(roll.photos)
          ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));

        if (tokens.isLiquidGlass) {
          return _buildLiquidPage(
            context,
            provider,
            tokens,
            roll,
            photos,
            isDesktop: isDesktop,
            isCompact: isCompact,
            hPad: hPad,
          );
        }

        final canvas = _buildCanvas(
          context,
          tokens,
          roll,
          photos,
          isDesktop: isDesktop,
          isCompact: isCompact,
          hPad: hPad,
        );

        final Widget body;
        if (isDesktop) {
          body = Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: canvas),
              if (_inspectorOpen)
                _buildInspectorPanel(context, provider, tokens, roll),
            ],
          );
        } else {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSummaryHeader(
                context,
                tokens,
                roll,
                isCompact: isCompact,
              ),
              Expanded(child: canvas),
            ],
          );
        }

        return Scaffold(
          backgroundColor: tokens.bgCanvas,
          body: SafeArea(
            top: true,
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildToolbar(
                  context,
                  tokens,
                  roll,
                  isDesktop: isDesktop,
                  isCompact: isCompact,
                ),
                Expanded(
                  child: _wrapWithDropTarget(
                    tokens,
                    roll,
                    child: body,
                    isDesktop: isDesktop,
                    hPad: hPad,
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
  // Liquid Glass 页面骨架：35% 衰减底衬 + 双悬浮工具胶囊 + 穿透滚动
  // ---------------------------------------------------------------------------

  Widget _buildLiquidPage(
    BuildContext context,
    VaultProvider provider,
    FilmVaultTokens tokens,
    FilmRoll roll,
    List<FilmPhoto> photos, {
    required bool isDesktop,
    required bool isCompact,
    required double hPad,
  }) {
    final topPad = MediaQuery.paddingOf(context).top;
    const toolbarTop = 10.0;
    const toolbarHeight = 44.0;
    const toolbarGap = 12.0;
    final topReserve = topPad + toolbarTop + toolbarHeight + toolbarGap;

    final toolbar = Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: _buildLiquidToolbar(
        context,
        tokens,
        roll,
        isDesktop: isDesktop,
        isCompact: isCompact,
        topPad: topPad,
      ),
    );

    final fade = Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Container(
          key: const ValueKey('roll_detail_top_fade'),
          height: topReserve + 34,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                tokens.bgCanvas.withValues(alpha: 0.92),
                tokens.bgCanvas.withValues(alpha: 0.65),
                tokens.bgCanvas.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
        ),
      ),
    );

    final Widget body;
    if (isDesktop) {
      final canvas = _buildCanvas(
        context,
        tokens,
        roll,
        photos,
        isDesktop: true,
        isCompact: isCompact,
        hPad: hPad,
        liquidTopInset: topReserve,
      );
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: _wrapWithDropTarget(
                    tokens,
                    roll,
                    child: canvas,
                    isDesktop: true,
                    hPad: hPad,
                    topInset: topReserve,
                  ),
                ),
                fade,
                toolbar,
              ],
            ),
          ),
          if (_inspectorOpen)
            _buildInspectorPanel(context, provider, tokens, roll),
        ],
      );
    } else {
      final header = _buildSummaryHeader(
        context,
        tokens,
        roll,
        isCompact: isCompact,
      );
      final canvas = _buildCanvas(
        context,
        tokens,
        roll,
        photos,
        isDesktop: false,
        isCompact: isCompact,
        hPad: hPad,
        liquidTopInset: topReserve,
        liquidLeadingHeader: header,
      );
      body = Stack(
        children: [
          Positioned.fill(
            child: _wrapWithDropTarget(
              tokens,
              roll,
              child: canvas,
              isDesktop: false,
              hPad: hPad,
              topInset: topReserve,
            ),
          ),
          fade,
          toolbar,
        ],
      );
    }

    return AmbientCanvas(
      intensity: 0.35,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: false,
          bottom: false,
          child: body,
        ),
      ),
    );
  }

  Widget _buildLiquidToolbar(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isDesktop,
    required bool isCompact,
    required double topPad,
  }) {
    final statusColor = _statusColor(tokens, roll.status);
    final hInset = isCompact ? 16.0 : 24.0;
    final backExtent = isCompact ? 32.0 : 36.0;

    final leftCapsule = GlassSurface(
      key: const ValueKey('roll_detail_toolbar_left'),
      tier: GlassTier.pill,
      borderRadius: BorderRadius.circular(999),
      padding: EdgeInsets.only(left: isCompact ? 2 : 4, right: isCompact ? 10 : 14),
      overrideShadows: tokens.glass.capsuleShadow,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolbarIconButton(
              key: const ValueKey('roll_detail_back'),
              tooltip: '返回',
              icon: Icons.arrow_back_rounded,
              extent: backExtent,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 2),
            Container(
              key: const ValueKey('roll_detail_status_dot'),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    roll.filmStock,
                    key: const ValueKey('roll_detail_title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.body(
                      desktop: isDesktop,
                      color: tokens.textPrimary,
                    ).copyWith(
                      fontSize: isDesktop ? 14 : 13,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${roll.status.label} · ${roll.photoCount} 张底片',
                          key: const ValueKey('roll_detail_subtitle'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FilmVaultType.caption(
                            color: tokens.textSecondary,
                          ).copyWith(height: 1.2),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final rightCapsule = GlassSurface(
      key: const ValueKey('roll_detail_toolbar_right'),
      tier: GlassTier.pill,
      borderRadius: BorderRadius.circular(999),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      overrideShadows: tokens.glass.capsuleShadow,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLiquidGridModeSwitch(tokens, isCompact: isCompact),
            const SizedBox(width: 4),
            _buildLiquidImportButton(
              context,
              tokens,
              roll,
              isCompact: isCompact,
            ),
            if (isDesktop) ...[
              const SizedBox(width: 2),
              _ToolbarIconButton(
                key: const ValueKey('roll_inspector_toggle'),
                tooltip: _inspectorOpen ? '折叠档案检视栏' : '展开档案检视栏',
                icon: _inspectorOpen
                    ? Icons.view_sidebar_rounded
                    : Icons.view_sidebar_outlined,
                active: _inspectorOpen,
                extent: 36,
                onTap: () => setState(() => _inspectorOpen = !_inspectorOpen),
              ),
            ],
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(hInset, topPad + 10, hInset, 0),
      child: Row(
        key: const ValueKey('roll_detail_toolbar'),
        children: [
          Flexible(child: leftCapsule),
          const SizedBox(width: 8),
          rightCapsule,
        ],
      ),
    );
  }

  Widget _buildLiquidGridModeSwitch(
    FilmVaultTokens tokens, {
    required bool isCompact,
  }) {
    final highlight =
        tokens.isDark ? const Color(0x24FFFFFF) : const Color(0xEBFFFFFF);
    return Container(
      key: const ValueKey('roll_grid_mode_switch'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.isDark ? const Color(0x14FFFFFF) : const Color(0x0F0F172A),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLiquidGridModeButton(
            tokens,
            mode: RollPhotoGridMode.contain,
            label: '原比例',
            compact: isCompact,
            highlight: highlight,
          ),
          const SizedBox(width: 2),
          _buildLiquidGridModeButton(
            tokens,
            mode: RollPhotoGridMode.square,
            label: '方形',
            compact: isCompact,
            highlight: highlight,
          ),
        ],
      ),
    );
  }

  Widget _buildLiquidGridModeButton(
    FilmVaultTokens tokens, {
    required RollPhotoGridMode mode,
    required String label,
    required bool compact,
    required Color highlight,
  }) {
    final selected = _gridMode == mode;
    final radius = BorderRadius.circular(999);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: ValueKey('roll_grid_mode_${mode.name}'),
        color: selected ? highlight : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _gridMode = mode),
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceHover,
          child: SizedBox(
            height: 30,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiquidImportButton(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isCompact,
  }) {
    final radius = BorderRadius.circular(999);
    return Material(
      key: const ValueKey('roll_import_button'),
      color: tokens.accentBg,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => ImportSourceDialog.show(context: context, roll: roll),
        borderRadius: radius,
        child: Container(
          height: 32,
          padding: EdgeInsets.only(
            left: isCompact ? 8 : 10,
            right: isCompact ? 9 : 12,
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: const Color(0x59FFFFFF), width: 1),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x38FFFFFF), Color(0x00FFFFFF)],
              stops: [0.0, 0.48],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 15, color: tokens.textOnAccent),
              const SizedBox(width: 4),
              Text(
                '导入底片',
                maxLines: 1,
                style: TextStyle(
                  fontSize: isCompact ? 12 : 12.5,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: tokens.textOnAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissingRoll(BuildContext context, FilmVaultTokens tokens) {
    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: tokens.bgCanvas,
                border: Border(
                  bottom: BorderSide(color: tokens.borderSubtle, width: 1),
                ),
              ),
              child: Row(
                children: [
                  _ToolbarIconButton(
                    key: const ValueKey('roll_detail_back'),
                    tooltip: '返回',
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '胶卷详情',
                      style: FilmVaultType.pageTitle(
                        desktop: true,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: tokens.bgSurfaceSubtle,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.hide_image_outlined,
                          size: 28,
                          color: tokens.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '该胶卷不存在或已被删除',
                        key: const ValueKey('roll_missing_message'),
                        textAlign: TextAlign.center,
                        style: FilmVaultType.sectionTitle(
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        key: const ValueKey('roll_missing_back'),
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.textPrimary,
                          side: BorderSide(
                            color: tokens.borderDefault,
                            width: 1,
                          ),
                          minimumSize: const Size(0, FilmVaultSpacing.minTouch),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(FilmVaultRadii.rSm),
                          ),
                        ),
                        child: Text(
                          '返回胶卷库',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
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
  // 顶部工具栏
  // ---------------------------------------------------------------------------

  Widget _buildToolbar(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isDesktop,
    required bool isCompact,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final contentHeight = (isDesktop ? 26.0 : 24.0) + 1.0 + 18.0;
    final toolbarHeight = math.max(56.0, contentHeight * scale + 10.0);
    final statusColor = _statusColor(tokens, roll.status);

    return Container(
      key: const ValueKey('roll_detail_toolbar'),
      height: toolbarHeight,
      padding: EdgeInsets.only(left: isCompact ? 4 : 8, right: isCompact ? 8 : 16),
      decoration: BoxDecoration(
        color: tokens.bgCanvas,
        border: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          _ToolbarIconButton(
            key: const ValueKey('roll_detail_back'),
            tooltip: '返回',
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          SizedBox(width: isCompact ? 2 : 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roll.filmStock,
                  key: const ValueKey('roll_detail_title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.pageTitle(
                    desktop: isDesktop,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Container(
                      key: const ValueKey('roll_detail_status_dot'),
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${roll.status.label} · ${roll.photoCount} 张底片',
                        key: const ValueKey('roll_detail_subtitle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FilmVaultType.caption(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildGridModeSwitch(tokens, isCompact: isCompact),
          SizedBox(width: isCompact ? 6 : 10),
          _buildImportButton(context, tokens, roll, isCompact: isCompact),
          if (isDesktop) ...[
            const SizedBox(width: 6),
            _ToolbarIconButton(
              key: const ValueKey('roll_inspector_toggle'),
              tooltip: _inspectorOpen ? '折叠档案检视栏' : '展开档案检视栏',
              icon: _inspectorOpen
                  ? Icons.view_sidebar_rounded
                  : Icons.view_sidebar_outlined,
              active: _inspectorOpen,
              onTap: () => setState(() => _inspectorOpen = !_inspectorOpen),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGridModeSwitch(
    FilmVaultTokens tokens, {
    required bool isCompact,
  }) {
    return Container(
      key: const ValueKey('roll_grid_mode_switch'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.bgSurfaceSubtle,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildGridModeButton(
            tokens,
            mode: RollPhotoGridMode.contain,
            label: '原比例',
            compact: isCompact,
          ),
          const SizedBox(width: 2),
          _buildGridModeButton(
            tokens,
            mode: RollPhotoGridMode.square,
            label: '方形',
            compact: isCompact,
          ),
        ],
      ),
    );
  }

  Widget _buildGridModeButton(
    FilmVaultTokens tokens, {
    required RollPhotoGridMode mode,
    required String label,
    required bool compact,
  }) {
    final selected = _gridMode == mode;
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: ValueKey('roll_grid_mode_${mode.name}'),
        color: selected ? tokens.bgSurfaceElevated : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _gridMode = mode),
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceHover,
          child: SizedBox(
            height: compact ? 36 : 28,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? tokens.textPrimary : tokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImportButton(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isCompact,
  }) {
    return ElevatedButton.icon(
      key: const ValueKey('roll_import_button'),
      onPressed: () => ImportSourceDialog.show(context: context, roll: roll),
      icon: Icon(Icons.add, size: 16, color: tokens.textOnAccent),
      label: Text(
        '导入底片',
        maxLines: 1,
        style: TextStyle(
          fontSize: isCompact ? 12.5 : 13,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: tokens.textOnAccent,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: tokens.accentBg,
        foregroundColor: tokens.textOnAccent,
        disabledBackgroundColor: tokens.accentBg,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: Size(0, isCompact ? FilmVaultSpacing.minTouch : 36),
        padding: EdgeInsets.only(
          left: isCompact ? 8 : 12,
          right: isCompact ? 10 : 14,
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 平板 / 移动端：2 行可折叠摘要头 + 完整档案 Bottom Sheet
  // ---------------------------------------------------------------------------

  Widget _buildSummaryHeader(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isCompact,
  }) {
    final metaParts = <String>[
      roll.format.displayName,
      if (roll.cameraModel.trim().isNotEmpty) roll.cameraModel.trim(),
      DateFormat('yyyy-MM-dd').format(roll.startDate),
      '${roll.photoCount}/${roll.format.defaultFrames} 张',
    ];

    final liquid = tokens.isLiquidGlass;
    final BoxDecoration headerDecoration = liquid
        ? tokens.cardDecoration(radius: tokens.glass.radiusCard)
        : BoxDecoration(
            color: tokens.bgSurface,
            border: Border(
              bottom: BorderSide(color: tokens.borderSubtle, width: 1),
            ),
          );

    return Container(
      key: const ValueKey('roll_summary_header'),
      decoration: headerDecoration,
      padding: liquid
          ? EdgeInsets.fromLTRB(
              isCompact ? 12 : 16,
              6,
              isCompact ? 6 : 10,
              6,
            )
          : EdgeInsets.fromLTRB(
              isCompact ? 16 : 20,
              4,
              isCompact ? 6 : 10,
              4,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  roll.filmStock,
                  key: const ValueKey('roll_summary_title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.cardTitle(
                    desktop: false,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _StatusPill(
                key: const ValueKey('roll_summary_status'),
                tokens: tokens,
                status: roll.status,
              ),
              const SizedBox(width: 6),
              _SummaryArchiveButton(
                key: const ValueKey('roll_summary_archive_button'),
                tokens: tokens,
                onTap: () => _showArchiveSheet(context, roll),
              ),
              _ToolbarIconButton(
                key: const ValueKey('roll_summary_toggle'),
                tooltip: _summaryExpanded ? '收起摘要' : '展开摘要',
                icon: _summaryExpanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                onTap: () =>
                    setState(() => _summaryExpanded = !_summaryExpanded),
              ),
            ],
          ),
          if (_summaryExpanded)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: Text(
                metaParts.join(' · '),
                key: const ValueKey('roll_summary_meta'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.caption(color: tokens.textTertiary),
              ),
            ),
        ],
      ),
    );
  }

  void _showArchiveSheet(BuildContext context, FilmRoll roll) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final tokens = FilmVaultTokens.of(sheetCtx);
        final screenHeight = MediaQuery.sizeOf(sheetCtx).height;
        return Container(
          key: const ValueKey('roll_archive_sheet'),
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
              constraints: BoxConstraints(maxHeight: screenHeight * 0.86),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 4),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: tokens.borderDefault,
                        borderRadius: BorderRadius.circular(FilmVaultRadii.rFull),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '完整档案',
                                key: const ValueKey('roll_archive_sheet_title'),
                                style: FilmVaultType.pageTitle(
                                  desktop: false,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              Text(
                                roll.filmStock,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FilmVaultType.caption(
                                  color: tokens.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('roll_archive_sheet_close'),
                          tooltip: '关闭档案',
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          style: IconButton.styleFrom(
                            minimumSize:
                                const Size.square(FilmVaultSpacing.minTouch),
                            maximumSize:
                                const Size.square(FilmVaultSpacing.minTouch),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                  Flexible(
                    child: Consumer<VaultProvider>(
                      builder: (sheetCtx, provider, _) {
                        final liveRoll = provider.getRollById(roll.id) ?? roll;
                        return SingleChildScrollView(
                          key: const ValueKey('roll_archive_sheet_scroll'),
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildStatusSegment(
                                provider,
                                tokens,
                                liveRoll,
                                touch: true,
                                keyPrefix: 'sheet',
                              ),
                              const SizedBox(height: 16),
                              ..._buildFieldGroups(tokens, liveRoll),
                              const SizedBox(height: 4),
                              _buildEditButton(
                                tokens,
                                key: const ValueKey('roll_archive_edit_button'),
                                touch: true,
                                onTap: () {
                                  Navigator.of(sheetCtx).pop();
                                  NewRollSheet.show(context, roll: liveRoll);
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildDeleteButton(
                                tokens,
                                key: const ValueKey('roll_archive_delete_button'),
                                touch: true,
                                onTap: () {
                                  Navigator.of(sheetCtx).pop();
                                  _confirmDeleteRoll(liveRoll);
                                },
                              ),
                            ],
                          ),
                        );
                      },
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
  // 档案内容：3 态分段条 + 10 字段分组 + 操作区（检视栏与 Bottom Sheet 共用）
  // ---------------------------------------------------------------------------

  Widget _buildStatusSegment(
    VaultProvider provider,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool touch,
    required String keyPrefix,
  }) {
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    return Container(
      key: ValueKey('roll_status_segment_$keyPrefix'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.bgSurfaceSubtle,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      child: Row(
        children: [
          for (final status in RollStatus.values) ...[
            if (status != RollStatus.values.first) const SizedBox(width: 2),
            Expanded(
              child: Builder(
                builder: (context) {
                  final selected = roll.status == status;
                  final fg = _statusColor(tokens, status);
                  final bg = _statusBgColor(tokens, status);
                  return Semantics(
                    selected: selected,
                    button: true,
                    child: Material(
                      key: ValueKey(
                        'roll_status_option_${status.name}_$keyPrefix',
                      ),
                      color: selected ? bg : Colors.transparent,
                      borderRadius: radius,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: selected
                            ? null
                            : () => _changeStatus(provider, roll, status),
                        borderRadius: radius,
                        hoverColor: tokens.bgSurfaceHover,
                        child: SizedBox(
                          height: touch ? 44 : 32,
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? fg
                                        : tokens.textTertiary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    status.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.2,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: selected
                                          ? fg
                                          : tokens.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildFieldGroups(FilmVaultTokens tokens, FilmRoll roll) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final basicFields = <_ArchiveField>[
      _ArchiveField(
        keyName: 'filmStock',
        label: '胶卷型号',
        value: roll.filmStock.trim(),
      ),
      _ArchiveField(
        keyName: 'format',
        label: '画幅规格',
        value: roll.format.displayName,
      ),
      _ArchiveField(
        keyName: 'startDate',
        label: '拍摄日期',
        value: dateFmt.format(roll.startDate),
      ),
      _ArchiveField(
        keyName: 'location',
        label: '拍摄地点',
        value: roll.endLocation.trim(),
      ),
    ];
    final processFields = <_ArchiveField>[
      _ArchiveField(
        keyName: 'camera',
        label: '使用相机',
        value: roll.cameraModel.trim(),
      ),
      _ArchiveField(
        keyName: 'filmLab',
        label: '冲洗店',
        value: roll.filmLab.trim(),
      ),
      _ArchiveField(
        keyName: 'scanner',
        label: '扫描仪',
        value: roll.scanner.trim(),
      ),
      _ArchiveField(
        keyName: 'progress',
        label: '底片进度',
        value: '${roll.photoCount} / ${roll.format.defaultFrames} 张',
      ),
    ];
    final notesFields = <_ArchiveField>[
      _ArchiveField(
        keyName: 'notes',
        label: '备注/冲洗配方',
        value: roll.notes.trim(),
        stacked: true,
      ),
      _ArchiveField(
        keyName: 'createdAt',
        label: '录入日期',
        value: dateFmt.format(roll.createdAt),
      ),
    ];

    return [
      _buildFieldGroup(tokens, 'basic', '基础信息', basicFields),
      _buildFieldGroup(tokens, 'process', '拍摄与冲洗', processFields),
      _buildFieldGroup(tokens, 'notes', '备注与记录', notesFields),
    ];
  }

  Widget _buildFieldGroup(
    FilmVaultTokens tokens,
    String keyName,
    String title,
    List<_ArchiveField> fields,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        key: ValueKey('roll_field_group_$keyName'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              title,
              style: FilmVaultType.microMono(
                color: tokens.textTertiary,
                letterSpacing: 0.6,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: tokens.isLiquidGlass
                  ? tokens.bgSurfaceSubtle
                  : tokens.bgSurfaceSubtle.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(
                tokens.isLiquidGlass
                    ? tokens.glass.radiusControl
                    : FilmVaultRadii.rSm,
              ),
              border: Border.all(color: tokens.borderSubtle, width: 1),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < fields.length; i++)
                  _buildFieldRow(
                    tokens,
                    fields[i],
                    showDivider: i > 0,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldRow(
    FilmVaultTokens tokens,
    _ArchiveField field, {
    required bool showDivider,
  }) {
    final isEmpty = field.value.isEmpty;
    final valueStyle = isEmpty
        ? FilmVaultType.body(desktop: true, color: tokens.textTertiary)
            .copyWith(fontWeight: FontWeight.w400)
        : FilmVaultType.body(desktop: true, color: tokens.textPrimary)
            .copyWith(fontWeight: FontWeight.w500);
    final valueWidget = Text(
      isEmpty ? '未填写' : field.value,
      key: ValueKey('roll_field_${field.keyName}'),
      softWrap: true,
      style: valueStyle,
    );
    final labelWidget = Text(
      field.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FilmVaultType.caption(color: tokens.textTertiary).copyWith(
        fontSize: 12,
        height: 18 / 12,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDivider)
          Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: field.stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    labelWidget,
                    const SizedBox(height: 4),
                    valueWidget,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 68,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: labelWidget,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: valueWidget),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEditButton(
    FilmVaultTokens tokens, {
    required Key key,
    required VoidCallback onTap,
    bool touch = false,
  }) {
    return OutlinedButton.icon(
      key: key,
      onPressed: onTap,
      icon: Icon(Icons.edit_outlined, size: 16, color: tokens.textPrimary),
      label: Text(
        '编辑档案',
        maxLines: 1,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: tokens.textPrimary,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.textPrimary,
        backgroundColor: tokens.bgSurfaceElevated,
        side: BorderSide(color: tokens.borderDefault, width: 1),
        elevation: 0,
        minimumSize: Size.fromHeight(touch ? 46 : 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
      ),
    );
  }

  Widget _buildDeleteButton(
    FilmVaultTokens tokens, {
    required Key key,
    required VoidCallback onTap,
    bool touch = false,
  }) {
    return OutlinedButton.icon(
      key: key,
      onPressed: onTap,
      icon: Icon(Icons.delete_outline_rounded, size: 16, color: tokens.danger),
      label: Text(
        '删除胶卷',
        maxLines: 1,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: tokens.danger,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.danger,
        backgroundColor: tokens.dangerBg,
        side: BorderSide(
          color: tokens.danger.withValues(alpha: 0.28),
          width: 1,
        ),
        elevation: 0,
        minimumSize: Size.fromHeight(touch ? 46 : 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 桌面端：312px 档案检视栏（默认常显）
  // ---------------------------------------------------------------------------

  Widget _buildInspectorPanel(
    BuildContext context,
    VaultProvider provider,
    FilmVaultTokens tokens,
    FilmRoll roll,
  ) {
    if (tokens.isLiquidGlass) {
      return SizedBox(
        key: const ValueKey('roll_inspector_panel'),
        width: 312,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
          child: GlassSurface(
            key: const ValueKey('roll_inspector_surface'),
            tier: GlassTier.chrome,
            borderRadius: BorderRadius.circular(tokens.glass.radiusShell),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(tokens.glass.radiusShell),
              child: SingleChildScrollView(
                key: const ValueKey('roll_inspector_scroll'),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '档案检视',
                            key: const ValueKey('roll_inspector_title'),
                            style: FilmVaultType.sectionTitle(
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${roll.photoCount}/${roll.format.defaultFrames}',
                          style: FilmVaultType.mono(
                            fontSize: 11.5,
                            color: tokens.textTertiary,
                            height: 16 / 11.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildStatusSegment(
                      provider,
                      tokens,
                      roll,
                      touch: false,
                      keyPrefix: 'inspector',
                    ),
                    const SizedBox(height: 18),
                    ..._buildFieldGroups(tokens, roll),
                    const SizedBox(height: 4),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: tokens.borderSubtle,
                    ),
                    const SizedBox(height: 16),
                    _buildEditButton(
                      tokens,
                      key: const ValueKey('roll_inspector_edit_button'),
                      onTap: () => NewRollSheet.show(context, roll: roll),
                    ),
                    const SizedBox(height: 8),
                    _buildDeleteButton(
                      tokens,
                      key: const ValueKey('roll_inspector_delete_button'),
                      onTap: () => _confirmDeleteRoll(roll),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      key: const ValueKey('roll_inspector_panel'),
      width: 312,
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        border: Border(
          left: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      child: SingleChildScrollView(
        key: const ValueKey('roll_inspector_scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '档案检视',
                    key: const ValueKey('roll_inspector_title'),
                    style: FilmVaultType.sectionTitle(
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${roll.photoCount}/${roll.format.defaultFrames}',
                  style: FilmVaultType.mono(
                    fontSize: 11.5,
                    color: tokens.textTertiary,
                    height: 16 / 11.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildStatusSegment(
              provider,
              tokens,
              roll,
              touch: false,
              keyPrefix: 'inspector',
            ),
            const SizedBox(height: 18),
            ..._buildFieldGroups(tokens, roll),
            const SizedBox(height: 4),
            Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
            const SizedBox(height: 16),
            _buildEditButton(
              tokens,
              key: const ValueKey('roll_inspector_edit_button'),
              onTap: () => NewRollSheet.show(context, roll: roll),
            ),
            const SizedBox(height: 8),
            _buildDeleteButton(
              tokens,
              key: const ValueKey('roll_inspector_delete_button'),
              onTap: () => _confirmDeleteRoll(roll),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 主画布：原比例印样网格（默认）/ 方形网格
  // ---------------------------------------------------------------------------

  Widget _buildCanvas(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll,
    List<FilmPhoto> photos, {
    required bool isDesktop,
    required bool isCompact,
    required double hPad,
    double liquidTopInset = 0,
    Widget? liquidLeadingHeader,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth =
            (constraints.maxWidth - hPad * 2).clamp(0.0, double.infinity);
        final gap = isDesktop ? 16.0 : (isCompact ? 10.0 : 12.0);
        final maxExtent = isDesktop ? 216.0 : (isCompact ? 176.0 : 190.0);
        final columns =
            (innerWidth / (maxExtent + gap)).ceil().clamp(1, 64).toInt();
        final tileWidth = columns <= 1
            ? innerWidth
            : (innerWidth - gap * (columns - 1)) / columns;
        final infoHeight = _photoInfoBarHeight(context, isDesktop: isDesktop);
        final containFrameHeight = tileWidth * 3 / 4;
        final isSquare = _gridMode == RollPhotoGridMode.square;
        final frameHeight = isSquare ? tileWidth : containFrameHeight;
        final mainAxisExtent = frameHeight + 4 + infoHeight;

        return CustomScrollView(
          key: const ValueKey('roll_photos_scroll'),
          slivers: [
            if (liquidLeadingHeader != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(hPad, liquidTopInset, hPad, 0),
                  child: liquidLeadingHeader,
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                (liquidLeadingHeader != null ? 12.0 : (isDesktop ? 16.0 : 12.0)) +
                    liquidTopInset,
                hPad,
                0,
              ),
              sliver: photos.isEmpty
                  ? SliverToBoxAdapter(
                      child: _buildEmptyPhotos(
                        context,
                        tokens,
                        roll,
                        isDesktop: isDesktop,
                        isCompact: isCompact,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: gap,
                        mainAxisSpacing: gap,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildPhotoTile(
                          context,
                          tokens,
                          roll,
                          photos[index],
                          isDesktop: isDesktop,
                          isCompact: isCompact,
                          frameHeight: frameHeight,
                          infoHeight: infoHeight,
                        ),
                        childCount: photos.length,
                      ),
                    ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: isCompact ? 28 : 36),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyPhotos(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required bool isDesktop,
    required bool isCompact,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isCompact ? 28 : 48,
        horizontal: isCompact ? 8 : 24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            key: const ValueKey('roll_empty_photos'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 28,
                  color: tokens.accentText,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '这一卷还没有导入底片',
                textAlign: TextAlign.center,
                style: FilmVaultType.sectionTitle(color: tokens.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                isDesktop
                    ? '点击下方「导入底片」，或直接将照片文件拖拽到此区域'
                    : '点击下方按钮，从相册或文件管理器导入底片扫描件',
                textAlign: TextAlign.center,
                style: FilmVaultType.body(
                  desktop: isDesktop,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                key: const ValueKey('roll_empty_import_button'),
                onPressed: () =>
                    ImportSourceDialog.show(context: context, roll: roll),
                icon: Icon(Icons.add, size: 16, color: tokens.textOnAccent),
                label: Text(
                  '导入底片',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: tokens.textOnAccent,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.accentBg,
                  foregroundColor: tokens.textOnAccent,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  minimumSize: Size(
                    0,
                    isCompact ? FilmVaultSpacing.minTouch : 38,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
                  ),
                ),
              ),
              if (isDesktop) ...[
                const SizedBox(height: 14),
                Text(
                  '支持直接拖拽照片文件到此处',
                  key: const ValueKey('roll_empty_drop_hint'),
                  textAlign: TextAlign.center,
                  style: FilmVaultType.caption(color: tokens.textTertiary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoTile(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll,
    FilmPhoto photo, {
    required bool isDesktop,
    required bool isCompact,
    required double frameHeight,
    required double infoHeight,
  }) {
    final isCover = roll.coverPhotoPath == photo.filePath;
    final hovered = isDesktop && _hoveredPhotoId == photo.id;

    return MouseRegion(
      onEnter: isDesktop
          ? (_) {
              if (_hoveredPhotoId != photo.id) {
                setState(() => _hoveredPhotoId = photo.id);
              }
            }
          : null,
      onExit: isDesktop
          ? (_) {
              if (_hoveredPhotoId == photo.id) {
                setState(() => _hoveredPhotoId = null);
              }
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPhotoFrame(
            context,
            tokens,
            roll,
            photo,
            isDesktop: isDesktop,
            isCompact: isCompact,
            frameHeight: frameHeight,
          ),
          const SizedBox(height: 4),
          _buildPhotoInfoBar(
            tokens,
            roll,
            photo,
            isCover: isCover,
            hovered: hovered,
            isDesktop: isDesktop,
            infoHeight: infoHeight,
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoFrame(
    BuildContext context,
    FilmVaultTokens tokens,
    FilmRoll roll,
    FilmPhoto photo, {
    required bool isDesktop,
    required bool isCompact,
    required double frameHeight,
  }) {
    final isSquare = _gridMode == RollPhotoGridMode.square;
    final liquid = tokens.isLiquidGlass;
    final radius = BorderRadius.circular(
      liquid ? tokens.glass.radiusControl : FilmVaultRadii.rSm,
    );
    final BoxDecoration frameDecoration = liquid
        ? BoxDecoration(
            color: tokens.isDark ? const Color(0xFF171A21) : Colors.white,
            borderRadius: radius,
            border: Border.all(color: tokens.borderSubtle, width: 1),
            boxShadow: tokens.glass.cardShadow,
          )
        : BoxDecoration(
            color: tokens.bgSurfaceSubtle,
            borderRadius: radius,
            border: Border.all(color: tokens.borderSubtle, width: 1),
          );
    final image = FilmImage(
      key: ValueKey('roll_photo_image_${photo.id}'),
      path: photo.filePath,
      fit: isSquare ? BoxFit.cover : BoxFit.contain,
      cacheWidth: isSquare ? 480 : 640,
      quarterTurns: photo.rotation,
    );

    final Widget frame;
    if (isSquare) {
      frame = AspectRatio(
        key: ValueKey('roll_photo_frame_${photo.id}'),
        aspectRatio: 1.0,
        child: Container(
          key: ValueKey('roll_photo_canvas_${photo.id}'),
          decoration: frameDecoration,
          clipBehavior: Clip.antiAlias,
          child: ClipRect(child: SizedBox.expand(child: image)),
        ),
      );
    } else {
      frame = SizedBox(
        key: ValueKey('roll_photo_frame_${photo.id}'),
        height: frameHeight,
        child: Container(
          key: ValueKey('roll_photo_canvas_${photo.id}'),
          decoration: frameDecoration,
          clipBehavior: Clip.antiAlias,
          padding: liquid
              ? EdgeInsets.zero
              : EdgeInsets.all(isCompact ? 4 : 6),
          child: ClipRect(child: SizedBox.expand(child: image)),
        ),
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openPhoto(roll, photo),
        onSecondaryTapDown: isDesktop
            ? (details) => _showPhotoContextMenu(
                  context,
                  details.globalPosition,
                  roll,
                  photo,
                )
            : null,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          _showPhotoActionSheet(context, roll, photo);
        },
        child: frame,
      ),
    );
  }

  Widget _buildPhotoInfoBar(
    FilmVaultTokens tokens,
    FilmRoll roll,
    FilmPhoto photo, {
    required bool isCover,
    required bool hovered,
    required bool isDesktop,
    required double infoHeight,
  }) {
    return SizedBox(
      key: ValueKey('roll_photo_info_${photo.id}'),
      height: infoHeight,
      child: Row(
        children: [
          Text(
            _frameLabel(photo.frameNumber),
            key: ValueKey('roll_photo_frame_label_${photo.id}'),
            maxLines: 1,
            style: FilmVaultType.mono(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
              height: 16 / 11.5,
              letterSpacing: 0.3,
            ),
          ),
          if (isCover) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: '当前封面',
              child: Row(
                key: ValueKey('roll_photo_cover_star_${photo.id}'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded, size: 13, color: tokens.accentText),
                  const SizedBox(width: 2),
                  Text(
                    '封面',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: tokens.accentText,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Spacer(),
          if (isDesktop)
            AnimatedOpacity(
              key: ValueKey('roll_photo_hover_actions_${photo.id}'),
              opacity: hovered ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: IgnorePointer(
                ignoring: !hovered,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isCover)
                      _PhotoBarAction(
                        key: ValueKey('roll_photo_action_cover_${photo.id}'),
                        tooltip: '设为封面',
                        icon: Icons.star_border_rounded,
                        onTap: () => _setCover(roll, photo),
                      ),
                    _PhotoBarAction(
                      key: ValueKey('roll_photo_action_view_${photo.id}'),
                      tooltip: '全屏查看',
                      icon: Icons.fullscreen_rounded,
                      onTap: () => _openPhoto(roll, photo),
                    ),
                    _PhotoBarAction(
                      key: ValueKey('roll_photo_action_delete_${photo.id}'),
                      tooltip: '删除底片',
                      icon: Icons.delete_outline_rounded,
                      color: tokens.danger,
                      onTap: () => _confirmDeletePhoto(roll, photo),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 单张底片操作：设为封面 / 全屏查看 / 删除底片
  // ---------------------------------------------------------------------------

  void _openPhoto(FilmRoll roll, FilmPhoto photo) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
      ),
    );
  }

  Future<void> _setCover(FilmRoll roll, FilmPhoto photo) async {
    final provider = context.read<VaultProvider>();
    final frameStr = _frameLabel(photo.frameNumber);
    try {
      await provider.setCoverPhoto(rollId: roll.id, photoPath: photo.filePath);
      if (!mounted) return;
      _showSnack(
        '已将 $frameStr 设为胶卷封面',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      if (mounted) _showSnack('设置封面失败: $e', isError: true);
    }
  }

  Future<void> _handlePhotoAction(
    String action,
    FilmRoll roll,
    FilmPhoto photo,
  ) async {
    switch (action) {
      case 'cover':
        await _setCover(roll, photo);
        break;
      case 'view':
        _openPhoto(roll, photo);
        break;
      case 'delete':
        await _confirmDeletePhoto(roll, photo);
        break;
    }
  }

  Future<void> _showPhotoContextMenu(
    BuildContext context,
    Offset globalPosition,
    FilmRoll roll,
    FilmPhoto photo,
  ) async {
    final tokens = FilmVaultTokens.of(context);
    final isCover = roll.coverPhotoPath == photo.filePath;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final overlaySize = overlay?.size ?? MediaQuery.sizeOf(context);
    const menuWidth = 196.0;
    final left = globalPosition.dx
        .clamp(8.0, math.max(8.0, overlaySize.width - menuWidth - 8.0))
        .toDouble();
    final top = globalPosition.dy
        .clamp(8.0, math.max(8.0, overlaySize.height - 170.0))
        .toDouble();

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        left,
        top,
        math.max(0.0, overlaySize.width - left),
        math.max(0.0, overlaySize.height - top),
      ),
      color: tokens.bgSurfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
        side: BorderSide(color: tokens.borderDefault, width: 1),
      ),
      items: <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          key: const ValueKey('roll_photo_menu_cover'),
          value: 'cover',
          enabled: !isCover,
          height: 40,
          child: _MenuRow(
            icon: isCover ? Icons.star_rounded : Icons.star_border_rounded,
            label: isCover ? '当前封面' : '设为封面',
            color: isCover ? tokens.accentText : tokens.textPrimary,
            iconColor: isCover ? tokens.accentText : tokens.textSecondary,
            tokens: tokens,
          ),
        ),
        PopupMenuDivider(height: 1, color: tokens.borderSubtle),
        PopupMenuItem<String>(
          key: const ValueKey('roll_photo_menu_view'),
          value: 'view',
          height: 40,
          child: _MenuRow(
            icon: Icons.fullscreen_rounded,
            label: '全屏查看',
            color: tokens.textPrimary,
            iconColor: tokens.textSecondary,
            tokens: tokens,
          ),
        ),
        PopupMenuItem<String>(
          key: const ValueKey('roll_photo_menu_delete'),
          value: 'delete',
          height: 40,
          child: _MenuRow(
            icon: Icons.delete_outline_rounded,
            label: '删除底片',
            color: tokens.danger,
            iconColor: tokens.danger,
            tokens: tokens,
          ),
        ),
      ],
    );

    if (!mounted || selected == null) return;
    await _handlePhotoAction(selected, roll, photo);
  }

  Future<void> _showPhotoActionSheet(
    BuildContext context,
    FilmRoll roll,
    FilmPhoto photo,
  ) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (sheetCtx) {
        return Consumer<VaultProvider>(
          builder: (sheetCtx, provider, _) {
            final tokens = FilmVaultTokens.of(sheetCtx);
            final liveRoll = provider.getRollById(roll.id) ?? roll;
            final isCover = liveRoll.coverPhotoPath == photo.filePath;
            return Container(
              key: const ValueKey('roll_photo_action_sheet'),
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
                          borderRadius:
                              BorderRadius.circular(FilmVaultRadii.rFull),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                      child: Row(
                        children: [
                          Text(
                            _frameLabel(photo.frameNumber),
                            key: const ValueKey('roll_photo_sheet_frame'),
                            style: FilmVaultType.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentText,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              liveRoll.filmStock,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FilmVaultType.caption(
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                    _SheetActionTile(
                      key: const ValueKey('roll_photo_sheet_cover'),
                      icon: isCover
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      label: isCover ? '当前封面' : '设为封面',
                      enabled: !isCover,
                      iconColor: isCover ? tokens.accentText : tokens.textSecondary,
                      textColor: isCover ? tokens.accentText : tokens.textPrimary,
                      onTap: () => Navigator.of(sheetCtx).pop('cover'),
                    ),
                    _SheetActionTile(
                      key: const ValueKey('roll_photo_sheet_view'),
                      icon: Icons.fullscreen_rounded,
                      label: '全屏查看',
                      iconColor: tokens.textSecondary,
                      textColor: tokens.textPrimary,
                      onTap: () => Navigator.of(sheetCtx).pop('view'),
                    ),
                    Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                    _SheetActionTile(
                      key: const ValueKey('roll_photo_sheet_delete'),
                      icon: Icons.delete_outline_rounded,
                      label: '删除底片',
                      iconColor: tokens.danger,
                      textColor: tokens.danger,
                      onTap: () => Navigator.of(sheetCtx).pop('delete'),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (!mounted || selected == null) return;
    await _handlePhotoAction(selected, roll, photo);
  }

  // ---------------------------------------------------------------------------
  // 状态切换 / 删除确认 / SnackBar
  // ---------------------------------------------------------------------------

  Future<void> _changeStatus(
    VaultProvider provider,
    FilmRoll roll,
    RollStatus next,
  ) async {
    if (roll.status == next) return;
    try {
      await provider.updateRoll(roll.copyWith(status: next));
      if (!mounted) return;
      _showSnack(
        '状态已切换为「${next.label}」',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      if (mounted) _showSnack('切换状态失败: $e', isError: true);
    }
  }

  Future<void> _confirmDeletePhoto(FilmRoll roll, FilmPhoto photo) async {
    final frameStr = _frameLabel(photo.frameNumber);
    final confirmed = await _showDangerConfirmDialog(
      title: '确认删除该底片？',
      message: '将从本卷中删除 $frameStr 底片。\n此操作不可撤销。',
      confirmLabel: '删除',
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<VaultProvider>();
    try {
      await provider.deletePhoto(rollId: roll.id, photoId: photo.id);
      if (mounted) {
        _showSnack(
          '已删除底片 $frameStr',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (mounted) _showSnack('删除底片失败: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteRoll(FilmRoll roll) async {
    final confirmed = await _showDangerConfirmDialog(
      title: '确认删除该卷？',
      message:
          '将删除「${roll.filmStock}」整卷档案及其 ${roll.photoCount} 张底片记录与受管底片文件。\n此操作不可撤销。',
      confirmLabel: '确认删除',
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<VaultProvider>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final tokens = FilmVaultTokens.of(context);
    try {
      await provider.deleteRoll(roll.id);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop();
      }
      if (messenger != null) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          _buildSnackBar(tokens, '已删除胶卷「${roll.filmStock}」'),
        );
      }
    } catch (e) {
      if (mounted) _showSnack('删除胶卷失败: $e', isError: true);
    }
  }

  Future<bool?> _showDangerConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = '取消',
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final tokens = FilmVaultTokens.of(dialogCtx);
        final dangerFg =
            tokens.isDark ? tokens.bgCanvas : tokens.textOnAccent;
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: BorderRadius.circular(FilmVaultRadii.rLg),
                border: Border.all(color: tokens.borderDefault, width: 1),
                boxShadow: tokens.modalShadow,
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: tokens.dangerBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                          color: tokens.danger,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          key: const ValueKey('danger_dialog_title'),
                          style: FilmVaultType.sectionTitle(
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    key: const ValueKey('danger_dialog_message'),
                    style: FilmVaultType.body(
                      desktop: true,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        key: const ValueKey('danger_dialog_cancel'),
                        onPressed: () => Navigator.of(dialogCtx).pop(false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.textPrimary,
                          side: BorderSide(
                            color: tokens.borderDefault,
                            width: 1,
                          ),
                          minimumSize:
                              const Size(0, FilmVaultSpacing.minTouch),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(FilmVaultRadii.rSm),
                          ),
                        ),
                        child: Text(
                          cancelLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        key: const ValueKey('danger_dialog_confirm'),
                        onPressed: () => Navigator.of(dialogCtx).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tokens.danger,
                          foregroundColor: dangerFg,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          minimumSize:
                              const Size(0, FilmVaultSpacing.minTouch),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(FilmVaultRadii.rSm),
                          ),
                        ),
                        child: Text(
                          confirmLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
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
        );
      },
    );
  }

  SnackBar _buildSnackBar(
    FilmVaultTokens tokens,
    String message, {
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final iconColor = isError ? tokens.danger : tokens.accentText;
    return SnackBar(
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: iconColor, width: 3)),
          borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
        ),
        child: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 17,
              color: iconColor,
            ),
            const SizedBox(width: 10),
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
    );
  }

  void _showSnack(
    String message, {
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final tokens = FilmVaultTokens.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      _buildSnackBar(
        tokens,
        message,
        isError: isError,
        duration: duration,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 桌面拖拽导入底片（desktop_drop）
  // ---------------------------------------------------------------------------

  Widget _wrapWithDropTarget(
    FilmVaultTokens tokens,
    FilmRoll roll, {
    required Widget child,
    required bool isDesktop,
    required double hPad,
    double topInset = 0,
  }) {
    if (!_supportsDesktopDrop) return child;
    final overlayFill = tokens.isLiquidGlass
        ? tokens.bgCanvas.withValues(alpha: 0.55)
        : Color.alphaBlend(
            tokens.accentSoft,
            tokens.bgSurface.withValues(alpha: 0.82),
          );

    return DropTarget(
      key: const ValueKey('roll_drop_target'),
      onDragEntered: (_) {
        if (!_dragHovering) setState(() => _dragHovering = true);
      },
      onDragExited: (_) {
        if (_dragHovering) setState(() => _dragHovering = false);
      },
      onDragDone: (details) {
        if (_dragHovering) setState(() => _dragHovering = false);
        _handleDroppedFiles(details);
      },
      child: Stack(
        children: [
          Positioned.fill(child: child),
          if (_dragHovering)
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  topInset + (isDesktop ? 12 : 8),
                  hPad,
                  isDesktop ? 16 : 12,
                ),
                child: IgnorePointer(
                  child: RollDropHintOverlay(
                    key: const ValueKey('roll_drop_overlay'),
                    borderColor: tokens.accentBg,
                    fillColor: overlayFill,
                    foregroundColor: tokens.accentText,
                  ),
                ),
              ),
            ),
          if (_dropImporting)
            Positioned(
              top: 12,
              right: hPad,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('roll_drop_importing_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.bgSurfaceElevated,
                    borderRadius: BorderRadius.circular(FilmVaultRadii.rFull),
                    border: Border.all(color: tokens.borderDefault, width: 1),
                    boxShadow: tokens.isDark ? null : tokens.cardHoverShadow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.accentText,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '正在导入底片…',
                        style: FilmVaultType.caption(color: tokens.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _handleDroppedFiles(DropDoneDetails details) async {
    if (_dropImporting) return;
    final paths = details.files
        .where((item) => item is! DropItemDirectory)
        .map((item) => item.path)
        .where((path) => path.trim().isNotEmpty)
        .toList();
    if (paths.isEmpty) {
      _showSnack('未检测到可导入的图片文件', isError: true);
      return;
    }

    final provider = context.read<VaultProvider>();
    final rollId = widget.rollId;
    setState(() => _dropImporting = true);
    try {
      final result = await provider.importPhotosFromPaths(rollId, paths);
      if (!mounted) return;
      _showDropResult(result);
    } catch (e) {
      if (mounted) _showSnack('导入底片失败: $e', isError: true);
    } finally {
      if (mounted) setState(() => _dropImporting = false);
    }
  }

  void _showDropResult(ImportFromPathsResult result) {
    final imported = result.importedCount;
    final skipped = result.skippedCount;
    final failed = result.failedCount;
    if (imported == 0 && failed == 0) {
      _showSnack(
        skipped > 0 ? '未导入：已跳过 $skipped 个非图片文件' : '没有可导入的图片文件',
        isError: true,
      );
      return;
    }
    final parts = <String>['已导入 $imported 张底片'];
    if (skipped > 0) parts.add('跳过 $skipped 个非图片文件');
    if (failed > 0) parts.add('$failed 个文件写入失败');
    _showSnack(
      parts.join('，'),
      isError: failed > 0 && imported == 0,
    );
  }
}

// -----------------------------------------------------------------------------
// 私有数据模型与小组件
// -----------------------------------------------------------------------------

class _ArchiveField {
  final String keyName;
  final String label;
  final String value;
  final bool stacked;

  const _ArchiveField({
    required this.keyName,
    required this.label,
    required this.value,
    this.stacked = false,
  });
}

class _ToolbarIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final double extent;

  const _ToolbarIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.extent = FilmVaultSpacing.minTouch,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? tokens.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(
          tokens.isLiquidGlass ? 999 : FilmVaultRadii.rSm,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            width: extent,
            height: extent,
            child: Icon(
              icon,
              size: extent >= 44 ? 20 : 19,
              color: active ? tokens.accentText : tokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final FilmVaultTokens tokens;
  final RollStatus status;

  const _StatusPill({
    super.key,
    required this.tokens,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg;
    final Color bg;
    switch (status) {
      case RollStatus.shooting:
        fg = tokens.statusShooting;
        bg = tokens.statusShootingBg;
        break;
      case RollStatus.developed:
        fg = tokens.statusDeveloped;
        bg = tokens.statusDevelopedBg;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            status.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              height: 15 / 11,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryArchiveButton extends StatelessWidget {
  final FilmVaultTokens tokens;
  final VoidCallback onTap;

  const _SummaryArchiveButton({
    super.key,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '查看完整档案',
      child: Material(
        color: tokens.accentSoft,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: FilmVaultSpacing.minTouch,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.article_outlined, size: 15, color: tokens.accentText),
                  const SizedBox(width: 4),
                  Text(
                    '查看档案',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: tokens.accentText,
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
}

class _PhotoBarAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;

  const _PhotoBarAction({
    super.key,
    required this.tooltip,
    required this.icon,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    if (tokens.isLiquidGlass) {
      // Liquid Glass：无模糊深色半透明圆按钮（绝不逐格 BackdropFilter）
      return Tooltip(
        message: tooltip,
        child: Material(
          color: const Color(0xAD0F1013),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 26,
              height: 26,
              child: Icon(
                icon,
                size: 14,
                color: color == null ? Colors.white : const Color(0xFFFF9E9E),
              ),
            ),
          ),
        ),
      );
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            width: 24,
            height: 26,
            child: Icon(icon, size: 15, color: color ?? tokens.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final FilmVaultTokens tokens;

  const _MenuRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FilmVaultType.body(desktop: true, color: color)
                .copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color textColor;
  final VoidCallback onTap;
  final bool enabled;

  const _SheetActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        hoverColor: tokens.bgSurfaceSubtle,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.body(desktop: true, color: textColor)
                        .copyWith(fontWeight: FontWeight.w500),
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

class _DashedRRectPainter extends CustomPainter {
  static const double _dashLength = 9;
  static const double _gapLength = 6;

  final Color color;
  final double radius;
  final double strokeWidth;

  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      math.max(0, size.width - strokeWidth),
      math.max(0, size.height - strokeWidth),
    );
    final effectiveRadius = math.max(0.0, radius - inset);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(effectiveRadius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = math.min(distance + _dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += _dashLength + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
