import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/film_vault_provider.dart';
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
  final TransformationController _transformationController = TransformationController();
  final FocusNode _focusNode = FocusNode();
  Timer? _hideTimer;
  bool _showControls = true;
  DateTime _lastWheelTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    final initialIndex = widget.roll.photos.indexWhere((p) => p.id == widget.photo.id);
    _currentIndex = initialIndex >= 0 ? initialIndex : 0;
    _pageController = PageController(initialPage: _currentIndex);
    _startHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _pageController.dispose();
    _transformationController.dispose();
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

  void _rotateClockwise(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    final nextTurns = (currentPhoto.rotation + 1) % 4;
    _transformationController.value = Matrix4.identity();
    _isZoomed = false;
    context.read<FilmVaultProvider>().updatePhotoRotation(
      rollId: currentRoll.id,
      photoId: currentPhoto.id,
      rotation: nextTurns,
    );
  }

  void _rotateCounterClockwise(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    final nextTurns = (currentPhoto.rotation - 1 + 4) % 4;
    _transformationController.value = Matrix4.identity();
    _isZoomed = false;
    context.read<FilmVaultProvider>().updatePhotoRotation(
      rollId: currentRoll.id,
      photoId: currentPhoto.id,
      rotation: nextTurns,
    );
  }

  void _resetRotation(FilmRoll currentRoll, FilmPhoto currentPhoto) {
    _transformationController.value = Matrix4.identity();
    _isZoomed = false;
    context.read<FilmVaultProvider>().updatePhotoRotation(
      rollId: currentRoll.id,
      photoId: currentPhoto.id,
      rotation: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final provider = context.watch<FilmVaultProvider>();
    final currentRoll = provider.getRollById(widget.roll.id) ?? widget.roll;
    final photos = currentRoll.photos;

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
            style: const TextStyle(fontSize: 16, color: Colors.white),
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
                      await provider.setCoverPhoto(
                        rollId: currentRoll.id,
                        photoPath: currentPhoto.filePath,
                      );
                      if (context.mounted) {
                        final colors = AppTheme.of(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: colors.surfaceVariant,
                            content: Row(
                              children: [
                                const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  '已将 #${currentPhoto.frameNumber.toString().padLeft(2, '0')} 设为胶卷封面，将在主页卡片呈现',
                                  style: TextStyle(color: colors.textPrimary),
                                ),
                              ],
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
            ),
            if (currentPhoto.rotation != 0)
              TextButton(
                onPressed: () => _resetRotation(currentRoll, currentPhoto),
                child: Text(
                  '${currentPhoto.rotation * 90}° 还原',
                  style: const TextStyle(color: AppTheme.amberGold, fontSize: 12),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.rotate_left_rounded, color: Colors.white70, size: 22),
              tooltip: '向左旋转 90°',
              onPressed: () => _rotateCounterClockwise(currentRoll, currentPhoto),
            ),
            IconButton(
              icon: const Icon(Icons.rotate_right_rounded, color: AppTheme.amberGold, size: 24),
              tooltip: '向右旋转 90°',
              onPressed: () => _rotateClockwise(currentRoll, currentPhoto),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // 顶部齿孔条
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
                              _transformationController.value = Matrix4.identity();
                              _isZoomed = false;
                            });
                            _onUserInteraction();
                          },
                          itemBuilder: (context, index) {
                            final p = photos[index];
                            return Center(
                              child: InteractiveViewer(
                                transformationController: _transformationController,
                                panEnabled: true,
                                minScale: 0.8,
                                maxScale: 4.0,
                                onInteractionUpdate: (details) {
                                  final scale =
                                      _transformationController.value.getMaxScaleOnAxis();
                                  if ((scale > 1.05) != _isZoomed) {
                                    setState(() => _isZoomed = scale > 1.05);
                                  }
                                },
                                child: RotatedBox(
                                  quarterTurns: p.rotation,
                                  child: FilmImage(
                                    path: p.filePath,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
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
                                    hoverColor: AppTheme.amberGold.withOpacity(0.2),
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.65),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.border.withOpacity(0.8),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.4),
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
                                    hoverColor: AppTheme.amberGold.withOpacity(0.2),
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.65),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.border.withOpacity(0.8),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.4),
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

              // 底部元信息栏
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                color: colors.surface,
                child: Row(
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
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '记录时间: $dateStr',
                          style: TextStyle(color: colors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                    const Spacer(),
                    if (currentPhoto.rotation != 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.amberGold.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.amberGold.withOpacity(0.5)),
                        ),
                        child: Text(
                          '旋转: ${currentPhoto.rotation * 90}°',
                          style: const TextStyle(color: AppTheme.amberGold, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (currentRoll.cameraModel.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          currentRoll.cameraModel,
                          style: TextStyle(color: colors.textPrimary, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (currentRoll.scanner.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          '🖨️ ${currentRoll.scanner}',
                          style: TextStyle(color: colors.textMuted, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
