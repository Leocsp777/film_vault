import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../models/film_format.dart';
import '../models/film_roll.dart';
import '../theme/film_vault_tokens.dart';
import 'film_image.dart';
import 'glass/glass_surface.dart';

/// 胶卷卡三种形态：
/// - [cassette]：0 张底片 · 画册分组「待冲扫」区紧凑片盒卡
/// - [typographicCover]：0 张底片 · 时间轴与画册卡等高的字体排印片盒封面卡
/// - [album]：≥1 张底片的 3:2 纯封面画册卡（有底片时始终按画册卡渲染）
enum FilmCardVariant { cassette, typographicCover, album }

/// 双形态胶卷卡（「光学画册 · 策展印样台」）
///
/// - 表面：Light 柔和扩散阴影 + Hover 上浮 2px；Dark 无黑影，1px 描边提亮 + 顶部微高光
/// - 信息区永不被角标/文字遮挡封面；进度（如 `0/36`、`32/36`）只在右下角出现一次
/// - 桌面端 Hover 信息区微操作 + 右键菜单；移动/平板端 `⋯`（≥44dp 热区）唤起底部操作单
class FilmCard extends StatefulWidget {
  final FilmRoll roll;
  final FilmCardVariant variant;
  final VoidCallback onTap;
  final VoidCallback onImportPressed;
  final VoidCallback onDeletePressed;
  final VoidCallback? onEditPressed;
  final ValueChanged<RollStatus>? onStatusChanged;

  /// 选中态：2px 强调外框（不缩放）
  final bool selected;

  const FilmCard({
    super.key,
    required this.roll,
    this.variant = FilmCardVariant.cassette,
    required this.onTap,
    required this.onImportPressed,
    required this.onDeletePressed,
    this.onEditPressed,
    this.onStatusChanged,
    this.selected = false,
  });

  // ---------------------------------------------------------------------------
  // 网格高度估算（首页 / 相机详情 SliverGrid 共用，与卡片内部排版保持同源）
  // ---------------------------------------------------------------------------

  /// 估算网格单元高度：封面比例、标题折行数、状态徽章与操作行均按实际文本测量，
  /// 1.3x 系统字号下同样不溢出。
  ///
  /// [baseStyle] 传入卡片所处的 `DefaultTextStyle`（即主题 `bodyMedium`），
  /// 让测量样式与 `Text` 实际继承的字距 / 字体完全一致，避免折行数被低估。
  static TextStyle _cassetteTitleStyle({Color? color}) => TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 20.0 / 14.5,
        letterSpacing: -0.22,
        color: color,
      );

  static TextStyle _cassetteMetaStyle({
    required bool mobile,
    Color? color,
  }) =>
      TextStyle(
        fontSize: mobile ? 12.5 : 12.0,
        fontWeight: FontWeight.w400,
        height: 16.0 / (mobile ? 12.5 : 12.0),
        color: color,
        fontFeatures: FilmVaultType.tabularFigures,
      );

  // 方案一紧凑单行信息区排版常量（与 `_buildAlbumInfo` 严格同源，彻底消除 ~20px 中空留白）
  static const double _infoPadH = 12.0;
  static const double _infoPadTop = 10.0;
  static const double _infoPadBottom = 10.0;
  static const double _titleLineHeight = 20.0;
  static const double _titleMetaGap = 5.0;
  static const double _metaLineHeight = 16.0;
  static const double _metaGap = 10.0; // 元数据 → 0.5px 分割线 固定间距
  static const double _dividerHeight = 0.5;
  static const double _dividerGap = 8.0; // 0.5px 分割线 → 20px 底栏 固定间距
  static const double _footerMinHeight = 20.0;
  static const double _footerLineHeight = 16.0;
  static const double _badgeMinHeight = 20.0;
  static const double _gridSafety = 2.0; // 亚像素 / 字体度量舍入余量

  static const TextStyle _badgeLabelStyle = TextStyle(
    fontSize: 11.0,
    fontWeight: FontWeight.w500,
    height: 1.0,
    letterSpacing: 0.0,
  );

  static const TextStyle _metaTextStyle = TextStyle(
    fontSize: 12.0,
    fontWeight: FontWeight.w400,
    height: 16.0 / 12.0,
    fontFeatures: FilmVaultType.tabularFigures,
  );

  static double gridMainAxisExtent({
    required FilmCardVariant variant,
    required double cardWidth,
    required TextScaler textScaler,
    required Iterable<FilmRoll> rolls,
    bool desktop = true,
    TextStyle baseStyle = const TextStyle(),
    bool isLiquid = false,
  }) {
    final scale = textScaler.scale(1.0);
    if (cardWidth <= 0) return 120;

    if (variant == FilmCardVariant.cassette) {
      // 方案一：待冲扫片盒卡同样收敛为单行省略标题（不再按多行拉高整排），零中空留白
      final row1 = desktop ? 24.0 : 44.0;
      final titleH = (20.0 * scale).ceilToDouble();
      final metaH = (16.0 * scale).ceilToDouble();
      final row3 = math.max(20.0, (16.0 * scale).ceilToDouble());
      // 11 + 24 + 8 + 20 + 3 + 16 + 8 + 0.5 + 7.5 + 20 + 10 = 128.0
      return 11.0 + row1 + 8.0 + titleH + 3.0 + metaH + 8.0 + 0.5 + 7.5 + row3 + 10.0;
    }

    // 方案一画册卡 / 时间轴光学片盒封套卡：3:2 封面 + 锁死单行紧凑信息区（四线严格齐平）
    final coverHeight = isLiquid
        ? 6.0 + (math.max(0.0, cardWidth - 12.0) * 2 / 3).ceilToDouble()
        : (cardWidth * 2 / 3).ceilToDouble();

    final titleH = (_titleLineHeight * scale).ceilToDouble();
    final badgeH = math.max(
      _badgeMinHeight,
      (11.0 * scale).ceilToDouble() + 6.0,
    );
    final row1 = math.max(titleH, badgeH);
    final row2 = (_metaLineHeight * scale).ceilToDouble();
    final row3 = math.max(
      _footerMinHeight,
      (_footerLineHeight * scale).ceilToDouble(),
    );
    // 1.0x: coverHeight + 10 + 20 + 5 + 16 + 10 + 0.5 + 8 + 20 + 10 + 2 = coverHeight + 101.5
    //（旧版 2 行标题 = coverHeight + 123.5，整体收紧 ~22px，彻底零中空）
    return coverHeight +
        _infoPadTop +
        row1 +
        _titleMetaGap +
        row2 +
        _metaGap +
        _dividerHeight +
        _dividerGap +
        row3 +
        _infoPadBottom +
        _gridSafety;
  }

  @override
  State<FilmCard> createState() => _FilmCardState();
}

