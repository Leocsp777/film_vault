Future<String> savePhotoFile(
  String srcPath,
  String rollId,
  int frameNumber,
  String photoId, {
  String? baseDir,
}) async {
  // Web 模式下直接保留图片 blob 或访问路径
  return srcPath;
}
