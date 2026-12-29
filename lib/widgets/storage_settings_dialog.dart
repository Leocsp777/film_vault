import 'dart:io' show Directory, File, Platform, Process;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../services/storage_service.dart';
import '../services/vault_backup_service.dart';
import '../theme/app_theme.dart';

typedef SettingsDialog = StorageSettingsDialog;

/// 设置中心（3 分组重构）：
/// - 宽屏（>=720px）：居中 3 分组弹窗
/// - 移动端（<720px）：分组全屏页
///
/// 1. 外观主题风格：3 张可视化迷你界面预览卡片（浅色 / 深色 / 跟随系统）
/// 2. 存储模式与位置：桌面端 3 档存储模式、打开目录、复制路径与带二次确认/回滚保护的迁移流
/// 3. 数据备份与恢复：流式 ZIP 导出与带高危确认/回滚保护的恢复
class StorageSettingsDialog extends StatefulWidget {
  const StorageSettingsDialog({super.key});

  static const double dialogBreakpoint = 720.0;

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: FilmVaultTokens.of(context).bgScrim,
      builder: (context) => const StorageSettingsDialog(),
    );
  }

  @override
  State<StorageSettingsDialog> createState() => _StorageSettingsDialogState();
}

class _StorageSettingsDialogState extends State<StorageSettingsDialog> {
  bool _isProcessing = false;
  String? _processingMessage;

  // ---------------------------------------------------------------------------
  // 反馈与通用确认弹窗
  // ---------------------------------------------------------------------------

