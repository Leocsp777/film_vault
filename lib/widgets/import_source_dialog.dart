import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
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
        final colors = AppTheme.of(ctx);
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xxl,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            border: Border(
              top: BorderSide(color: colors.border, width: 1.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.add_photo_alternate_rounded, color: colors.accentText, size: 24),
                  const SizedBox(width: AppSpacing.sm + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '导入底片照片',
                          style: TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          '为【${roll.filmStock}】添加拍摄底片',
                          style: TextStyle(fontSize: AppFontSize.caption, color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(Icons.close, color: colors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Divider(color: colors.border, height: 1),
              const SizedBox(height: AppSpacing.md),

              // 方式 A 安全存储机制说明
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.amberGold.withValues(alpha: 0.1),
                  borderRadius: AppRadius.smAll,
                  border: Border.all(color: colors.accentText.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: colors.accentText),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '照片将复制至软件专属底片库，原图删除或移动不影响本卷',
                        style: TextStyle(fontSize: AppFontSize.badge, color: colors.accentText),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md + 2),

              // 来源 1：本地相册
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs + 2,
                ),
                tileColor: colors.surfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.lgAll,
                  side: BorderSide(color: colors.border),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppTheme.amberGold.withValues(alpha: 0.15),
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Icon(Icons.photo_library_outlined, color: colors.accentText, size: 22),
                ),
                title: Text(
                  '从本地相册导入',
                  style: TextStyle(
                    fontSize: AppFontSize.section,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  '支持多选手机或电脑相册中的照片',
                  style: TextStyle(fontSize: AppFontSize.caption, color: colors.textSecondary),
                ),
                trailing: Icon(Icons.chevron_right, color: colors.textMuted),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _executeImport(context, roll, ImportSource.gallery);
                },
              ),

              const SizedBox(height: AppSpacing.md),

              // 来源 2：文件管理
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs + 2,
                ),
                tileColor: colors.surfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.lgAll,
                  side: BorderSide(color: colors.border),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppTheme.fujiGreen.withValues(alpha: 0.15),
                    borderRadius: AppRadius.smAll,
                  ),
                  child: Icon(Icons.folder_open_outlined, color: colors.fujiGreenText, size: 22),
                ),
                title: Text(
                  '从文件管理导入',
                  style: TextStyle(
                    fontSize: AppFontSize.section,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  '适用于导入底片扫描仪导出文件夹，支持 JPG / PNG / HEIC / WebP',
                  style: TextStyle(fontSize: AppFontSize.caption, color: colors.textSecondary),
                ),
                trailing: Icon(Icons.chevron_right, color: colors.textMuted),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _executeImport(context, roll, ImportSource.files);
                },
              ),

              const SizedBox(height: AppSpacing.md),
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
    final colors = AppTheme.of(context);
    final scaffold = ScaffoldMessenger.of(context);
    scaffold.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: colors.surfaceVariant,
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(color: AppTheme.amberGold, strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text('正在导入并归档照片底片...', style: TextStyle(color: colors.textPrimary)),
          ],
        ),
      ),
    );

    final provider = context.read<VaultProvider>();
    try {
      final count = await provider.importPhotos(rollId: roll.id, source: source);
      scaffold.hideCurrentSnackBar();
      if (count > 0) {
        scaffold.showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.accentText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '成功为【${roll.filmStock}】导入 $count 张底片照片！',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      scaffold.hideCurrentSnackBar();
      scaffold.showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('导入底片失败: $e', style: const TextStyle(color: Colors.white)),
        ),
      );
    }
  }
}
