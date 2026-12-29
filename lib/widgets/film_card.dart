import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../models/film_roll.dart';
import '../theme/film_vault_tokens.dart';
import 'film_image.dart';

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
  static double gridMainAxisExtent({
    required FilmCardVariant variant,
    required double cardWidth,
    required TextScaler textScaler,
    required Iterable<FilmRoll> rolls,
    bool desktop = true,
    TextStyle baseStyle = const TextStyle(),
  }) {
    final scale = textScaler.scale(1.0);
    final inner = cardWidth - 2; // 1px 边框 × 2
    if (inner <= 0) return 120;

    if (variant == FilmCardVariant.cassette) {
      final titleStyle = baseStyle.merge(FilmVaultType.cardTitle(desktop: true));
      // 预留 1px 安全余量，避免字宽亚像素舍入导致折行数被低估
      final avail = inner - 28 - 6 - (desktop ? 28 : 44 + 44) - 1.0;
      var lines = 1;
      for (final roll in rolls) {
        final l = _measureLines(roll.filmStock, titleStyle, avail, textScaler);
        if (l > lines) lines = l;
      }
      final row1 = math.max(desktop ? 28.0 : 44.0, lines * 20.0 * scale);
      final row2 = 18.0 * scale;
      final row3 = desktop ? math.max(24.0, 16.0 * scale) : 16.0 * scale;
      return 2 + 4 + 12 + row1 + 6 + row2 + 6 + row3 + 10 + 2;
    }

    // 画册卡 / 时间轴排印封面卡：3:2 封面 + 三行信息区
    final coverHeight = inner * 2 / 3;
    final titleStyle = baseStyle.merge(FilmVaultType.cardTitle(desktop: true));
    final badgeStyle = baseStyle.merge(
      const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 15 / 11,
        letterSpacing: 0.1,
      ),
    );
    var badgeWidth = 0.0;
    for (final roll in rolls) {
      final w = _measureWidth(roll.status.label, badgeStyle, textScaler) + 26;
      if (w > badgeWidth) badgeWidth = w;
    }
    final reserve = desktop ? 0.0 : 32.0; // 平板端右侧 ⋯ 热区留白
    // 预留 1px 安全余量：徽章宽度含字距与像素舍入，宁可多估一行也不溢出
    final avail = inner - 28 - 8 - badgeWidth - reserve - 1.0;
    var lines = 1;
    for (final roll in rolls) {
      final l = _measureLines(roll.filmStock, titleStyle, avail, textScaler);
      if (l > lines) lines = l;
    }
    final row1 = math.max(lines * 20.0 * scale, 15.0 * scale + 4);
    final row2 = 18.0 * scale;
    final row3 = desktop ? math.max(24.0, 16.0 * scale) : 16.0 * scale;
    return 2 + coverHeight + 12 + row1 + 6 + row2 + 6 + row3 + 12 + 2;
  }

  static double _measureWidth(
    String text,
    TextStyle style,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  static int _measureLines(
    String text,
    TextStyle style,
    double maxWidth,
    TextScaler textScaler,
  ) {
    if (maxWidth <= 0) return 1;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    final count = painter.computeLineMetrics().length;
    return count < 1 ? 1 : count;
  }

  @override
  State<FilmCard> createState() => _FilmCardState();
}

class _FilmCardState extends State<FilmCard> {
  static const Duration _hoverDuration = Duration(milliseconds: 180);
  static const Curve _hoverCurve = Cubic(0.22, 1, 0.36, 1);

