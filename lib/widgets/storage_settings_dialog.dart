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

  // ---------------------------------------------------------------------------
  // 通用反馈与弹窗构件
  // ---------------------------------------------------------------------------

  void _showSuccessSnack(String message, {Duration? duration}) {
    if (!mounted) return;
    final colors = AppTheme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: duration ?? const Duration(seconds: 2),
        backgroundColor: colors.surfaceElevated,
        content: Row(
          children: [
            Icon(Icons.check_circle, color: colors.success, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: AppType.base(color: colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoSnack(String message, {Duration? duration}) {
    if (!mounted) return;
    final colors = AppTheme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: duration ?? const Duration(seconds: 2),
        backgroundColor: colors.surfaceElevated,
        content: Text(
          message,
          style: AppType.base(color: colors.textPrimary),
        ),
      ),
    );
  }

  void _showErrorSnack(String message) {
    if (!mounted) return;
    final colors = AppTheme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: colors.danger,
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  /// 通用确认弹窗外框：宽 360 桌面 / 视口-48 移动，圆角 8，内距 16
  Widget _buildConfirmDialog({
    required AppColors colors,
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: AppRadius.lgAll,
            border: Border.all(
              color: colors.borderStrong,
              width: AppStroke.hairline,
            ),
            boxShadow: [colors.shadowFloat],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: iconColor, size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          title,
                          style: AppType.lg(color: colors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  content,
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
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
    required AppColors colors,
    required bool touch,
    required String label,
    required Object? result,
    required Color color,
  }) {
    return TextButton(
      onPressed: () => Navigator.of(ctx).pop(result),
      style: TextButton.styleFrom(
        minimumSize: Size(0, touch ? AppBreakpoints.minTouch : 32),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        foregroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
      ),
      child: Text(
        label,
        style: AppType.base(color: color).copyWith(
          fontWeight: AppType.wMedium,
        ),
      ),
    );
  }

  Widget _dialogPrimaryButton({
    required BuildContext ctx,
    required AppColors colors,
    required bool touch,
    required String label,
    required Object? result,
    IconData? icon,
  }) {
    final style = ElevatedButton.styleFrom(
      backgroundColor: colors.accent,
      foregroundColor: colors.onAccent,
      elevation: 0,
      minimumSize: Size(0, touch ? AppBreakpoints.minTouch : 32),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
    );
    final text = Text(
      label,
      style: AppType.base(color: colors.onAccent).copyWith(
        fontWeight: AppType.wMedium,
      ),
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
    required AppColors colors,
    required bool touch,
    required String label,
    required Object? result,
  }) {
    final foreground =
        colors.isDark ? const Color(0xFF111112) : const Color(0xFFFFFFFF);
    return ElevatedButton(
      onPressed: () => Navigator.of(ctx).pop(result),
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.danger,
        foregroundColor: foreground,
        elevation: 0,
        minimumSize: Size(0, touch ? AppBreakpoints.minTouch : 32),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
      ),
      child: Text(
        label,
        style: AppType.base(color: foreground).copyWith(
          fontWeight: AppType.wMedium,
        ),
      ),
    );
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    _showInfoSnack('已复制存储路径到剪贴板', duration: const Duration(seconds: 1));
  }

  // ---------------------------------------------------------------------------
  // 业务逻辑（保持原有行为不变）
  // ---------------------------------------------------------------------------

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
      _showErrorSnack('打开目录失败: $e');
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
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    bool migrateExisting = true;

    // 如果当前已有底片，弹出二次确认与数据迁移提示
    if (totalPhotos > 0 && mounted) {
      final colors = AppTheme.of(context);
      final touch =
          MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => _buildConfirmDialog(
          colors: colors,
          icon: Icons.sd_storage_outlined,
          iconColor: colors.accentText,
          title: '开启绿色便携模式',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '便携模式下，底片与档案元数据将一并保存在当前软件所在目录下：',
                style: AppType.base(color: colors.textSecondary)
                    .copyWith(height: 1.4),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant,
                  borderRadius: AppRadius.smAll,
                  border: Border.all(
                    color: colors.border,
                    width: AppStroke.hairline,
                  ),
                ),
                child: SelectableText(
                  portablePath,
                  style: AppType.monoSm(color: colors.accentText),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到此便携目录？',
                style: AppType.base(color: colors.textPrimary).copyWith(
                  fontWeight: AppType.wMedium,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '• 推荐选择「同步迁移现有底片」：将所有底片与档案索引随软件整合在一起。拷贝软件文件夹到移动硬盘或插到其他电脑，随插随用，数据完整无遗漏。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                style: AppType.sm(color: colors.textMuted)
                    .copyWith(height: 1.5),
              ),
            ],
          ),
          actions: [
            _dialogTextButton(
              ctx: ctx,
              colors: colors,
              touch: touch,
              label: '取消',
              result: null,
              color: colors.textMuted,
            ),
            _dialogTextButton(
              ctx: ctx,
              colors: colors,
              touch: touch,
              label: '仅对新导入生效',
              result: false,
              color: colors.textSecondary,
            ),
            _dialogPrimaryButton(
              ctx: ctx,
              colors: colors,
              touch: touch,
              label: '同步迁移现有底片（推荐）',
              result: true,
              icon: Icons.check,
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
        _showSuccessSnack(
          migrateExisting && count > 0
              ? '已开启绿色便携模式！已成功迁移 $count 张底片与档案元数据至软件同级目录。'
              : '已开启绿色便携模式！底片与档案元数据将随软件保存在同级目录，随拷随走。',
        );
      }
    } catch (e) {
      _showErrorSnack('开启便携模式失败: $e');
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
      final String? selectedDirectory =
          await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择底片库自定义存储文件夹（如 D 盘、移动固态硬盘）',
      );

      if (selectedDirectory == null || selectedDirectory.trim().isEmpty) {
        return;
      }

      final newPath = selectedDirectory.trim();
      final totalPhotos =
          vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

      bool migrateExisting = true;

      // 如果当前已有底片，弹出二次确认与迁移选择
      if (totalPhotos > 0 && mounted) {
        final colors = AppTheme.of(context);
        final touch =
            MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
        final choice = await showDialog<bool>(
          context: context,
          builder: (ctx) => _buildConfirmDialog(
            colors: colors,
            icon: Icons.drive_file_move_outlined,
            iconColor: colors.accentText,
            title: '底片文件迁移',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '您选择将底片存储路径更改为：',
                  style: AppType.base(color: colors.textSecondary)
                      .copyWith(height: 1.4),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: colors.border,
                      width: AppStroke.hairline,
                    ),
                  ),
                  child: SelectableText(
                    newPath,
                    style: AppType.monoSm(color: colors.accentText),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到新目录？',
                  style: AppType.base(color: colors.textPrimary).copyWith(
                    fontWeight: AppType.wMedium,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '• 推荐选择「同步迁移现有底片」，现有底片与后续新导入均统一保存在新路径中。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                  style: AppType.sm(color: colors.textMuted)
                      .copyWith(height: 1.5),
                ),
              ],
            ),
            actions: [
              _dialogTextButton(
                ctx: ctx,
                colors: colors,
                touch: touch,
                label: '取消',
                result: null,
                color: colors.textMuted,
              ),
              _dialogTextButton(
                ctx: ctx,
                colors: colors,
                touch: touch,
                label: '仅对新导入生效',
                result: false,
                color: colors.textSecondary,
              ),
              _dialogPrimaryButton(
                ctx: ctx,
                colors: colors,
                touch: touch,
                label: '同步迁移现有底片（推荐）',
                result: true,
                icon: Icons.check,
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
        _showSuccessSnack(
          migrateExisting && count > 0
              ? '底片存储路径已更新，并成功迁移 $count 张底片文件！'
              : '底片存储路径已更新！后续导入底片将保存在新目录。',
        );
      }
    } catch (e) {
      _showErrorSnack('设置存储路径失败: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// 导出全库 ZIP 备份包（打包 vault_metadata.json + photos/）
  Future<void> _exportBackup(SettingsProvider settings) async {
    if (kIsWeb) {
      _showInfoSnack(
        'Web 网页模式暂不支持本地物理目录 ZIP 打包，请在移动端或桌面端导出全库备份。',
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在打包档案与底片照片为 ZIP，请稍候...';
    });

    try {
      final backupService =
          VaultBackupService(storageService: settings.storageService);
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
        _showSuccessSnack(
          '备份导出成功！共打包 ${result.rollCount} 卷胶卷、${result.photoFileCount} 张底片。',
        );
      }
    } catch (e) {
      _showErrorSnack('导出备份失败: $e');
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
      _showInfoSnack(
        'Web 网页模式暂不支持从 ZIP 备份包恢复，请在移动端或桌面端操作。',
      );
      return;
    }

    final colors = AppTheme.of(context);
    final touch =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _buildConfirmDialog(
        colors: colors,
        icon: Icons.warning_amber_rounded,
        iconColor: colors.danger,
        title: '确认从备份覆盖恢复？',
        content: Text(
          '恢复操作会先校验备份包完整性，随后使用备份中的胶卷档案、相机与底片照片覆盖当前所有本地数据，且不可撤销。\n\n建议先点击「导出全库备份 (.zip)」留存当前数据后再继续。',
          style: AppType.base(color: colors.textSecondary)
              .copyWith(height: 1.5),
        ),
        actions: [
          _dialogTextButton(
            ctx: ctx,
            colors: colors,
            touch: touch,
            label: '取消',
            result: false,
            color: colors.textMuted,
          ),
          _dialogDangerButton(
            ctx: ctx,
            colors: colors,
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
        withData: true,
      );

      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;

      Uint8List? zipBytes = file.bytes;
      if ((zipBytes == null || zipBytes.isEmpty) &&
          file.path != null &&
          file.path!.isNotEmpty) {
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

      final backupService =
          VaultBackupService(storageService: settings.storageService);
      final restored = await backupService.restoreBackupFromBytes(zipBytes);
      await vault.reloadFromStorage();

      if (mounted) {
        _showSuccessSnack(
          '备份恢复完成！已还原 ${restored.rollCount} 卷胶卷、${restored.cameraCount} 台相机与 ${restored.photoFileCount} 张底片。',
        );
      }
    } catch (e) {
      _showErrorSnack('恢复备份失败: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processingMessage = null;
        });
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 界面区块
  // ---------------------------------------------------------------------------

  Widget _sectionDivider(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Container(height: AppStroke.hairline, color: colors.border),
    );
  }

  Widget _sectionTitle(
    AppColors colors,
    IconData icon,
    String title, {
    bool desktop = false,
    Color? iconColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor ?? colors.accentText),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: AppType.base(desktop: desktop, color: colors.textPrimary)
              .copyWith(fontWeight: AppType.wMedium),
        ),
      ],
    );
  }

  /// 三态外观主题切换选项组（4px 圆角，中性底，选中 1.5px accent 描边）
  Widget _buildThemeModeSelector(
    BuildContext context,
    SettingsProvider settings, {
    required bool compact,
  }) {
    final colors = AppTheme.of(context);
    final currentMode = settings.themeMode;

    final options = [
      (
        mode: ThemeMode.dark,
        label: '深色模式',
        desc: '经典暗房 · 沉浸护眼',
        icon: Icons.dark_mode_outlined,
      ),
      (
        mode: ThemeMode.light,
        label: '浅色模式',
        desc: '明亮纸感 · 胶卷典藏',
        icon: Icons.light_mode_outlined,
      ),
      (
        mode: ThemeMode.system,
        label: '跟随系统',
        desc: '自动匹配系统设置',
        icon: Icons.brightness_auto_outlined,
      ),
    ];

    return Row(
      children: options.map((opt) {
        final isSelected = currentMode == opt.mode;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: opt.mode != ThemeMode.system ? AppSpacing.sm : 0.0,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: AppRadius.smAll,
                onTap: () async {
                  try {
                    await settings.setThemeMode(opt.mode);
                  } catch (e) {
                    _showErrorSnack('保存主题设置失败: $e');
                  }
                },
                child: AnimatedContainer(
                  duration: AppMotion.panelIn,
                  curve: AppMotion.curve,
                  constraints: BoxConstraints(minHeight: compact ? 72.0 : 64.0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colors.accent
                            .withValues(alpha: colors.isDark ? 0.12 : 0.10)
                        : colors.surfaceVariant,
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: isSelected ? colors.accent : colors.border,
                      width: isSelected ? 1.5 : AppStroke.hairline,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        opt.icon,
                        size: 20,
                        color: isSelected
                            ? colors.accentText
                            : colors.textSecondary,
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      Text(
                        opt.label,
                        textAlign: TextAlign.center,
                        style: AppType.base(
                          desktop: !compact,
                          color: isSelected
                              ? colors.accentText
                              : colors.textPrimary,
                        ).copyWith(
                          fontWeight: isSelected
                              ? AppType.wMedium
                              : AppType.wRegular,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        opt.desc,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.xs(
                          desktop: !compact,
                          color: isSelected
                              ? colors.accentText
                              : colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildThemeSection(
    BuildContext context,
    SettingsProvider settings,
    AppColors colors,
    bool compact,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          colors,
          Icons.palette_outlined,
          '外观主题风格',
          desktop: !compact,
        ),
        const SizedBox(height: AppSpacing.md),
        _buildThemeModeSelector(context, settings, compact: compact),
      ],
    );
  }

  Widget _buildMobileStorageSection(
    BuildContext context,
    SettingsProvider settings,
    VaultProvider vault,
    AppColors colors,
    bool compact,
  ) {
    final desktop = !compact;
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          colors,
          Icons.shield_outlined,
          '本地底片库存储',
          desktop: desktop,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 16,
              color: colors.accentText,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '当前底片库: ',
                      style: AppType.base(
                        desktop: desktop,
                        color: colors.textPrimary,
                      ).copyWith(fontWeight: AppType.wMedium),
                    ),
                    TextSpan(
                      text:
                          '${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                      style: AppType.monoSm(color: colors.textPrimary),
                    ),
                  ],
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
          style: AppType.sm(desktop: desktop, color: colors.textSecondary)
              .copyWith(height: 1.5),
        ),
      ],
    );
  }

  Widget _buildDesktopStorageSection(
    BuildContext context,
    SettingsProvider settings,
    VaultProvider vault,
    AppColors colors,
    bool compact,
  ) {
    final desktop = !compact;
    final touch = compact;
    final effectivePath = settings.effectiveStoragePath;
    final isPortable = settings.isPortableMode;
    final isCustom = settings.isCustomMode;
    final isDefault = settings.isDefaultMode;
    final totalPhotos =
        vault.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    final modeIcon = isPortable
        ? Icons.sd_storage_outlined
        : isCustom
            ? Icons.folder_outlined
            : Icons.computer_outlined;
    final modeLabel = isPortable
        ? '绿色便携模式 (随软件)'
        : isCustom
            ? '自定义指定路径'
            : '系统默认路径';
    final statusColor = isPortable
        ? colors.portableGreenText
        : isCustom
            ? colors.accentText
            : colors.textMuted;
    final pathColor = isPortable
        ? colors.portableGreenText
        : isCustom
            ? colors.accentText
            : colors.textSecondary;
    final buttonHeight = touch ? AppBreakpoints.minTouch : 32.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle(
              colors,
              modeIcon,
              '底片存储模式与位置',
              desktop: desktop,
              iconColor: isPortable
                  ? colors.portableGreenText
                  : isCustom
                      ? colors.accentText
                      : colors.textSecondary,
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: isPortable
                    ? colors.portableGreenText.withValues(alpha: 0.12)
                    : isCustom
                        ? colors.accent.withValues(alpha: 0.12)
                        : colors.surfaceVariant,
                borderRadius: AppRadius.smAll,
                border: Border.all(
                  color: isPortable
                      ? colors.portableGreenText.withValues(alpha: 0.5)
                      : isCustom
                          ? colors.accent.withValues(alpha: 0.5)
                          : colors.border,
                  width: AppStroke.hairline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(modeIcon, size: 13, color: statusColor),
                  if (isPortable) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    modeLabel,
                    style: AppType.sm(
                      color: statusColor,
                      fontWeight: AppType.wMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // 平铺键值路径行（左图标 + 名称，右等宽路径，点击复制）
        Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.border, width: AppStroke.hairline),
              bottom:
                  BorderSide(color: colors.border, width: AppStroke.hairline),
            ),
          ),
          child: Row(
            children: [
              Icon(modeIcon, size: 16, color: colors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '存储路径',
                style: AppType.sm(desktop: desktop, color: colors.textSecondary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Tooltip(
                  message: effectivePath.isEmpty ? '正在获取路径...' : effectivePath,
                  child: InkWell(
                    borderRadius: AppRadius.smAll,
                    onTap: effectivePath.isEmpty
                        ? null
                        : () => _copyPath(effectivePath),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Text(
                        effectivePath.isEmpty ? '正在获取路径...' : effectivePath,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.monoSm(color: pathColor),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                icon: Icon(
                  Icons.copy_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                tooltip: '复制路径到剪贴板',
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(
                  minWidth: touch ? AppBreakpoints.minTouch : 32.0,
                  minHeight: touch ? AppBreakpoints.minTouch : 32.0,
                ),
                onPressed: effectivePath.isEmpty
                    ? null
                    : () => _copyPath(effectivePath),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 容量 / 计数行（等宽数字）
        Row(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 14,
              color: colors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '当前底片库: ',
                      style: AppType.sm(
                        desktop: desktop,
                        color: colors.textMuted,
                      ),
                    ),
                    TextSpan(
                      text:
                          '${vault.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                      style: AppType.monoSm(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.md),

        // 存储操作按钮行
        if (_isProcessing)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  '正在迁移底片文件，请稍候...',
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (isPortable)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.portableGreenText.withValues(alpha: 0.12),
                    borderRadius: AppRadius.smAll,
                    border: Border.all(
                      color: colors.portableGreenText.withValues(alpha: 0.5),
                      width: AppStroke.hairline,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 14,
                        color: colors.portableGreenText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '已是便携模式 (随拷随走)',
                        style: AppType.sm(
                          color: colors.portableGreenText,
                          fontWeight: AppType.wMedium,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () => _enablePortableMode(settings, vault),
                  icon: const Icon(Icons.sd_storage_outlined, size: 16),
                  label: const Text('一键开启便携模式'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: Size(0, buttonHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.smAll,
                    ),
                    elevation: 0,
                  ),
                ),

              // 自定义存储文件夹按钮
              OutlinedButton.icon(
                onPressed: () => _pickAndChangeStoragePath(settings, vault),
                icon: Icon(
                  Icons.folder_open_outlined,
                  size: 15,
                  color: colors.textPrimary,
                ),
                label: Text(
                  '自定义存储文件夹...',
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textPrimary,
                    fontWeight: AppType.wMedium,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  side: BorderSide(
                    color: colors.borderStrong,
                    width: AppStroke.hairline,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.smAll,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                ),
              ),

              // 在文件管理器中打开
              OutlinedButton.icon(
                onPressed: () => _openInFileManager(effectivePath),
                icon: Icon(
                  Icons.open_in_new,
                  size: 15,
                  color: colors.textSecondary,
                ),
                label: Text(
                  _fileManagerButtonLabel(),
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textSecondary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  side: BorderSide(
                    color: colors.border,
                    width: AppStroke.hairline,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.smAll,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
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
                        _showInfoSnack('已恢复为系统默认存储路径');
                      }
                    } catch (e) {
                      _showErrorSnack('恢复默认路径失败: $e');
                    }
                  },
                  icon: Icon(Icons.restore, size: 15, color: colors.textMuted),
                  label: Text(
                    '恢复系统默认路径',
                    style: AppType.sm(color: colors.textMuted),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: Size(0, buttonHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    foregroundColor: colors.textMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.smAll,
                    ),
                  ),
                ),
            ],
          ),

        const SizedBox(height: AppSpacing.md),

        // 存储方案指南（平铺注记）
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.lightbulb_outline,
                size: 15,
                color: colors.accentText,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '存储方案指南',
                    style: AppType.sm(
                      desktop: desktop,
                      color: colors.accentText,
                      fontWeight: AppType.wMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '• 绿色便携模式：底片库与档案索引（vault_metadata.json）自动保存在软件执行目录旁的 FilmVaultData。拷贝整个文件夹到移动硬盘或 U 盘，插到其他电脑即可完整继承档案！\n• 自定义文件夹：可将底片与档案索引统一存放在电脑任意分区或外接 NAS / 高速移动固态硬盘（PSSD）中。',
                    style: AppType.sm(
                      desktop: desktop,
                      color: colors.textSecondary,
                    ).copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBackupSection(
    BuildContext context,
    SettingsProvider settings,
    VaultProvider vault,
    AppColors colors,
    bool compact,
  ) {
    final desktop = !compact;
    final touch = compact;
    final buttonHeight = touch ? AppBreakpoints.minTouch : 32.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          colors,
          Icons.backup_outlined,
          '数据备份与恢复',
          desktop: desktop,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          kIsWeb
              ? '网页端受浏览器沙盒限制暂不支持本地 ZIP 打包，请在移动端或桌面端使用全库备份与跨设备迁移。'
              : '将档案元数据与全部底片照片打包为单个 ZIP 文件，可用于换机迁移或在卸载应用前安全留存。',
          style: AppType.sm(desktop: desktop, color: colors.textMuted)
              .copyWith(height: 1.4),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isProcessing && _processingMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    _processingMessage!,
                    style: AppType.sm(
                      desktop: desktop,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : () => _exportBackup(settings),
                icon: Icon(
                  Icons.archive_outlined,
                  size: 16,
                  color: colors.accentText,
                ),
                label: Text(
                  '导出全库备份 (.zip)',
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textPrimary,
                    fontWeight: AppType.wMedium,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  side: BorderSide(
                    color: colors.borderStrong,
                    width: AppStroke.hairline,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.smAll,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed:
                    _isProcessing ? null : () => _restoreBackup(settings, vault),
                icon: Icon(
                  Icons.restore_page_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                label: Text(
                  '从备份恢复',
                  style: AppType.sm(
                    desktop: desktop,
                    color: colors.textSecondary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  side: BorderSide(
                    color: colors.border,
                    width: AppStroke.hairline,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.smAll,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppColors colors, {
    required bool compact,
    required bool isDesktopStorage,
  }) {
    if (compact) {
      return SizedBox(
        height: 56,
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              icon: Icon(Icons.arrow_back, color: colors.textPrimary, size: 22),
              tooltip: '返回',
              constraints: const BoxConstraints(
                minWidth: AppBreakpoints.minTouch,
                minHeight: AppBreakpoints.minTouch,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                '应用偏好设置',
                style: AppType.lg(color: colors.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Icon(Icons.settings_outlined, color: colors.accentText, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '应用偏好设置',
                  style: AppType.lg(desktop: true, color: colors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  isDesktopStorage
                      ? '外观主题模式与底片存储路径管理'
                      : '外观主题模式与本地底片库备份',
                  style: AppType.sm(
                    desktop: true,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, color: colors.textMuted, size: 20),
            tooltip: '关闭设置',
            constraints: const BoxConstraints(
              minWidth: AppBreakpoints.minTouch,
              minHeight: AppBreakpoints.minTouch,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < AppBreakpoints.compactMax;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      insetPadding: isCompact
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
      child: ConstrainedBox(
        constraints: isCompact
            ? const BoxConstraints.expand()
            : BoxConstraints(
                maxWidth: (screenSize.width - 32)
                    .clamp(280.0, AppBreakpoints.dialogWide),
                maxHeight: screenSize.height * 0.85,
              ),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: isCompact ? BorderRadius.zero : AppRadius.lgAll,
            border: isCompact
                ? null
                : Border.all(
                    color: colors.borderStrong,
                    width: AppStroke.hairline,
                  ),
            boxShadow: isCompact ? null : [colors.shadowFloat],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: Consumer2<SettingsProvider, VaultProvider>(
              builder: (context, settings, vault, _) {
                final isDesktopStorage =
                    settings.storageService.canManageDesktopStorage;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(
                      context,
                      colors,
                      compact: isCompact,
                      isDesktopStorage: isDesktopStorage,
                    ),
                    Container(
                      height: AppStroke.hairline,
                      color: colors.border,
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          isCompact ? AppSpacing.lg : AppSpacing.xl,
                          AppSpacing.lg,
                          isCompact ? AppSpacing.lg : AppSpacing.xl,
                          AppSpacing.xl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildThemeSection(
                              context,
                              settings,
                              colors,
                              isCompact,
                            ),
                            _sectionDivider(colors),
                            if (!isDesktopStorage)
                              _buildMobileStorageSection(
                                context,
                                settings,
                                vault,
                                colors,
                                isCompact,
                              )
                            else
                              _buildDesktopStorageSection(
                                context,
                                settings,
                                vault,
                                colors,
                                isCompact,
                              ),
                            _sectionDivider(colors),
                            _buildBackupSection(
                              context,
                              settings,
                              vault,
                              colors,
                              isCompact,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
