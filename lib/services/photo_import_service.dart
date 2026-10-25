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

class PhotoImportService {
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
    try {
      final List<XFile> pickedImages = await _imagePicker.pickMultiImage();
      if (pickedImages.isEmpty) return [];

      return await _processAndSaveFiles(
        filePaths: pickedImages.map((x) => x.path).toList(),
        rollId: rollId,
        startingFrameNumber: startingFrameNumber,
      );
    } catch (e) {
      debugPrint('Error picking from gallery: $e');
      return [];
    }
  }

  /// 从文件管理器选取图片文件导入 (支持桌面端 Windows / Mac，移动端，及 Web)
  Future<List<FilmPhoto>> pickFromFiles({
    required String rollId,
    required int startingFrameNumber,
  }) async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'heic', 'tif', 'tiff', 'dng', 'cr2', 'nef', 'arw'],
        allowMultiple: true,
      );

      if (result == null || result.paths.isEmpty) return [];

      final validPaths = result.paths
          .where((path) => path != null && path.isNotEmpty)
          .cast<String>()
          .toList();

      return await _processAndSaveFiles(
        filePaths: validPaths,
        rollId: rollId,
        startingFrameNumber: startingFrameNumber,
      );
    } catch (e) {
      debugPrint('Error picking from files: $e');
      return [];
    }
  }

  /// 将选取的照片拷贝至专属胶卷目录，并生成底片记录
  Future<List<FilmPhoto>> _processAndSaveFiles({
    required List<String> filePaths,
    required String rollId,
    required int startingFrameNumber,
  }) async {
    final List<FilmPhoto> importedPhotos = [];
    int currentFrame = startingFrameNumber;
    final effectiveBaseDir = await _storageService.getEffectiveStoragePath();

    for (final srcPath in filePaths) {
      try {
        final originalName = p.basename(srcPath);
        final photoId = _uuid.v4();

        // 统一在本地底片库内保留副本，防止原图被移动或清理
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
      }
    }

    return importedPhotos;
  }
}
