import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/film_image.dart';
import '../widgets/glass/glass_surface.dart';

/// 灯箱画布视觉配色（依据 4 档画布背景自适应前景，确保「纸白 #F3F2EE」高对比可读）
class _LightboxChrome {
  final Color canvas;
  final Color hudBg;
  final Color panelBg;
  final Color border;
  final Color fgPrimary;
  final Color fgSecondary;
  final Color fgTertiary;
  final Color chipBg;
  final bool isLight;

  /// Liquid Glass：HUD 配色仅随画布亮度自适应（完全独立于全局浅/深主题）
  final bool isLiquid;
  final Color activeThumbBorder;
  final List<Color> rimColors;
  final List<double> rimStops;
  final Color outlineColor;
  final double outlineWidth;
  final List<BoxShadow> hudShadow;
  final List<BoxShadow> panelShadow;

  const _LightboxChrome({
    required this.canvas,
    required this.hudBg,
    required this.panelBg,
    required this.border,
    required this.fgPrimary,
    required this.fgSecondary,
    required this.fgTertiary,
    required this.chipBg,
    required this.isLight,
    this.isLiquid = false,
    this.activeThumbBorder = const Color(0xFFFFFFFF),
    this.rimColors = const [
      Color(0x00FFFFFF),
      Color(0x00FFFFFF),
      Color(0x00FFFFFF),
    ],
    this.rimStops = const [0.0, 0.46, 1.0],
    this.outlineColor = const Color(0x00000000),
    this.outlineWidth = 0,
    this.hudShadow = const [],
    this.panelShadow = const [],
  });

  /// Liquid Glass 灯箱 HUD 真值：
  /// - 深色画布群（暗墨/18% 灰/纯黑）：rgba(28,31,38,.58) 胶囊 + rgba(22,25,32,.72) 面板；
  /// - 纸白画布（#F3F2EE）：rgba(255,255,255,.68) 胶囊 + rgba(250,250,248,.80) 面板 + 0.5px 暗廓。
  factory _LightboxChrome.liquid(Color backdrop) {
    if (backdrop == FilmVaultTokens.lightboxPaperWhite) {
      return const _LightboxChrome(
        canvas: FilmVaultTokens.lightboxPaperWhite,
        hudBg: Color(0xADFFFFFF),
        panelBg: Color(0xCCFAFAF8),
        border: Color(0x1A0F172A),
        fgPrimary: Color(0xFF14161A),
        fgSecondary: Color(0x9E14161A),
        fgTertiary: Color(0x6B14161A),
        chipBg: Color(0x0F0F172A),
        isLight: true,
        isLiquid: true,
        activeThumbBorder: Color(0xFF14161A),
        rimColors: [
          Color(0xF2FFFFFF),
          Color(0x40FFFFFF),
          Color(0x99FFFFFF),
        ],
        rimStops: [0.0, 0.46, 1.0],
        outlineColor: Color(0x1A0F172A),
        outlineWidth: 0.5,
        hudShadow: [
          BoxShadow(
            color: Color(0x240F172A),
            offset: Offset(0, 12),
            blurRadius: 30,
            spreadRadius: -8,
          ),
          BoxShadow(
            color: Color(0x0F0F172A),
            offset: Offset(0, 2),
            blurRadius: 6,
          ),
        ],
        panelShadow: [
          BoxShadow(
            color: Color(0x240F172A),
            offset: Offset(0, 16),
            blurRadius: 40,
            spreadRadius: -10,
          ),
          BoxShadow(
            color: Color(0x0F0F172A),
            offset: Offset(0, 4),
            blurRadius: 10,
          ),
        ],
      );
    }
    return _LightboxChrome(
      canvas: backdrop,
      hudBg: const Color(0x941C1F26),
      panelBg: const Color(0xB8161920),
      border: const Color(0x24FFFFFF),
      fgPrimary: const Color(0xFFF4F7FC),
      fgSecondary: const Color(0xADF4F7FC),
      fgTertiary: const Color(0x73F4F7FC),
      chipBg: const Color(0x1FFFFFFF),
      isLight: false,
      isLiquid: true,
      activeThumbBorder: const Color(0xFFFFFFFF),
      rimColors: const [
        Color(0x52FFFFFF),
        Color(0x14FFFFFF),
        Color(0x24FFFFFF),
      ],
      rimStops: const [0.0, 0.46, 1.0],
      outlineColor: const Color(0x00000000),
      outlineWidth: 0,
      hudShadow: const [
        BoxShadow(
          color: Color(0x8C000000),
          offset: Offset(0, 12),
          blurRadius: 32,
          spreadRadius: -8,
        ),
      ],
      panelShadow: const [
        BoxShadow(
          color: Color(0x99000000),
          offset: Offset(0, 16),
          blurRadius: 40,
          spreadRadius: -10,
        ),
      ],
    );
  }

  factory _LightboxChrome.fromBackdrop(Color backdrop, {bool liquid = false}) {
    if (liquid) return _LightboxChrome.liquid(backdrop);
    final isLight = backdrop == FilmVaultTokens.lightboxPaperWhite ||
        ThemeData.estimateBrightnessForColor(backdrop) == Brightness.light;
    if (isLight) {
      const light = FilmVaultTokens.light;
      return _LightboxChrome(
        canvas: backdrop,
        hudBg: const Color(0xD9F8F7F4),
        panelBg: const Color(0xDCF8F7F4),
        border: light.borderDefault,
        fgPrimary: light.textPrimary,
        fgSecondary: light.textSecondary,
        fgTertiary: light.textTertiary,
        chipBg: light.bgSurfaceSubtle,
        isLight: true,
      );
    }
    const dark = FilmVaultTokens.dark;
    return _LightboxChrome(
      canvas: backdrop,
      hudBg: backdrop.withValues(alpha: 0.76),
      panelBg: const Color(0xCC17191E),
      border: dark.borderSubtle,
      fgPrimary: dark.textPrimary,
      fgSecondary: dark.textSecondary,
      fgTertiary: dark.textTertiary,
      chipBg: const Color(0x1FFFFFFF),
      isLight: false,
    );
  }
}

