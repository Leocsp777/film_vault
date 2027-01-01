import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:film_vault/models/film_roll.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/services/vault_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// 构造一份旧版（三态时代）胶卷 JSON，允许注入任意历史 status 值。
Map<String, dynamic> _legacyRollJson({
  String id = 'r_legacy',
  Object? status = 'archived',
  String filmStock = 'Kodak Vision3 200T (5213)',
}) {
  final ts = DateTime(2026, 8, 4, 10, 30).toIso8601String();
  return <String, dynamic>{
    'id': id,
    'filmStock': filmStock,
    'formatId': '135_full',
    'startDate': ts,
    'endLocation': '上海',
    'cameraId': null,
    'cameraModel': 'AL-1',
    'scanner': 'Noritsu HS-1800',
    'filmLab': '白塔暗房',
    'notes': '历史归档数据',
    'status': status,
    'coverPhotoPath': null,
    'createdAt': ts,
    'updatedAt': ts,
    'photos': <dynamic>[],
  };
}

void main() {
  group('方案 A：RollStatus 两态收敛', () {
    test('枚举仅保留 shooting / developed，彻底移除 archived', () {
      expect(RollStatus.values, [RollStatus.shooting, RollStatus.developed]);
      expect(
        RollStatus.values.map((s) => s.name).toList(),
        ['shooting', 'developed'],
      );
      expect(RollStatus.shooting.label, '拍摄中');
      expect(RollStatus.developed.label, '已冲洗');
      expect(
        RollStatus.values.any((s) => s.label == '已归档'),
        isFalse,
      );
    });

    test('两态互切：shooting ↔ developed', () {
      expect(RollStatus.shooting.toggled, RollStatus.developed);
      expect(RollStatus.developed.toggled, RollStatus.shooting);
      expect(
        RollStatus.developed.toggled.toggled,
        RollStatus.developed,
      );
    });
  });

  group('历史 JSON 反序列化无损迁移', () {
    test('status=archived（含大小写 / 空白变体）一律无损转为 developed', () {
      for (final legacy in const [
        'archived',
        'ARCHIVED',
        'Archived',
        ' aRcHiVeD ',
        '\tarchived\n',
      ]) {
        final roll = FilmRoll.fromJson(_legacyRollJson(status: legacy));

        // 无损迁移：状态归一为已冲洗，其余字段完整保留
        expect(roll.status, RollStatus.developed, reason: 'legacy=$legacy');
        expect(roll.status.label, '已冲洗');
        expect(roll.id, 'r_legacy');
        expect(roll.filmStock, 'Kodak Vision3 200T (5213)');
        expect(roll.endLocation, '上海');
        expect(roll.cameraModel, 'AL-1');
        expect(roll.scanner, 'Noritsu HS-1800');
        expect(roll.filmLab, '白塔暗房');
        expect(roll.notes, '历史归档数据');
        expect(roll.photos, isEmpty);

        // 再次保存写为 developed，且二次加载保持 developed（幂等）
        final saved = roll.toJson();
        expect(saved['status'], 'developed', reason: 'legacy=$legacy');
        expect(FilmRoll.fromJson(saved).status, RollStatus.developed);
      }
    });

    test('shooting / developed 保持原值，未知或缺失值回退 shooting', () {
      expect(
        FilmRoll.fromJson(_legacyRollJson(status: 'shooting')).status,
        RollStatus.shooting,
      );
      expect(
        FilmRoll.fromJson(_legacyRollJson(status: 'developed')).status,
        RollStatus.developed,
      );
      expect(
        FilmRoll.fromJson(_legacyRollJson(status: 'unknown_future_value')).status,
        RollStatus.shooting,
      );
      final missing = _legacyRollJson()..remove('status');
      expect(FilmRoll.fromJson(missing).status, RollStatus.shooting);
      final nullStatus = _legacyRollJson(status: null);
      expect(FilmRoll.fromJson(nullStatus).status, RollStatus.shooting);
    });
  });

  group('本地元数据与备份文件加载迁移', () {
    late Directory tempRoot;
    late StorageService storageService;
    late String rootDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempRoot = await Directory.systemTemp.createTemp('film_vault_status_migration_');
      storageService = StorageService(
        overrideDefaultRootDir: p.join(tempRoot.path, 'default_vault'),
        overridePortableRootDir: p.join(tempRoot.path, 'portable_vault'),
        overrideSupportsDesktopStorage: true,
      );
      rootDir = await storageService.getDefaultVaultRootPath();
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('vault_metadata.json 含 archived 历史胶卷：加载无损转为 developed，再次保存写回 developed',
        () async {
      await Directory(rootDir).create(recursive: true);
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));
      await metaFile.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'updatedAt': DateTime(2026, 8, 4).toIso8601String(),
          'rolls': [
            _legacyRollJson(id: 'r_archived_lower', status: 'archived'),
            _legacyRollJson(id: 'r_archived_upper', status: 'ARCHIVED'),
            _legacyRollJson(
              id: 'r_archived_mixed',
              status: ' aRcHiVeD ',
              filmStock: 'Amber 400',
            ),
            _legacyRollJson(
              id: 'r_shooting',
              status: 'shooting',
              filmStock: 'Kodak Gold 200',
            ),
          ],
          'cameras': <dynamic>[],
        }),
        flush: true,
      );

      // 1. 首次加载：archived 历史数据自动无损转为 developed
      final snapshot = await storageService.loadVaultData();
      final byId = {for (final r in snapshot.rolls) r.id: r};
      expect(snapshot.rolls.length, 4);
      expect(byId['r_archived_lower']!.status, RollStatus.developed);
      expect(byId['r_archived_upper']!.status, RollStatus.developed);
      expect(byId['r_archived_mixed']!.status, RollStatus.developed);
      expect(byId['r_archived_mixed']!.filmStock, 'Amber 400');
      expect(byId['r_shooting']!.status, RollStatus.shooting);

      // 2. 再次保存：落盘 JSON 一律写为两态枚举名 developed，不再出现 archived
      await storageService.saveRolls(snapshot.rolls);
      final savedJson =
          jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
      final savedRolls = (savedJson['rolls'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final savedById = {for (final r in savedRolls) r['id'] as String: r};
      expect(savedById['r_archived_lower']!['status'], 'developed');
      expect(savedById['r_archived_upper']!['status'], 'developed');
      expect(savedById['r_archived_mixed']!['status'], 'developed');
      expect(savedById['r_shooting']!['status'], 'shooting');
      expect(
        savedRolls.any(
          (r) => (r['status'] as String).toLowerCase().contains('archived'),
        ),
        isFalse,
      );

      // 3. 重新加载仍为 developed（幂等，无数据丢失）
      final reloaded = await storageService.loadRolls();
      expect(reloaded.length, 4);
      expect(
        reloaded.firstWhere((r) => r.id == 'r_archived_lower').status,
        RollStatus.developed,
      );
      expect(
        reloaded.firstWhere((r) => r.id == 'r_shooting').status,
        RollStatus.shooting,
      );
    });

    test('主元数据损坏时从历史 .bak 备份恢复：备份中的 archived 同样无损迁移为 developed',
        () async {
      await Directory(rootDir).create(recursive: true);
      final metaFile = File(p.join(rootDir, StorageService.metadataFileName));
      final bakFile = File(
        p.join(rootDir, '${StorageService.metadataFileName}.bak'),
      );

      // 旧版主文件（含 archived）；保存一次使其轮转为历史 .bak 备份
      await metaFile.writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'updatedAt': DateTime(2026, 8, 4).toIso8601String(),
          'rolls': [
            _legacyRollJson(id: 'r_backup_archived', status: 'archived'),
          ],
          'cameras': <dynamic>[],
        }),
        flush: true,
      );
      await storageService.saveRolls([
        FilmRoll.fromJson(
          _legacyRollJson(
            id: 'r_current',
            status: 'developed',
            filmStock: 'Kodak Vision3 250D',
          ),
        ),
      ]);
      expect(await bakFile.exists(), isTrue);
      // 备份文件保留历史原文（raw archived），验证迁移发生在反序列化入口
      final bakRaw = jsonDecode(await bakFile.readAsString()) as Map<String, dynamic>;
      expect(
        ((bakRaw['rolls'] as List<dynamic>).first as Map<String, dynamic>)['status'],
        'archived',
      );

      // 损坏主文件，触发从 .bak 自动恢复
      await metaFile.writeAsString('{corrupted', flush: true);
      final recovered = await storageService.loadVaultData();
      expect(recovered.recoveredFromBackup, isTrue);
      expect(recovered.rolls.single.id, 'r_backup_archived');
      expect(recovered.rolls.single.status, RollStatus.developed);

      // 恢复后的快照再次保存，写回 developed
      await storageService.saveRolls(recovered.rolls);
      final saved = jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
      final savedRoll = (saved['rolls'] as List<dynamic>).first as Map<String, dynamic>;
      expect(savedRoll['status'], 'developed');
    });

    test('全库 ZIP 备份包内含 archived 历史胶卷：恢复后自动无损转为 developed，再保存写回 developed',
        () async {
      final backupZipPath = p.join(tempRoot.path, 'legacy_backup.zip');
      final legacyMetaBytes = utf8.encode(
        jsonEncode({
          'schemaVersion': 1,
          'exportedAt': DateTime(2026, 8, 4).toIso8601String(),
          'rolls': [
            _legacyRollJson(id: 'r_zip_archived', status: 'archived'),
            _legacyRollJson(id: 'r_zip_upper', status: 'Archived'),
          ],
          'cameras': <dynamic>[],
        }),
      );
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('vault_metadata.json', legacyMetaBytes));
      await File(backupZipPath).writeAsBytes(
        ZipEncoder().encodeBytes(archive),
        flush: true,
      );

      final targetRoot = p.join(tempRoot.path, 'restore_target');
      final targetStorage = StorageService(overrideDefaultRootDir: targetRoot);
      final backupService = VaultBackupService(storageService: targetStorage);
      final result = await backupService.restoreBackupFromFile(backupZipPath);
      expect(result.rollCount, 2);

      final restoredRolls = await targetStorage.loadRolls();
      expect(restoredRolls.length, 2);
      for (final roll in restoredRolls) {
        expect(roll.status, RollStatus.developed, reason: roll.id);
        expect(roll.notes, '历史归档数据');
      }

      await targetStorage.saveRolls(restoredRolls);
      final savedMeta = File(p.join(targetRoot, StorageService.metadataFileName));
      final savedJson =
          jsonDecode(await savedMeta.readAsString()) as Map<String, dynamic>;
      final savedStatuses = (savedJson['rolls'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((r) => r['status'])
          .toList();
      expect(savedStatuses, ['developed', 'developed']);
    });
  });
}