  void _showSnack(
    String message, {
    bool isError = false,
    Duration duration = const Duration(seconds: 2),
  }) {
    if (!mounted) return;
    final tokens = FilmVaultTokens.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: isError ? tokens.danger : tokens.bgSurfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.mdAll,
          side: isError
              ? BorderSide.none
              : BorderSide(color: tokens.borderDefault, width: 1),
        ),
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: isError ? tokens.textOnAccent : tokens.statusShooting,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: FilmVaultType.body(
                  desktop: true,
                  color: isError ? tokens.textOnAccent : tokens.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmDialog({
    required FilmVaultTokens tokens,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          decoration: BoxDecoration(
            color: tokens.bgSurfaceElevated,
            borderRadius: FilmVaultRadii.lgAll,
            border: Border.all(color: tokens.borderDefault, width: 1),
            boxShadow: tokens.modalShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: iconBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: iconColor, size: 17),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: FilmVaultType.sectionTitle(
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  content,
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: actions,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogTextButton({
    required BuildContext ctx,
    required FilmVaultTokens tokens,
    required bool touch,
    required String label,
    required Object? result,
    Color? color,
  }) {
    final fg = color ?? tokens.textSecondary;
    return TextButton(
      onPressed: () => Navigator.of(ctx).pop(result),
      style: TextButton.styleFrom(
        minimumSize: Size(0, touch ? FilmVaultSpacing.minTouch : 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: fg,
        shape: const RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.smAll,
        ),
      ),
      child: Text(
        label,
        style: FilmVaultType.body(desktop: !touch, color: fg)
            .copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _dialogPrimaryButton({
    required BuildContext ctx,
    required FilmVaultTokens tokens,
    required bool touch,
    required String label,
    required Object? result,
    IconData? icon,
  }) {
    final style = ElevatedButton.styleFrom(
      backgroundColor: tokens.accentBg,
      foregroundColor: tokens.textOnAccent,
      elevation: 0,
      shadowColor: Colors.transparent,
      minimumSize: Size(0, touch ? FilmVaultSpacing.minTouch : 36),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shape: const RoundedRectangleBorder(
        borderRadius: FilmVaultRadii.smAll,
      ),
    );
    final text = Text(
      label,
      style: FilmVaultType.body(
        desktop: !touch,
        color: tokens.textOnAccent,
      ).copyWith(fontWeight: FontWeight.w600),
    );
    if (icon == null) {
      return ElevatedButton(
        onPressed: () => Navigator.of(ctx).pop(result),
        style: style,
        child: text,
      );
    }
    return ElevatedButton.icon(
      onPressed: () => Navigator.of(ctx).pop(result),
      style: style,
      icon: Icon(icon, size: 16),
      label: text,
    );
  }

  Widget _dialogDangerButton({
    required BuildContext ctx,
    required FilmVaultTokens tokens,
    required bool touch,
    required String label,
    required Object? result,
  }) {
    final fg = tokens.isDark ? tokens.bgCanvas : tokens.textOnAccent;
    return ElevatedButton(
      key: const ValueKey('settings_danger_confirm'),
      onPressed: () => Navigator.of(ctx).pop(result),
      style: ElevatedButton.styleFrom(
        backgroundColor: tokens.danger,
        foregroundColor: fg,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: Size(0, touch ? FilmVaultSpacing.minTouch : 36),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: const RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.smAll,
        ),
      ),
      child: Text(
        label,
        style: FilmVaultType.body(desktop: !touch, color: fg)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    _showSnack('已复制存储路径到剪贴板', duration: const Duration(seconds: 1));
  }

  // ---------------------------------------------------------------------------
  // 存储与备份核心业务逻辑
  // ---------------------------------------------------------------------------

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
      _showSnack('打开目录失败: $e', isError: true);
    }
  }

  String _fileManagerButtonLabel() {
    if (kIsWeb) return '打开目录';
    if (Platform.isMacOS) return '在访达中打开';
    if (Platform.isLinux) return '在文件管理器中打开';
    return '在资源管理器中打开';
  }

  Future<void> _enablePortableMode(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    final portablePath = settings.portableStoragePath.isNotEmpty
        ? settings.portableStoragePath
        : await settings.storageService.getPortableStoragePath();
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    bool migrateExisting = true;
    if (totalPhotos > 0 && mounted) {
      final tokens = FilmVaultTokens.of(context);
      final touch = MediaQuery.sizeOf(context).width <
          StorageSettingsDialog.dialogBreakpoint;
      final choice = await showDialog<bool>(
        context: context,
        barrierColor: tokens.bgScrim,
        builder: (ctx) => _buildConfirmDialog(
          tokens: tokens,
          icon: Icons.sd_storage_outlined,
          iconColor: tokens.accentText,
          iconBg: tokens.accentSoft,
          title: '开启绿色便携模式',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '便携模式下，底片与档案元数据将保存在当前软件同级目录：',
                style: FilmVaultType.body(
                  desktop: !touch,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceSubtle,
                  borderRadius: FilmVaultRadii.smAll,
                  border: Border.all(color: tokens.borderSubtle, width: 1),
                ),
                child: SelectableText(
                  portablePath,
                  style: FilmVaultType.mono(
                    fontSize: 11.5,
                    color: tokens.accentText,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '当前共有 $totalPhotos 张底片，是否自动复制迁移到此便携目录？',
                style: FilmVaultType.body(
                  desktop: !touch,
                  color: tokens.textPrimary,
                ).copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
          actions: [
            _dialogTextButton(
              ctx: ctx,
              tokens: tokens,
              touch: touch,
              label: '取消',
              result: null,
              color: tokens.textTertiary,
            ),
            _dialogTextButton(
              ctx: ctx,
              tokens: tokens,
              touch: touch,
              label: '仅对新导入生效',
              result: false,
            ),
            _dialogPrimaryButton(
              ctx: ctx,
              tokens: tokens,
              touch: touch,
              label: '同步迁移现有底片（推荐）',
              result: true,
              icon: Icons.check_rounded,
            ),
          ],
        ),
      );
      if (choice == null) return;
      migrateExisting = choice;
    }

    if (!mounted) return;
    setState(() {
      _isProcessing = true;
      _processingMessage = '正在迁移底片至便携目录…';
    });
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
        _showSnack(
          migrateExisting && count > 0
              ? '已开启绿色便携模式，迁移 $count 张底片至 FilmVaultData'
              : '已开启绿色便携模式，底片将随软件保存在同级目录',
        );
      }
    } catch (e) {
      _showSnack('开启便携模式失败: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  Future<void> _pickAndChangeStoragePath(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    try {
      final String? selectedDirectory =
          await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择底片库自定义存储文件夹',
      );
      if (selectedDirectory == null || selectedDirectory.trim().isEmpty) return;

      final newPath = selectedDirectory.trim();
      final totalPhotos =
          vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

      bool migrateExisting = true;
      if (totalPhotos > 0 && mounted) {
        final tokens = FilmVaultTokens.of(context);
        final touch = MediaQuery.sizeOf(context).width <
            StorageSettingsDialog.dialogBreakpoint;
        final choice = await showDialog<bool>(
          context: context,
          barrierColor: tokens.bgScrim,
          builder: (ctx) => _buildConfirmDialog(
            tokens: tokens,
            icon: Icons.drive_file_move_outlined,
            iconColor: tokens.accentText,
            iconBg: tokens.accentSoft,
            title: '底片文件迁移',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '您选择将底片存储路径更改为：',
                  style: FilmVaultType.body(
                    desktop: !touch,
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tokens.bgSurfaceSubtle,
                    borderRadius: FilmVaultRadii.smAll,
                    border: Border.all(color: tokens.borderSubtle, width: 1),
                  ),
                  child: SelectableText(
                    newPath,
                    style: FilmVaultType.mono(
                      fontSize: 11.5,
                      color: tokens.accentText,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '当前共有 $totalPhotos 张底片，是否自动复制迁移到新目录？',
                  style: FilmVaultType.body(
                    desktop: !touch,
                    color: tokens.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            actions: [
              _dialogTextButton(
                ctx: ctx,
                tokens: tokens,
                touch: touch,
                label: '取消',
                result: null,
                color: tokens.textTertiary,
              ),
              _dialogTextButton(
                ctx: ctx,
                tokens: tokens,
                touch: touch,
                label: '仅对新导入生效',
                result: false,
              ),
              _dialogPrimaryButton(
                ctx: ctx,
                tokens: tokens,
                touch: touch,
                label: '同步迁移现有底片（推荐）',
                result: true,
                icon: Icons.check_rounded,
              ),
            ],
          ),
        );
        if (choice == null) return;
        migrateExisting = choice;
      }

      if (!mounted) return;
      setState(() {
        _isProcessing = true;
        _processingMessage = '正在迁移底片至自定义路径…';
      });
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
        _showSnack(
          migrateExisting && count > 0
              ? '存储路径已更新，成功迁移 $count 张底片'
              : '存储路径已更新，后续导入将保存至新目录',
        );
      }
    } catch (e) {
      _showSnack('设置存储路径失败: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  Future<void> _exportBackup(SettingsProvider settings) async {
    if (kIsWeb) {
      _showSnack('Web 网页模式暂不支持本地 ZIP 打包导出，请在桌面端或移动端操作。');
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在打包档案与底片照片为 ZIP…';
    });

    Directory? mobileTempDir;
    try {
      final backupService =
          VaultBackupService(storageService: settings.storageService);
      final isDesktop =
          Platform.isMacOS || Platform.isWindows || Platform.isLinux;

      if (isDesktop) {
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: '导出 FilmVault 全库备份 (.zip)',
          fileName: VaultBackupService.suggestBackupFileName(),
          type: FileType.custom,
          allowedExtensions: const ['zip'],
        );
        if (savedPath == null || savedPath.trim().isEmpty) return;

        final normalizedPath = savedPath.toLowerCase().endsWith('.zip')
            ? savedPath
            : '$savedPath.zip';
        final result =
            await backupService.createBackupArchiveToFile(normalizedPath);
        if (mounted) {
          _showSnack(
            '备份导出成功：${result.rollCount} 卷胶卷 · ${result.photoFileCount} 张底片',
          );
        }
      } else {
        mobileTempDir =
            await Directory.systemTemp.createTemp('film_vault_export_');
        final suggestedName = VaultBackupService.suggestBackupFileName();
        final tempZipPath = p.join(mobileTempDir.path, suggestedName);
        final result =
            await backupService.createBackupArchiveToFile(tempZipPath);
        final tempBytes = await File(result.zipFilePath).readAsBytes();

        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: '导出 FilmVault 全库备份 (.zip)',
          fileName: suggestedName,
          type: FileType.custom,
          allowedExtensions: const ['zip'],
          bytes: tempBytes,
        );
        if (savedPath == null || savedPath.trim().isEmpty) return;
        if (mounted) {
          _showSnack(
            '备份导出成功：${result.rollCount} 卷胶卷 · ${result.photoFileCount} 张底片',
          );
        }
      }
    } catch (e) {
      _showSnack('导出备份失败: $e', isError: true);
    } finally {
      if (mobileTempDir != null && await mobileTempDir.exists()) {
        try {
          await mobileTempDir.delete(recursive: true);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  Future<void> _restoreBackup(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    if (kIsWeb) {
      _showSnack('Web 网页模式暂不支持从 ZIP 备份包恢复，请在桌面端或移动端操作。');
      return;
    }

    final tokens = FilmVaultTokens.of(context);
    final touch = MediaQuery.sizeOf(context).width <
        StorageSettingsDialog.dialogBreakpoint;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: tokens.bgScrim,
      builder: (ctx) => _buildConfirmDialog(
        tokens: tokens,
        icon: Icons.warning_amber_rounded,
        iconColor: tokens.danger,
        iconBg: tokens.dangerBg,
        title: '确认从备份覆盖恢复？',
        content: Text(
          '恢复操作会先校验备份包完整性，随后使用备份中的胶卷档案、相机与底片覆盖当前本地数据，且不可撤销。\n\n建议先导出当前全库备份 (.zip) 留存后再继续。',
          style: FilmVaultType.body(
            desktop: !touch,
            color: tokens.textSecondary,
          ),
        ),
        actions: [
          _dialogTextButton(
            ctx: ctx,
            tokens: tokens,
            touch: touch,
            label: '取消',
            result: false,
            color: tokens.textTertiary,
          ),
          _dialogDangerButton(
            ctx: ctx,
            tokens: tokens,
            touch: touch,
            label: '确认覆盖恢复',
            result: true,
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
        withData: false,
      );
      if (picked == null || picked.files.isEmpty) return;
      final zipPath = picked.files.first.path;
      if (zipPath == null || zipPath.trim().isEmpty) {
        throw const VaultBackupException('无法读取所选 ZIP 备份文件路径');
      }

      if (!mounted) return;
      setState(() {
        _isProcessing = true;
        _processingMessage = '正在校验并恢复底片库备份，请勿关闭窗口…';
      });
      final backupService =
          VaultBackupService(storageService: settings.storageService);
      final restored = await backupService.restoreBackupFromFile(zipPath);
      await vault.reloadFromStorage();
      if (mounted) {
        _showSnack(
          '备份恢复完成：${restored.rollCount} 卷胶卷 · ${restored.cameraCount} 台相机 · ${restored.photoFileCount} 张底片',
        );
      }
    } catch (e) {
      _showSnack('恢复备份失败: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  Future<void> _resetToDefault(
    SettingsProvider settings,
    VaultProvider vault,
  ) async {
    try {
      await settings.resetStoragePath(
        onPersistToDefault: (defaultVaultRoot) =>
            vault.persistCurrentVaultToRoot(defaultVaultRoot),
      );
      if (mounted) _showSnack('已恢复为系统默认存储路径');
    } catch (e) {
      _showSnack('恢复默认路径失败: $e', isError: true);
    }
  }

  // ---------------------------------------------------------------------------
  // 3 分组界面构件
  // ---------------------------------------------------------------------------

  Widget _buildGroupCard({
    required Key key,
    required FilmVaultTokens tokens,
    required String stepLabel,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.bgSurface,
        borderRadius: FilmVaultRadii.mdAll,
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: FilmVaultRadii.xsAll,
                ),
                child: Icon(icon, size: 15, color: tokens.accentText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: FilmVaultType.sectionTitle(
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          stepLabel,
                          style: FilmVaultType.microMono(
                            color: tokens.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      subtitle,
                      style: FilmVaultType.caption(color: tokens.textTertiary)
                          .copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildThemeSection(
    FilmVaultTokens tokens,
    SettingsProvider settings, {
    required bool isCompact,
  }) {
    final currentMode = settings.themeMode;
    final options = [
      (
        mode: ThemeMode.light,
        label: '浅色模式',
        desc: '光学纸感画册',
      ),
      (
        mode: ThemeMode.dark,
        label: '深色模式',
        desc: '低眩光印样台',
      ),
      (
        mode: ThemeMode.system,
        label: '跟随系统',
        desc: '自动匹配外观',
      ),
    ];

    return _buildGroupCard(
      key: const ValueKey('settings_group_theme'),
      tokens: tokens,
      stepLabel: '01',
      icon: Icons.palette_outlined,
      title: '外观主题风格',
      subtitle: '实时预览并持久化保存',
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: _ThemePreviewCard(
                key: ValueKey('theme_preview_${options[i].mode.name}'),
                tokens: tokens,
                mode: options[i].mode,
                label: options[i].label,
                desc: options[i].desc,
                selected: currentMode == options[i].mode,
                compact: isCompact,
                onTap: () async {
                  try {
                    await settings.setThemeMode(options[i].mode);
                  } catch (e) {
                    _showSnack('保存主题设置失败: $e', isError: true);
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileStorageSection(
    FilmVaultTokens tokens,
    VaultProvider vault,
    bool isCompact,
  ) {
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);
    return _buildGroupCard(
      key: const ValueKey('settings_group_storage'),
      tokens: tokens,
      stepLabel: '02',
      icon: Icons.shield_outlined,
      title: '本地底片库存储',
      subtitle: '应用专属沙盒安全隔离',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: tokens.bgSurfaceSubtle,
              borderRadius: FilmVaultRadii.smAll,
              border: Border.all(color: tokens.borderSubtle, width: 1),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.photo_library_outlined,
                  size: 16,
                  color: tokens.accentText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                    style: FilmVaultType.mono(
                      fontSize: 12.5,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            kIsWeb
                ? '网页模式下数据保存在当前浏览器本地存储空间中，清理站点数据会一并清除记录。'
                : '照片与档案均保存在应用专属沙盒中，删除系统相册原图不影响本卷；卸载应用前请先导出备份。',
            style: FilmVaultType.caption(color: tokens.textSecondary)
                .copyWith(fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopStorageSection(
    FilmVaultTokens tokens,
    SettingsProvider settings,
    VaultProvider vault, {
    required bool isCompact,
  }) {
    final effectivePath = settings.effectiveStoragePath;
    final isPortable = settings.isPortableMode;
    final isCustom = settings.isCustomMode;
    final isDefault = settings.isDefaultMode;
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);
    final buttonHeight = isCompact ? FilmVaultSpacing.minTouch : 34.0;

    final badgeColor = isPortable
        ? tokens.statusShooting
        : isCustom
            ? tokens.accentText
            : tokens.textSecondary;
    final badgeBg = isPortable
        ? tokens.statusShootingBg
        : isCustom
            ? tokens.accentSoft
            : tokens.bgSurfaceSubtle;
    final badgeLabel = isPortable
        ? '绿色便携'
        : isCustom
            ? '自定义路径'
            : '系统默认';

    return _buildGroupCard(
      key: const ValueKey('settings_group_storage'),
      tokens: tokens,
      stepLabel: '02',
      icon: Icons.sd_storage_outlined,
      title: '底片存储模式与位置',
      subtitle: '${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: badgeBg,
          borderRadius: FilmVaultRadii.fullAll,
        ),
        child: Text(
          badgeLabel,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: badgeColor,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 3 档存储模式选择器
          Row(
            children: [
              Expanded(
                child: _StorageModeChip(
                  key: const ValueKey('storage_mode_default'),
                  tokens: tokens,
                  icon: Icons.computer_outlined,
                  label: '系统默认',
                  selected: isDefault,
                  compact: isCompact,
                  onTap: isDefault || _isProcessing
                      ? null
                      : () => _resetToDefault(settings, vault),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StorageModeChip(
                  key: const ValueKey('storage_mode_portable'),
                  tokens: tokens,
                  icon: Icons.sd_storage_outlined,
                  label: '便携模式',
                  selected: isPortable,
                  compact: isCompact,
                  onTap: isPortable || _isProcessing
                      ? null
                      : () => _enablePortableMode(settings, vault),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StorageModeChip(
                  key: const ValueKey('storage_mode_custom'),
                  tokens: tokens,
                  icon: Icons.folder_outlined,
                  label: '自定义路径',
                  selected: isCustom,
                  compact: isCompact,
                  onTap: _isProcessing
                      ? null
                      : () => _pickAndChangeStoragePath(settings, vault),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 当前路径展示 + 复制路径
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(
              color: tokens.bgSurfaceSubtle,
              borderRadius: FilmVaultRadii.smAll,
              border: Border.all(color: tokens.borderSubtle, width: 1),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.folder_copy_outlined,
                  size: 15,
                  color: tokens.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: effectivePath.isEmpty ? '正在获取路径…' : effectivePath,
                    child: InkWell(
                      onTap: effectivePath.isEmpty
                          ? null
                          : () => _copyPath(effectivePath),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          effectivePath.isEmpty ? '正在获取路径…' : effectivePath,
                          key: const ValueKey('storage_effective_path'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FilmVaultType.mono(
                            fontSize: 11.5,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('storage_copy_path_button'),
                  tooltip: '复制路径到剪贴板',
                  onPressed: effectivePath.isEmpty
                      ? null
                      : () => _copyPath(effectivePath),
                  style: IconButton.styleFrom(
                    minimumSize: Size.square(
                      isCompact ? FilmVaultSpacing.minTouch : 32,
                    ),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.copy_outlined,
                    size: 16,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (_isProcessing)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tokens.accentText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _processingMessage ?? '正在迁移底片文件，请稍候…',
                      style: FilmVaultType.caption(color: tokens.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!isPortable)
                  ElevatedButton.icon(
                    onPressed: () => _enablePortableMode(settings, vault),
                    icon: const Icon(Icons.sd_storage_outlined, size: 15),
                    label: const Text('一键开启便携模式'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tokens.accentBg,
                      foregroundColor: tokens.textOnAccent,
                      elevation: 0,
                      minimumSize: Size(0, buttonHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const RoundedRectangleBorder(
                        borderRadius: FilmVaultRadii.smAll,
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _pickAndChangeStoragePath(settings, vault),
                  icon: Icon(
                    Icons.folder_open_outlined,
                    size: 15,
                    color: tokens.textPrimary,
                  ),
                  label: Text(
                    '自定义存储文件夹...',
                    style: FilmVaultType.caption(color: tokens.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(0, buttonHeight),
                    side: BorderSide(color: tokens.borderDefault, width: 1),
                    shape: const RoundedRectangleBorder(
                      borderRadius: FilmVaultRadii.smAll,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openInFileManager(effectivePath),
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: 15,
                    color: tokens.textSecondary,
                  ),
                  label: Text(
                    _fileManagerButtonLabel(),
                    style: FilmVaultType.caption(color: tokens.textSecondary),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(0, buttonHeight),
                    side: BorderSide(color: tokens.borderSubtle, width: 1),
                    shape: const RoundedRectangleBorder(
                      borderRadius: FilmVaultRadii.smAll,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                if (!isDefault)
                  TextButton.icon(
                    onPressed: () => _resetToDefault(settings, vault),
                    icon: Icon(
                      Icons.restore_rounded,
                      size: 15,
                      color: tokens.textTertiary,
                    ),
                    label: Text(
                      '恢复系统默认路径',
                      style: FilmVaultType.caption(color: tokens.textTertiary),
                    ),
                    style: TextButton.styleFrom(
                      minimumSize: Size(0, buttonHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: const RoundedRectangleBorder(
                        borderRadius: FilmVaultRadii.smAll,
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            '绿色便携模式将底片与索引保存在软件同级 FilmVaultData 目录，随拷随走；切换模式或自定义路径时支持带确认与回滚保护的自动迁移。',
            style: FilmVaultType.caption(color: tokens.textTertiary)
                .copyWith(fontSize: 11.5, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildBackupSection(
    FilmVaultTokens tokens,
    SettingsProvider settings,
    VaultProvider vault, {
    required bool isCompact,
  }) {
    final buttonHeight = isCompact ? FilmVaultSpacing.minTouch : 36.0;
    return _buildGroupCard(
      key: const ValueKey('settings_group_backup'),
      tokens: tokens,
      stepLabel: '03',
      icon: Icons.backup_outlined,
      title: '数据备份与恢复',
      subtitle: kIsWeb
          ? '网页端暂不支持本地 ZIP 打包，请在桌面端或移动端使用'
          : '流式打包 vault_metadata.json 与全部底片为 ZIP',
      child: _isProcessing && _processingMessage != null
          ? Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: tokens.accentText,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _processingMessage!,
                    style: FilmVaultType.caption(color: tokens.textSecondary),
                  ),
                ),
              ],
            )
          : Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('settings_export_zip_button'),
                  onPressed: _isProcessing ? null : () => _exportBackup(settings),
                  icon: Icon(
                    Icons.archive_outlined,
                    size: 16,
                    color: tokens.accentText,
                  ),
                  label: Text(
                    '导出全库备份 (.zip)',
                    style: FilmVaultType.body(
                      desktop: !isCompact,
                      color: tokens.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(0, buttonHeight),
                    side: BorderSide(color: tokens.borderDefault, width: 1),
                    shape: const RoundedRectangleBorder(
                      borderRadius: FilmVaultRadii.smAll,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('settings_restore_zip_button'),
                  onPressed: _isProcessing
                      ? null
                      : () => _restoreBackup(settings, vault),
                  icon: Icon(
                    Icons.restore_page_outlined,
                    size: 16,
                    color: tokens.danger,
                  ),
                  label: Text(
                    '从备份恢复',
                    style: FilmVaultType.body(
                      desktop: !isCompact,
                      color: tokens.danger,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: tokens.dangerBg,
                    minimumSize: Size(0, buttonHeight),
                    side: BorderSide(
                      color: tokens.danger.withValues(alpha: 0.28),
                      width: 1,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: FilmVaultRadii.smAll,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool isCompact,
    required bool isDesktopStorage,
  }) {
    return Container(
      constraints: BoxConstraints(minHeight: isCompact ? 56 : 58),
      padding: EdgeInsets.fromLTRB(isCompact ? 6 : 22, 8, isCompact ? 16 : 10, 8),
      child: Row(
        children: [
          if (isCompact) ...[
            IconButton(
              icon: Icon(
                Icons.arrow_back_rounded,
                color: tokens.textPrimary,
                size: 22,
              ),
              tooltip: '返回',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                padding: EdgeInsets.zero,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 4),
          ] else ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tokens.accentSoft,
                borderRadius: FilmVaultRadii.xsAll,
              ),
              child: Icon(
                Icons.settings_outlined,
                color: tokens.accentText,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '应用偏好设置',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.pageTitle(
                    desktop: !isCompact,
                    color: tokens.textPrimary,
                  ),
                ),
                if (!isCompact)
                  Text(
                    isDesktopStorage
                        ? '外观主题、底片存储模式与全库备份'
                        : '外观主题与本地底片库备份',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.caption(color: tokens.textTertiary)
                        .copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                  ),
              ],
            ),
          ),
          if (!isCompact)
            IconButton(
              icon: Icon(
                Icons.close_rounded,
                color: tokens.textSecondary,
                size: 20,
              ),
              tooltip: '关闭设置',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                padding: EdgeInsets.zero,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < StorageSettingsDialog.dialogBreakpoint;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: isCompact
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: isCompact
            ? const BoxConstraints.expand()
            : BoxConstraints(
                maxWidth: (screenSize.width - 40).clamp(280.0, 660.0),
                maxHeight: screenSize.height * 0.88,
              ),
        child: Container(
          key: ValueKey(
            isCompact ? 'settings_fullscreen_page' : 'settings_dialog',
          ),
          decoration: BoxDecoration(
            color: tokens.bgCanvas,
            borderRadius: isCompact ? BorderRadius.zero : FilmVaultRadii.lgAll,
            border: isCompact
                ? null
                : Border.all(color: tokens.borderDefault, width: 1),
            boxShadow: isCompact ? null : tokens.modalShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: Consumer2<SettingsProvider, VaultProvider>(
              builder: (context, settings, vault, _) {
                final isDesktopStorage =
                    settings.storageService.canManageDesktopStorage;
                return SafeArea(
                  top: isCompact,
                  bottom: isCompact,
                  child: Column(
                    mainAxisSize:
                        isCompact ? MainAxisSize.max : MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(
                        color: tokens.bgSurfaceElevated,
                        child: _buildHeader(
                          context,
                          tokens,
                          isCompact: isCompact,
                          isDesktopStorage: isDesktopStorage,
                        ),
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: tokens.borderSubtle,
                      ),
                      Flexible(
                        fit: isCompact ? FlexFit.tight : FlexFit.loose,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(isCompact ? 16 : 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildThemeSection(
                                tokens,
                                settings,
                                isCompact: isCompact,
                              ),
                              const SizedBox(height: 14),
                              if (isDesktopStorage)
                                _buildDesktopStorageSection(
                                  tokens,
                                  settings,
                                  vault,
                                  isCompact: isCompact,
                                )
                              else
                                _buildMobileStorageSection(
                                  tokens,
                                  vault,
                                  isCompact,
                                ),
                              const SizedBox(height: 14),
                              _buildBackupSection(
                                tokens,
                                settings,
                                vault,
                                isCompact: isCompact,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 可视化外观主题预览卡片：内嵌迷你界面示意图 + 选中钴蓝边框
class _ThemePreviewCard extends StatelessWidget {
  final FilmVaultTokens tokens;
  final ThemeMode mode;
  final String label;
  final String desc;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _ThemePreviewCard({
    super.key,
    required this.tokens,
    required this.mode,
    required this.label,
    required this.desc,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  Widget _buildMiniPreview() {
    Widget half(FilmVaultTokens t) {
      return ColoredBox(
        color: t.bgCanvas,
        child: Row(
          children: [
            Container(width: 10, color: t.bgSidebar),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: t.accentBg,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: t.bgSurface,
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: t.borderSubtle,
                                  width: 0.7,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: t.bgSurface,
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: t.borderSubtle,
                                  width: 0.7,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final preview = switch (mode) {
      ThemeMode.light => half(FilmVaultTokens.light),
      ThemeMode.dark => half(FilmVaultTokens.dark),
      ThemeMode.system => Row(
          children: [
            Expanded(child: half(FilmVaultTokens.light)),
            Expanded(child: half(FilmVaultTokens.dark)),
          ],
        ),
    };

    return Container(
      height: compact ? 44 : 52,
      decoration: BoxDecoration(
        borderRadius: FilmVaultRadii.xsAll,
        border: Border.all(
          color: selected ? tokens.accentBg.withValues(alpha: 0.5) : tokens.borderSubtle,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: preview,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? tokens.accentSoft : tokens.bgSurfaceSubtle,
      borderRadius: FilmVaultRadii.smAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: FilmVaultRadii.smAll,
        hoverColor: tokens.bgSurfaceHover,
        child: Container(
          padding: EdgeInsets.all(compact ? 8 : 10),
          decoration: BoxDecoration(
            borderRadius: FilmVaultRadii.smAll,
            border: Border.all(
              color: selected ? tokens.accentBg : tokens.borderSubtle,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMiniPreview(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FilmVaultType.caption(
                        color: selected ? tokens.accentText : tokens.textPrimary,
                      ).copyWith(
                        fontSize: compact ? 11.5 : 12.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 14,
                      color: tokens.accentText,
                    ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                desc,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StorageModeChip extends StatelessWidget {
  final FilmVaultTokens tokens;
  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback? onTap;

  const _StorageModeChip({
    super.key,
    required this.tokens,
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? tokens.accentText : tokens.textSecondary;
    return Material(
      color: selected ? tokens.accentSoft : tokens.bgSurfaceSubtle,
      borderRadius: FilmVaultRadii.smAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: FilmVaultRadii.smAll,
        hoverColor: tokens.bgSurfaceHover,
        child: Container(
          constraints: BoxConstraints(
            minHeight: compact ? FilmVaultSpacing.minTouch : 38,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: FilmVaultRadii.smAll,
            border: Border.all(
              color: selected ? tokens.accentBg : tokens.borderSubtle,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
