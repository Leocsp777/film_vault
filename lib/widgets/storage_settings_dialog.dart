import 'dart:io' show Directory, File, Platform, Process;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../services/storage_service.dart';
import '../services/vault_backup_service.dart';
import '../theme/app_theme.dart';

typedef SettingsDialog = StorageSettingsDialog;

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
  String? _processingMessage;

  /// 在系统文件管理器（访达 / 资源管理器）中高亮打开当前底片目录（仅桌面端）
  Future<void> _openInFileManager(String path) async {
    if (!StorageService.supportsDesktopStorageManagement) return;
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

  String _fileManagerButtonLabel() {
    if (kIsWeb) return '打开目录';
    if (Platform.isMacOS) return '在访达中打开';
    if (Platform.isLinux) return '在文件管理器中打开';
    return '在资源管理器中打开';
  }

  /// 一键开启绿色便携模式
  Future<void> _enablePortableMode(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    final portablePath = settings.portableStoragePath.isNotEmpty
        ? settings.portableStoragePath
        : await settings.storageService.getPortableStoragePath();
    final totalPhotos = vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    bool migrateExisting = true;

    // 如果当前已有底片，弹出二次确认与数据迁移提示
    if (totalPhotos > 0 && mounted) {
      final colors = AppTheme.of(context);
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.lgAll,
            side: BorderSide(color: colors.border),
          ),
          title: Row(
            children: [
              Icon(Icons.backpack_outlined, color: colors.accentText, size: 22),
              const SizedBox(width: AppSpacing.sm + 2),
              Text('开启绿色便携模式', style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.title)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '便携模式下，底片与档案元数据将一并保存在当前软件所在目录下：',
                style: TextStyle(color: colors.textSecondary, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.isDark ? colors.bg : colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: SelectableText(
                  portablePath,
                  style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: colors.accentText),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到此便携目录？',
                style: TextStyle(color: colors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                '• 推荐选择「同步迁移现有底片」：将所有底片与档案索引随软件整合在一起。拷贝软件文件夹到移动硬盘或插到其他电脑，随插随用，数据完整无遗漏。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                style: TextStyle(color: colors.textMuted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: Text('取消', style: TextStyle(color: colors.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('仅对新导入生效', style: TextStyle(color: colors.textSecondary)),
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

    if (!mounted) return;
    setState(() => _isProcessing = true);
    try {
      final count = await settings.enablePortableMode(
        migrateExisting: migrateExisting,
        onMigrateVault: (targetPhotosPath, targetVaultRoot, migrate) =>
            vault.migratePhotosAndPersist(
          targetPhotosPath: targetPhotosPath,
          targetVaultRoot: targetVaultRoot,
          migrateExisting: migrate,
        ),
      );
      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.portableGreenText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    migrateExisting && count > 0
                        ? '已开启绿色便携模式！已成功迁移 $count 张底片与档案元数据至软件同级目录。'
                        : '已开启绿色便携模式！底片与档案元数据将随软件保存在同级目录，随拷随走。',
                    style: TextStyle(color: colors.textPrimary),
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
            content: Text('开启便携模式失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// 选择新文件夹并处理迁移交互（自定义路径）
  Future<void> _pickAndChangeStoragePath(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    try {
      final String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择底片库自定义存储文件夹（如 D 盘、移动固态硬盘）',
      );

      if (selectedDirectory == null || selectedDirectory.trim().isEmpty) return;

      final newPath = selectedDirectory.trim();
      final totalPhotos = vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

      bool migrateExisting = true;

      // 如果当前已有底片，弹出二次确认与迁移选择
      if (totalPhotos > 0 && mounted) {
        final colors = AppTheme.of(context);
        final choice = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.lgAll,
              side: BorderSide(color: colors.border),
            ),
            title: Row(
              children: [
                Icon(Icons.drive_file_move_outlined, color: colors.accentText, size: 22),
                const SizedBox(width: AppSpacing.sm + 2),
                Text('底片文件迁移', style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.title)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '您选择将底片存储路径更改为：\n$newPath',
                  style: TextStyle(color: colors.textSecondary, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 14),
                Text(
                  '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到新目录？',
                  style: TextStyle(color: colors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, height: 1.4),
                ),
                const SizedBox(height: 8),
                Text(
                  '• 推荐选择「同步迁移现有底片」，现有底片与后续新导入均统一保存在新路径中。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                  style: TextStyle(color: colors.textMuted, fontSize: 11, height: 1.5),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: Text('取消', style: TextStyle(color: colors.textMuted)),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('仅对新导入生效', style: TextStyle(color: colors.textSecondary)),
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

      if (!mounted) return;
      setState(() => _isProcessing = true);

      final count = await settings.updateStoragePath(
        newPath,
        migrateExisting: migrateExisting,
        onMigrateVault: (targetPhotosPath, targetVaultRoot, migrate) =>
            vault.migratePhotosAndPersist(
          targetPhotosPath: targetPhotosPath,
          targetVaultRoot: targetVaultRoot,
          migrateExisting: migrate,
        ),
      );

      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.accentText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    migrateExisting && count > 0
                        ? '底片存储路径已更新，并成功迁移 $count 张底片文件！'
                        : '底片存储路径已更新！后续导入底片将保存在新目录。',
                    style: TextStyle(color: colors.textPrimary),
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

  /// 绘制三态外观主题切换卡片组 (深色 / 浅色 / 跟随系统)
  Widget _buildThemeModeSelector(BuildContext context, SettingsProvider settings) {
    final colors = AppTheme.of(context);
    final currentMode = settings.themeMode;

    final options = [
      (
        mode: ThemeMode.dark,
        label: '深色模式',
        desc: '经典暗房 · 沉浸护眼',
        icon: Icons.dark_mode,
      ),
      (
        mode: ThemeMode.light,
        label: '浅色模式',
        desc: '明亮纸感 · 胶卷典藏',
        icon: Icons.light_mode,
      ),
      (
        mode: ThemeMode.system,
        label: '跟随系统',
        desc: '自动匹配系统设置',
        icon: Icons.brightness_auto,
      ),
    ];

    return Row(
      children: options.map((opt) {
        final isSelected = currentMode == opt.mode;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: opt.mode != ThemeMode.system ? 8.0 : 0.0,
            ),
            child: InkWell(
              borderRadius: AppRadius.lgAll,
              onTap: () async {
                try {
                  await settings.setThemeMode(opt.mode);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.redAccent,
                        content: Text('保存主题设置失败: $e'),
                      ),
                    );
                  }
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm + 2,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.amberGold.withValues(alpha: colors.isDark ? 0.12 : 0.14)
                      : colors.surfaceVariant,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(
                    color: isSelected ? colors.accentText : colors.border,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      opt.icon,
                      size: 20,
                      color: isSelected ? colors.accentText : colors.textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.xs + 2),
                    Text(
                      opt.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? colors.accentText : colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      opt.desc,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppFontSize.badge,
                        color: isSelected
                            ? colors.accentText.withValues(alpha: 0.9)
                            : colors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 导出全库 ZIP 备份包（打包 vault_metadata.json + photos/）
  Future<void> _exportBackup(SettingsProvider settings) async {
    if (kIsWeb) {
      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Text(
              'Web 网页模式暂不支持本地物理目录 ZIP 打包，请在移动端或桌面端导出全库备份。',
              style: TextStyle(color: colors.textPrimary),
            ),
          ),
        );
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在打包档案与底片照片为 ZIP，请稍候...';
    });

    try {
      final backupService = VaultBackupService(storageService: settings.storageService);
      final result = await backupService.createBackupArchive();

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: '导出 FilmVault 全库备份 (.zip)',
        fileName: result.suggestedFileName,
        type: FileType.custom,
        allowedExtensions: const ['zip'],
        bytes: result.zipBytes,
      );

      if (savedPath == null || savedPath.trim().isEmpty) return;

      // 桌面端 file_picker.saveFile 仅返回用户选择的路径，需显式将压缩包字节写入磁盘
      if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
        final normalizedPath = savedPath.toLowerCase().endsWith('.zip')
            ? savedPath
            : '$savedPath.zip';
        await File(normalizedPath).writeAsBytes(result.zipBytes, flush: true);
      }

      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.portableGreenText, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '备份导出成功！共打包 ${result.rollCount} 卷胶卷、${result.photoFileCount} 张底片。',
                    style: TextStyle(color: colors.textPrimary),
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
            content: Text('导出备份失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  /// 从 ZIP 备份包校验并覆盖恢复全库数据（含危险操作二次确认）
  Future<void> _restoreBackup(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    if (kIsWeb) {
      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            content: Text(
              'Web 网页模式暂不支持从 ZIP 备份包恢复，请在移动端或桌面端操作。',
              style: TextStyle(color: colors.textPrimary),
            ),
          ),
        );
      }
      return;
    }

    final colors = AppTheme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: colors.border),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 22),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Text(
                '确认从备份覆盖恢复？',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: AppFontSize.title,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '恢复操作会先校验备份包完整性，随后使用备份中的胶卷档案、相机与底片照片覆盖当前所有本地数据，且不可撤销。\n\n建议先点击「导出全库备份 (.zip)」留存当前数据后再继续。',
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: AppFontSize.body,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('取消', style: TextStyle(color: colors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认覆盖恢复'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: '选择 FilmVault 全库备份包 (.zip)',
        type: FileType.custom,
        allowedExtensions: const ['zip'],
        withData: true,
      );

      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;

      Uint8List? zipBytes = file.bytes;
      if ((zipBytes == null || zipBytes.isEmpty) && file.path != null && file.path!.isNotEmpty) {
        zipBytes = await File(file.path!).readAsBytes();
      }
      if (zipBytes == null || zipBytes.isEmpty) {
        throw const VaultBackupException('无法读取所选 ZIP 备份文件内容');
      }

      if (!mounted) return;
      setState(() {
        _isProcessing = true;
        _processingMessage = '正在校验并恢复底片库备份，请勿关闭窗口...';
      });

      final backupService = VaultBackupService(storageService: settings.storageService);
      final restored = await backupService.restoreBackupFromBytes(zipBytes);
      await vault.reloadFromStorage();

      if (mounted) {
        final innerColors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: innerColors.surfaceVariant,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: innerColors.portableGreenText, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '备份恢复完成！已还原 ${restored.rollCount} 卷胶卷、${restored.cameraCount} 台相机与 ${restored.photoFileCount} 张底片。',
                    style: TextStyle(color: innerColors.textPrimary),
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
            content: Text('恢复备份失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  Widget _buildBackupSection(
    BuildContext context,
    SettingsProvider settings,
    VaultProvider vault,
  ) {
    final colors = AppTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.backup_outlined, size: 16, color: colors.accentText),
            const SizedBox(width: AppSpacing.xs + 2),
            Text(
              '数据备份与恢复',
              style: TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          kIsWeb
              ? '网页端受浏览器沙盒限制暂不支持本地 ZIP 打包，请在移动端或桌面端使用全库备份与跨设备迁移。'
              : '将档案元数据与全部底片照片打包为单个 ZIP 文件，可用于换机迁移或在卸载应用前安全留存。',
          style: TextStyle(
            fontSize: AppFontSize.caption,
            color: colors.textMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isProcessing && _processingMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amberGold),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    _processingMessage!,
                    style: TextStyle(color: colors.textSecondary, fontSize: AppFontSize.body),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.sm + 2,
            runSpacing: AppSpacing.sm + 2,
            children: [
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : () => _exportBackup(settings),
                icon: Icon(Icons.archive_outlined, size: 16, color: colors.accentText),
                label: Text(
                  '导出全库备份 (.zip)',
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.minTouchTarget),
                  side: BorderSide(color: colors.accentText.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md + 2,
                    vertical: AppSpacing.sm,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : () => _restoreBackup(settings, vault),
                icon: Icon(Icons.restore_page_outlined, size: 16, color: colors.textSecondary),
                label: Text(
                  '从备份恢复',
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    color: colors.textSecondary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.minTouchTarget),
                  side: BorderSide(color: colors.border),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md + 2,
                    vertical: AppSpacing.sm,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: BorderSide(color: colors.border),
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Container(
        width: 640,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Consumer2<SettingsProvider, VaultProvider>(
          builder: (context, settings, vault, _) {
            final isDesktopStorage = settings.storageService.canManageDesktopStorage;
            final effectivePath = settings.effectiveStoragePath;
            final isPortable = settings.isPortableMode;
            final isCustom = settings.isCustomMode;
            final isDefault = settings.isDefaultMode;
            final totalPhotos = vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. 顶部标题栏
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.amberGold.withValues(alpha: 0.15),
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: AppTheme.amberGold.withValues(alpha: 0.35)),
                        ),
                        child: Icon(Icons.settings, color: colors.accentText, size: 21),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '应用偏好设置',
                              style: TextStyle(
                                fontSize: AppFontSize.title,
                                fontWeight: FontWeight.bold,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isDesktopStorage
                                  ? '外观主题模式与底片存储路径管理'
                                  : '外观主题模式与本地底片库备份',
                              style: TextStyle(
                                fontSize: AppFontSize.badge,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: colors.textMuted, size: 20),
                        tooltip: '关闭设置',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  Divider(color: colors.border, height: 1),
                  const SizedBox(height: AppSpacing.lg),

                  // 2. 外观主题设置区块（全平台通用）
                  Row(
                    children: [
                      Icon(Icons.palette, size: 16, color: colors.accentText),
                      const SizedBox(width: AppSpacing.xs + 2),
                      Text(
                        '外观主题风格',
                        style: TextStyle(
                          fontSize: AppFontSize.body,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm + 2),
                  _buildThemeModeSelector(context, settings),

                  const SizedBox(height: AppSpacing.xl),
                  Divider(color: colors.border, height: 1),
                  const SizedBox(height: AppSpacing.lg),

                  // 3. 按平台能力渲染存储区块：桌面端展示完整路径与便携模式，移动端/Web 展示沙盒概览与备份恢复入口
                  if (!isDesktopStorage) ...[
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 16, color: colors.accentText),
                        const SizedBox(width: AppSpacing.xs + 2),
                        Text(
                          '本地底片库存储',
                          style: TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm + 2),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md + 2),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.photo_library_outlined, size: 15, color: colors.accentText),
                              const SizedBox(width: AppSpacing.xs + 2),
                              Expanded(
                                child: Text(
                                  '当前底片库: ${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                                  style: TextStyle(
                                    fontSize: AppFontSize.body,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            kIsWeb
                                ? '网页模式下数据保存在当前浏览器的本地存储空间中，清理浏览器站点数据将一并清除记录。'
                                : '照片与胶卷档案已安全隔离保存在应用专属沙盒目录中，删除系统相册原图不影响本卷记录；请注意卸载应用会一并清除本地底片库数据。',
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              color: colors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _buildBackupSection(context, settings, vault),
                  ] else ...[
                    // 桌面端：底片存储位置与便携模式区块标题
                    Row(
                      children: [
                        Icon(
                          isPortable
                              ? Icons.backpack_outlined
                              : isCustom
                                  ? Icons.folder_special_outlined
                                  : Icons.folder_outlined,
                          size: 16,
                          color: isPortable
                              ? colors.portableGreenText
                              : isCustom
                                  ? colors.accentText
                                  : colors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '底片存储模式与位置',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isPortable
                                ? colors.portableGreenText.withValues(alpha: 0.14)
                                : isCustom
                                    ? AppTheme.amberGold.withValues(alpha: 0.15)
                                    : colors.surfaceVariant,
                            borderRadius: AppRadius.smAll,
                            border: Border.all(
                              color: isPortable
                                  ? colors.portableGreenText
                                  : isCustom
                                      ? colors.accentText
                                      : colors.border,
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            isPortable
                                ? '🎒 绿色便携模式 (随软件)'
                                : isCustom
                                    ? '📁 自定义指定路径'
                                    : '💻 系统默认路径',
                            style: TextStyle(
                              fontSize: AppFontSize.badge,
                              fontWeight: FontWeight.bold,
                              color: isPortable
                                  ? colors.portableGreenText
                                  : isCustom
                                      ? colors.accentText
                                      : colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.sm + 2),

                    // 当前存储路径状态卡片
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: AppRadius.lgAll,
                        border: Border.all(
                          color: isPortable
                              ? colors.portableGreenText.withValues(alpha: 0.45)
                              : isCustom
                                  ? colors.accentText.withValues(alpha: 0.45)
                                  : colors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 路径文字与复制
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm + 2,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.isDark ? colors.bg : colors.surface,
                              borderRadius: AppRadius.smAll,
                              border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    effectivePath.isEmpty ? '正在获取路径...' : effectivePath,
                                    style: TextStyle(
                                      fontSize: AppFontSize.caption,
                                      fontFamily: 'monospace',
                                      color: isPortable
                                          ? colors.portableGreenText
                                          : isCustom
                                              ? colors.accentText
                                              : colors.textSecondary,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.copy_outlined, size: 16, color: colors.textSecondary),
                                  tooltip: '复制路径到剪贴板',
                                  constraints: const BoxConstraints(
                                    minWidth: AppLayout.minTouchTarget,
                                    minHeight: AppLayout.minTouchTarget,
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: effectivePath));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: colors.surfaceVariant,
                                        content: Text('已复制存储路径到剪贴板', style: TextStyle(color: colors.textPrimary)),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Icon(Icons.photo_library_outlined, size: 13, color: colors.textMuted.withValues(alpha: 0.7)),
                              const SizedBox(width: 5),
                              Text(
                                '当前底片库: ${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                                style: TextStyle(fontSize: AppFontSize.badge, color: colors.textMuted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 4. 存储操作按钮行
                    if (_isProcessing)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.amberGold),
                              ),
                              const SizedBox(width: 12),
                              Text('正在迁移底片文件，请稍候...', style: TextStyle(color: colors.textSecondary, fontSize: 13)),
                            ],
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // 一键开启便携模式按钮
                          if (isPortable)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: colors.portableGreenText.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: colors.portableGreenText.withValues(alpha: 0.6)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle, size: 15, color: colors.portableGreenText),
                                  const SizedBox(width: 6),
                                  Text(
                                    '已是便携模式 (随拷随走)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: colors.portableGreenText,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: () => _enablePortableMode(settings, vault),
                              icon: const Icon(Icons.backpack_outlined, size: 16),
                              label: const Text('一键开启便携模式'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.amberGold,
                                foregroundColor: Colors.black,
                                minimumSize: const Size(0, AppLayout.minTouchTarget),
                                shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md + 2,
                                  vertical: AppSpacing.sm,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                          // 自定义存储文件夹按钮
                          OutlinedButton.icon(
                            onPressed: () => _pickAndChangeStoragePath(settings, vault),
                            icon: Icon(Icons.folder_open, size: 15, color: colors.textPrimary),
                            label: Text(
                              '自定义存储文件夹...',
                              style: TextStyle(
                                fontSize: AppFontSize.caption,
                                color: colors.textPrimary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, AppLayout.minTouchTarget),
                              side: BorderSide(color: colors.border),
                              shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md + 2,
                                vertical: AppSpacing.sm,
                              ),
                            ),
                          ),

                          // 在文件管理器中打开
                          OutlinedButton.icon(
                            onPressed: () => _openInFileManager(effectivePath),
                            icon: Icon(Icons.open_in_new, size: 15, color: colors.textSecondary),
                            label: Text(
                              _fileManagerButtonLabel(),
                              style: TextStyle(
                                fontSize: AppFontSize.caption,
                                color: colors.textSecondary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, AppLayout.minTouchTarget),
                              side: BorderSide(color: colors.border),
                              shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md + 2,
                                vertical: AppSpacing.sm,
                              ),
                            ),
                          ),

                          // 恢复系统默认路径 (仅非默认模式时显示)
                          if (!isDefault)
                            TextButton.icon(
                              onPressed: () async {
                                try {
                                  await settings.resetStoragePath(
                                    onPersistToDefault: (defaultVaultRoot) =>
                                        vault.persistCurrentVaultToRoot(defaultVaultRoot),
                                  );
                                  if (mounted) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: colors.surfaceVariant,
                                        content: Text('已恢复为系统默认存储路径', style: TextStyle(color: colors.textPrimary)),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: Colors.redAccent,
                                        content: Text('恢复默认路径失败: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                              icon: Icon(Icons.restore, size: 15, color: colors.textMuted),
                              label: Text('恢复系统默认路径', style: TextStyle(fontSize: 12, color: colors.textMuted)),
                            ),
                        ],
                      ),

                    const SizedBox(height: 14),

                    // 5. 温馨提示卡片
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppTheme.amberGold.withValues(alpha: 0.06),
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: colors.accentText.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.lightbulb_outline, size: 15, color: colors.accentText),
                              const SizedBox(width: 6),
                              Text(
                                '存储方案指南',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: colors.accentText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '• 🎒 绿色便携模式：底片库与档案索引（vault_metadata.json）自动保存在软件执行目录旁的 FilmVaultData。拷贝整个文件夹到移动硬盘或 U 盘，插到其他电脑即可完整继承档案！\n• 📁 自定义文件夹：可将底片与档案索引统一存放在电脑任意分区或外接 NAS / 高速移动固态硬盘（PSSD）中。',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Divider(color: colors.border, height: 1),
                    const SizedBox(height: AppSpacing.lg),
                    _buildBackupSection(context, settings, vault),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
