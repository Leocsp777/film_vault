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
    FilmVaultTokens tokens, {
    required bool loading,
    String? label,
  }) {
    return Container(
      width: width,
      height: height,
      color: tokens.bgSurfaceSubtle,
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(FilmVaultSpacing.x8),
          child: loading
              ? Container(
                  width: 24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: tokens.borderDefault,
                    borderRadius: BorderRadius.circular(1),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 24,
                      color: tokens.textTertiary,
                    ),
                    if (label != null) ...[
                      const SizedBox(height: FilmVaultSpacing.x4),
                      Text(
                        label,
                        style: FilmVaultType.caption(color: tokens.textTertiary)
                            .copyWith(fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    if (path.isEmpty) {
      return _buildPlaceholder(tokens, loading: false, label: '无法读取');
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
          return _buildPlaceholder(tokens, loading: true);
        }
        return child;
      },
      errorBuilder: (context, error, stackTrace) {
        return _buildPlaceholder(tokens, loading: false, label: '无法读取');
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