class _FilmCardState extends State<FilmCard>
    with SingleTickerProviderStateMixin {
  static const Duration _hoverDuration = Duration(milliseconds: 180);
  static const Curve _hoverCurve = Cubic(0.22, 1, 0.36, 1);

  /// 底栏 Hover 零重影分段切换：总时长 160ms，
  /// 退出元素 0%→45% 淡出至 0，进入元素 55%→100% 淡入至 1，中段 45%~55% 双方均为 0。
  static const Duration _footerSwapDuration = Duration(milliseconds: 160);
  static const Interval _footerExitInterval = Interval(
    0.0,
    0.45,
    curve: Curves.easeOut,
  );
  static const Interval _footerEnterInterval = Interval(
    0.55,
    1.0,
    curve: Curves.easeOut,
  );

  bool _hovered = false;
  late final AnimationController _footerController;
  late final CurvedAnimation _footerExitCurve;
  late final CurvedAnimation _footerEnterCurve;
  late final Animation<double> _dateOpacity;
  late final Animation<double> _actionsOpacity;

  @override
  void initState() {
    super.initState();
    _footerController = AnimationController(
      vsync: this,
      duration: _footerSwapDuration,
    );
    _footerExitCurve = CurvedAnimation(
      parent: _footerController,
      curve: _footerExitInterval,
    );
    _footerEnterCurve = CurvedAnimation(
      parent: _footerController,
      curve: _footerEnterInterval,
    );
    // Hover IN：日期 0%→45% 淡出、微操作 55%→100% 淡入；
    // Hover OUT 反向播放：微操作 0%→45% 淡出、日期 55%→100% 淡入。
    _dateOpacity = ReverseAnimation(_footerExitCurve);
    _actionsOpacity = _footerEnterCurve;
  }

  @override
  void dispose() {
    _footerExitCurve.dispose();
    _footerEnterCurve.dispose();
    _footerController.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
    if (value) {
      _footerController.forward();
    } else {
      _footerController.reverse();
    }
  }

  // ---------------------------------------------------------------------------
  // 基础样式工具
  // ---------------------------------------------------------------------------

  FilmCardVariant _resolveVariant() {
    if (widget.roll.photoCount > 0) return FilmCardVariant.album;
    return widget.variant == FilmCardVariant.typographicCover
        ? FilmCardVariant.typographicCover
        : FilmCardVariant.cassette;
  }

  static Color _statusColor(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShooting;
      case RollStatus.developed:
        return tokens.statusDeveloped;
    }
  }

  static IconData _statusIcon(RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return Icons.radio_button_checked_rounded;
      case RollStatus.developed:
        return Icons.check_circle_outline_rounded;
    }
  }

  static TextStyle _cassetteDateStyle({Color? color}) {
    return FilmVaultType.mono(
      fontSize: 11.0,
      height: 16 / 11.0,
      fontWeight: FontWeight.w400,
      color: color,
      letterSpacing: 0.2,
    );
  }

  String _metaLine(FilmRoll roll) {
    final parts = <String>[];
    final camera = roll.cameraModel.trim();
    if (camera.isNotEmpty) parts.add(camera);
    parts.add(roll.format.displayName);
    return parts.join(' · ');
  }

  String? _coverPath(FilmRoll roll) {
    final cover = roll.coverPhotoPath;
    if (cover != null && cover.isNotEmpty) return cover;
    if (roll.photos.isNotEmpty) {
      final sorted = [...roll.photos]
        ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));
      final first = sorted.first.filePath;
      return first.isEmpty ? null : first;
    }
    return null;
  }

  int _coverQuarterTurns(FilmRoll roll, String? path) {
    if (path == null) return 0;
    for (final photo in roll.photos) {
      if (photo.filePath == path) return photo.rotation;
    }
    return 0;
  }

  // ---------------------------------------------------------------------------
  // 构建入口
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < FilmVaultBreakpoints.tabletMin;
    final isDesktop = width >= FilmVaultBreakpoints.desktopMin;
    final variant = _resolveVariant();

    final Widget body;
    switch (variant) {
      case FilmCardVariant.cassette:
        body = _buildCassette(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        );
      case FilmCardVariant.typographicCover:
        body = _buildTypographicCard(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        );
      case FilmCardVariant.album:
        body = _buildAlbumCard(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        );
    }

    final liquid = tokens.isLiquidGlass;
    final radiusValue = liquid
        ? (isMobile && variant == FilmCardVariant.cassette
            ? 18.0
            : tokens.glass.radiusCard)
        : FilmVaultRadii.rMd;
    final cardRadius = BorderRadius.circular(radiusValue);
    final surface = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: cardRadius,
        onTap: widget.onTap,
        onSecondaryTapDown: isDesktop
            ? (details) => _showContextMenu(details.globalPosition)
            : null,
        child: body,
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: CardGlassShell(
        containerKey: ValueKey('film_card_${widget.roll.id}'),
        fillKey: ValueKey('film_card_fill_${widget.roll.id}'),
        sheenKey: ValueKey('film_card_sheen_${widget.roll.id}'),
        rimKey: ValueKey('film_card_rim_${widget.roll.id}'),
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
  // (a) 0 张底片 · 三段式建筑感片盒卡
  // ---------------------------------------------------------------------------

  Widget _buildCassette(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final roll = widget.roll;
    final emulsion = tokens.emulsionColor(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final meta = _metaLine(roll);
    final touch = !isDesktop;
    final dividerColor =
        tokens.borderSubtle.withValues(alpha: tokens.borderSubtle.a * 0.55);

    final mainInfo = Stack(
      children: [
        Positioned(
          left: 0,
          top: 2,
          bottom: 2,
          width: 3.5,
          child: Container(
            key: ValueKey('film_card_emulsion_${roll.id}'),
            decoration: BoxDecoration(
              color: emulsion,
              borderRadius: FilmVaultRadii.fullAll,
              boxShadow: tokens.isLiquidGlass
                  ? [
                      BoxShadow(
                        color: emulsion.withValues(alpha: 0.26),
                        blurRadius: 6,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 13.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _EllipsisGlassTooltipText(
                key: ValueKey('film_card_title_${roll.id}'),
                text: roll.filmStock,
                style: FilmCard._cassetteTitleStyle(color: tokens.textPrimary),
              ),
              const SizedBox(height: 3),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmCard._cassetteMetaStyle(
                  mobile: isMobile,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (isMobile) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _StatusBadge(
                  key: ValueKey('film_card_status_${roll.id}'),
                  tokens: tokens,
                  status: roll.status,
                ),
                const Spacer(),
                _CassetteImportButton(
                  key: ValueKey('film_card_import_${roll.id}'),
                  tokens: tokens,
                  touch: true,
                  cardHovered: _hovered,
                  onTap: widget.onImportPressed,
                ),
                _buildMoreButton(tokens),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: mainInfo,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(height: 0.5, color: dividerColor),
            ),
            const SizedBox(height: 7.5),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _cassetteDateStyle(color: tokens.textTertiary),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _ProgressText(tokens: tokens, roll: roll),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.hasBoundedHeight &&
            constraints.minHeight == constraints.maxHeight;
        final footer = isDesktop
            ? _buildDesktopFooterRow(
                tokens,
                dateStr: dateStr,
                dateStyle: _cassetteDateStyle(color: tokens.textTertiary),
                roll: roll,
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        dateStr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _cassetteDateStyle(color: tokens.textTertiary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _ProgressText(tokens: tokens, roll: roll),
                  ],
                ),
              );

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: tight ? MainAxisSize.max : MainAxisSize.min,
            children: [
              SizedBox(
                height: isDesktop ? 24 : 44,
                child: Row(
                  children: [
                    _StatusBadge(
                      key: ValueKey('film_card_status_${roll.id}'),
                      tokens: tokens,
                      status: roll.status,
                    ),
                    const Spacer(),
                    _CassetteImportButton(
                      key: ValueKey('film_card_import_${roll.id}'),
                      tokens: tokens,
                      touch: touch,
                      cardHovered: _hovered,
                      onTap: widget.onImportPressed,
                    ),
                    if (touch) _buildMoreButton(tokens),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              mainInfo,
              const SizedBox(height: 8),
              if (tight) const Spacer(),
              Container(height: 0.5, color: dividerColor),
              const SizedBox(height: 7.5),
              footer,
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // (b) 0 张底片 · 时间轴光学片盒封套卡（与画册卡等高、共享外壳与信息区）
  // ---------------------------------------------------------------------------

  Widget _buildTypographicCard(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final cover = AspectRatio(
      aspectRatio: 3 / 2,
      child: _buildTypoCover(tokens, isMobile: isMobile),
    );
    return _buildCoverInfoCard(
      context,
      tokens,
      cover: cover,
      isMobile: isMobile,
      isDesktop: isDesktop,
    );
  }

  /// 光学片盒封套（无图卡 3:2 上半区，1:1 对齐 filmvault (1).html `EMULSION_STYLES`）：
  /// 乳剂柔和渐变底色 + 0.5px 内廓 + 双同心取景细环（外实 104 / 内虚 74）+ 品系短签 /
  /// 规格印记 / 40px 淡彩水印 + 视觉居中「+ 导入底片」胶囊。零假齿孔、零重复胶卷名。
  Widget _buildTypoCover(FilmVaultTokens tokens, {required bool isMobile}) {
    final roll = widget.roll;
    final liquid = tokens.isLiquidGlass;
    final dark = tokens.isDark;
    final palette = tokens.emulsionSleevePalette(roll.filmStock);
    final label = tokens.emulsionLabel(roll.filmStock);
    final frames = roll.format.defaultFrames;
    final spec = _specStamp(roll);

    // 取景双环：HTML --envelope-ring（浅 8.5% 墨黑 / 深 10% 亮白）
    final ringColor = dark
        ? const Color(0x1AFFFFFF)
        : const Color(0x160F172A);
    final specColor = tokens.textTertiary;

    return Stack(
      key: ValueKey('film_card_typo_cover_${roll.id}'),
      fit: StackFit.expand,
      children: [
        // 封套底色（145° 乳剂柔和渐变）
        DecoratedBox(
          key: ValueKey('film_card_typo_sleeve_${roll.id}'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.bgStart, palette.bgEnd],
            ),
          ),
        ),
        // 背景光学取景双同心细环（外 104px 实线 + 内 74px 虚线，Hover 240ms 放大至 1.04）
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedScale(
              key: ValueKey('film_card_typo_rings_scale_${roll.id}'),
              scale: _hovered ? 1.04 : 1.0,
              duration: const Duration(milliseconds: 240),
              curve: _hoverCurve,
              child: CustomPaint(
                key: ValueKey('film_card_typo_rings_${roll.id}'),
                painter: ViewfinderRingsPainter(
                  color: ringColor,
                  strokeWidth: 1.0,
                  outerDiameter: 104.0,
                  innerDiameter: 74.0,
                  dashedInner: true,
                ),
              ),
            ),
          ),
        ),
        // 左上角（L10 T10）：3.5×13 竖向圆角乳剂胶囊 + 6px 间距 + 11px 品系短签
        Positioned(
          left: 10,
          top: 10,
          child: IgnorePointer(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  key: ValueKey('film_card_emulsion_${roll.id}'),
                  width: 3.5,
                  height: 13,
                  decoration: BoxDecoration(
                    color: palette.bar,
                    borderRadius: FilmVaultRadii.fullAll,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  key: ValueKey('film_card_typo_label_${roll.id}'),
                  maxLines: 1,
                  style: FilmVaultType.mono(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w500,
                    height: 1.0,
                    letterSpacing: 0.1,
                    color: palette.label,
                  ),
                ),
              ],
            ),
          ),
        ),
        // 右上角（R10 T10）：10px 等宽规格印记（如 135 · 36 EXP）
        if (spec != null)
          Positioned(
            right: 10,
            top: 10,
            child: IgnorePointer(
              child: Text(
                spec,
                key: ValueKey('film_card_typo_spec_${roll.id}'),
                maxLines: 1,
                style: FilmVaultType.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                  letterSpacing: 0.4,
                  color: specColor,
                ),
              ),
            ),
          ),
        // 右下角（R10 B-2）：40px 等宽淡彩张数水印
        if (frames > 0)
          Positioned(
            right: 10,
            bottom: 0,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Text(
                  '$frames',
                  key: ValueKey('film_card_typo_watermark_${roll.id}'),
                  maxLines: 1,
                  style: FilmVaultType.mono(
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                    height: 0.88,
                    letterSpacing: -1.4,
                    color: palette.watermark,
                  ),
                ),
              ),
            ),
          ),
        // 视觉居中「+ 导入底片」低噪胶囊（高 32 / 移动 36，水平内边距 12）
        Positioned.fill(
          child: Center(
            child: _TypoImportCapsule(
              key: ValueKey('film_card_typo_import_${roll.id}'),
              tokens: tokens,
              touch: isMobile,
              cardHovered: _hovered,
              liquid: liquid,
              onTap: widget.onImportPressed,
            ),
          ),
        ),
      ],
    );
  }

  /// 规格印记：如 `135 · 36 EXP` / `120 · 12 EXP` / `4×5 · 1 EXP`。
  String? _specStamp(FilmRoll roll) {
    final format = roll.format;
    final gauge = _gaugeLabel(format);
    if (gauge.isEmpty) return null;
    final frames = format.defaultFrames;
    if (frames <= 0) return gauge;
    return '$gauge · $frames EXP';
  }

  static String _gaugeLabel(FilmFormat format) {
    final id = format.id;
    if (id.startsWith('135')) return '135';
    if (id.startsWith('120')) return '120';
    if (id.startsWith('large_4x5')) return '4×5';
    final name = format.displayName.trim();
    final space = name.indexOf(' ');
    return space > 0 ? name.substring(0, space) : name;
  }

  // ---------------------------------------------------------------------------
  // (c) ≥1 张底片 · 3:2 纯封面画册卡
  // ---------------------------------------------------------------------------

  Widget _buildAlbumCard(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final cover = AspectRatio(
      key: ValueKey('film_card_cover_${widget.roll.id}'),
      aspectRatio: 3 / 2,
      child: _buildAlbumCover(tokens),
    );
    return _buildCoverInfoCard(
      context,
      tokens,
      cover: cover,
      isMobile: isMobile,
      isDesktop: isDesktop,
    );
  }

  /// 双形态共享外壳：3:2 封面容器（Liquid 6px 同心内缩 + r13 裁剪 + 0.5px 内轮廓 /
  /// Optical 满出血顶角随外框裁切）+ 100% 共用下半区信息区。
  ///
  /// 网格中（高度受限）信息区 `Expanded` 撑满剩余高度，由内部 `Spacer` 吸收
  /// 1 行与 2–3 行标题的高度差，保证同排卡片四条水平基线严丝合缝。
  Widget _buildCoverInfoCard(
    BuildContext context,
    FilmVaultTokens tokens, {
    required Widget cover,
    required bool isMobile,
    required bool isDesktop,
  }) {
    final roll = widget.roll;
    final Widget framedCover;
    if (tokens.isLiquidGlass) {
      // Liquid：6px 内缩 + 13px 同心圆角（19 - 6 = 13）+ 0.5px 极细内轮廓
      const innerRadius = BorderRadius.all(Radius.circular(13));
      framedCover = Padding(
        key: ValueKey('film_card_cover_inset_${roll.id}'),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: ClipRRect(
          key: ValueKey('film_card_cover_clip_${roll.id}'),
          borderRadius: innerRadius,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              cover,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: ValueKey('film_card_cover_rim_${roll.id}'),
                    foregroundPainter: SolidCardBorderPainter(
                      borderRadius: innerRadius,
                      color: tokens.isDark
                          ? const Color(0x14FFFFFF)
                          : const Color(0x100F172A),
                      strokeWidth: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      // Optical：满出血贴边，仅裁剪封面内 Hover 微缩放溢出
      framedCover = ClipRect(child: cover);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final info = _buildAlbumInfo(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            framedCover,
            info,
          ],
        );
      },
    );
  }

  Widget _buildAlbumCover(FilmVaultTokens tokens) {
    final roll = widget.roll;
    final path = _coverPath(roll);
    final turns = _coverQuarterTurns(roll, path);
    return AnimatedScale(
      scale: _hovered ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 240),
      curve: _hoverCurve,
      child: FilmImage(
        path: path ?? '',
        fit: BoxFit.cover,
        cacheWidth: 600,
        quarterTurns: turns,
      ),
    );
  }

  /// 画册卡 / 光学片盒封套卡 100% 共用信息区（位于封面下方，永不被封面遮挡）：
  /// 顶对齐标题行 + 20px 两态徽章 → 7px 乳剂点 + 12px 元数据 → 弹性留白 →
  /// 0.5px 分割线 → 20px 底栏（桌面端 Hover 零重影分段切换 / 移动与平板静态）。
  Widget _buildAlbumInfo(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final roll = widget.roll;
    final titleStyle = TextStyle(
      fontFamily: FilmVaultType.sansFamily,
      fontFamilyFallback: FilmVaultType.sansFallback,
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      height: 20.0 / 14.5,
      letterSpacing: -0.22,
      color: tokens.textPrimary,
    );
    final metaStyle = FilmCard._metaTextStyle.copyWith(
      color: tokens.textSecondary,
    );
    final dateStyle = _cassetteDateStyle(color: tokens.textTertiary);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final meta = _metaLine(roll);
    final emulsion = tokens.emulsionSleevePalette(roll.filmStock).dot;

    // 方案一锁死紧凑单行间距：padTop 10 / Row1(20) / gap 5 / Row2(16) / gap 10 /
    // 0.5px divider / gap 8 / Row3(20) / padBottom 10。
    final padTop = isMobile ? 6.0 : FilmCard._infoPadTop;
    final padBottom = isMobile ? 6.0 : FilmCard._infoPadBottom;
    final titleMetaGap = isMobile ? 2.0 : FilmCard._titleMetaGap;
    final elasticGap = isMobile ? 4.0 : FilmCard._metaGap;
    final dividerGap = isMobile ? 4.0 : FilmCard._dividerGap;
    final footerMinHeight = isMobile ? 16.0 : FilmCard._footerMinHeight;

    final Widget footer;
    if (isDesktop) {
      footer = _buildDesktopFooterRow(
        tokens,
        dateStr: dateStr,
        dateStyle: dateStyle,
        roll: roll,
      );
    } else {
      footer = ConstrainedBox(
        key: ValueKey('film_card_footer_${roll.id}'),
        constraints: BoxConstraints(minHeight: footerMinHeight),
        child: Row(
          children: [
            Expanded(
              child: Text(
                dateStr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dateStyle,
              ),
            ),
            const SizedBox(width: 6),
            _ProgressText(tokens: tokens, roll: roll),
          ],
        ),
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 标题行：强制单行省略 + 仅真实截断时 300ms 弹出轻玻璃 Tooltip；右侧紧跟 20px 两态徽章
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _EllipsisGlassTooltipText(
                key: ValueKey('film_card_title_${roll.id}'),
                text: roll.filmStock,
                style: titleStyle,
              ),
            ),
            const SizedBox(width: 8),
            _StatusBadge(
              key: ValueKey('film_card_status_${roll.id}'),
              tokens: tokens,
              status: roll.status,
            ),
            if (!isDesktop) const SizedBox(width: 32),
          ],
        ),
        SizedBox(height: titleMetaGap),
        // 第二行：7px 乳剂色圆点 + 12px 次级字（单行省略）
        Row(
          children: [
            _EmulsionDot(
              key: ValueKey('film_card_emulsion_dot_${roll.id}'),
              color: emulsion,
              size: 7,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: metaStyle,
              ),
            ),
            if (!isDesktop) const SizedBox(width: 32),
          ],
        ),
        SizedBox(height: elasticGap),
        // 0.5px 极淡分割线
        Container(height: FilmCard._dividerHeight, color: tokens.borderSubtle),
        SizedBox(height: dividerGap),
        // 20px 底栏
        footer,
      ],
    );

    final padded = Padding(
      padding: EdgeInsets.fromLTRB(
        FilmCard._infoPadH,
        padTop,
        FilmCard._infoPadH,
        padBottom,
      ),
      child: content,
    );

    if (isDesktop) return padded;
    return Stack(
      children: [
        padded,
        Positioned(top: 0, right: 2, child: _buildMoreButton(tokens)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 操作按钮
  // ---------------------------------------------------------------------------

  /// 桌面底栏零重影分段切换：Hover 时左侧日期 0%→45% 淡出、4 枚微操作 55%→100% 淡入
  /// （中段双方均为 0，绝无叠字重影）；右侧计数纹丝不动。
  Widget _buildDesktopFooterRow(
    FilmVaultTokens tokens, {
    required String dateStr,
    required TextStyle dateStyle,
    required FilmRoll roll,
  }) {
    return ConstrainedBox(
      key: ValueKey('film_card_footer_${roll.id}'),
      constraints: const BoxConstraints(minHeight: FilmCard._footerMinHeight),
      child: Row(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                FadeTransition(
                  key: ValueKey('film_card_date_fade_${roll.id}'),
                  opacity: _dateOpacity,
                  child: IgnorePointer(
                    ignoring: _hovered,
                    child: Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dateStyle,
                    ),
                  ),
                ),
                Positioned(
                  left: -2,
                  right: 0,
                  top: -2,
                  bottom: -2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FadeTransition(
                      key: ValueKey('film_card_actions_fade_${roll.id}'),
                      opacity: _actionsOpacity,
                      child: IgnorePointer(
                        ignoring: !_hovered,
                        child: _buildHoverActionsRow(tokens),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _ProgressText(tokens: tokens, roll: roll),
        ],
      ),
    );
  }

  Widget _buildMoreButton(FilmVaultTokens tokens) {
    return Tooltip(
      message: '更多操作',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('film_card_more_${widget.roll.id}'),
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

  /// 桌面端 Hover 底栏微操作行（导入 / 切换状态 / 编辑 / 删除）
  Widget _buildHoverActionsRow(FilmVaultTokens tokens) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MicroAction(
          tooltip: '导入照片',
          icon: Icons.add_photo_alternate_outlined,
          color: tokens.textSecondary,
          hoverBg: tokens.accentSoft,
          hoverColor: tokens.accentText,
          onTap: widget.onImportPressed,
        ),
        if (widget.onStatusChanged != null) ...[
          const SizedBox(width: 2),
          _buildStatusQuickMenu(tokens),
        ],
        if (widget.onEditPressed != null) ...[
          const SizedBox(width: 2),
          _MicroAction(
            tooltip: '编辑该卷',
            icon: Icons.edit_outlined,
            color: tokens.textSecondary,
            hoverBg: tokens.accentSoft,
            hoverColor: tokens.accentText,
            onTap: widget.onEditPressed,
          ),
        ],
        const SizedBox(width: 2),
        _MicroAction(
          tooltip: '删除该卷',
          icon: Icons.delete_outline,
          color: tokens.danger,
          hoverBg: tokens.dangerBg,
          hoverColor: tokens.danger,
          onTap: widget.onDeletePressed,
        ),
      ],
    );
  }

  Widget _buildStatusQuickMenu(FilmVaultTokens tokens) {
    return PopupMenuButton<RollStatus>(
      tooltip: '切换状态',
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
      onSelected: (status) => widget.onStatusChanged?.call(status),
      itemBuilder: (context) => [
        for (final status in RollStatus.values)
          PopupMenuItem<RollStatus>(
            value: status,
            height: 38,
            enabled: widget.roll.status != status,
            child: _menuRow(
              tokens,
              icon: widget.roll.status == status
                  ? Icons.check_rounded
                  : _statusIcon(status),
              color: _statusColor(tokens, status),
              label: widget.roll.status == status
                  ? '当前：${status.label}'
                  : '标记为${status.label}',
              textColor: widget.roll.status == status
                  ? _statusColor(tokens, status)
                  : tokens.textPrimary,
            ),
          ),
      ],
      child: SizedBox(
        width: 24,
        height: 24,
        child: Icon(Icons.flag_outlined, size: 13.5, color: tokens.textSecondary),
      ),
    );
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
      case 'import':
        widget.onImportPressed();
        break;
      case 'edit':
        widget.onEditPressed?.call();
        break;
      case 'delete':
        widget.onDeletePressed();
        break;
      case 'status_shooting':
        widget.onStatusChanged?.call(RollStatus.shooting);
        break;
      case 'status_developed':
        widget.onStatusChanged?.call(RollStatus.developed);
        break;
    }
  }

  List<PopupMenuEntry<String>> _buildContextMenuItems(FilmVaultTokens tokens) {
    return [
      PopupMenuItem<String>(
        value: 'import',
        height: 38,
        child: _menuRow(
          tokens,
          icon: Icons.add_photo_alternate_outlined,
          color: tokens.accentText,
          label: '导入照片',
        ),
      ),
      if (widget.onEditPressed != null)
        PopupMenuItem<String>(
          value: 'edit',
          height: 38,
          child: _menuRow(
            tokens,
            icon: Icons.edit_outlined,
            color: tokens.textSecondary,
            label: '编辑该卷',
          ),
        ),
      const PopupMenuDivider(height: 9),
      if (widget.onStatusChanged != null) ...[
        for (final status in RollStatus.values)
          PopupMenuItem<String>(
            value: 'status_${status.name}',
            height: 38,
            enabled: widget.roll.status != status,
            child: _menuRow(
              tokens,
              icon: widget.roll.status == status
                  ? Icons.check_rounded
                  : _statusIcon(status),
              color: _statusColor(tokens, status),
              label: widget.roll.status == status
                  ? '当前：${status.label}'
                  : '标记为${status.label}',
              textColor: widget.roll.status == status
                  ? _statusColor(tokens, status)
                  : tokens.textPrimary,
            ),
          ),
        const PopupMenuDivider(height: 9),
      ],
      PopupMenuItem<String>(
        value: 'delete',
        height: 38,
        child: _menuRow(
          tokens,
          icon: Icons.delete_outline,
          color: tokens.danger,
          label: '删除该卷',
          textColor: tokens.danger,
        ),
      ),
    ];
  }

  /// 桌面端右键菜单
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
      items: _buildContextMenuItems(tokens),
    );
    if (selected != null) _dispatchMenuValue(selected);
  }

  /// 移动 / 平板端 `⋯` 底部操作单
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
                    '胶卷操作',
                    style: FilmVaultType.sectionTitle(color: tokens.textPrimary),
                  ),
                ),
                Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                _SheetActionTile(
                  tokens: tokens,
                  icon: Icons.add_photo_alternate_outlined,
                  color: tokens.accentText,
                  textColor: tokens.textPrimary,
                  label: '导入照片',
                  onTap: () => close(widget.onImportPressed),
                ),
                if (widget.onEditPressed != null)
                  _SheetActionTile(
                    tokens: tokens,
                    icon: Icons.edit_outlined,
                    color: tokens.textSecondary,
                    textColor: tokens.textPrimary,
                    label: '编辑该卷',
                    onTap: () => close(widget.onEditPressed!),
                  ),
                if (widget.onStatusChanged != null) ...[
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
                  for (final status in RollStatus.values)
                    _SheetActionTile(
                      tokens: tokens,
                      icon: widget.roll.status == status
                          ? Icons.check_rounded
                          : _statusIcon(status),
                      color: _statusColor(tokens, status),
                      textColor: widget.roll.status == status
                          ? _statusColor(tokens, status)
                          : tokens.textPrimary,
                      label: widget.roll.status == status
                          ? '当前：${status.label}'
                          : '标记为${status.label}',
                      enabled: widget.roll.status != status,
                      onTap: () =>
                          close(() => widget.onStatusChanged?.call(status)),
                    ),
                ],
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
                _SheetActionTile(
                  tokens: tokens,
                  icon: Icons.delete_outline,
                  color: tokens.danger,
                  textColor: tokens.danger,
                  label: '删除该卷',
                  onTap: () => close(widget.onDeletePressed),
                ),
                const SizedBox(height: 10),
              ],
            ),
        );
        if (tokens.isLiquidGlass) {
          return GlassSurface(
            key: const ValueKey('film_card_action_sheet'),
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
}

// -----------------------------------------------------------------------------
// 私有小组件
// -----------------------------------------------------------------------------

class _StatusBadge extends StatelessWidget {
  final FilmVaultTokens tokens;
  final RollStatus status;

  const _StatusBadge({super.key, required this.tokens, required this.status});

  @override
  Widget build(BuildContext context) {
    final Color fg;
    final Color bg;
    final Color borderColor;
    if (tokens.isLiquidGlass) {
      switch (status) {
        case RollStatus.shooting:
          fg = tokens.statusShooting;
          bg = tokens.statusShootingBg;
          borderColor = tokens.isDark
              ? const Color(0x3DF59E0B) // rgba(245,158,11,0.24)
              : const Color(0x2EF59E0B); // rgba(245,158,11,0.18)
          break;
        case RollStatus.developed:
          fg = tokens.statusDeveloped;
          bg = tokens.statusDevelopedBg;
          borderColor = tokens.isDark
              ? const Color(0x3D10B981) // rgba(16,185,129,0.24)
              : const Color(0x2E10B981); // rgba(16,185,129,0.18)
          break;
      }
    } else {
      switch (status) {
        case RollStatus.shooting:
          fg = tokens.statusShooting;
          break;
        case RollStatus.developed:
          fg = tokens.statusDeveloped;
          break;
      }
      bg = fg.withValues(alpha: tokens.isDark ? 0.13 : 0.09);
      borderColor = Colors.transparent;
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: FilmVaultRadii.fullAll,
        border: tokens.isLiquidGlass
            ? Border.all(color: borderColor, width: 0.5)
            : null,
      ),
      child: Text(
        status.label,
        maxLines: 1,
        style: FilmCard._badgeLabelStyle.copyWith(color: fg),
      ),
    );
  }
}

