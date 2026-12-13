import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> savePhotoFile(
  String srcPath,
  String rollId,
  int frameNumber,
  String photoId, {
  String? baseDir,
}) async {
  final srcFile = File(srcPath);
  if (!await srcFile.exists()) {
    throw FileSystemException('待导入的照片源文件不存在或无法访问', srcPath);
  }

  final Directory targetDir;
  if (baseDir != null && baseDir.trim().isNotEmpty) {
    targetDir = Directory(p.join(baseDir.trim(), rollId));
  } else {
    final docDir = await getApplicationDocumentsDirectory();
    targetDir = Directory(p.join(docDir.path, 'FilmVault', 'photos', rollId));
  }

  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final extension = p.extension(srcPath);
  final targetFileName = 'frame_${frameNumber}_$photoId$extension';
  final destPath = p.join(targetDir.path, targetFileName);

  await srcFile.copy(destPath);
  return destPath;
}
