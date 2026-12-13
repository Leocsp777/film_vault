import 'dart:convert';
import 'dart:io' show Directory, File;
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import 'storage_service.dart';

class VaultBackupException implements Exception {
  final String message;
  final Object? cause;

  const VaultBackupException(this.message, [this.cause]);

  @override
  String toString() => message;
}

class VaultBackupExportResult {
  final Uint8List zipBytes;
  final String suggestedFileName;
  final int rollCount;
  final int cameraCount;
  final int photoFileCount;

  const VaultBackupExportResult({
    required this.zipBytes,
    required this.suggestedFileName,
    required this.rollCount,
    required this.cameraCount,
    required this.photoFileCount,
  });
}

class VaultBackupRestoreResult {
  final int rollCount;
  final int cameraCount;
  final int photoFileCount;

  const VaultBackupRestoreResult({
    required this.rollCount,
    required this.cameraCount,
    required this.photoFileCount,
  });
}

/// 全库 ZIP 备份与校验恢复服务（打包 vault_metadata.json 与 photos/ 目录，支持跨设备路径自动重映射）
class VaultBackupService {
  final StorageService _storageService;

  const VaultBackupService({required StorageService storageService})
      : _storageService = storageService;

  /// 将当前底片库的元数据（vault_metadata.json）和 photos/ 目录全部打包为 ZIP 字节流
  Future<VaultBackupExportResult> createBackupArchive() async {
    if (kIsWeb) {
      throw const VaultBackupException('Web 浏览器环境暂不支持物理目录 ZIP 打包，请在移动端或桌面端使用全库备份功能');
    }

    final snapshot = await _storageService.loadVaultData();
    final photosDirPath = await _storageService.getEffectiveStoragePath();

    final archive = Archive();

    // 1. 写入最新规范化元数据 vault_metadata.json
    final metadataPayload = jsonEncode({
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'rolls': snapshot.rolls.map((r) => r.toJson()).toList(),
      'cameras': snapshot.cameras.map((c) => c.toJson()).toList(),
    });
    final metadataBytes = utf8.encode(metadataPayload);
    archive.addFile(
      ArchiveFile(StorageService.metadataFileName, metadataBytes.length, metadataBytes),
    );

    final addedZipPaths = <String>{};
    int photoFileCount = 0;

    // 2. 递归打包当前生效底片目录下的全部照片文件 -> photos/<relPosixPath>
    final photosDir = Directory(photosDirPath);
    if (await photosDir.exists()) {
      await for (final entity in photosDir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final baseName = p.basename(entity.path);
        // 跳过临时/元数据文件，避免重复打包
        if (baseName == StorageService.metadataFileName ||
            baseName == '${StorageService.metadataFileName}.tmp' ||
            baseName == '${StorageService.metadataFileName}.bak' ||
            baseName.startsWith('.')) {
          continue;
        }
        final relPath = p.relative(entity.path, from: photosDirPath);
        final posixRel = p.posix.joinAll(p.split(relPath));
        final zipEntryPath = 'photos/$posixRel';
        if (addedZipPaths.contains(zipEntryPath)) continue;

        final fileBytes = await entity.readAsBytes();
        archive.addFile(ArchiveFile(zipEntryPath, fileBytes.length, fileBytes));
        addedZipPaths.add(zipEntryPath);
        photoFileCount++;
      }
    }

    // 3. 兜底：若存在仍指向旧目录或外部目录的已引用底片文件，一并归档进 photos/<rollId>/<fileName>
    for (final roll in snapshot.rolls) {
      for (final photo in roll.photos) {
        if (photo.filePath.trim().isEmpty) continue;
        final fileName = p.basename(photo.filePath);
        final zipEntryPath = 'photos/${roll.id}/$fileName';
        if (addedZipPaths.contains(zipEntryPath)) continue;

        final file = File(photo.filePath);
        if (await file.exists()) {
          final fileBytes = await file.readAsBytes();
          archive.addFile(ArchiveFile(zipEntryPath, fileBytes.length, fileBytes));
          addedZipPaths.add(zipEntryPath);
          photoFileCount++;
        }
      }
    }

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw const VaultBackupException('生成 ZIP 备份压缩包失败');
    }

    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return VaultBackupExportResult(
      zipBytes: Uint8List.fromList(encoded),
      suggestedFileName: 'FilmVault_Backup_$timestamp.zip',
      rollCount: snapshot.rolls.length,
      cameraCount: snapshot.cameras.length,
      photoFileCount: photoFileCount,
    );
  }

  /// 校验 ZIP 路径安全性，防止 Zip-Slip 目录穿越攻击
  List<String> _safeRelativeSegments(String rawZipPath) {
    final normalized = rawZipPath.replaceAll('\\', '/').trim();
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        RegExp(r'^[A-Za-z]:').hasMatch(normalized)) {
      throw VaultBackupException('备份包包含非法绝对路径: $rawZipPath');
    }
    final segments = normalized.split('/').where((s) => s.isNotEmpty && s != '.').toList();
    if (segments.any((s) => s == '..')) {
      throw VaultBackupException('备份包包含不安全的越权路径: $rawZipPath');
    }
    return segments;
  }

  /// 读取并校验 ZIP 备份包，覆盖还原当前底片库并自动重映射跨设备照片路径
  Future<VaultBackupRestoreResult> restoreBackupFromBytes(Uint8List zipBytes) async {
    if (kIsWeb) {
      throw const VaultBackupException('Web 浏览器环境暂不支持从 ZIP 物理恢复，请在移动端或桌面端操作');
    }
    if (zipBytes.isEmpty) {
      throw const VaultBackupException('所选备份文件为空');
    }

    // 1. 完整解析与校验（在修改任何本地数据前完成，失败则零影响）
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw VaultBackupException('备份文件已损坏或不是有效的 ZIP 压缩包', e);
    }

    ArchiveFile? metadataEntry;
    final photoEntries = <({List<String> relSegments, ArchiveFile file})>[];

    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final rawName = entry.name.replaceAll('\\', '/');
      if (rawName.startsWith('__MACOSX/') || p.posix.basename(rawName).startsWith('._')) {
        continue;
      }

      final segments = _safeRelativeSegments(rawName);
      if (segments.isEmpty) continue;

      if (segments.length == 1 && segments.first == StorageService.metadataFileName) {
        metadataEntry = entry;
      } else if (segments.length >= 2 && segments.first == 'photos') {
        photoEntries.add((relSegments: segments.sublist(1), file: entry));
      }
    }

    if (metadataEntry == null) {
      throw const VaultBackupException('备份包缺少核心档案文件 vault_metadata.json，无法恢复');
    }

    final List<FilmRoll> parsedRolls;
    final List<UserCamera> parsedCameras;
    try {
      final rawBytes = metadataEntry.content as List<int>;
      final content = utf8.decode(rawBytes);
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('根节点不是有效的 JSON 对象');
      }
      final rawRolls = decoded['rolls'];
      final rawCameras = decoded['cameras'];
      if (rawRolls is! List || rawCameras is! List) {
        throw const FormatException('缺少 rolls 或 cameras 数据列表');
      }
      parsedRolls = rawRolls
          .map((item) => FilmRoll.fromJson(item as Map<String, dynamic>))
          .toList();
      parsedCameras = rawCameras
          .map((item) => UserCamera.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw VaultBackupException('备份包内的档案元数据格式损坏，已取消恢复: $e', e);
    }

    // 2. 校验通过：清理当前 photos 目录中旧照片并解压恢复新照片
    final targetPhotosDirPath = await _storageService.getEffectiveStoragePath();
    final targetPhotosDir = Directory(targetPhotosDirPath);
    if (!await targetPhotosDir.exists()) {
      await targetPhotosDir.create(recursive: true);
    } else {
      await for (final entity in targetPhotosDir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        // 保护同级可能存在的元数据文件（如 custom 模式下 photos 与 metadata 同目录）
        if (name == StorageService.metadataFileName ||
            name == '${StorageService.metadataFileName}.tmp' ||
            name == '${StorageService.metadataFileName}.bak') {
          continue;
        }
        await entity.delete(recursive: true);
      }
    }

    // 记录解压出来的相对路径 -> 本机真实路径，便于跨设备自动重映射
    final extractedByRelPosix = <String, String>{};
    final extractedByFileName = <String, String>{};
    int restoredPhotoFiles = 0;

    for (final item in photoEntries) {
      final destPath = p.normalize(p.joinAll([targetPhotosDirPath, ...item.relSegments]));
      if (!p.isWithin(p.normalize(targetPhotosDirPath), destPath)) {
        throw VaultBackupException('解压目标路径越权: ${item.file.name}');
      }
      final outFile = File(destPath);
      await outFile.parent.create(recursive: true);
      final bytes = item.file.content as List<int>;
      await outFile.writeAsBytes(bytes, flush: true);

      final relPosix = p.posix.joinAll(item.relSegments);
      extractedByRelPosix[relPosix] = destPath;
      extractedByFileName[item.relSegments.last] = destPath;
      restoredPhotoFiles++;
    }

    // 3. 将恢复后的照片路径与封面路径重映射到本机新的 photos 目录
    final remappedRolls = <FilmRoll>[];
    for (final roll in parsedRolls) {
      final remappedPhotos = <FilmPhoto>[];
      String? remappedCover = roll.coverPhotoPath;

      for (final photo in roll.photos) {
        final fileName = _extractFileNameCrossPlatform(photo.filePath);
        final preferredKey = '${roll.id}/$fileName';
        final resolvedPath = extractedByRelPosix[preferredKey] ??
            extractedByFileName[fileName] ??
            photo.filePath;
        remappedPhotos.add(photo.copyWith(filePath: resolvedPath));

        if (roll.coverPhotoPath != null && roll.coverPhotoPath == photo.filePath) {
          remappedCover = resolvedPath;
        }
      }

      if (remappedCover != null &&
          remappedCover.isNotEmpty &&
          !await File(remappedCover).exists()) {
        final coverName = _extractFileNameCrossPlatform(remappedCover);
        final preferredKey = '${roll.id}/$coverName';
        remappedCover = extractedByRelPosix[preferredKey] ??
            extractedByFileName[coverName] ??
            (remappedPhotos.isNotEmpty ? remappedPhotos.first.filePath : null);
      }

      remappedRolls.add(roll.copyWith(
        photos: remappedPhotos,
        coverPhotoPath: remappedCover,
        clearCoverPhotoPath: remappedCover == null,
      ));
    }

    // 4. 原子写入恢复后的 vault_metadata.json
    await _storageService.saveVaultData(
      rolls: remappedRolls,
      cameras: parsedCameras,
    );

    return VaultBackupRestoreResult(
      rollCount: remappedRolls.length,
      cameraCount: parsedCameras.length,
      photoFileCount: restoredPhotoFiles,
    );
  }

  /// 兼容 Windows 反斜杠与 POSIX 正斜杠的文件名提取（确保跨平台恢复准确匹配）
  String _extractFileNameCrossPlatform(String rawPath) {
    final normalized = rawPath.replaceAll('\\', '/');
    return p.posix.basename(normalized);
  }
}
