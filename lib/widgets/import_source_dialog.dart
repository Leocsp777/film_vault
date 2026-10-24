import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../providers/film_vault_provider.dart';
import '../services/photo_import_service.dart';
import '../theme/app_theme.dart';

class ImportSourceDialog {
  static Future<void> show({
    required BuildContext context,
    required FilmRoll roll,
  }) async {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: const BoxDecoration(
            color: AppTheme.darkSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppTheme.darkBorder, width: 1.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.add_photo_alternate_rounded, color: AppTheme.amberGold, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '导入底片照片',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '为【${roll.filmStock}】添加拍摄底片',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: AppTheme.darkBorder, height: 1),
              const SizedBox(height: 12),

              // 方式 A 安全存储机制说明
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.amberGold.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.amberGold.withOpacity(0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: AppTheme.amberGold),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '照片将复制至软件专属底片库，原图删除或移动不影响本卷',
                        style: TextStyle(fontSize: 11, color: AppTheme.amberGold),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 来源 1：本地相册
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                tileColor: AppTheme.darkSurfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.darkBorder),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.amberGold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.photo_library_outlined, color: AppTheme.amberGold, size: 22),
                ),
                title: const Text(
                  '从本地相册导入',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                subtitle: const Text(
                  '支持多选手机或电脑相册中的照片',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _executeImport(context, roll, ImportSource.gallery);
                },
              ),

              const SizedBox(height: 12),

              // 来源 2：文件管理
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                tileColor: AppTheme.darkSurfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.darkBorder),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.fujiGreen.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.folder_open_outlined, color: AppTheme.fujiGreen, size: 22),
                ),
                title: const Text(
                  '从文件管理导入',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                subtitle: const Text(
                  '适用于导入底片扫描仪导出文件夹、TIFF/高清单反翻拍图',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _executeImport(context, roll, ImportSource.files);
                },
              ),

              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _executeImport(
    BuildContext context,
    FilmRoll roll,
    ImportSource source,
  ) async {
    final scaffold = ScaffoldMessenger.of(context);
    scaffold.showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 1),
        backgroundColor: AppTheme.darkSurfaceVariant,
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(color: AppTheme.amberGold, strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('正在导入并归档照片底片...', style: TextStyle(color: AppTheme.textPrimary)),
          ],
        ),
      ),
    );

    final provider = context.read<FilmVaultProvider>();
    final count = await provider.importPhotos(rollId: roll.id, source: source);

    if (count > 0) {
      scaffold.showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.darkSurfaceVariant,
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
              const SizedBox(width: 8),
              Text(
                '成功为【${roll.filmStock}】导入 $count 张底片照片！',
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
            ],
          ),
        ),
      );
    }
  }
}