/// 待冲扫卡片右上角快捷导入圆形微按钮（支持卡片 Hover 提示与按钮直 Hover 实色高亮）。
class _CassetteImportButton extends StatefulWidget {
  final FilmVaultTokens tokens;
  final bool touch;
  final bool cardHovered;
  final VoidCallback onTap;

  const _CassetteImportButton({
    super.key,
    required this.tokens,
    required this.touch,
    required this.cardHovered,
    required this.onTap,
  });

  @override
  State<_CassetteImportButton> createState() => _CassetteImportButtonState();
}

class _CassetteImportButtonState extends State<_CassetteImportButton> {
  bool _btnHovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final visual = widget.touch ? 30.0 : 24.0;
    final hit = widget.touch ? 44.0 : 24.0;
    final iconSize = widget.touch ? 16.0 : 14.0;

    final Color bg;
    final Color fg;
    final Border? border;
    if (_btnHovered) {
      bg = tokens.accentBg;
      fg = tokens.textOnAccent;
      border = null;
    } else if (widget.cardHovered) {
      bg = tokens.accentSoft;
      fg = tokens.accentText;
      border = Border.all(
        color: tokens.accentBg.withValues(alpha: 0.22),
        width: 0.5,
      );
    } else {
      bg = tokens.bgSurfaceSubtle;
      fg = tokens.textSecondary;
      border = Border.all(color: tokens.borderSubtle, width: 0.5);
    }