/// 全屏照片查看器（新看图灯箱）：
/// - 彻底移除上下假齿孔与断层底栏
/// - 4 档画布背景色环（暗墨 / 18% 灰 / 纯黑 / 纸白，仅本次会话生效，重开恢复暗墨）
/// - 自动显隐顶栏 HUD（单击画布切换）、独立缩放与双击缩放（1x <-> 2.5x）
/// - 键盘快捷键：← / → 切帧、[ / ] 旋转 90° 并持久化、Esc 收起面板或退出
/// - 底部 64px 真实横向胶片缩略条（当前帧钴蓝高亮并自动滚动居中）
/// - 右侧 280px 毛玻璃元信息面板（移动端为底部半屏 Sheet），键名与值紧凑对齐，隐藏空字段
class PhotoViewerScreen extends StatefulWidget {
  final FilmRoll roll;
  final FilmPhoto photo;

  const PhotoViewerScreen({
    super.key,
    required this.roll,
    required this.photo,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  static const double _desktopBreakpoint = 720.0;
  static const double _infoPanelWidth = 280.0;
  static const double _stripHeight = 64.0;
  static const double _stripItemWidth = 56.0;
  static const double _stripItemGap = 6.0;

  /// Liquid Glass 缩略条：外圆角 20 / 内距 6 / 缩略图高 52（圆角 14 同心，4:3 比例）
  static const double _liquidStripRadius = 20.0;
  static const double _liquidStripPadding = 6.0;
  static const double _liquidStripThumbHeight = 52.0;
  static const double _liquidStripThumbRadius = 14.0;
  static const double _liquidStripItemWidth =
      _liquidStripThumbHeight * 4 / 3;

  late PageController _pageController;
  final ScrollController _stripScrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final Map<String, TransformationController> _zoomControllers = {};

  /// 当前索引
  late int _currentIndex;

  /// 单次会话画布背景索引（默认 0：暗墨 #0F1013，不持久化）
  int _backdropIndex = 0;

  /// 顶栏 HUD 与缩略条是否显示（单击画布切换）
  bool _showHud = true;

  /// 桌面端右侧 280px 毛玻璃元信息面板是否展开
  bool _showInfoPanel = false;

  /// 当前帧缩放倍率
  double _currentScale = 1.0;

  /// 每张照片的连续旋转圈数（以 1/4 圈为单位），保证 3->0 顺时针平滑转 90°
  final Map<String, double> _animatedTurns = {};

  DateTime _lastWheelTime = DateTime.fromMillisecondsSinceEpoch(0);

  List<FilmPhoto> _sortedPhotos(FilmRoll roll) {
    return List<FilmPhoto>.from(roll.photos)
      ..sort((a, b) {
        final frameCompare = a.frameNumber.compareTo(b.frameNumber);
        if (frameCompare != 0) return frameCompare;
        final dateA = a.captureDate ?? a.importedAt;
        final dateB = b.captureDate ?? b.importedAt;
        return dateA.compareTo(dateB);
      });
  }

  TransformationController _zoomControllerFor(String photoId) {
    return _zoomControllers.putIfAbsent(photoId, () {
      final ctrl = TransformationController();
      ctrl.addListener(() {
        final scale = ctrl.value.getMaxScaleOnAxis();
        if ((scale - _currentScale).abs() > 0.01 && mounted) {
          setState(() => _currentScale = scale);
        }
      });
      return ctrl;
    });
  }

  double _turnsFor(FilmPhoto photo) {
    return _animatedTurns.putIfAbsent(photo.id, () => photo.rotation / 4.0);
  }

  @override
  void initState() {
    super.initState();
    final ordered = _sortedPhotos(widget.roll);
    final initialIndex = ordered.indexWhere((p) => p.id == widget.photo.id);
    _currentIndex = initialIndex >= 0 ? initialIndex : 0;
    _pageController = PageController(initialPage: _currentIndex);
    for (final p in ordered) {
      _animatedTurns[p.id] = p.rotation / 4.0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollStripToCurrent(animate: false);
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _stripScrollController.dispose();
    _focusNode.dispose();
    for (final ctrl in _zoomControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _resetZoom(FilmPhoto photo) {
    final ctrl = _zoomControllers[photo.id];
    if (ctrl != null) {
      ctrl.value = Matrix4.identity();
    }
    if (_currentScale != 1.0 && mounted) {
      setState(() => _currentScale = 1.0);
    }
  }

  void _toggleDoubleTapZoom(FilmPhoto photo, Offset localPosition) {
    final ctrl = _zoomControllerFor(photo.id);
    final scale = ctrl.value.getMaxScaleOnAxis();
    if (scale > 1.05) {
      _resetZoom(photo);
    } else {
      const targetScale = 2.5;
      final tx = -localPosition.dx * (targetScale - 1);
      final ty = -localPosition.dy * (targetScale - 1);
      ctrl.value = Matrix4.identity()
        ..translateByDouble(tx, ty, 0, 1)
        ..scaleByDouble(targetScale, targetScale, 1, 1);
      setState(() => _currentScale = targetScale);
    }
  }

  void _scrollStripToCurrent({bool animate = true}) {
    if (!_stripScrollController.hasClients) return;
    final liquid = mounted && FilmVaultTokens.of(context).isLiquidGlass;
    final itemWidth = liquid ? _liquidStripItemWidth : _stripItemWidth;
    final leading = liquid ? 0.0 : 12.0;
    final viewport = _stripScrollController.position.viewportDimension;
    final itemCenter =
        leading + _currentIndex * (itemWidth + _stripItemGap) + itemWidth / 2;
    final target = (itemCenter - viewport / 2)
        .clamp(0.0, _stripScrollController.position.maxScrollExtent);
    if (animate) {
      _stripScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      _stripScrollController.jumpTo(target);
    }
  }

  void _goToIndex(int index, List<FilmPhoto> photos, {bool jump = false}) {
    if (photos.isEmpty) return;
    final clamped = index.clamp(0, photos.length - 1);
    if (clamped == _currentIndex) return;
    final previous = photos[_currentIndex.clamp(0, photos.length - 1)];
    _resetZoom(previous);
    if (jump) {
      _pageController.jumpToPage(clamped);
    } else {
      _pageController.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _rotatePhoto(FilmRoll roll, FilmPhoto photo, int delta) async {
    final currentTurns = _turnsFor(photo);
    setState(() {
      _animatedTurns[photo.id] = currentTurns + (delta * 0.25);
    });
    final nextRotation = (photo.rotation + delta) % 4;
    final normalized = nextRotation < 0 ? nextRotation + 4 : nextRotation;
    try {
      await context.read<VaultProvider>().updatePhotoRotation(
            rollId: roll.id,
            photoId: photo.id,
            rotation: normalized,
          );
    } catch (e) {
      if (mounted) _showSnack('旋转保存失败: $e', isError: true);
    }
  }

  Future<void> _setAsCover(FilmRoll roll, FilmPhoto photo) async {
    final isCover = roll.coverPhotoPath == photo.filePath;
    if (isCover) {
      _showSnack('当前底片已是本卷封面');
      return;
    }
    try {
      await context.read<VaultProvider>().setCoverPhoto(
            rollId: roll.id,
            photoPath: photo.filePath,
          );
      if (mounted) {
        _showSnack(
          '已将 #${photo.frameNumber.toString().padLeft(2, '0')} 设为胶卷封面',
        );
      }
    } catch (e) {
      if (mounted) _showSnack('设置封面失败: $e', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final tokens = FilmVaultTokens.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: isError ? tokens.danger : tokens.bgSurfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.mdAll,
          side: isError
              ? BorderSide.none
              : BorderSide(color: tokens.borderDefault, width: 1),
        ),
        content: Text(
          message,
          style: FilmVaultType.body(
            desktop: true,
            color: isError ? tokens.textOnAccent : tokens.textPrimary,
          ),
        ),
      ),
    );
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event,
    FilmRoll roll,
    List<FilmPhoto> photos,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (photos.isEmpty) return KeyEventResult.ignored;
    final currentPhoto = photos[_currentIndex.clamp(0, photos.length - 1)];

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.pageUp) {
      _goToIndex(_currentIndex - 1, photos);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown) {
      _goToIndex(_currentIndex + 1, photos);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketLeft) {
      _rotatePhoto(roll, currentPhoto, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      _rotatePhoto(roll, currentPhoto, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_showInfoPanel) {
        setState(() => _showInfoPanel = false);
      } else {
        Navigator.of(context).maybePop();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, _) {
        final liveRoll = provider.getRollById(widget.roll.id) ?? widget.roll;
        final photos = _sortedPhotos(liveRoll);
        if (photos.isEmpty) {
          return _buildEmptyState(context);
        }

        final safeIndex = _currentIndex.clamp(0, photos.length - 1);
        final currentPhoto = photos[safeIndex];
        final backdrop = FilmVaultTokens.lightboxBackdrops[_backdropIndex].color;
        final liquid = FilmVaultTokens.of(context).isLiquidGlass;
        final chrome = _LightboxChrome.fromBackdrop(backdrop, liquid: liquid);
        final isCompact =
            MediaQuery.sizeOf(context).width < _desktopBreakpoint;
        final bottomPadding = MediaQuery.paddingOf(context).bottom;
        final accent = chrome.isLiquid
            ? chrome.activeThumbBorder
            : (chrome.isLight
                ? FilmVaultTokens.light.accentBg
                : FilmVaultTokens.dark.accentBg);
        final accentText = chrome.isLiquid
            ? chrome.fgPrimary
            : (chrome.isLight
                ? FilmVaultTokens.light.accentText
                : FilmVaultTokens.dark.accentText);

        final viewerContent = Stack(
          children: [
            // 主看图画布（单击切换 HUD 显隐，双击缩放，滚轮切帧）
            Positioned.fill(
              child: Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent && _currentScale <= 1.05) {
                    final now = DateTime.now();
                    if (now.difference(_lastWheelTime).inMilliseconds < 220) {
                      return;
                    }
                    _lastWheelTime = now;
                    if (event.scrollDelta.dy > 0) {
                      _goToIndex(safeIndex + 1, photos);
                    } else if (event.scrollDelta.dy < 0) {
                      _goToIndex(safeIndex - 1, photos);
                    }
                  }
                },
                child: PageView.builder(
                  key: const ValueKey('lightbox_page_view'),
                  controller: _pageController,
                  physics: _currentScale > 1.05
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  itemCount: photos.length,
                  onPageChanged: (index) {
                    final prev = photos[_currentIndex.clamp(0, photos.length - 1)];
                    _resetZoom(prev);
                    setState(() => _currentIndex = index);
                    _scrollStripToCurrent();
                  },
                  itemBuilder: (context, index) {
                    final item = photos[index];
                    final zoomCtrl = _zoomControllerFor(item.id);
                    final turns = _turnsFor(item);
                    Offset doubleTapPos = Offset.zero;

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _showHud = !_showHud),
                      onDoubleTapDown: (details) =>
                          doubleTapPos = details.localPosition,
                      onDoubleTap: () =>
                          _toggleDoubleTapZoom(item, doubleTapPos),
                      child: InteractiveViewer(
                        key: ValueKey('lightbox_zoom_${item.id}'),
                        transformationController: zoomCtrl,
                        minScale: 0.8,
                        maxScale: 4.0,
                        panEnabled: _currentScale > 1.05,
                        scaleEnabled: true,
                        child: Center(
                          child: AnimatedRotation(
                            key: ValueKey('lightbox_rotation_${item.id}'),
                            turns: turns,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            child: FilmImage(
                              key: ValueKey('lightbox_image_${item.id}'),
                              path: item.filePath,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // 桌面端悬浮左右切帧箭头
            if (!isCompact && _showHud && photos.length > 1) ...[
              if (safeIndex > 0)
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavArrowButton(
                      key: const ValueKey('lightbox_prev_arrow'),
                      chrome: chrome,
                      icon: Icons.chevron_left_rounded,
                      tooltip: '上一张 (←)',
                      onTap: () => _goToIndex(safeIndex - 1, photos),
                    ),
                  ),
                ),
              if (safeIndex < photos.length - 1)
                Positioned(
                  right: (_showInfoPanel ? _infoPanelWidth : 0) + 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavArrowButton(
                      key: const ValueKey('lightbox_next_arrow'),
                      chrome: chrome,
                      icon: Icons.chevron_right_rounded,
                      tooltip: '下一张 (→)',
                      onTap: () => _goToIndex(safeIndex + 1, photos),
                    ),
                  ),
                ),
            ],

            // 顶栏 HUD（自动显隐）
            Positioned(
              top: 0,
              left: 0,
              right: !chrome.isLiquid && !isCompact && _showInfoPanel
                  ? _infoPanelWidth
                  : 0,
              child: AnimatedOpacity(
                key: const ValueKey('lightbox_hud_opacity'),
                opacity: _showHud ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: IgnorePointer(
                  ignoring: !_showHud,
                  child: _buildTopHud(
                    context,
                    chrome: chrome,
                    roll: liveRoll,
                    photo: currentPhoto,
                    index: safeIndex,
                    total: photos.length,
                    isCompact: isCompact,
                    accent: accent,
                    accentText: accentText,
                  ),
                ),
              ),
            ),

            // 底部 64px 真实横向胶片缩略条（随 HUD 显隐）
            Positioned(
              bottom: 0,
              left: 0,
              right: !isCompact && _showInfoPanel
                  ? _infoPanelWidth + (chrome.isLiquid ? 14 : 0)
                  : 0,
              child: AnimatedOpacity(
                key: const ValueKey('lightbox_strip_opacity'),
                opacity: _showHud ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: IgnorePointer(
                  ignoring: !_showHud,
                  child: _buildThumbnailStrip(
                    chrome: chrome,
                    photos: photos,
                    activeIndex: safeIndex,
                    accent: accent,
                    bottomPadding: bottomPadding,
                  ),
                ),
              ),
            ),

            // 桌面端右侧 280px 毛玻璃元信息面板
            if (!isCompact && _showInfoPanel)
              Positioned(
                top: chrome.isLiquid ? 66 : 0,
                bottom: chrome.isLiquid ? 16 : 0,
                right: chrome.isLiquid ? 14 : 0,
                width: _infoPanelWidth,
                child: _buildDesktopInfoPanel(
                  chrome: chrome,
                  roll: liveRoll,
                  photo: currentPhoto,
                ),
              ),
          ],
        );

        // HUD 明暗严格跟随画布亮度；风格保留全局选择，避免把 Liquid Glass 子树
        // 误降级为 Optical 主题（玻璃原语依赖 ThemeExtension 的 style 判定）。
        final hudTheme = AppTheme.themeFor(
          FilmVaultTokens.of(context).isLiquidGlass
              ? ThemeStyle.liquidGlass
              : ThemeStyle.opticalGallery,
          chrome.isLight ? Brightness.light : Brightness.dark,
        );

        return Theme(
          data: hudTheme,
          child: Focus(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (node, event) =>
                _handleKeyEvent(node, event, liveRoll, photos),
            child: Scaffold(
              key: const ValueKey('lightbox_scaffold'),
              backgroundColor: chrome.canvas,
              body: viewerContent,
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    const tokens = FilmVaultTokens.dark;
    return Scaffold(
      backgroundColor: FilmVaultTokens.lightboxInk,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_outlined,
                size: 36,
                color: tokens.textTertiary,
              ),
              const SizedBox(height: 12),
              Text(
                '当前胶卷暂无可预览的底片',
                style: FilmVaultType.body(
                  desktop: true,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.textPrimary,
                  side: BorderSide(color: tokens.borderDefault),
                ),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHud(
    BuildContext context, {
    required _LightboxChrome chrome,
    required FilmRoll roll,
    required FilmPhoto photo,
    required int index,
    required int total,
    required bool isCompact,
    required Color accent,
    required Color accentText,
  }) {
    if (chrome.isLiquid) {
      return _buildLiquidTopHud(
        context,
        chrome: chrome,
        roll: roll,
        photo: photo,
        index: index,
        total: total,
        isCompact: isCompact,
        accent: accent,
        accentText: accentText,
      );
    }
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    final isCover = roll.coverPhotoPath == photo.filePath;
    final zoomPct = '${(_currentScale * 100).round()}%';
    final isZoomed = _currentScale > 1.02;
    final topPad = MediaQuery.paddingOf(context).top;
    final iconExtent = isCompact ? FilmVaultSpacing.minTouch : 36.0;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          key: const ValueKey('lightbox_top_hud'),
          padding: EdgeInsets.fromLTRB(
            isCompact ? 4 : 10,
            topPad + 6,
            isCompact ? 4 : 12,
            6,
          ),
          decoration: BoxDecoration(
            color: chrome.hudBg,
            border: Border(bottom: BorderSide(color: chrome.border, width: 1)),
          ),
          child: Row(
            children: [
              _HudIconButton(
                key: const ValueKey('lightbox_back_button'),
                tooltip: '返回 (Esc)',
                icon: Icons.arrow_back_rounded,
                color: chrome.fgPrimary,
                extent: iconExtent,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '$frameStr · ${roll.filmStock}',
                        key: const ValueKey('lightbox_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FilmVaultType.mono(
                          fontSize: isCompact ? 12.5 : 13,
                          fontWeight: FontWeight.w600,
                          color: chrome.fgPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${index + 1} / $total',
                      key: const ValueKey('lightbox_counter'),
                      style: FilmVaultType.microMono(color: chrome.fgSecondary),
                    ),
                  ],
                ),
              ),
              if (!isCompact) ...[
                // 4 档画布背景色环
                _buildBackdropSwatches(chrome, accent),
                const SizedBox(width: 8),
                // 设为封面
                _HudIconButton(
                  key: const ValueKey('lightbox_cover_button'),
                  tooltip: isCover ? '当前封面' : '设为封面',
                  icon: isCover ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isCover ? accentText : chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _setAsCover(roll, photo),
                ),
                // 左旋 / 右旋 90°
                _HudIconButton(
                  key: const ValueKey('lightbox_rotate_left'),
                  tooltip: '左旋 90° ([)',
                  icon: Icons.rotate_left_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _rotatePhoto(roll, photo, -1),
                ),
                _HudIconButton(
                  key: const ValueKey('lightbox_rotate_right'),
                  tooltip: '右旋 90° (])',
                  icon: Icons.rotate_right_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _rotatePhoto(roll, photo, 1),
                ),
                // 缩放倍率 & 一键复位
                Tooltip(
                  message: isZoomed ? '点击复位缩放 (100%)' : '当前缩放倍率',
                  child: Material(
                    color: isZoomed ? chrome.chipBg : Colors.transparent,
                    borderRadius: FilmVaultRadii.xsAll,
                    child: InkWell(
                      key: const ValueKey('lightbox_zoom_reset'),
                      onTap: isZoomed ? () => _resetZoom(photo) : null,
                      borderRadius: FilmVaultRadii.xsAll,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          zoomPct,
                          key: const ValueKey('lightbox_zoom_label'),
                          style: FilmVaultType.microMono(
                            color: isZoomed ? accentText : chrome.fgSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                // 信息侧栏开关
                _HudIconButton(
                  key: const ValueKey('lightbox_info_toggle'),
                  tooltip: _showInfoPanel ? '收起元信息' : '查看元信息',
                  icon: _showInfoPanel
                      ? Icons.info_rounded
                      : Icons.info_outline_rounded,
                  color: _showInfoPanel ? accentText : chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => setState(() => _showInfoPanel = !_showInfoPanel),
                ),
              ] else ...[
                // 移动端精简动作：信息 Sheet + 更多操作菜单
                _HudIconButton(
                  key: const ValueKey('lightbox_info_toggle'),
                  tooltip: '查看元信息',
                  icon: Icons.info_outline_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _showMobileInfoSheet(context, roll, photo),
                ),
                _HudIconButton(
                  key: const ValueKey('lightbox_more_button'),
                  tooltip: '更多操作',
                  icon: Icons.more_horiz_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _showMobileActionsSheet(
                    context,
                    chrome: chrome,
                    roll: roll,
                    photo: photo,
                    accent: accent,
                    accentText: accentText,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Liquid Glass 顶栏：距顶 SafeArea.top + 14、左右 16 的双悬浮液态胶囊岛（高 44, r999, σ=18）
  Widget _buildLiquidTopHud(
    BuildContext context, {
    required _LightboxChrome chrome,
    required FilmRoll roll,
    required FilmPhoto photo,
    required int index,
    required int total,
    required bool isCompact,
    required Color accent,
    required Color accentText,
  }) {
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    final isCover = roll.coverPhotoPath == photo.filePath;
    final zoomPct = '${(_currentScale * 100).round()}%';
    final isZoomed = _currentScale > 1.02;
    final topPad = MediaQuery.paddingOf(context).top;
    final iconExtent = isCompact ? 36.0 : 32.0;

    Widget capsule({
      required Key key,
      required EdgeInsetsGeometry padding,
      required Widget child,
    }) {
      const radius = BorderRadius.all(Radius.circular(999));
      return _withLiquidOutline(
        chrome: chrome,
        borderRadius: radius,
        child: GlassSurface(
          key: key,
          tier: GlassTier.pill,
          borderRadius: radius,
          padding: padding,
          overrideFill: chrome.hudBg,
          overrideBorderColor: chrome.border,
          overrideBlurSigma: 18,
          overrideRimColors: chrome.rimColors,
          overrideRimStops: chrome.rimStops,
          overrideShadows: chrome.hudShadow,
          child: SizedBox(height: 44, child: child),
        ),
      );
    }

    final leftCapsule = capsule(
      key: const ValueKey('lightbox_hud_left_capsule'),
      padding: const EdgeInsets.only(left: 4, right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _HudIconButton(
            key: const ValueKey('lightbox_back_button'),
            tooltip: '返回 (Esc)',
            icon: Icons.arrow_back_rounded,
            color: chrome.fgPrimary,
            extent: iconExtent,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              '$frameStr · ${roll.filmStock}',
              key: const ValueKey('lightbox_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FilmVaultType.mono(
                fontSize: isCompact ? 12.5 : 13,
                fontWeight: FontWeight.w600,
                color: chrome.fgPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${index + 1} / $total',
            key: const ValueKey('lightbox_counter'),
            style: FilmVaultType.microMono(color: chrome.fgSecondary),
          ),
        ],
      ),
    );

    final rightCapsule = capsule(
      key: const ValueKey('lightbox_hud_right_capsule'),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: isCompact
            ? [
                _HudIconButton(
                  key: const ValueKey('lightbox_info_toggle'),
                  tooltip: '查看元信息',
                  icon: Icons.info_outline_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _showMobileInfoSheet(context, roll, photo),
                ),
                _HudIconButton(
                  key: const ValueKey('lightbox_more_button'),
                  tooltip: '更多操作',
                  icon: Icons.more_horiz_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _showMobileActionsSheet(
                    context,
                    chrome: chrome,
                    roll: roll,
                    photo: photo,
                    accent: accent,
                    accentText: accentText,
                  ),
                ),
              ]
            : [
                _buildBackdropSwatches(chrome, accent),
                const SizedBox(width: 4),
                _HudIconButton(
                  key: const ValueKey('lightbox_cover_button'),
                  tooltip: isCover ? '当前封面' : '设为封面',
                  icon: isCover
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _setAsCover(roll, photo),
                ),
                _HudIconButton(
                  key: const ValueKey('lightbox_rotate_left'),
                  tooltip: '左旋 90° ([)',
                  icon: Icons.rotate_left_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _rotatePhoto(roll, photo, -1),
                ),
                _HudIconButton(
                  key: const ValueKey('lightbox_rotate_right'),
                  tooltip: '右旋 90° (])',
                  icon: Icons.rotate_right_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => _rotatePhoto(roll, photo, 1),
                ),
                Tooltip(
                  message: isZoomed ? '点击复位缩放 (100%)' : '当前缩放倍率',
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: FilmVaultRadii.fullAll,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const ValueKey('lightbox_zoom_reset'),
                      onTap: isZoomed ? () => _resetZoom(photo) : null,
                      borderRadius: FilmVaultRadii.fullAll,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          zoomPct,
                          key: const ValueKey('lightbox_zoom_label'),
                          style: FilmVaultType.microMono(
                            color: isZoomed
                                ? chrome.fgPrimary
                                : chrome.fgSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                _HudIconButton(
                  key: const ValueKey('lightbox_info_toggle'),
                  tooltip: _showInfoPanel ? '收起元信息' : '查看元信息',
                  icon: _showInfoPanel
                      ? Icons.info_rounded
                      : Icons.info_outline_rounded,
                  color: chrome.fgPrimary,
                  extent: iconExtent,
                  onTap: () => setState(() => _showInfoPanel = !_showInfoPanel),
                ),
              ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, topPad + 14, 16, 0),
      child: Row(
        key: const ValueKey('lightbox_top_hud'),
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: leftCapsule,
            ),
          ),
          const SizedBox(width: 8),
          rightCapsule,
        ],
      ),
    );
  }

  Widget _buildBackdropSwatches(_LightboxChrome chrome, Color accent) {
    return Container(
      key: const ValueKey('lightbox_backdrop_swatches'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: chrome.isLiquid
          ? BoxDecoration(
              border: Border(
                right: BorderSide(color: chrome.border, width: 1),
              ),
            )
          : BoxDecoration(
              color: chrome.chipBg,
              borderRadius: FilmVaultRadii.fullAll,
              border: Border.all(color: chrome.border, width: 1),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < FilmVaultTokens.lightboxBackdrops.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _BackdropDot(
              key: ValueKey('lightbox_backdrop_$i'),
              label: FilmVaultTokens.lightboxBackdrops[i].label,
              color: FilmVaultTokens.lightboxBackdrops[i].color,
              selected: _backdropIndex == i,
              ringColor: accent,
              outlineColor: chrome.border,
              onTap: () => setState(() => _backdropIndex = i),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildThumbnailStrip({
    required _LightboxChrome chrome,
    required List<FilmPhoto> photos,
    required int activeIndex,
    required Color accent,
    required double bottomPadding,
  }) {
    if (chrome.isLiquid) {
      return _buildLiquidThumbnailStrip(
        chrome: chrome,
        photos: photos,
        activeIndex: activeIndex,
        bottomPadding: bottomPadding,
      );
    }
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          key: const ValueKey('lightbox_thumbnail_strip'),
          height: _stripHeight + bottomPadding,
          padding: EdgeInsets.only(bottom: bottomPadding),
          decoration: BoxDecoration(
            color: chrome.hudBg,
            border: Border(top: BorderSide(color: chrome.border, width: 1)),
          ),
          child: ListView.separated(
            controller: _stripScrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: _stripItemGap),
            itemBuilder: (context, index) {
              final item = photos[index];
              final isActive = index == activeIndex;
              return GestureDetector(
                key: ValueKey('lightbox_thumb_$index'),
                onTap: () => _goToIndex(index, photos, jump: true),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: _stripItemWidth,
                  decoration: BoxDecoration(
                    borderRadius: FilmVaultRadii.xsAll,
                    border: Border.all(
                      color: isActive ? accent : chrome.border,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Opacity(
                    opacity: isActive ? 1.0 : 0.62,
                    child: FilmImage(
                      key: ValueKey('lightbox_thumb_img_${item.id}'),
                      path: item.filePath,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                      quarterTurns: item.rotation,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Liquid Glass 底部 64px 缩略条：距底 SafeArea.bottom + 14、左右 >=16 的居中悬浮玻璃 Dock
  /// （外圆角 20、内距 6、缩略图高 52 圆角 14 严格同心，σ=18）。
  Widget _buildLiquidThumbnailStrip({
    required _LightboxChrome chrome,
    required List<FilmPhoto> photos,
    required int activeIndex,
    required double bottomPadding,
  }) {
    final maxWidth = math.min(
      720.0,
      math.max(0.0, MediaQuery.sizeOf(context).width - 32),
    );
    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomPadding + 14),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: _withLiquidOutline(
            chrome: chrome,
            borderRadius: BorderRadius.circular(_liquidStripRadius),
            child: GlassSurface(
              key: const ValueKey('lightbox_thumbnail_strip'),
              tier: GlassTier.pill,
              borderRadius: BorderRadius.circular(_liquidStripRadius),
              padding: const EdgeInsets.all(_liquidStripPadding),
              overrideFill: chrome.hudBg,
              overrideBorderColor: chrome.border,
              overrideBlurSigma: 18,
              overrideRimColors: chrome.rimColors,
              overrideRimStops: chrome.rimStops,
              overrideShadows: chrome.hudShadow,
              child: SizedBox(
                height: _liquidStripThumbHeight,
                child: SingleChildScrollView(
                  controller: _stripScrollController,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0; index < photos.length; index++) ...[
                        if (index > 0) const SizedBox(width: _stripItemGap),
                        _buildLiquidThumb(
                          chrome: chrome,
                          photos: photos,
                          item: photos[index],
                          index: index,
                          isActive: index == activeIndex,
                        ),
                      ],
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

  Widget _buildLiquidThumb({
    required _LightboxChrome chrome,
    required List<FilmPhoto> photos,
    required FilmPhoto item,
    required int index,
    required bool isActive,
  }) {
    return GestureDetector(
      key: ValueKey('lightbox_thumb_$index'),
      onTap: () => _goToIndex(index, photos, jump: true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: _liquidStripItemWidth,
        height: _liquidStripThumbHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_liquidStripThumbRadius),
          border: Border.all(
            color: isActive ? chrome.activeThumbBorder : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Opacity(
          opacity: isActive ? 1.0 : 0.68,
          child: FilmImage(
            key: ValueKey('lightbox_thumb_img_${item.id}'),
            path: item.filePath,
            fit: BoxFit.cover,
            cacheWidth: 160,
            quarterTurns: item.rotation,
          ),
        ),
      ),
    );
  }

  /// 构建有效（非空）的元信息行列表：空字段直接隐藏，严禁出现孤立 `-`
  List<({String label, String value})> _buildMetaEntries(
    FilmRoll roll,
    FilmPhoto photo,
  ) {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final entries = <({String label, String value})>[
      (label: '帧号', value: '#${photo.frameNumber.toString().padLeft(2, '0')}'),
      if (photo.fileName.trim().isNotEmpty)
        (label: '文件名', value: photo.fileName.trim()),
      (label: '胶卷型号', value: roll.filmStock.trim()),
      (label: '画幅', value: roll.format.displayName),
      (label: '拍摄日期', value: dateFmt.format(roll.startDate)),
      if (photo.captureDate != null)
        (label: '抓拍日期', value: dateFmt.format(photo.captureDate!))
      else
        (label: '导入时间', value: dateFmt.format(photo.importedAt)),
      if (roll.cameraModel.trim().isNotEmpty)
        (label: '相机', value: roll.cameraModel.trim()),
      if (roll.endLocation.trim().isNotEmpty)
        (label: '地点', value: roll.endLocation.trim()),
      if (roll.filmLab.trim().isNotEmpty)
        (label: '冲洗店', value: roll.filmLab.trim()),
      if (roll.scanner.trim().isNotEmpty)
        (label: '扫描仪', value: roll.scanner.trim()),
      if (photo.focalLength != null && photo.focalLength!.trim().isNotEmpty)
        (label: '焦段', value: photo.focalLength!.trim()),
      if (photo.aperture != null && photo.aperture!.trim().isNotEmpty)
        (label: '光圈', value: photo.aperture!.trim()),
      if (photo.shutterSpeed != null && photo.shutterSpeed!.trim().isNotEmpty)
        (label: '快门', value: photo.shutterSpeed!.trim()),
      if (photo.notes != null && photo.notes!.trim().isNotEmpty)
        (label: '单张备注', value: photo.notes!.trim()),
      if (roll.notes.trim().isNotEmpty)
        (label: '整卷备注', value: roll.notes.trim()),
    ];
    return entries;
  }

  Widget _buildInfoContent({
    required _LightboxChrome chrome,
    required FilmRoll roll,
    required FilmPhoto photo,
    required String keyPrefix,
    VoidCallback? onClose,
  }) {
    final entries = _buildMetaEntries(roll, photo);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '底片信息',
                  style: FilmVaultType.sectionTitle(color: chrome.fgPrimary),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: '关闭信息面板',
                  onPressed: onClose,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                    maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: chrome.fgSecondary,
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: chrome.border),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: entries.length,
            separatorBuilder: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, thickness: 1, color: chrome.border),
            ),
            itemBuilder: (_, i) {
              final e = entries[i];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    key: ValueKey('${keyPrefix}_label_$i'),
                    width: 68,
                    child: Text(
                      e.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FilmVaultType.caption(color: chrome.fgTertiary)
                          .copyWith(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      e.value,
                      key: ValueKey('${keyPrefix}_value_$i'),
                      style: FilmVaultType.mono(
                        fontSize: 12,
                        color: chrome.fgPrimary,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// 纸白画布专属：在液态玻璃表面外叠 0.5px 冷暗轮廓 rgba(15,23,42,0.10)，
  /// 深色画布群 outlineWidth=0 时直接透传，零额外绘制。
  Widget _withLiquidOutline({
    required _LightboxChrome chrome,
    required BorderRadius borderRadius,
    Key? key,
    required Widget child,
  }) {
    if (chrome.outlineWidth <= 0 || chrome.outlineColor.a <= 0) return child;
    return CustomPaint(
      key: key,
      foregroundPainter: SpecularRimPainter(
        borderRadius: borderRadius,
        rimColors: const [Color(0x00000000), Color(0x00000000)],
        rimStops: const [0.0, 1.0],
        rimWidth: 0,
        outlineColor: chrome.outlineColor,
        outlineWidth: chrome.outlineWidth,
      ),
      child: child,
    );
  }

  Widget _buildDesktopInfoPanel({
    required _LightboxChrome chrome,
    required FilmRoll roll,
    required FilmPhoto photo,
  }) {
    if (chrome.isLiquid) {
      final radius = BorderRadius.circular(22);
      return _withLiquidOutline(
        chrome: chrome,
        borderRadius: radius,
        key: const ValueKey('lightbox_info_outline'),
        child: GlassSurface(
          key: const ValueKey('lightbox_info_panel'),
          tier: GlassTier.chrome,
          borderRadius: radius,
          overrideBlurSigma: 22,
          overrideFill: chrome.panelBg,
          overrideBorderColor: chrome.border,
          overrideRimColors: chrome.rimColors,
          overrideRimStops: chrome.rimStops,
          overrideShadows: chrome.panelShadow,
          child: ClipRRect(
            borderRadius: radius,
            child: SafeArea(
              left: false,
              top: false,
              child: _buildInfoContent(
                chrome: chrome,
                roll: roll,
                photo: photo,
                keyPrefix: 'lightbox_meta',
                onClose: () => setState(() => _showInfoPanel = false),
              ),
            ),
          ),
        ),
      );
    }
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          key: const ValueKey('lightbox_info_panel'),
          width: _infoPanelWidth,
          decoration: BoxDecoration(
            color: chrome.panelBg,
            border: Border(left: BorderSide(color: chrome.border, width: 1)),
          ),
          child: SafeArea(
            left: false,
            child: _buildInfoContent(
              chrome: chrome,
              roll: roll,
              photo: photo,
              keyPrefix: 'lightbox_meta',
              onClose: () => setState(() => _showInfoPanel = false),
            ),
          ),
        ),
      ),
    );
  }

  void _showMobileInfoSheet(
    BuildContext context,
    FilmRoll roll,
    FilmPhoto photo,
  ) {
    final backdrop = FilmVaultTokens.lightboxBackdrops[_backdropIndex].color;
    final liquid = FilmVaultTokens.of(context).isLiquidGlass;
    final chrome = _LightboxChrome.fromBackdrop(backdrop, liquid: liquid);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (sheetCtx) {
        if (liquid) {
          const radius = BorderRadius.vertical(top: Radius.circular(26));
          return RepaintBoundary(
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 22,
                  sigmaY: 22,
                  tileMode: TileMode.clamp,
                ),
                child: Container(
                  key: const ValueKey('lightbox_info_sheet'),
                  height: MediaQuery.sizeOf(sheetCtx).height * 0.52,
                  decoration: BoxDecoration(
                    color: chrome.panelBg,
                    borderRadius: radius,
                  ),
                  child: CustomPaint(
                    foregroundPainter: SpecularRimPainter(
                      borderRadius: radius,
                      rimColors: chrome.rimColors,
                      rimStops: chrome.rimStops,
                      rimWidth: 1.0,
                      outlineColor: chrome.outlineColor,
                      outlineWidth: chrome.outlineWidth,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 4),
                          child: Container(
                            key: const ValueKey('lightbox_sheet_handle'),
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: chrome.fgTertiary.withValues(alpha: 0.45),
                              borderRadius: FilmVaultRadii.fullAll,
                            ),
                          ),
                        ),
                          Expanded(
                            child: _buildInfoContent(
                              chrome: chrome,
                              roll: roll,
                              photo: photo,
                              keyPrefix: 'lightbox_sheet_meta',
                              onClose: () => Navigator.of(sheetCtx).pop(),
                            ),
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
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(FilmVaultRadii.rLg),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              key: const ValueKey('lightbox_info_sheet'),
              height: MediaQuery.sizeOf(sheetCtx).height * 0.52,
              decoration: BoxDecoration(
                color: chrome.panelBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(FilmVaultRadii.rLg),
                ),
                border: Border(top: BorderSide(color: chrome.border, width: 1)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 2),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: chrome.fgTertiary.withValues(alpha: 0.45),
                        borderRadius: FilmVaultRadii.fullAll,
                      ),
                    ),
                    Expanded(
                      child: _buildInfoContent(
                        chrome: chrome,
                        roll: roll,
                        photo: photo,
                        keyPrefix: 'lightbox_sheet_meta',
                        onClose: () => Navigator.of(sheetCtx).pop(),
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

  void _showMobileActionsSheet(
    BuildContext context, {
    required _LightboxChrome chrome,
    required FilmRoll roll,
    required FilmPhoto photo,
    required Color accent,
    required Color accentText,
  }) {
    final isCover = roll.coverPhotoPath == photo.filePath;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final liveChrome = _LightboxChrome.fromBackdrop(
              FilmVaultTokens.lightboxBackdrops[_backdropIndex].color,
              liquid: FilmVaultTokens.of(sheetCtx).isLiquidGlass,
            );
            return Container(
              key: const ValueKey('lightbox_actions_sheet'),
              decoration: BoxDecoration(
                color: liveChrome.panelBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(FilmVaultRadii.rLg),
                ),
                border: Border(
                  top: BorderSide(color: liveChrome.border, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: liveChrome.fgTertiary.withValues(alpha: 0.45),
                            borderRadius: FilmVaultRadii.fullAll,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '画布背景',
                            style: FilmVaultType.caption(
                              color: liveChrome.fgSecondary,
                            ),
                          ),
                          const Spacer(),
                          for (var i = 0;
                              i < FilmVaultTokens.lightboxBackdrops.length;
                              i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            _BackdropDot(
                              label: FilmVaultTokens.lightboxBackdrops[i].label,
                              color: FilmVaultTokens.lightboxBackdrops[i].color,
                              selected: _backdropIndex == i,
                              ringColor: accent,
                              outlineColor: liveChrome.border,
                              size: 26,
                              onTap: () {
                                setState(() => _backdropIndex = i);
                                setSheetState(() {});
                              },
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: liveChrome.border,
                      ),
                      _SheetActionRow(
                        icon: isCover
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        label: isCover ? '当前封面' : '设为封面',
                        color: isCover ? accentText : liveChrome.fgPrimary,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _setAsCover(roll, photo);
                        },
                      ),
                      _SheetActionRow(
                        icon: Icons.rotate_left_rounded,
                        label: '左旋 90°',
                        color: liveChrome.fgPrimary,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _rotatePhoto(roll, photo, -1);
                        },
                      ),
                      _SheetActionRow(
                        icon: Icons.rotate_right_rounded,
                        label: '右旋 90°',
                        color: liveChrome.fgPrimary,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _rotatePhoto(roll, photo, 1);
                        },
                      ),
                      if (_currentScale > 1.02)
                        _SheetActionRow(
                          icon: Icons.zoom_out_map_rounded,
                          label: '还原缩放 (100%)',
                          color: liveChrome.fgPrimary,
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            _resetZoom(photo);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _HudIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final double extent;
  final VoidCallback onTap;

  const _HudIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.extent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: FilmVaultRadii.xsAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: FilmVaultRadii.xsAll,
          child: SizedBox(
            width: extent,
            height: extent,
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }
}

class _BackdropDot extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final Color ringColor;
  final Color outlineColor;
  final double size;
  final VoidCallback onTap;

  const _BackdropDot({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.ringColor,
    required this.outlineColor,
    this.size = 18,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '画布背景：$label',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size + 4,
          height: size + 4,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? ringColor : Colors.transparent,
              width: 1.8,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: outlineColor, width: 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  final _LightboxChrome chrome;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _NavArrowButton({
    super.key,
    required this.chrome,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: chrome.hudBg,
        shape: CircleBorder(side: BorderSide(color: chrome.border, width: 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 24, color: chrome.fgPrimary),
          ),
        ),
      ),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SheetActionRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: FilmVaultType.body(desktop: false, color: color)
                  .copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
