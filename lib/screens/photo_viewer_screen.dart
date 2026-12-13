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
  late PageController _pageController;
  late int _currentIndex;
  final FocusNode _focusNode = FocusNode();
  Timer? _hideTimer;
  bool _showControls = true;
  DateTime _lastWheelTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isZoomed = false;
  int _zoomResetToken = 0;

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
    if (!_showControls) {
      setState(() => _showControls = true);
    }
    _startHideTimer();
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOutCubic,
      );
      _onUserInteraction();
    }
  }

  void _goToNext(int total) {
    if (_currentIndex < total - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOutCubic,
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
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.of(context).maybePop();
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('保存旋转角度失败: $e'),
          ),
        );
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

          if (photos.isEmpty) {
            return Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(backgroundColor: Colors.black),
              body: const Center(
                child: Text('没有可浏览的照片', style: TextStyle(color: Colors.white70)),
              ),
            );
          }

          final safeIndex = _currentIndex.clamp(0, photos.length - 1);
          final currentPhoto = photos[safeIndex];
          final isCover = currentRoll.coverPhotoPath == currentPhoto.filePath;

          final dateStr = currentPhoto.captureDate != null
              ? DateFormat('yyyy-MM-dd HH:mm').format(currentPhoto.captureDate!)
              : DateFormat('yyyy-MM-dd HH:mm').format(currentPhoto.importedAt);

          return KeyboardListener(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (e) => _handleKeyEvent(e, photos.length),
            child: Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(
                backgroundColor: Colors.black,
                iconTheme: const IconThemeData(color: Colors.white),
                title: Text(
                  '#${currentPhoto.frameNumber.toString().padLeft(2, '0')} - ${currentRoll.filmStock} (${safeIndex + 1}/${photos.length})',
                  style: const TextStyle(
                    fontSize: AppFontSize.title,
                    color: Colors.white,
                  ),
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      isCover ? Icons.bookmark : Icons.bookmark_add_outlined,
                      color: isCover ? AppTheme.amberGold : Colors.white70,
                      size: 22,
                    ),
                    tooltip: isCover ? '当前已是胶卷封面' : '设为胶卷封面',
                    onPressed: isCover
                        ? null
                        : () async {
                            try {
                              await provider.setCoverPhoto(
                                rollId: currentRoll.id,
                                photoPath: currentPhoto.filePath,
                              );
                              if (context.mounted) {
                                final innerColors = AppTheme.of(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: innerColors.surfaceVariant,
                                    content: Row(
                                      children: [
                                        const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '已将 #${currentPhoto.frameNumber.toString().padLeft(2, '0')} 设为胶卷封面，将在主页卡片呈现',
                                            style: TextStyle(color: innerColors.textPrimary),
                                          ),
                                        ),
                                      ],
                                    ),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: Colors.redAccent,
                                    content: Text('设置封面失败: $e'),
                                  ),
                                );
                              }
                            }
                          },
                  ),
                  if (currentPhoto.rotation != 0)
                    TextButton(
                      onPressed: () => _resetRotation(currentRoll, currentPhoto),
                      child: Text(
                        '${currentPhoto.rotation * 90}° 还原',
                        style: const TextStyle(
                          color: AppTheme.amberGold,
                          fontSize: AppFontSize.caption,
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(
                      Icons.rotate_left_rounded,
                      color: Colors.white70,
                      size: 22,
                    ),
                    tooltip: '向左旋转 90°',
                    onPressed: () => _rotateCounterClockwise(currentRoll, currentPhoto),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.rotate_right_rounded,
                      color: Colors.white70,
                      size: 22,
                    ),
                    tooltip: '向右旋转 90°',
                    onPressed: () => _rotateClockwise(currentRoll, currentPhoto),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ),
              body: SafeArea(
                child: Column(
                  children: [
                    // 顶部齿孔条（已处于深色暗房主题中）
                    const FilmSprocketBar(holeCount: 20, height: 16),

                    // 底片主体与翻页区
                    Expanded(
                      child: MouseRegion(
                        onHover: (_) => _onUserInteraction(),
                        onExit: (_) => setState(() => _showControls = false),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // PageView + 鼠标滚轮监听
                            Listener(
                              onPointerSignal: (e) => _handlePointerSignal(e, photos.length),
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
                                    onZoomChanged: (zoomed) {
                                      if (index == safeIndex && zoomed != _isZoomed) {
                                        setState(() => _isZoomed = zoomed);
                                      }
                                    },
                                  );
                                },
                              ),
                            ),

                            // 左侧可隐藏翻页箭头
                            if (safeIndex > 0)
                              Positioned(
                                left: 16,
                                child: AnimatedOpacity(
                                  opacity: _showControls ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: IgnorePointer(
                                    ignoring: !_showControls,
                                    child: MouseRegion(
                                      onEnter: (_) => _hideTimer?.cancel(),
                                      onExit: (_) => _startHideTimer(),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: _goToPrevious,
                                          borderRadius: BorderRadius.circular(24),
                                          hoverColor: AppTheme.amberGold.withValues(alpha: 0.2),
                                          child: Container(
                                            width: 46,
                                            height: 46,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.65),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: colors.border.withValues(alpha: 0.8),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withValues(alpha: 0.4),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.arrow_back_ios_new_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // 右侧可隐藏翻页箭头
                            if (safeIndex < photos.length - 1)
                              Positioned(
                                right: 16,
                                child: AnimatedOpacity(
                                  opacity: _showControls ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: IgnorePointer(
                                    ignoring: !_showControls,
                                    child: MouseRegion(
                                      onEnter: (_) => _hideTimer?.cancel(),
                                      onExit: (_) => _startHideTimer(),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _goToNext(photos.length),
                                          borderRadius: BorderRadius.circular(24),
                                          hoverColor: AppTheme.amberGold.withValues(alpha: 0.2),
                                          child: Container(
                                            width: 46,
                                            height: 46,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.65),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: colors.border.withValues(alpha: 0.8),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withValues(alpha: 0.4),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.arrow_forward_ios_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // 底部齿孔条
                    const FilmSprocketBar(holeCount: 20, height: 16),

                    // 底部元信息栏（使用 Wrap 自适应折行，彻底消除手机竖屏横向溢出）
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                        vertical: AppSpacing.md,
                      ),
                      color: colors.surface,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '底片帧号: #${currentPhoto.frameNumber.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: AppTheme.amberGold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: AppFontSize.section,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${currentPhoto.captureDate != null ? '拍摄时间' : '导入时间'}: $dateStr',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: AppFontSize.caption,
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs + 2,
                            children: [
                              if (currentPhoto.rotation != 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.amberGold.withValues(alpha: 0.15),
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(
                                      color: AppTheme.amberGold.withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Text(
                                    '旋转: ${currentPhoto.rotation * 90}°',
                                    style: const TextStyle(
                                      color: AppTheme.amberGold,
                                      fontSize: AppFontSize.badge,
                                    ),
                                  ),
                                ),
                              if (currentRoll.cameraModel.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm + 2,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceVariant,
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.photo_camera_outlined,
                                        size: 13,
                                        color: colors.textSecondary,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text(
                                        currentRoll.cameraModel,
                                        style: TextStyle(
                                          color: colors.textPrimary,
                                          fontSize: AppFontSize.caption,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (currentRoll.scanner.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm + 2,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceVariant,
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.scanner_outlined,
                                        size: 13,
                                        color: colors.textMuted,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text(
                                        currentRoll.scanner,
                                        style: TextStyle(
                                          color: colors.textMuted,
                                          fontSize: AppFontSize.caption,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (currentRoll.filmLab.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm + 2,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceVariant,
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.storefront_outlined,
                                        size: 13,
                                        color: colors.textMuted,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text(
                                        currentRoll.filmLab,
                                        style: TextStyle(
                                          color: colors.textMuted,
                                          fontSize: AppFontSize.caption,
                                        ),
                                      ),
                                    ],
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
            ),
          );
        },
      ),
    );
  }
}

/// 独立缩放页：确保 PageView 每页拥有各自独立的 TransformationController，互不干扰
class _ZoomablePhotoPage extends StatefulWidget {
  final FilmPhoto photo;
  final bool isActive;
  final int resetToken;
  final ValueChanged<bool> onZoomChanged;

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
          if (zoomedNow != _isZoomed) {
            _isZoomed = zoomedNow;
            widget.onZoomChanged(zoomedNow);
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
