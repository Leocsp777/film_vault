import 'dart:convert';
import 'dart:io' show Directory, File, FileSystemEntity, FileSystemEntityType;
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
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

/// 恢复流程阶段名，供 [VaultBackupService.onRestorePhase] 测试钩子注入故障
class VaultBackupRestorePhases {
  static const String extractEntry = 'extractEntry';
  static const String afterExtract = 'afterExtract';
  static const String beforeSwitch = 'beforeSwitch';
  static const String afterMoveOld = 'afterMoveOld';
  static const String afterMoveNew = 'afterMoveNew';
  static const String beforeSaveMetadata = 'beforeSaveMetadata';
}

typedef VaultBackupRestorePhaseHook = Future<void> Function(String phase);

class VaultBackupExportResult {
  final String zipFilePath;
  final String suggestedFileName;
  final int rollCount;
  final int cameraCount;
  final int photoFileCount;

  const VaultBackupExportResult({
    required this.zipFilePath,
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

class _BackupPhotoEntry {
  final List<String> relSegments;
  final ArchiveFile entry;

  const _BackupPhotoEntry({
    required this.relSegments,
    required this.entry,
  });
}

/// 全库 ZIP 流式备份与校验恢复服务：
/// - 导出：ZipFileEncoder 逐张流式写盘到 `.zip.tmp` 后原子替换目标文件；
/// - 恢复：InputFileStream + ZipDecoder 流式解压到同级暂存目录，校验通过后原子切换并支持失败回滚；
/// - 同时兼容「独立 photos 子目录」与「custom 同目录」两种目录布局。
class VaultBackupService {
  /// 独立 photos 布局的暂存/回滚目录前缀（与 photos 同级）
  static const String restoreTempDirPrefix = 'photos_restore_tmp_';
  static const String restoreOldDirPrefix = 'photos_old_';

  /// custom 同目录布局的暂存/回滚隐藏目录前缀（位于 custom 根目录内）
  static const String sameDirStagingPrefix = '.film_vault_restore_stage_';
  static const String sameDirRollbackPrefix = '.film_vault_restore_rollback_';

  final StorageService _storageService;

  /// 仅用于自动化测试的恢复阶段钩子：在对应阶段抛出异常可验证回滚完整性
  final VaultBackupRestorePhaseHook? onRestorePhase;

  const VaultBackupService({
    required StorageService storageService,
    this.onRestorePhase,
  }) : _storageService = storageService;

  /// 生成跨平台文件名安全的建议备份文件名
  static String suggestBackupFileName([DateTime? now]) {
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(now ?? DateTime.now());
    return 'FilmVault_Backup_$timestamp.zip';
  }

  // ---------------------------------------------------------------------------
  // 导出
  // ---------------------------------------------------------------------------

  /// 将当前底片库的元数据（vault_metadata.json）和 photos/ 目录流式打包到 [targetPath]。
  /// 全程逐张流式写入临时 `.zip.tmp`，成功后原子替换目标文件，不在内存中拼装整包字节。
  Future<VaultBackupExportResult> createBackupArchiveToFile(String targetPath) async {
    if (kIsWeb) {
      throw const VaultBackupException('Web 浏览器环境暂不支持物理目录 ZIP 打包，请在移动端或桌面端使用全库备份功能');
    }

    final trimmedTarget = targetPath.trim();
    if (trimmedTarget.isEmpty) {
      throw const VaultBackupException('导出备份的目标路径不能为空');
    }

    final snapshot = await _storageService.loadVaultData();
    final photosDirPath = p.normalize(await _storageService.getEffectiveStoragePath());
    final photosDir = Directory(photosDirPath);

    // 1. 先扫描待打包照片清单（在创建临时 zip 之前完成，避免把导出临时文件自身扫进备份）
    final filesToArchive = <({File file, String zipEntryPath})>[];
    final addedZipPaths = <String>{};
    final addedSourcePaths = <String>{};

    if (await photosDir.exists()) {
      await for (final entity in photosDir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final relPath = p.relative(entity.path, from: photosDirPath);
        final relSegments = p.split(relPath);
        if (_shouldSkipPhotoRelativeSegments(relSegments)) continue;
        final posixRel = p.posix.joinAll(relSegments);
        final zipEntryPath = 'photos/$posixRel';
        if (!addedZipPaths.add(zipEntryPath)) continue;
        addedSourcePaths.add(p.normalize(entity.path));
        filesToArchive.add((file: entity, zipEntryPath: zipEntryPath));
      }
    }

    // 2. 兜底：仍指向旧目录或外部目录的已引用底片文件，一并归档进 photos/<rollId>/<fileName>
    for (final roll in snapshot.rolls) {
      for (final photo in roll.photos) {
        if (photo.filePath.trim().isEmpty) continue;
        final fileName = _extractFileNameCrossPlatform(photo.filePath);
        if (fileName.isEmpty) continue;
        final zipEntryPath = 'photos/${roll.id}/$fileName';
        if (addedZipPaths.contains(zipEntryPath)) continue;
        final file = File(photo.filePath);
        if (!await file.exists()) continue;
        if (!addedSourcePaths.add(p.normalize(file.path))) continue;
        addedZipPaths.add(zipEntryPath);
        filesToArchive.add((file: file, zipEntryPath: zipEntryPath));
      }
    }

    // 3. 元数据（仅文本进内存，体积很小）
    final metadataPayload = jsonEncode({
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'rolls': snapshot.rolls.map((r) => r.toJson()).toList(),
      'cameras': snapshot.cameras.map((c) => c.toJson()).toList(),
    });
    final metadataBytes = utf8.encode(metadataPayload);

    final targetFile = File(trimmedTarget);
    final parentDir = targetFile.parent;
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }
    final tempFile = File('$trimmedTarget.tmp');
    if (await tempFile.exists()) {
      await tempFile.delete();
    }

    final encoder = ZipFileEncoder();
    var encoderClosed = false;
    try {
      encoder.create(tempFile.path);
      encoder.addArchiveFile(
        ArchiveFile.bytes(StorageService.metadataFileName, metadataBytes),
      );
      for (final item in filesToArchive) {
        // 照片本身已是压缩格式，store 模式直写文件，避免逐张在内存中缓冲压缩输出
        await encoder.addFile(item.file, item.zipEntryPath, ZipFileEncoder.store);
      }
      await encoder.close();
      encoderClosed = true;

      await _replaceTargetFile(tempFile: tempFile, targetFile: targetFile);
    } catch (e) {
      if (e is VaultBackupException) rethrow;
      throw VaultBackupException('生成 ZIP 备份压缩包失败：$e', e);
    } finally {
      if (!encoderClosed) {
        try {
          await encoder.close();
        } catch (e) {
          debugPrint('Failed to close backup encoder cleanly: $e');
        }
      }
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (e) {
          debugPrint('Failed to clean temp export zip ${tempFile.path}: $e');
        }
      }
    }

    return VaultBackupExportResult(
      zipFilePath: targetFile.path,
      suggestedFileName: p.basename(targetFile.path),
      rollCount: snapshot.rolls.length,
      cameraCount: snapshot.cameras.length,
      photoFileCount: filesToArchive.length,
    );
  }

  /// 用临时文件原子替换导出目标；Windows 无法 rename 覆盖已存在文件时先移至 .old，失败则还原
  Future<void> _replaceTargetFile({
    required File tempFile,
    required File targetFile,
  }) async {
    if (!await targetFile.exists()) {
      await tempFile.rename(targetFile.path);
      return;
    }
    final oldFile = File('${targetFile.path}.old');
    if (await oldFile.exists()) {
      await oldFile.delete();
    }
    await targetFile.rename(oldFile.path);
    try {
      await tempFile.rename(targetFile.path);
    } catch (e) {
      if (await oldFile.exists()) {
        await oldFile.rename(targetFile.path);
      }
      rethrow;
    }
    try {
      await oldFile.delete();
    } catch (e) {
      debugPrint('Failed to delete old export backup ${oldFile.path}: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 恢复
  // ---------------------------------------------------------------------------

  /// 从 [zipFilePath] 流式读取并校验备份包，解压到同级暂存目录后原子切换恢复全库。
  /// 任一步骤失败都会回滚照片并清理暂存目录，保证原有照片与元数据不被破坏。
  Future<VaultBackupRestoreResult> restoreBackupFromFile(String zipFilePath) async {
    if (kIsWeb) {
      throw const VaultBackupException('Web 浏览器环境暂不支持从 ZIP 物理恢复，请在移动端或桌面端操作');
    }

    final trimmedZipPath = zipFilePath.trim();
    if (trimmedZipPath.isEmpty) {
      throw const VaultBackupException('备份文件路径不能为空');
    }
    final zipFile = File(trimmedZipPath);
    if (!await zipFile.exists()) {
      throw const VaultBackupException('所选备份文件不存在或无法访问');
    }
    if (await zipFile.length() == 0) {
      throw const VaultBackupException('所选备份文件为空');
    }

    final photosDirPath = p.normalize(await _storageService.getEffectiveStoragePath());
    final vaultRootPath = p.normalize(await _storageService.getEffectiveVaultRootPath());
    final isSameDirectoryLayout = p.equals(photosDirPath, vaultRootPath);

    InputFileStream? inputStream;
    String? stagingPath;
    try {
      // 1. 流式打开 ZIP 并解析中央目录（仅条目元数据进内存，照片内容按需流式解压）
      final Archive archive;
      try {
        inputStream = InputFileStream(zipFile.path);
        archive = ZipDecoder().decodeStream(inputStream, verify: true);
      } catch (e) {
        throw VaultBackupException('备份文件已损坏或不是有效的 ZIP 压缩包', e);
      }

      ArchiveFile? metadataEntry;
      final photoEntries = <_BackupPhotoEntry>[];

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
          final relSegments = segments.sublist(1);
          if (_shouldSkipPhotoRelativeSegments(relSegments)) continue;
          photoEntries.add(_BackupPhotoEntry(relSegments: relSegments, entry: entry));
        }
      }

      if (metadataEntry == null) {
        throw const VaultBackupException('备份包缺少核心档案文件 vault_metadata.json，无法恢复');
      }

      // 2. 校验元数据与全部解压目标路径（在任何磁盘修改前完成）
      final List<FilmRoll> parsedRolls;
      final List<UserCamera> parsedCameras;
      try {
        final rawBytes = metadataEntry.readBytes();
        if (rawBytes == null || rawBytes.isEmpty) {
          throw const FormatException('vault_metadata.json 内容为空');
        }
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
        if (e is VaultBackupException) rethrow;
        throw VaultBackupException('备份包内的档案元数据格式损坏，已取消恢复: $e', e);
      }

      for (final item in photoEntries) {
        final destPath = p.normalize(p.joinAll([photosDirPath, ...item.relSegments]));
        if (!p.isWithin(photosDirPath, destPath)) {
          throw VaultBackupException('解压目标路径越权: ${item.entry.name}');
        }
      }

      // 3. 创建同级暂存目录与回滚目录
      final parentDirPath = isSameDirectoryLayout ? vaultRootPath : p.dirname(photosDirPath);
      final parentDir = Directory(parentDirPath);
      if (!await parentDir.exists()) {
        await parentDir.create(recursive: true);
      }
      final timestamp = _formatTimestamp(DateTime.now().toUtc());
      stagingPath = await _uniquePath(
        isSameDirectoryLayout
            ? p.join(vaultRootPath, '$sameDirStagingPrefix$timestamp')
            : p.join(parentDirPath, '$restoreTempDirPrefix$timestamp'),
      );
      final rollbackPath = await _uniquePath(
        isSameDirectoryLayout
            ? p.join(vaultRootPath, '$sameDirRollbackPrefix$timestamp')
            : p.join(parentDirPath, '$restoreOldDirPrefix$timestamp'),
      );
      await Directory(stagingPath).create(recursive: true);

      // 4. 流式解压全部照片到暂存目录（失败只清理暂存目录，原数据零改动）
      var restoredPhotoFiles = 0;
      for (final item in photoEntries) {
        final destPath = p.normalize(p.joinAll([stagingPath, ...item.relSegments]));
        if (!p.isWithin(stagingPath, destPath)) {
          throw VaultBackupException('暂存解压路径越权: ${item.entry.name}');
        }
        final outFile = File(destPath);
        await outFile.parent.create(recursive: true);
        OutputFileStream? outStream;
        try {
          outStream = OutputFileStream(destPath);
          item.entry.writeContent(outStream);
        } finally {
          await outStream?.close();
        }
        restoredPhotoFiles++;
        await _notifyPhase(VaultBackupRestorePhases.extractEntry);
      }
      await _notifyPhase(VaultBackupRestorePhases.afterExtract);

      // 5. 计算跨设备路径重映射（切换前存在性校验以暂存目录为准）
      final extractedByRelPosix = <String, String>{};
      final extractedByFileName = <String, String>{};
      for (final item in photoEntries) {
        final finalPath = p.normalize(p.joinAll([photosDirPath, ...item.relSegments]));
        extractedByRelPosix[p.posix.joinAll(item.relSegments)] = finalPath;
        extractedByFileName[item.relSegments.last] = finalPath;
      }

      Future<bool> existsAfterSwitch(String finalPath) async {
        final normalized = p.normalize(finalPath);
        if (p.isWithin(photosDirPath, normalized)) {
          final rel = p.relative(normalized, from: photosDirPath);
          return File(p.join(stagingPath!, rel)).exists();
        }
        return File(normalized).exists();
      }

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
            !await existsAfterSwitch(remappedCover)) {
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

      // 6. 原子切换（失败自动回滚）
      await _notifyPhase(VaultBackupRestorePhases.beforeSwitch);
      if (isSameDirectoryLayout) {
        await _switchSameDirectoryLayout(
          vaultRootPath: vaultRootPath,
          stagingPath: stagingPath,
          rollbackPath: rollbackPath,
          remappedRolls: remappedRolls,
          parsedCameras: parsedCameras,
        );
      } else {
        await _switchSeparatePhotosLayout(
          photosDirPath: photosDirPath,
          stagingPath: stagingPath,
          rollbackPath: rollbackPath,
          vaultRootPath: vaultRootPath,
          remappedRolls: remappedRolls,
          parsedCameras: parsedCameras,
        );
      }

      return VaultBackupRestoreResult(
        rollCount: remappedRolls.length,
        cameraCount: parsedCameras.length,
        photoFileCount: restoredPhotoFiles,
      );
    } catch (e) {
      if (e is VaultBackupException) rethrow;
      throw VaultBackupException('恢复备份失败：$e', e);
    } finally {
      try {
        await inputStream?.close();
      } catch (e) {
        debugPrint('Failed to close backup zip stream: $e');
      }
      if (stagingPath != null) {
        try {
          final stagingDir = Directory(stagingPath);
          if (await stagingDir.exists()) {
            await stagingDir.delete(recursive: true);
          }
        } catch (e) {
          debugPrint('Failed to clean restore staging dir $stagingPath: $e');
        }
      }
    }
  }

  /// 独立 photos 子目录布局（default / portable）：整目录 swap + 失败回滚
  Future<void> _switchSeparatePhotosLayout({
    required String photosDirPath,
    required String stagingPath,
    required String rollbackPath,
    required String vaultRootPath,
    required List<FilmRoll> remappedRolls,
    required List<UserCamera> parsedCameras,
  }) async {
    final targetDir = Directory(photosDirPath);
    final rollbackDir = Directory(rollbackPath);
    bool movedOldToRollback = false;
    bool movedStagingToTarget = false;

    try {
      if (await targetDir.exists()) {
        if (await rollbackDir.exists()) {
          await rollbackDir.delete(recursive: true);
        }
        await targetDir.rename(rollbackPath);
        movedOldToRollback = true;
      }
      await _notifyPhase(VaultBackupRestorePhases.afterMoveOld);

      await Directory(stagingPath).rename(photosDirPath);
      movedStagingToTarget = true;
      await _notifyPhase(VaultBackupRestorePhases.afterMoveNew);

      await _notifyPhase(VaultBackupRestorePhases.beforeSaveMetadata);
      await _storageService.saveVaultData(
        rolls: remappedRolls,
        cameras: parsedCameras,
        targetVaultRoot: vaultRootPath,
      );
    } catch (e) {
      // 回滚：新照片目录退回暂存位，旧照片目录复位
      try {
        if (movedStagingToTarget && await Directory(photosDirPath).exists()) {
          await Directory(photosDirPath).rename(stagingPath);
        }
        if (movedOldToRollback && await rollbackDir.exists()) {
          await rollbackDir.rename(photosDirPath);
        }
      } catch (rollbackError) {
        debugPrint(
          'Rollback failed for photos directory: $rollbackError (old photos preserved at $rollbackPath)',
        );
      }
      if (e is VaultBackupException) rethrow;
      throw VaultBackupException('切换恢复照片目录失败，已回滚原数据：$e', e);
    }

    // 恢复成功后清理旧照片回滚目录（失败仅记录日志，不回滚已完成的恢复）
    if (await rollbackDir.exists()) {
      try {
        await rollbackDir.delete(recursive: true);
      } catch (e) {
        debugPrint('Failed to clean old photos rollback dir $rollbackPath: $e');
      }
    }
  }

  /// custom 同目录布局（photos 目录即元数据根目录）：
  /// 绝不 rename 根目录本身，仅暂存移出/移入照片条目，元数据与多世代 .bak 全程不动。
  Future<void> _switchSameDirectoryLayout({
    required String vaultRootPath,
    required String stagingPath,
    required String rollbackPath,
    required List<FilmRoll> remappedRolls,
    required List<UserCamera> parsedCameras,
  }) async {
    final rootDir = Directory(vaultRootPath);
    final rollbackDir = Directory(rollbackPath);
    final movedOutNames = <String>[];
    final movedInNames = <String>[];

    try {
      await rollbackDir.create(recursive: true);

      // 1. 将原有照片条目移入回滚目录（严格跳过元数据、多世代备份与临时目录）
      final existingEntries = await rootDir.list(followLinks: false).toList();
      for (final entity in existingEntries) {
        final name = p.basename(entity.path);
        if (_isReservedVaultBaseName(name) || _isTempOrBackupDirName(name)) {
          continue;
        }
        await _moveEntity(entity.path, p.join(rollbackPath, name));
        movedOutNames.add(name);
      }
      await _notifyPhase(VaultBackupRestorePhases.afterMoveOld);

      // 2. 将暂存目录中的新照片条目移入根目录
      final stagedEntries = await Directory(stagingPath).list(followLinks: false).toList();
      for (final entity in stagedEntries) {
        final name = p.basename(entity.path);
        await _moveEntity(entity.path, p.join(vaultRootPath, name));
        movedInNames.add(name);
      }
      await _notifyPhase(VaultBackupRestorePhases.afterMoveNew);

      await _notifyPhase(VaultBackupRestorePhases.beforeSaveMetadata);
      await _storageService.saveVaultData(
        rolls: remappedRolls,
        cameras: parsedCameras,
        targetVaultRoot: vaultRootPath,
      );
    } catch (e) {
      // 回滚：新移入条目退回暂存目录，旧条目从回滚目录完整移回
      try {
        for (final name in movedInNames.reversed) {
          final newEntryPath = p.join(vaultRootPath, name);
          if (await _pathType(newEntryPath) == FileSystemEntityType.notFound) continue;
          final stagingTarget = p.join(stagingPath, name);
          if (await _pathType(stagingTarget) == FileSystemEntityType.notFound) {
            await _moveEntity(newEntryPath, stagingTarget);
          } else {
            await _deleteEntity(newEntryPath);
          }
        }
        for (final name in movedOutNames.reversed) {
          final rollbackEntryPath = p.join(rollbackPath, name);
          if (await _pathType(rollbackEntryPath) == FileSystemEntityType.notFound) continue;
          await _moveEntity(rollbackEntryPath, p.join(vaultRootPath, name));
        }
        // 全部旧条目复位后回滚目录应为空，及时清理避免残留
        if (await rollbackDir.exists() && await rollbackDir.list().isEmpty) {
          await rollbackDir.delete();
        }
      } catch (rollbackError) {
        debugPrint(
          'Rollback failed for same-directory custom vault: $rollbackError (old entries preserved at $rollbackPath)',
        );
      }
      if (e is VaultBackupException) rethrow;
      throw VaultBackupException('切换恢复同目录底片库失败，已回滚原数据：$e', e);
    }

    // 恢复成功后清理回滚目录与暂存目录
    try {
      if (await rollbackDir.exists()) {
        await rollbackDir.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('Failed to clean same-dir rollback dir $rollbackPath: $e');
    }
    try {
      final stagingDir = Directory(stagingPath);
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('Failed to clean same-dir staging dir $stagingPath: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 工具函数
  // ---------------------------------------------------------------------------

  Future<void> _notifyPhase(String phase) async {
    final hook = onRestorePhase;
    if (hook != null) {
      await hook(phase);
    }
  }

  /// 校验 ZIP 路径安全性，防止 Zip-Slip 目录穿越攻击
  List<String> _safeRelativeSegments(String rawZipPath) {
    final normalized = rawZipPath.replaceAll('\\', '/').trim();
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        RegExp(r'^[A-Za-z]:').hasMatch(normalized) ||
        normalized.contains('\u0000')) {
      throw VaultBackupException('备份包包含非法绝对路径: $rawZipPath');
    }
    final segments = normalized.split('/').where((s) => s.isNotEmpty && s != '.').toList();
    if (segments.any((s) => s == '..')) {
      throw VaultBackupException('备份包包含不安全的越权路径: $rawZipPath');
    }
    return segments;
  }

  /// 元数据及其多世代备份文件（vault_metadata.json / .tmp / .bak / vault_metadata.bak.*.json）
  static bool _isReservedVaultBaseName(String baseName) {
    return baseName.startsWith('vault_metadata.');
  }

  /// 恢复/导出过程创建的临时目录前缀
  static bool _isTempOrBackupDirName(String name) {
    return name.startsWith(restoreTempDirPrefix) ||
        name.startsWith(restoreOldDirPrefix) ||
        name.startsWith(sameDirStagingPrefix) ||
        name.startsWith(sameDirRollbackPrefix) ||
        name.startsWith('.film_vault_restore_');
  }

  /// 扫描照片目录或 ZIP 条目时统一过滤：隐藏项、元数据/多世代备份、恢复临时目录、临时文件
  static bool _shouldSkipPhotoRelativeSegments(List<String> segments) {
    if (segments.isEmpty) return true;
    if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) return true;
    if (_isTempOrBackupDirName(segments.first)) return true;
    if (segments.any((s) => s.startsWith('.'))) return true;
    final last = segments.last;
    if (_isReservedVaultBaseName(last)) return true;
    if (last.endsWith('.tmp')) return true;
    return false;
  }

  Future<FileSystemEntityType> _pathType(String path) {
    return FileSystemEntity.type(path, followLinks: false);
  }

  Future<void> _moveEntity(String fromPath, String toPath) async {
    final type = await _pathType(fromPath);
    if (type == FileSystemEntityType.directory) {
      await Directory(fromPath).rename(toPath);
    } else {
      await File(fromPath).rename(toPath);
    }
  }

  Future<void> _deleteEntity(String path) async {
    final type = await _pathType(path);
    if (type == FileSystemEntityType.directory) {
      await Directory(path).delete(recursive: true);
    } else if (type != FileSystemEntityType.notFound) {
      await File(path).delete();
    }
  }

  Future<String> _uniquePath(String basePath) async {
    if (await _pathType(basePath) == FileSystemEntityType.notFound) {
      return basePath;
    }
    var suffix = 1;
    while (true) {
      final candidate = '${basePath}_$suffix';
      if (await _pathType(candidate) == FileSystemEntityType.notFound) {
        return candidate;
      }
      suffix++;
    }
  }

  /// 生成跨平台文件名安全的 UTC 时间戳：yyyyMMdd_HHmmss_SSS
  static String _formatTimestamp(DateTime utc) {
    String two(int value) => value.toString().padLeft(2, '0');
    String three(int value) => value.toString().padLeft(3, '0');
    return '${utc.year.toString().padLeft(4, '0')}${two(utc.month)}${two(utc.day)}'
        '_${two(utc.hour)}${two(utc.minute)}${two(utc.second)}'
        '_${three(utc.millisecond)}';
  }

  /// 兼容 Windows 反斜杠与 POSIX 正斜杠的文件名提取（确保跨平台恢复准确匹配）
  String _extractFileNameCrossPlatform(String rawPath) {
    final normalized = rawPath.replaceAll('\\', '/');
    return p.posix.basename(normalized);
  }
}
