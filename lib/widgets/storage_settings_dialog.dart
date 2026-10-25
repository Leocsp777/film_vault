import 'dart:io' show Directory, Platform, Process;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/film_vault_provider.dart';
import '../theme/app_theme.dart';

class StorageSettingsDialog extends StatefulWidget {
  const StorageSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => const StorageSettingsDialog(),
    );
  }

  @override
  State<StorageSettingsDialog> createState() => _StorageSettingsDialogState();
}

class _StorageSettingsDialogState extends State<StorageSettingsDialog> {
  bool _isProcessing = false;

  /// 在系统文件管理器（访达 / 资源管理器）中高亮打开当前底片目录
  Future<void> _openInFileManager(String path) async {
    if (kIsWeb) return;
    try {
      final dir = Directory(path);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      if (Platform.isMacOS) {
        await Process.run('open', [path]);
      } else if (Platform.isWindows) {
        await Process.run('explorer.exe', [path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [path]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('打开目录失败: $e'),
          ),
        );
      }
    }
  }

  /// 选择新文件夹并处理迁移交互
  Future<void> _pickAndChangeStoragePath(BuildContext context, FilmVaultProvider provider) async {
    try {
      final String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择底片库自定义存储文件夹（如 D 盘、移动固态硬盘）',
      );

      if (selectedDirectory == null || selectedDirectory.trim().isEmpty) return;

      final newPath = selectedDirectory.trim();
      final totalPhotos = provider.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

      bool migrateExisting = true;

      // 如果当前已有底片，弹出二次确认与迁移选择
      if (totalPhotos > 0 && mounted) {
        final choice = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppTheme.darkSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppTheme.darkBorder),
            ),
            title: const Row(
              children: [
                Icon(Icons.drive_file_move_outlined, color: AppTheme.amberGold, size: 22),
                SizedBox(width: 10),
                Text('底片文件迁移', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '您选择将底片存储路径更改为：\n$newPath',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 14),
                Text(
                  '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到新目录？',
                  style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, height: 1.4),
                ),
                const SizedBox(height: 8),
                const Text(
                  '• 推荐选择「同步迁移现有底片」，现有底片与后续新导入均统一保存在新路径中。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 11, height: 1.5),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('仅对新导入生效', style: TextStyle(color: AppTheme.textMuted)),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.check, size: 16),
                label: const Text('同步迁移现有底片（推荐）'),
              ),
            ],
          ),
        );

        if (choice == null) return;
        migrateExisting = choice;
      }

      setState(() => _isProcessing = true);

      final count = await provider.updateStoragePath(newPath, migrateExisting: migrateExisting);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.darkSurfaceVariant,
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    migrateExisting && count > 0
                        ? '底片存储路径已更新，并成功迁移 $count 张底片文件！'
                        : '底片存储路径已更新！后续导入底片将保存在新目录。',
                    style: const TextStyle(color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('设置存储路径失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.darkBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: 540,
        padding: const EdgeInsets.all(22),
        child: Consumer<FilmVaultProvider>(
          builder: (context, provider, _) {
            final effectivePath = provider.effectiveStoragePath;
            final isCustom = provider.hasCustomStoragePath;
            final totalPhotos = provider.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. 顶部标题栏
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.amberGold.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.amberGold.withOpacity(0.35)),
                      ),
                      child: const Icon(Icons.storage_rounded, color: AppTheme.amberGold, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '底片存储路径设置',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            '自定义导入底片原图副本的保存磁盘分区与目录',
                            style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                const Divider(color: AppTheme.darkBorder, height: 1),
                const SizedBox(height: 18),

                // 2. 当前存储路径状态卡片
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161A),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isCustom ? AppTheme.amberGold.withOpacity(0.4) : AppTheme.darkBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.folder_outlined, size: 16, color: AppTheme.textSecondary),
                          const SizedBox(width: 6),
                          const Text(
                            '当前底片库路径',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: isCustom ? AppTheme.amberGold.withOpacity(0.18) : AppTheme.darkSurfaceVariant,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isCustom ? AppTheme.amberGold : AppTheme.darkBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              isCustom ? '已自定义路径' : '系统默认路径',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isCustom ? AppTheme.amberGold : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // 路径文字与复制
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.darkBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.darkBorder.withOpacity(0.6)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                effectivePath.isEmpty ? '加载中...' : effectivePath,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                  color: AppTheme.amberGold,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.copy_outlined, size: 16, color: AppTheme.textSecondary),
                              tooltip: '复制路径到剪贴板',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: effectivePath));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: AppTheme.darkSurfaceVariant,
                                    content: Text('已复制存储路径到剪贴板', style: TextStyle(color: AppTheme.textPrimary)),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(Icons.photo_library_outlined, size: 13, color: AppTheme.textMuted.withOpacity(0.7)),
                          const SizedBox(width: 5),
                          Text(
                            '当前底片库: ${provider.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. 操作按钮行
                if (_isProcessing)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amberGold),
                          ),
                          SizedBox(width: 12),
                          Text('正在迁移底片文件，请稍候...', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                        ],
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _pickAndChangeStoragePath(context, provider),
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('更改存储路径（支持任意磁盘）'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openInFileManager(effectivePath),
                        icon: const Icon(Icons.open_in_new, size: 15, color: AppTheme.textSecondary),
                        label: Text(
                          Platform.isMacOS ? '在访达中打开' : '在文件管理器中打开',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.darkBorder),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                      if (isCustom)
                        TextButton.icon(
                          onPressed: () async {
                            await provider.resetStoragePath();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  backgroundColor: AppTheme.darkSurfaceVariant,
                                  content: Text('已恢复为系统默认存储路径', style: TextStyle(color: AppTheme.textPrimary)),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.restore, size: 15, color: AppTheme.textMuted),
                          label: const Text('恢复默认路径', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                        ),
                    ],
                  ),

                const SizedBox(height: 16),

                // 4. 温馨提示卡片
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.amberGold.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.amberGold.withOpacity(0.18)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline, size: 16, color: AppTheme.amberGold),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '您可以将底片库设置在电脑的任意磁盘分区（如 D 盘、E 盘）或高速移动固态硬盘（PSSD）中。大批量导入高清底片扫描件时，将不会占用系统 C 盘空间。',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
