import 'dart:async';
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
import '../widgets/film_sprocket_bar.dart';

/// 灯箱画布三档背景（仅当前查看器会话内存状态，不持久化）
enum _CanvasBackdrop { darkroom, gray18, lightbox }

class _CanvasPalette {
  final String label;
  final IconData icon;
  final Color canvas;
  final Color sprocketBar;
  final Color sprocketHole;
  final Color arrowBorder;

  const _CanvasPalette({
    required this.label,
    required this.icon,
    required this.canvas,
    required this.sprocketBar,
    required this.sprocketHole,
    required this.arrowBorder,
  });
}

_CanvasPalette _paletteOf(_CanvasBackdrop mode) {
  switch (mode) {
    case _CanvasBackdrop.darkroom:
      return _CanvasPalette(
        label: '暗房',
        icon: Icons.circle,
        canvas: const Color(0xFF111112),
        sprocketBar: const Color(0xFF111112),
        sprocketHole: Colors.white.withValues(alpha: 0.10),
        arrowBorder: Colors.white.withValues(alpha: 0.16),
      );
    case _CanvasBackdrop.gray18:
      return _CanvasPalette(
        label: '中灰',
        icon: Icons.contrast,
        canvas: const Color(0xFF777777),
        sprocketBar: const Color(0xFF6B6B6B),
        sprocketHole: Colors.black.withValues(alpha: 0.25),
        arrowBorder: Colors.white.withValues(alpha: 0.16),
      );
    case _CanvasBackdrop.lightbox:
      return _CanvasPalette(
        label: '灯箱',
        icon: Icons.circle_outlined,
        canvas: const Color(0xFFF5F5F4),
        sprocketBar: const Color(0xFFE6E6E4),
        sprocketHole: Colors.black.withValues(alpha: 0.14),
        arrowBorder: Colors.white.withValues(alpha: 0.24),
      );
  }
}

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
  static const Color _overlayTextColor = Color(0xFFEAEAEA);

  late PageController _pageController;
  late int _currentIndex;
  final FocusNode _focusNode = FocusNode();
  Timer? _hideTimer;
  Timer? _exitTimer;
  bool _showControls = true;
  DateTime _lastWheelTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isZoomed = false;
  double _zoomScale = 1.0;
  int _zoomResetToken = 0;
  _CanvasBackdrop _canvasMode = _CanvasBackdrop.darkroom;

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

  @override
  void initState() {
    super.initState();
    final ordered = _sortedPhotos(widget.roll);
    final initialIndex = ordered.indexWhere((p) => p.id == widget.photo.id);
    _currentIndex = initialIndex >= 0 ? initialIndex : 0;
    _pageController = PageController(initialPage: _currentIndex);
    _startHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _exitTimer?.cancel();
    _pageController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  void _onUserInteraction() {
    _exitTimer?.cancel();
    if (!_showControls) {
      setState(() => _showControls = true);
    }
    _startHideTimer();
  }

  /// 指针离开画布后延迟 300ms 再隐藏，避免边界抖动闪烁
  void _scheduleHideOnExit() {
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _hideTimer?.cancel();
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControlsByTap() {
    if (_showControls) {
      _hideTimer?.cancel();
      _exitTimer?.cancel();
      setState(() => _showControls = false);
    } else {
      _onUserInteraction();
    }
  }

  void _setCanvasMode(_CanvasBackdrop mode) {
    if (_canvasMode != mode) {
      setState(() => _canvasMode = mode);
    }
    _onUserInteraction();
  }

  void _cycleCanvasMode() {
    const values = _CanvasBackdrop.values;
    _setCanvasMode(values[(_canvasMode.index + 1) % values.length]);
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: AppMotion.panelIn,
        curve: AppMotion.curve,
      );
      _onUserInteraction();
    }
  }

  void _goToNext(int total) {
    if (_currentIndex < total - 1) {
      _pageController.nextPage(
        duration: AppMotion.panelIn,
        curve: AppMotion.curve,
      );
      _onUserInteraction();
    }
  }

  void _handlePointerSignal(PointerSignalEvent event, int total) {
    if (event is PointerScrollEvent) {
      _onUserInteraction();
      if (_isZoomed) return;

      final now = DateTime.now();
      if (now.difference(_lastWheelTime) < const Duration(milliseconds: 260)) {
        return;
      }

      // 滚轮向下或向右翻到下一张，向上或向左翻到上一张
      if (event.scrollDelta.dy > 12 || event.scrollDelta.dx > 12) {
        if (_currentIndex < total - 1) {
          _lastWheelTime = now;
          _goToNext(total);
        }
      } else if (event.scrollDelta.dy < -12 || event.scrollDelta.dx < -12) {
        if (_currentIndex > 0) {
          _lastWheelTime = now;
          _goToPrevious();
        }
      }
    }
  }

  void _handleKeyEvent(KeyEvent event, int total) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
          event.logicalKey == LogicalKeyboardKey.pageUp) {
        _goToPrevious();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
          event.logicalKey == LogicalKeyboardKey.pageDown) {
        _goToNext(total);
      } else if (event.logicalKey == LogicalKeyboardKey.keyB) {
        _cycleCanvasMode();
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.of(context).maybePop();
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

  Future<void> _setCover(
    BuildContext context,
    FilmRoll currentRoll,
    FilmPhoto currentPhoto,
  ) async {
    final frameStr = '#${currentPhoto.frameNumber.toString().padLeft(2, '0')}';
    try {
      await context.read<VaultProvider>().setCoverPhoto(
            rollId: currentRoll.id,
            photoPath: currentPhoto.filePath,
          );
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
  }

  Future<void> _updateRotation(
    FilmRoll currentRoll,
    FilmPhoto currentPhoto,
    int nextTurns,
  ) async {
    setState(() {
      _isZoomed = false;
      _zoomScale = 1.0;
      _zoomResetToken++;
    });
    try {
      await context.read<VaultProvider>().updatePhotoRotation(
            rollId: currentRoll.id,
            photoId: currentPhoto.id,
            rotation: nextTurns,
          );
    } catch (e) {
      if (mounted) {
        _showSnack(context, message: '保存旋转角度失败: $e', isError: true);
      }
    }
  }

  void _rotateClockwise(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    _updateRotation(currentRoll, currentPhoto, (currentPhoto.rotation + 1) % 4);
  }

  void _rotateCounterClockwise(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    _updateRotation(currentRoll, currentPhoto, (currentPhoto.rotation - 1 + 4) % 4);
  }

  void _resetRotation(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    _updateRotation(currentRoll, currentPhoto, 0);
  }

  @override
  Widget build(BuildContext context) {
    // 暗房灯箱查看器强制锁定为深色主题，避免浅色模式下呈现“上黑下白”割裂观感
    return Theme(
      data: AppTheme.darkTheme,
      child: Builder(
        builder: (context) {
          final colors = AppTheme.of(context);
          final provider = context.watch<VaultProvider>();
          final currentRoll = provider.getRollById(widget.roll.id) ?? widget.roll;
          final photos = _sortedPhotos(currentRoll);
          final compact =
              MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;

          if (photos.isEmpty) {
            return _buildEmptyState(context, colors);
          }

          final safeIndex = _currentIndex.clamp(0, photos.length - 1);
          final currentPhoto = photos[safeIndex];
          final isCover = currentRoll.coverPhotoPath == currentPhoto.filePath;
          final palette = _paletteOf(_canvasMode);

          return KeyboardListener(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (e) => _handleKeyEvent(e, photos.length),
            child: Scaffold(
              backgroundColor: colors.bg,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildTopBar(
                      context,
                      colors,
                      currentRoll,
                      currentPhoto,
                      photos,
                      safeIndex,
                      isCover,
                      compact,
                    ),
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppMotion.micro,
                        curve: AppMotion.curve,
                        color: palette.canvas,
                        child: Column(
                          children: [
                            FilmSprocketBar(
                              holeCount: 20,
                              height: 16,
                              backgroundColor: palette.sprocketBar,
                              holeColor: palette.sprocketHole,
                            ),
                            Expanded(
                              child: _buildCanvasStack(
                                context,
                                currentRoll,
                                photos,
                                safeIndex,
                                palette,
                                compact,
                              ),
                            ),
                            FilmSprocketBar(
                              holeCount: 20,
                              height: 16,
                              backgroundColor: palette.sprocketBar,
                              holeColor: palette.sprocketHole,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildBottomPanel(
                      context,
                      colors,
                      currentRoll,
                      currentPhoto,
                      compact,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppColors colors) {
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.photo_outlined,
                  size: 32,
                  color: colors.textSecondary,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '没有可查看的照片',
                  textAlign: TextAlign.center,
                  style: AppType.base(desktop: true, color: colors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.arrow_back, size: 16, color: colors.textPrimary),
                  label: Text(
                    '返回',
                    style: AppType.base(color: colors.textPrimary)
                        .copyWith(fontWeight: AppType.wMedium),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppBreakpoints.minTouch),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    side: BorderSide(color: colors.borderStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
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

  // ---------------------------------------------------------------------------
  // 顶栏（高 48，panel #18181A + 下沿 1px hairline，不随画布档位变色）
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    FilmPhoto photo,
    List<FilmPhoto> photos,
    int safeIndex,
    bool isCover,
    bool compact,
  ) {
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    final buttonExtent = compact ? AppBreakpoints.minTouch : 40.0;

    // 保留「#NN - 型号 (i/总)」纯文本格式（兼容既有测试断言），分段应用等宽与正文字体
    final title = Text.rich(
      TextSpan(
        style: AppType.base(desktop: !compact, color: colors.textPrimary),
        children: [
          TextSpan(
            text: frameStr,
            style: AppType.monoBase(
              color: colors.textPrimary,
              fontWeight: AppType.wMedium,
            ),
          ),
          TextSpan(
            text: ' - ${roll.filmStock}',
            style: AppType.base(desktop: !compact, color: colors.textPrimary),
          ),
          TextSpan(
            text: ' (${safeIndex + 1}/${photos.length})',
            style: AppType.monoSm(color: colors.textSecondary),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return Container(
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '返回',
            style: IconButton.styleFrom(
              minimumSize: Size.square(buttonExtent),
              maximumSize: Size.square(buttonExtent),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(Icons.arrow_back, size: 20, color: colors.textPrimary),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: title),
          if (compact)
            _buildMoreMenu(context, colors, roll, photo, isCover)
          else ...[
            _buildCanvasSegmented(context, colors),
            const SizedBox(width: AppSpacing.sm),
            _buildCoverButton(context, colors, roll, photo, isCover),
            if (photo.rotation != 0) ...[
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: () => _resetRotation(roll, photo),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: colors.accentText,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
                ),
                child: Text(
                  '${photo.rotation * 90}° 还原',
                  style: AppType.monoSm(
                    color: colors.accentText,
                    fontWeight: AppType.wMedium,
                  ),
                ),
              ),
            ],
            const SizedBox(width: AppSpacing.xs),
            _buildTopIconButton(
              context,
              icon: Icons.rotate_left_rounded,
              tooltip: '向左旋转 90°',
              onTap: () => _rotateCounterClockwise(roll, photo),
            ),
            _buildTopIconButton(
              context,
              icon: Icons.rotate_right_rounded,
              tooltip: '向右旋转 90°',
              onTap: () => _rotateClockwise(roll, photo),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildTopIconButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final colors = AppTheme.of(context);
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(40),
        maximumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 18, color: colors.textSecondary),
    );
  }

  Widget _buildCanvasSegmented(BuildContext context, AppColors colors) {
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border, width: AppStroke.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in _CanvasBackdrop.values)
            _buildCanvasSegment(context, colors, mode),
        ],
      ),
    );
  }

  Widget _buildCanvasSegment(
    BuildContext context,
    AppColors colors,
    _CanvasBackdrop mode,
  ) {
    final palette = _paletteOf(mode);
    final selected = _canvasMode == mode;
    return Tooltip(
      message: '${palette.label}画布（B 键切换）',
      child: InkWell(
        onTap: () => _setCanvasMode(mode),
        hoverColor: Colors.white.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: AppMotion.micro,
          curve: AppMotion.curve,
          width: 40,
          height: 32,
          decoration: BoxDecoration(
            color: selected
                ? colors.accent.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: selected ? colors.accent : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Icon(
            palette.icon,
            size: 15,
            color: selected ? colors.accentText : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildCoverButton(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    FilmPhoto photo,
    bool isCover,
  ) {
    final fg = isCover ? colors.textMuted : colors.textPrimary;
    final iconColor = isCover ? colors.textMuted : colors.accentText;
    return Tooltip(
      message: isCover ? '当前已是胶卷封面' : '设为胶卷封面',
      child: TextButton.icon(
        onPressed: isCover ? null : () => _setCover(context, roll, photo),
        icon: Icon(
          isCover ? Icons.check : Icons.bookmark_add_outlined,
          size: 16,
          color: iconColor,
        ),
        label: Text(
          isCover ? '封面' : '设为封面',
          style: AppType.sm(
            desktop: true,
            color: fg,
            fontWeight: AppType.wMedium,
          ),
        ),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: fg,
          disabledForegroundColor: colors.textMuted,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        ),
      ),
    );
  }

  Widget _buildMoreMenu(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    FilmPhoto photo,
    bool isCover,
  ) {
    return PopupMenuButton<String>(
      tooltip: '更多操作',
      padding: EdgeInsets.zero,
      color: colors.surfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.borderStrong, width: AppStroke.hairline),
      ),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(48),
        maximumSize: const Size.square(48),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(Icons.more_horiz, size: 22, color: colors.textPrimary),
      onSelected: (val) {
        if (val == 'cover') {
          _setCover(context, roll, photo);
        } else if (val == 'reset') {
          _resetRotation(roll, photo);
        } else if (val == 'left') {
          _rotateCounterClockwise(roll, photo);
        } else if (val == 'right') {
          _rotateClockwise(roll, photo);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          value: 'cover',
          enabled: !isCover,
          child: Row(
            children: [
              Icon(
                isCover ? Icons.check : Icons.bookmark_add_outlined,
                size: 18,
                color: isCover ? colors.textMuted : colors.accentText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                isCover ? '当前已是胶卷封面' : '设为胶卷封面',
                style: AppType.base(
                  color: isCover ? colors.textMuted : colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (photo.rotation != 0)
          PopupMenuItem<String>(
            value: 'reset',
            child: Row(
              children: [
                Icon(Icons.restore, size: 18, color: colors.accentText),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${photo.rotation * 90}° 还原',
                  style: AppType.base(color: colors.textPrimary),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'left',
          child: Row(
            children: [
              Icon(
                Icons.rotate_left_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '向左旋转 90°',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'right',
          child: Row(
            children: [
              Icon(
                Icons.rotate_right_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '向右旋转 90°',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 画布区（翻页、翻页钮、缩放百分比）
  // ---------------------------------------------------------------------------

  Widget _buildCanvasStack(
    BuildContext context,
    FilmRoll currentRoll,
    List<FilmPhoto> photos,
    int safeIndex,
    _CanvasPalette palette,
    bool compact,
  ) {
    final arrowExtent = compact ? AppBreakpoints.minTouch : 40.0;

    return MouseRegion(
      onEnter: (_) {
        _exitTimer?.cancel();
      },
      onHover: (_) => _onUserInteraction(),
      onExit: (_) => _scheduleHideOnExit(),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _toggleControlsByTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Listener(
              onPointerSignal: (e) =>
                  _handlePointerSignal(e, photos.length),
              child: PageView.builder(
                controller: _pageController,
                physics: _isZoomed
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
                itemCount: photos.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                    _isZoomed = false;
                    _zoomScale = 1.0;
                    _zoomResetToken++;
                  });
                  _onUserInteraction();
                },
                itemBuilder: (context, index) {
                  final p = photos[index];
                  return _ZoomablePhotoPage(
                    key: ValueKey(p.id),
                    photo: p,
                    isActive: index == safeIndex,
                    resetToken: _zoomResetToken,
                    onZoomChanged: (zoomed, scale) {
                      if (index != safeIndex) return;
                      final nextScale = zoomed ? scale : 1.0;
                      if (zoomed != _isZoomed ||
                          (nextScale - _zoomScale).abs() > 0.001) {
                        setState(() {
                          _isZoomed = zoomed;
                          _zoomScale = nextScale;
                        });
                      }
                    },
                  );
                },
              ),
            ),

            // 左侧翻页钮
            if (safeIndex > 0)
              Positioned(
                left: 12,
                child: _buildArrowButton(
                  context,
                  palette: palette,
                  extent: arrowExtent,
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: _goToPrevious,
                ),
              ),

            // 右侧翻页钮
            if (safeIndex < photos.length - 1)
              Positioned(
                right: 12,
                child: _buildArrowButton(
                  context,
                  palette: palette,
                  extent: arrowExtent,
                  icon: Icons.arrow_forward_ios_rounded,
                  onTap: () => _goToNext(photos.length),
                ),
              ),

            // 放大百分比（静态显示，无动画）
            if (_zoomScale > 1.05)
              Positioned(
                right: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: AppRadius.xsAll,
                  ),
                  child: Text(
                    '${(_zoomScale * 100).round()}%',
                    style: AppType.monoXs(color: _overlayTextColor),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildArrowButton(
    BuildContext context, {
    required _CanvasPalette palette,
    required double extent,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return AnimatedOpacity(
      opacity: _showControls ? 1.0 : 0.0,
      duration: AppMotion.micro,
      curve: AppMotion.curve,
      child: IgnorePointer(
        ignoring: !_showControls,
        child: MouseRegion(
          onEnter: (_) {
            _exitTimer?.cancel();
            _hideTimer?.cancel();
          },
          onExit: (_) => _startHideTimer(),
          child: Material(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: AppRadius.smAll,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppRadius.smAll,
              hoverColor: Colors.white.withValues(alpha: 0.05),
              child: Container(
                width: extent,
                height: extent,
                decoration: BoxDecoration(
                  borderRadius: AppRadius.smAll,
                  border: Border.all(
                    color: palette.arrowBorder,
                    width: AppStroke.hairline,
                  ),
                ),
                child: Icon(icon, color: _overlayTextColor, size: 18),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 底栏（全宽 panel #18181A + 上沿 1px hairline；compact 顶端三档画布切换 + 两列键值对）
  // ---------------------------------------------------------------------------

  Widget _buildBottomPanel(
    BuildContext context,
    AppColors colors,
    FilmRoll roll,
    FilmPhoto photo,
    bool compact,
  ) {
    final frameStr = '#${photo.frameNumber.toString().padLeft(2, '0')}';
    final hasCapture = photo.captureDate != null;
    final dateStr = DateFormat('yyyy-MM-dd HH:mm')
        .format(photo.captureDate ?? photo.importedAt);
    final cameraModel = roll.cameraModel.trim();
    final scanner = roll.scanner.trim();
    final filmLab = roll.filmLab.trim();

    final items = <({String label, String value})>[
      (label: '底片帧号:', value: frameStr),
      (label: hasCapture ? '拍摄时间:' : '导入时间:', value: dateStr),
      (label: '相机:', value: cameraModel.isEmpty ? '—' : cameraModel),
      (label: '扫描仪:', value: scanner.isEmpty ? '—' : scanner),
      (label: '冲洗店:', value: filmLab.isEmpty ? '—' : filmLab),
      (
        label: '旋转:',
        value: photo.rotation == 0 ? '—' : '${photo.rotation * 90}°'
      ),
    ];
    final leftItems = items.sublist(0, 3);
    final rightItems = items.sublist(3, 6);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (compact) _buildCompactCanvasSwitcher(colors),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildMetaColumn(colors, leftItems)),
                const SizedBox(width: AppSpacing.xl),
                Expanded(child: _buildMetaColumn(colors, rightItems)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaColumn(
    AppColors colors,
    List<({String label, String value})> items,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in items)
          SizedBox(
            height: 26,
            child: Row(
              children: [
                Text(
                  item.label,
                  style: AppType.xs(color: colors.textSecondary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    item.value,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.monoSm(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCompactCanvasSwitcher(AppColors colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 48,
          child: Row(
            children: [
              for (final mode in _CanvasBackdrop.values)
                Expanded(child: _buildCompactCanvasSegment(colors, mode)),
            ],
          ),
        ),
        Container(height: 1, color: colors.border),
      ],
    );
  }

  Widget _buildCompactCanvasSegment(AppColors colors, _CanvasBackdrop mode) {
    final palette = _paletteOf(mode);
    final selected = _canvasMode == mode;
    return Tooltip(
      message: '${palette.label}画布（B 键切换）',
      child: Material(
        color: selected
            ? colors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        child: InkWell(
          onTap: () => _setCanvasMode(mode),
          hoverColor: Colors.white.withValues(alpha: 0.05),
          child: SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      palette.icon,
                      size: 14,
                      color: selected
                          ? colors.accentText
                          : colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      palette.label,
                      style: AppType.xs(
                        color: selected
                            ? colors.accentText
                            : colors.textSecondary,
                      ).copyWith(
                        fontWeight: selected
                            ? AppType.wSemiBold
                            : AppType.wRegular,
                      ),
                    ),
                  ],
                ),
                if (selected)
                  Positioned(
                    bottom: 0,
                    child: Container(width: 24, height: 2, color: colors.accent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 独立缩放页：确保 PageView 每页拥有各自独立的 TransformationController，互不干扰
class _ZoomablePhotoPage extends StatefulWidget {
  final FilmPhoto photo;
  final bool isActive;
  final int resetToken;
  final void Function(bool zoomed, double scale) onZoomChanged;

  const _ZoomablePhotoPage({
    super.key,
    required this.photo,
    required this.isActive,
    required this.resetToken,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage> {
  final TransformationController _controller = TransformationController();
  bool _isZoomed = false;

  @override
  void didUpdateWidget(covariant _ZoomablePhotoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetToken != oldWidget.resetToken ||
        widget.photo.rotation != oldWidget.photo.rotation ||
        (!widget.isActive && oldWidget.isActive)) {
      if (_controller.value != Matrix4.identity()) {
        _controller.value = Matrix4.identity();
      }
      if (_isZoomed) {
        _isZoomed = false;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxCacheWidth =
        (mq.size.width * mq.devicePixelRatio * 2.5).round().clamp(1920, 4096);

    return Center(
      child: InteractiveViewer(
        transformationController: _controller,
        panEnabled: true,
        minScale: 0.8,
        maxScale: 4.0,
        onInteractionUpdate: (_) {
          final scale = _controller.value.getMaxScaleOnAxis();
          final zoomedNow = scale > 1.05;
          if (zoomedNow != _isZoomed || zoomedNow) {
            _isZoomed = zoomedNow;
            widget.onZoomChanged(zoomedNow, scale);
          }
        },
        child: RotatedBox(
          quarterTurns: widget.photo.rotation,
          child: FilmImage(
            path: widget.photo.filePath,
            fit: BoxFit.contain,
            cacheWidth: maxCacheWidth,
          ),
        ),
      ),
    );
  }
}