  bool _hovered = false;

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
      case RollStatus.archived:
        return tokens.statusArchived;
    }
  }

  static IconData _statusIcon(RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return Icons.radio_button_checked_rounded;
      case RollStatus.developed:
        return Icons.check_circle_outline_rounded;
      case RollStatus.archived:
        return Icons.inventory_2_outlined;
    }
  }

  static TextStyle _monoSmall({Color? color, FontWeight? weight}) {
    return FilmVaultType.mono(
      fontSize: 11.5,
      height: 16 / 11.5,
      fontWeight: weight ?? FontWeight.w500,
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

  BoxDecoration _cardDecoration(FilmVaultTokens tokens) {
    final base = tokens.cardDecoration(
      hovered: _hovered,
      radius: FilmVaultRadii.rMd,
    );
    if (!widget.selected) return base;
    return base.copyWith(
      border: Border.all(color: tokens.accentBg, width: 2),
    );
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

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: AnimatedContainer(
        key: ValueKey('film_card_${widget.roll.id}'),
        duration: _hoverDuration,
        curve: _hoverCurve,
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        clipBehavior: Clip.antiAlias,
        decoration: _cardDecoration(tokens),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onSecondaryTapDown: isDesktop
                ? (details) => _showContextMenu(details.globalPosition)
                : null,
            child: body,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // (a) 0 张底片 · 紧凑片盒卡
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

    final rows = <Widget>[
      // 第一行：完整胶卷型号（永不截断）+ 轻量导入按钮（+ 移动端 ⋯）
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              roll.filmStock,
              softWrap: true,
              style: FilmVaultType.cardTitle(
                desktop: !isMobile,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          _buildImportButton(tokens, touch: touch),
          if (touch) _buildMoreButton(tokens),
        ],
      ),
      // 第二行：解耦状态标签 + 画幅 · 相机
      Row(
        children: [
          _StatusBadge(
            key: ValueKey('film_card_status_${roll.id}'),
            tokens: tokens,
            status: roll.status,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FilmVaultType.caption(color: tokens.textSecondary),
            ),
          ),
        ],
      ),
      // 第三行：日期 +（桌面 Hover 微操作）+ 右下角唯一进度
      Row(
        children: [
          Expanded(
            child: Text(
              dateStr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _monoSmall(color: tokens.textTertiary),
            ),
          ),
          if (isDesktop) ..._buildHoverActions(tokens),
          const SizedBox(width: 6),
          _ProgressText(tokens: tokens, roll: roll),
        ],
      ),
    ];

    final padding = isMobile
        ? const EdgeInsets.fromLTRB(16, 11, 12, 10)
        : const EdgeInsets.fromLTRB(14, 12, 14, 10);

    Widget content({required bool tight}) {
      return Padding(
        padding: padding,
        child: Column(
          mainAxisSize: tight ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment:
              tight ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: tight
              ? rows
              : [
                  rows[0],
                  SizedBox(height: isMobile ? 4 : 6),
                  rows[1],
                  SizedBox(height: isMobile ? 4 : 6),
                  rows[2],
                ],
        ),
      );
    }

    if (isMobile) {
      return Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: ColoredBox(
              key: ValueKey('film_card_emulsion_${roll.id}'),
              color: emulsion,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) => content(
              tight: constraints.hasBoundedHeight &&
                  constraints.minHeight == constraints.maxHeight,
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = constraints.hasBoundedHeight &&
            constraints.minHeight == constraints.maxHeight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: ValueKey('film_card_emulsion_${roll.id}'),
              height: 4,
              color: emulsion,
            ),
            if (tight)
              Expanded(child: content(tight: true))
            else
              content(tight: false),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // (b) 0 张底片 · 时间轴字体排印片盒封面卡（与画册卡等高）
  // ---------------------------------------------------------------------------

  Widget _buildTypographicCard(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 3 / 2,
          child: _buildTypoCover(tokens, isMobile: isMobile),
        ),
        _buildAlbumInfo(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        ),
      ],
    );
  }

  Widget _buildTypoCover(FilmVaultTokens tokens, {required bool isMobile}) {
    final roll = widget.roll;
    final emulsion = tokens.emulsionColor(roll.filmStock);
    final label = tokens.emulsionLabel(roll.filmStock);
    final frames = roll.format.defaultFrames;

    return ColoredBox(
      key: ValueKey('film_card_typo_cover_${roll.id}'),
      color: tokens.bgSurfaceSubtle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                key: ValueKey('film_card_emulsion_${roll.id}'),
                height: 4,
                color: emulsion,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _EmulsionDot(
                                  key: ValueKey(
                                    'film_card_emulsion_dot_${roll.id}',
                                  ),
                                  color: emulsion,
                                  size: 7,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FilmVaultType.microMono(
                                      color: tokens.textSecondary,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              roll.format.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FilmVaultType.microMono(
                                color: tokens.textTertiary,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Flexible(
                              child: Text(
                                roll.filmStock,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: FilmVaultType.sectionTitle(
                                  color: tokens.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _buildTypoImportEntry(
                            tokens,
                            isMobile: isMobile,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (frames > 0)
            Positioned(
              right: 14,
              bottom: 22,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Text(
                    '$frames',
                    style: FilmVaultType.mono(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                      letterSpacing: -1.5,
                      color: tokens.textPrimary.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypoImportEntry(
    FilmVaultTokens tokens, {
    required bool isMobile,
  }) {
    return Material(
      color: tokens.bgSurface.withValues(alpha: tokens.isDark ? 0.45 : 0.72),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
        side: BorderSide(color: tokens.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onImportPressed,
        hoverColor: tokens.accentSoft,
        child: Container(
          height: isMobile ? 36 : 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 14, color: tokens.accentText),
              const SizedBox(width: 4),
              Text(
                '导入底片',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.accentText,
                  fontFeatures: FilmVaultType.tabularFigures,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          key: ValueKey('film_card_cover_${widget.roll.id}'),
          aspectRatio: 3 / 2,
          child: _buildAlbumCover(tokens),
        ),
        _buildAlbumInfo(
          context,
          tokens,
          isMobile: isMobile,
          isDesktop: isDesktop,
        ),
      ],
    );
  }

  Widget _buildAlbumCover(FilmVaultTokens tokens) {
    final roll = widget.roll;
    final path = _coverPath(roll);
    final turns = _coverQuarterTurns(roll, path);
    return ClipRect(
      child: AnimatedScale(
        scale: _hovered ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 240),
        curve: _hoverCurve,
        child: FilmImage(
          path: path ?? '',
          fit: BoxFit.cover,
          cacheWidth: 600,
          quarterTurns: turns,
        ),
      ),
    );
  }

  /// 画册卡 / 排印封面卡共用的信息区（位于封面下方，永不被封面遮挡）
  Widget _buildAlbumInfo(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final roll = widget.roll;
    final titleStyle = FilmVaultType.cardTitle(
      desktop: !isMobile,
      color: tokens.textPrimary,
    );
    final metaStyle = FilmVaultType.caption(color: tokens.textSecondary);
    final dateStyle = _monoSmall(color: tokens.textTertiary);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final meta = _metaLine(roll);
    final emulsion = tokens.emulsionColor(roll.filmStock);

    if (isMobile) {
      return Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        roll.filmStock,
                        softWrap: true,
                        style: titleStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _StatusBadge(
                      key: ValueKey('film_card_status_${roll.id}'),
                      tokens: tokens,
                      status: roll.status,
                    ),
                    const SizedBox(width: 32),
                  ],
                ),
                const SizedBox(height: 1),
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
                    const SizedBox(width: 32),
                  ],
                ),
                const SizedBox(height: 1),
                Row(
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
              ],
            ),
          ),
          Positioned(top: 0, right: 2, child: _buildMoreButton(tokens)),
        ],
      );
    }

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      roll.filmStock,
                      softWrap: true,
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
              const SizedBox(height: 6),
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
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dateStyle,
                    ),
                  ),
                  if (isDesktop) ..._buildHoverActions(tokens),
                  const SizedBox(width: 6),
                  _ProgressText(tokens: tokens, roll: roll),
                ],
              ),
            ],
          ),
        ),
        if (!isDesktop) Positioned(top: 0, right: 2, child: _buildMoreButton(tokens)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 操作按钮
  // ---------------------------------------------------------------------------

  Widget _buildImportButton(FilmVaultTokens tokens, {required bool touch}) {
    final visual = touch ? 28.0 : 26.0;
    final hit = touch ? 44.0 : 28.0;
    return Tooltip(
      message: '导入照片',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('film_card_import_${widget.roll.id}'),
          onTap: widget.onImportPressed,
          customBorder: const CircleBorder(),
          hoverColor: tokens.accentSoft,
          child: SizedBox(
            width: hit,
            height: hit,
            child: Center(
              child: Container(
                width: visual,
                height: visual,
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceSubtle,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.borderSubtle, width: 1),
                ),
                child: Icon(
                  Icons.add,
                  size: 15,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ),
        ),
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

  /// 桌面端 Hover 信息区微操作按钮（导入 / 切换状态 / 编辑 / 删除）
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
              _MicroAction(
                tooltip: '导入照片',
                icon: Icons.add_photo_alternate_outlined,
                color: tokens.textSecondary,
                onTap: widget.onImportPressed,
              ),
              if (widget.onStatusChanged != null) _buildStatusQuickMenu(tokens),
              if (widget.onEditPressed != null)
                _MicroAction(
                  tooltip: '编辑该卷',
                  icon: Icons.edit_outlined,
                  color: tokens.textSecondary,
                  onTap: widget.onEditPressed,
                ),
              _MicroAction(
                tooltip: '删除该卷',
                icon: Icons.delete_outline,
                color: tokens.danger,
                onTap: widget.onDeletePressed,
              ),
            ],
          ),
        ),
      ),
    ];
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
        child: Icon(Icons.flag_outlined, size: 15, color: tokens.textSecondary),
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
      case 'status_archived':
        widget.onStatusChanged?.call(RollStatus.archived);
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
          ),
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
    switch (status) {
      case RollStatus.shooting:
        fg = tokens.statusShooting;
        bg = tokens.statusShootingBg;
        break;
      case RollStatus.developed:
        fg = tokens.statusDeveloped;
        bg = tokens.statusDevelopedBg;
        break;
      case RollStatus.archived:
        fg = tokens.statusArchived;
        bg = tokens.statusArchivedBg;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: FilmVaultRadii.fullAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              height: 15 / 11,
              fontWeight: FontWeight.w600,
              color: fg,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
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
        fontWeight: FontWeight.w600,
        color: tokens.textSecondary,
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

class _MicroAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _MicroAction({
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
