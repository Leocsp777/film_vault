import 'dart:io';

/// 判断给定路径是否为已存在的目录（IO 平台实现）。
Future<bool> isDirectoryPath(String path) async {
  try {
    return await FileSystemEntity.isDirectory(path);
  } catch (_) {
    return false;
  }
}