    return Tooltip(
      message: '导入照片',
      child: MouseRegion(
        onEnter: (_) => setState(() => _btnHovered = true),
        onExit: (_) => setState(() => _btnHovered = false),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            customBorder: const CircleBorder(),
            hoverColor: Colors.transparent,
            child: SizedBox(
              width: hit,
              height: hit,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOut,
                  width: visual,
                  height: visual,
                  decoration: BoxDecoration(
                    color: bg,
                    shape: BoxShape.circle,
                    border: border,
                  ),
                  child: Icon(Icons.add, size: iconSize, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 无图光学片盒封套视觉居中「+ 导入底片」悬浮胶囊（三态平滑过渡）：
/// - 常态：Liquid 浅 `rgba(255,255,255,0.87)` + 细亮边轻影 + 深墨字；
///   Liquid 深 `rgba(255,255,255,0.14)` + 细白边 + 亮白字；Optical `bgSurface` + `borderDefault` + `textPrimary`。
/// - 整卡 Hover：`accentSoft` 柔蓝底 + `accentText` + 28% 蓝边。
/// - 按钮直接 Hover：实色 `accentBg`（Liquid 浅 `#006CE6` / 深 `#0A84FF`）+ 纯白字 + 柔和蓝光晕。
/// - 按下：缩放 0.96（110ms）。
class _TypoImportCapsule extends StatefulWidget {
  final FilmVaultTokens tokens;
  final bool touch;
  final bool cardHovered;
  final bool liquid;
  final VoidCallback onTap;

  const _TypoImportCapsule({
    super.key,
    required this.tokens,
    required this.touch,
    required this.cardHovered,
    this.liquid = true,
    required this.onTap,
  });

  @override
  State<_TypoImportCapsule> createState() => _TypoImportCapsuleState();
}

class _TypoImportCapsuleState extends State<_TypoImportCapsule> {
  static const Curve _curve = Cubic(0.22, 1, 0.36, 1);

  bool _btnHovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final liquid = tokens.isLiquidGlass;
    final dark = tokens.isDark;

    final Color bg;
    final Color fg;
    final Border border;
    final List<BoxShadow>? shadow;
    if (_btnHovered) {
      // 按钮直接 Hover：实色苹果蓝 + 纯白字 + 柔和蓝光晕
      bg = tokens.accentBg;
      fg = tokens.textOnAccent;
      border = Border.all(color: tokens.accentBg, width: 1);
      shadow = [
        BoxShadow(
          color: tokens.accentBg.withValues(alpha: dark ? 0.38 : 0.34),
          offset: const Offset(0, 4),
          blurRadius: 14,
        ),
      ];
    } else if (widget.cardHovered) {
      // 整卡 Hover：柔和苹果蓝底 + 苹果蓝字 + 28% 蓝边
      bg = tokens.accentSoft;
      fg = tokens.accentText;
      border = Border.all(
        color: tokens.accentBg.withValues(alpha: 0.28),
        width: 1,
      );
      shadow = null;
    } else if (liquid) {
      // 常态 1:1 对齐 HTML：浅 rgba(255,255,255,0.72) / 深 rgba(255,255,255,0.08)
      bg = dark ? const Color(0x14FFFFFF) : const Color(0xB8FFFFFF);
      fg = tokens.textPrimary;
      border = Border.all(
        color: dark ? const Color(0x21FFFFFF) : const Color(0x140F172A),
        width: 1,
      );
      shadow = dark
          ? null
          : const [
              BoxShadow(
                color: Color(0x0D0F172A),
                offset: Offset(0, 2),
                blurRadius: 8,
              ),
            ];
    } else {
      bg = tokens.bgSurface;
      fg = tokens.textPrimary;
      border = Border.all(color: tokens.borderDefault, width: 1);
      shadow = dark
          ? const [
              BoxShadow(
                color: Color(0x40000000),
                offset: Offset(0, 2),
                blurRadius: 8,
              ),
            ]
          : const [
              BoxShadow(
                color: Color(0x0F000000),
                offset: Offset(0, 1),
                blurRadius: 4,
              ),
            ];
    }

    final radius = liquid
        ? FilmVaultRadii.fullAll
        : const BorderRadius.all(Radius.circular(10));
    final visualHeight = widget.touch ? 36.0 : 32.0;
    final hitHeight = widget.touch ? 44.0 : 32.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_btnHovered) setState(() => _btnHovered = true);
      },
      onExit: (_) {
        if (_btnHovered || _pressed) {
          setState(() {
            _btnHovered = false;
            _pressed = false;
          });
        }
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            if (_pressed != value) setState(() => _pressed = value);
          },
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          hoverColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: SizedBox(
            height: hitHeight,
            child: Center(
              child: AnimatedScale(
                scale: _pressed ? 0.96 : 1.0,
                duration: const Duration(milliseconds: 110),
                curve: _curve,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: _curve,
                  height: visualHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: radius,
                    border: border,
                    boxShadow: shadow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 11.5, color: fg),
                      const SizedBox(width: 5),
                      Text(
                        '导入底片',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.06,
                          color: fg,
                          fontFeatures: FilmVaultType.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 光学取景双同心细环画笔（1:1 对齐 HTML：外 104px 实线 + 内 74px 虚线，支持等比回退）。
class ViewfinderRingsPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double outerDiameter;
  final double innerDiameter;
  final bool dashedInner;

  const ViewfinderRingsPainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.outerDiameter = 104.0,
    this.innerDiameter = 74.0,
    this.dashedInner = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = math.min(size.width, size.height) * 0.46;
    final outerR = math.min(outerDiameter / 2, maxR);
    final innerR = math.min(innerDiameter / 2, outerR * (innerDiameter / outerDiameter));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color
      ..isAntiAlias = true;
    canvas.drawCircle(center, outerR, paint);
    if (!dashedInner) {
      canvas.drawCircle(center, innerR, paint);
      return;
    }
    // 虚线内环（均匀分段 arc）
    const dashCount = 36;
    const sweepStep = (math.pi * 2) / dashCount;
    const dashSweep = sweepStep * 0.52;
    final rect = Rect.fromCircle(center: center, radius: innerR);
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * sweepStep, dashSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant ViewfinderRingsPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.outerDiameter != outerDiameter ||
        oldDelegate.innerDiameter != innerDiameter ||
        oldDelegate.dashedInner != dashedInner;
  }
}

/// 仅对真实发生单行省略（`TextPainter.didExceedMaxLines == true`）的标题，
/// 在鼠标悬停满 `300ms` 后弹出 1:1 复刻 HTML 轻玻璃气泡 Tooltip（零 `BackdropFilter`）。
///
/// 未截断的短标题绝不触发；离开、滚动或销毁时立即取消计时器并移除 `OverlayEntry`，零泄漏。
class _EllipsisGlassTooltipText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const _EllipsisGlassTooltipText({
    super.key,
    required this.text,
    required this.style,
  });

  @override
  State<_EllipsisGlassTooltipText> createState() =>
      _EllipsisGlassTooltipTextState();
}

class _EllipsisGlassTooltipTextState extends State<_EllipsisGlassTooltipText>
    with SingleTickerProviderStateMixin {
  static const Duration _delay = Duration(milliseconds: 300);
  static const Duration _animDuration = Duration(milliseconds: 160);

  Timer? _timer;
  OverlayEntry? _entry;
  bool _isTruncated = false;
  ScrollPosition? _scrollPosition;

  late final AnimationController _animController;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: _animDuration,
    );
    _opacity = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Cubic(0.22, 1, 0.36, 1),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (next != _scrollPosition) {
      _scrollPosition?.isScrollingNotifier.removeListener(_onScrollChanged);
      _scrollPosition = next;
      _scrollPosition?.isScrollingNotifier.addListener(_onScrollChanged);
    }
  }

  @override
  void dispose() {
    _scrollPosition?.isScrollingNotifier.removeListener(_onScrollChanged);
    _hideImmediate();
    _animController.dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    if (_scrollPosition?.isScrollingNotifier.value == true) {
      _hideImmediate();
    }
  }

  void _scheduleShow() {
    _timer?.cancel();
    if (!_isTruncated) return;
    _timer = Timer(_delay, () {
      if (!mounted || !_isTruncated) return;
      _showOverlay();
    });
  }

  void _showOverlay() {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (overlay == null || renderBox == null || !renderBox.attached) return;

    _removeEntryOnly();
    final targetRect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
    final tokens = FilmVaultTokens.of(context);
    final screen = MediaQuery.sizeOf(context);
    final isDark = tokens.isDark;

    final bg = tokens.isLiquidGlass
        ? (isDark ? const Color(0xEB1C212C) : const Color(0xE6FFFFFF))
        : tokens.bgSurfaceElevated;
    final border = tokens.isLiquidGlass
        ? (isDark ? const Color(0x24FFFFFF) : const Color(0x140F172A))
        : tokens.borderDefault;
    final shadows = isDark
        ? const [
            BoxShadow(
              color: Color(0xA6000000),
              offset: Offset(0, 12),
              blurRadius: 30,
              spreadRadius: -6,
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x290F172A),
              offset: Offset(0, 10),
              blurRadius: 28,
              spreadRadius: -6,
            ),
            BoxShadow(
              color: Color(0x0F0F172A),
              offset: Offset(0, 2),
              blurRadius: 6,
            ),
          ];

    // 测量气泡宽度以精准居中并防左右越界
    const textStyle = TextStyle(
      fontFamily: FilmVaultType.sansFamily,
      fontFamilyFallback: FilmVaultType.sansFallback,
      fontSize: 12.0,
      fontWeight: FontWeight.w500,
      height: 1.35,
    );
    final tp = TextPainter(
      text: TextSpan(text: widget.text, style: textStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: math.max(120.0, screen.width - 48.0));
    final bubbleW = tp.width + 22.0;
    final bubbleH = tp.height + 12.0;
    final rawLeft = targetRect.center.dx - bubbleW / 2;
    final double left = rawLeft
        .clamp(12.0, math.max(12.0, screen.width - bubbleW - 12.0))
        .toDouble();
    final showBelow = targetRect.top < bubbleH + 16.0;
    final top = showBelow
        ? targetRect.bottom + 8.0
        : targetRect.top - bubbleH - 8.0;

    _entry = OverlayEntry(
      builder: (_) => Positioned(
        left: left,
        top: top,
        child: IgnorePointer(
          child: FadeTransition(
            opacity: _opacity,
            child: ScaleTransition(
              scale: _scale,
              alignment:
                  showBelow ? Alignment.topCenter : Alignment.bottomCenter,
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  key: const ValueKey('ellipsis_glass_tooltip'),
                  constraints: BoxConstraints(
                    maxWidth: math.max(120.0, screen.width - 24.0),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: border, width: 1),
                    boxShadow: shadows,
                  ),
                  child: Text(
                    widget.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textStyle.copyWith(color: tokens.textPrimary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    _animController.forward(from: 0.0);
  }

  void _removeEntryOnly() {
    _entry?.remove();
    _entry = null;
  }

  void _hideImmediate() {
    _timer?.cancel();
    _timer = null;
    _removeEntryOnly();
    _animController.reset();
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (maxWidth.isFinite && maxWidth > 0) {
          final painter = TextPainter(
            text: TextSpan(text: widget.text, style: widget.style),
            textDirection: textDirection,
            textScaler: textScaler,
            maxLines: 1,
          )..layout(maxWidth: maxWidth);
          _isTruncated = painter.didExceedMaxLines;
        } else {
          _isTruncated = false;
        }
        return MouseRegion(
          onEnter: (_) => _scheduleShow(),
          onExit: (_) => _hideImmediate(),
          child: Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          ),
        );
      },
    );
  }
}

class _ProgressText extends StatelessWidget {
  final FilmVaultTokens tokens;
  final FilmRoll roll;

  const _ProgressText({required this.tokens, required this.roll});

  @override
  Widget build(BuildContext context) {
    final total = roll.format.defaultFrames;
    final text = total > 0 ? '${roll.photoCount}/$total' : '${roll.photoCount} 张';
    return Text(
      text,
      key: ValueKey('film_card_progress_${roll.id}'),
      maxLines: 1,
      style: FilmVaultType.mono(
        fontSize: 11.5,
        height: 16 / 11.5,
        fontWeight: FontWeight.w500,
        color: roll.photoCount > 0 ? tokens.textPrimary : tokens.textTertiary,
        letterSpacing: 0.2,
      ),
    );
  }
}

class _EmulsionDot extends StatelessWidget {
  final Color color;
  final double size;

  const _EmulsionDot({super.key, required this.color, this.size = 7});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _MicroAction extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final Color? hoverBg;
  final Color? hoverColor;
  final VoidCallback? onTap;

  const _MicroAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    this.hoverBg,
    this.hoverColor,
    this.onTap,
  });

  @override
  State<_MicroAction> createState() => _MicroActionState();
}

class _MicroActionState extends State<_MicroAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(6);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: _hovered
              ? (widget.hoverBg ?? tokens.bgSurfaceSubtle)
              : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: radius,
            hoverColor: Colors.transparent,
            child: SizedBox(
              width: 24,
              height: 24,
              child: Icon(
                widget.icon,
                size: 13.5,
                color: _hovered
                    ? (widget.hoverColor ?? widget.color)
                    : widget.color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  final FilmVaultTokens tokens;
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final bool enabled;

  const _SheetActionTile({
    required this.tokens,
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = enabled ? color : color.withValues(alpha: 0.45);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        hoverColor: tokens.bgSurfaceSubtle,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(icon, size: 19, color: iconColor),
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
                      color: enabled ? textColor : tokens.textTertiary,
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
