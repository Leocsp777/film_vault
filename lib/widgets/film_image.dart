import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/image_provider_stub.dart'
    if (dart.library.io) '../utils/image_provider_io.dart'
    if (dart.library.html) '../utils/image_provider_web.dart'
    if (dart.library.js_interop) '../utils/image_provider_web.dart';

class FilmImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final FilterQuality filterQuality;
  final int quarterTurns;

  const FilmImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.filterQuality = FilterQuality.medium,
    this.quarterTurns = 0,
  });

  /// 凹槽底占位：错误态为 24px 线性图标 +「无法读取」，加载态为低对比静态骨架
  Widget _buildPlaceholder(
    AppColors colors, {
    required bool loading,
    String? label,
  }) {
    return Container(
      width: width,
      height: height,
      color: colors.surfaceVariant,
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: loading
              ? Container(
                  width: 24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: colors.borderStrong,
                    borderRadius: BorderRadius.circular(1),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 24,
                      color: colors.textMuted,
                    ),
                    if (label != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(label, style: AppType.xs(color: colors.textMuted)),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    if (path.isEmpty) {
      return _buildPlaceholder(colors, loading: false, label: '无法读取');
    }

    final baseProvider = getFilmImageProvider(path);
    final imageProvider = (cacheWidth != null || cacheHeight != null)
        ? ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, baseProvider)
        : baseProvider;

    Widget imageWidget = Image(
      image: imageProvider,
      fit: fit,
      width: width,
      height: height,
      filterQuality: filterQuality,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        if (frame == null) {
          return _buildPlaceholder(colors, loading: true);
        }
        return child;
      },
      errorBuilder: (context, error, stackTrace) {
        return _buildPlaceholder(colors, loading: false, label: '无法读取');
      },
    );

    if (quarterTurns % 4 != 0) {
      imageWidget = RotatedBox(
        quarterTurns: quarterTurns % 4,
        child: imageWidget,
      );
    }

    return imageWidget;
  }
}
