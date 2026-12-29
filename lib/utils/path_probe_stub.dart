/// Web / 非 IO 平台占位实现：无法探测本地目录，直接视为非目录。
Future<bool> isDirectoryPath(String path) async => false;
