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

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    if (path.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: colors.surfaceVariant,
        child: Center(child: Icon(Icons.broken_image, color: colors.textMuted)),
      );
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
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: width,
          height: height,
          color: colors.surfaceVariant,
          child: Center(
            child: Icon(Icons.broken_image_outlined, color: colors.textMuted, size: 24),
          ),
        );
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
