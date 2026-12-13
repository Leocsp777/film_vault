import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../models/film_photo.dart';
import '../utils/file_saver_stub.dart'
    if (dart.library.io) '../utils/file_saver_io.dart'
    if (dart.library.html) '../utils/file_saver_web.dart'
    if (dart.library.js_interop) '../utils/file_saver_web.dart';
import 'storage_service.dart';

enum ImportSource {
  gallery, // 系统相册
  files,   // 文件管理器
}

class PhotoImportException implements Exception {
  final String message;
  final List<FilmPhoto> importedPhotos;

  const PhotoImportException(
    this.message, {
    this.importedPhotos = const [],
  });

  @override
  String toString() => message;
}

class PhotoImportService {
  /// 跨平台 Flutter 解码器稳定支持的图像格式（排除无法直接解码的 RAW 及跨端不兼容格式）
  static const List<String> supportedExtensions = [
    'jpg',
    'jpeg',
    'png',
    'heic',
    'webp',
  ];

  final StorageService _storageService;
  final ImagePicker _imagePicker;
  final Uuid _uuid = const Uuid();

  PhotoImportService({
    required StorageService storageService,
    ImagePicker? imagePicker,
  })  : _storageService = storageService,
        _imagePicker = imagePicker ?? ImagePicker();

  /// 从相册选取照片并导入
  Future<List<FilmPhoto>> pickFromGallery({
    required String rollId,
    required int startingFrameNumber,
  }) async {
    final List<XFile> pickedImages = await _imagePicker.pickMultiImage();
    if (pickedImages.isEmpty) return [];

    return _processAndSaveFiles(
      filePaths: pickedImages.map((x) => x.path).toList(),
      rollId: rollId,
      startingFrameNumber: startingFrameNumber,
    );
  }

  /// 从文件管理器选取图片文件导入 (支持桌面端 Windows / Mac，移动端，及 Web)
  Future<List<FilmPhoto>> pickFromFiles({
    required String rollId,
    required int startingFrameNumber,
  }) async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: supportedExtensions,
      allowMultiple: true,
    );

    if (result == null || result.paths.isEmpty) return [];

    final validPaths = result.paths
        .where((path) => path != null && path.isNotEmpty)
        .cast<String>()
        .toList();

    return _processAndSaveFiles(
      filePaths: validPaths,
      rollId: rollId,
      startingFrameNumber: startingFrameNumber,
    );
  }

  /// 将选取的照片拷贝至专属胶卷目录，并生成底片记录
  Future<List<FilmPhoto>> _processAndSaveFiles({
    required List<String> filePaths,
    required String rollId,
    required int startingFrameNumber,
  }) async {
    final List<FilmPhoto> importedPhotos = [];
    final List<String> failedDetails = [];
    int currentFrame = startingFrameNumber;
    final effectiveBaseDir = await _storageService.getEffectiveStoragePath();

    for (final srcPath in filePaths) {
      try {
        final originalName = p.basename(srcPath);
        final photoId = _uuid.v4();

        // 统一在本地底片库内保留副本，防止原图被移动或清理；若拷贝失败必须报错，不可静默退回临时路径
        final savedPath = await savePhotoFile(
          srcPath,
          rollId,
          currentFrame,
          photoId,
          baseDir: effectiveBaseDir,
        );

        final photo = FilmPhoto(
          id: photoId,
          rollId: rollId,
          filePath: savedPath,
          fileName: originalName,
          frameNumber: currentFrame,
          importedAt: DateTime.now(),
        );

        importedPhotos.add(photo);
        currentFrame++;
      } catch (e) {
        debugPrint('Failed to save photo $srcPath: $e');
        failedDetails.add('${p.basename(srcPath)}: $e');
      }
    }

    if (failedDetails.isNotEmpty) {
      if (importedPhotos.isEmpty) {
        throw PhotoImportException('照片写入底片库失败（${failedDetails.first}）');
      }
      throw PhotoImportException(
        '部分照片写入失败（成功 ${importedPhotos.length} 张，失败 ${failedDetails.length} 张）：${failedDetails.first}',
        importedPhotos: importedPhotos,
      );
    }

    return importedPhotos;
  }
}
