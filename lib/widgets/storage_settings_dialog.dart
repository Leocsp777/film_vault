import 'dart:io' show Directory, Platform, Process;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/film_vault_provider.dart';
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

  /// 一键开启绿色便携模式
  Future<void> _enablePortableMode(BuildContext context, FilmVaultProvider provider) async {
    final portablePath = provider.portableStoragePath.isNotEmpty
        ? provider.portableStoragePath
        : await provider.storageService.getPortableStoragePath();
    final totalPhotos = provider.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

    bool migrateExisting = true;

    // 如果当前已有底片，弹出二次确认与数据迁移提示
    if (totalPhotos > 0 && mounted) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.darkSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppTheme.darkBorder),
          ),
          title: Row(
            children: [
              const Icon(Icons.backpack_outlined, color: AppTheme.amberGold, size: 22),
              const SizedBox(width: 10),
              Text('开启绿色便携模式', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '便携模式下，底片库将保存在当前软件所在目录下：',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.darkBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.darkBorder),
                ),
                child: SelectableText(
                  portablePath,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppTheme.amberGold),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到此便携目录？',
                style: TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                '• 推荐选择「同步迁移现有底片」：将所有底片与软件整合在一起。拷贝软件文件夹到移动硬盘或插到其他电脑，随插随用，数据完整无遗漏。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: Text('取消', style: TextStyle(color: AppTheme.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('仅对新导入生效', style: TextStyle(color: AppTheme.textSecondary)),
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
    try {
      final count = await provider.enablePortableMode(migrateExisting: migrateExisting);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.darkSurfaceVariant,
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    migrateExisting && count > 0
                        ? '已开启绿色便携模式！已成功迁移 $count 张底片至软件同级目录。'
                        : '已开启绿色便携模式！底片将随软件保存在同级目录，随拷随走。',
                    style: TextStyle(color: AppTheme.textPrimary),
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
              side: BorderSide(color: AppTheme.darkBorder),
            ),
            title: Row(
              children: [
                const Icon(Icons.drive_file_move_outlined, color: AppTheme.amberGold, size: 22),
                const SizedBox(width: 10),
                Text('底片文件迁移', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '您选择将底片存储路径更改为：\n$newPath',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 14),
                Text(
                  '当前底片库中已有 $totalPhotos 张底片。是否将现有底片文件自动复制迁移到新目录？',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, height: 1.4),
                ),
                const SizedBox(height: 8),
                Text(
                  '• 推荐选择「同步迁移现有底片」，现有底片与后续新导入均统一保存在新路径中。\n• 若选择「仅对新导入生效」，现有底片将保留在原位置。',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 11, height: 1.5),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: Text('取消', style: TextStyle(color: AppTheme.textMuted)),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('仅对新导入生效', style: TextStyle(color: AppTheme.textSecondary)),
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
                    style: TextStyle(color: AppTheme.textPrimary),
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
  Widget _buildThemeModeSelector(BuildContext context, FilmVaultProvider provider) {
    final currentMode = provider.themeMode;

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
        icon: Icons.settings_brightness_outlined,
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
              borderRadius: BorderRadius.circular(12),
              onTap: () => provider.setThemeMode(opt.mode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.amberGold.withOpacity(0.12)
                      : AppTheme.darkSurfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppTheme.amberGold : AppTheme.darkBorder,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          opt.icon,
                          size: 18,
                          color: isSelected ? AppTheme.amberGold : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          opt.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppTheme.amberGold : AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      opt.desc,
                      style: TextStyle(
                        fontSize: 10,
                        color: isSelected
                            ? AppTheme.amberGold.withOpacity(0.85)
                            : AppTheme.textMuted,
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

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppTheme.darkBorder),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        width: 640,
        padding: const EdgeInsets.all(24),
        child: Consumer<FilmVaultProvider>(
          builder: (context, provider, _) {
            final effectivePath = provider.effectiveStoragePath;
            final isPortable = provider.isPortableMode;
            final isCustom = provider.isCustomMode;
            final isDefault = provider.isDefaultMode;
            final totalPhotos = provider.rolls.fold<int>(0, (sum, r) => sum + r.photos.length);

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
                        decoration: BoxDecoration(
                          color: AppTheme.amberGold.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.amberGold.withOpacity(0.35)),
                        ),
                        child: const Icon(Icons.settings_outlined, color: AppTheme.amberGold, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '应用偏好设置',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '外观主题模式与底片存储路径管理',
                              style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: AppTheme.textMuted, size: 20),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  Divider(color: AppTheme.darkBorder, height: 1),
                  const SizedBox(height: 16),

                  // 2. 新增：外观主题设置区块
                  Row(
                    children: [
                      const Icon(Icons.palette_outlined, size: 16, color: AppTheme.amberGold),
                      const SizedBox(width: 6),
                      Text(
                        '外观主题风格',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '当前：${provider.themeModeName}',
                        style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildThemeModeSelector(context, provider),

                  const SizedBox(height: 20),
                  Divider(color: AppTheme.darkBorder, height: 1),
                  const SizedBox(height: 16),

                  // 3. 底片存储位置与便携模式区块标题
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
                            ? const Color(0xFF10B981)
                            : isCustom
                                ? AppTheme.amberGold
                                : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '底片存储模式与位置',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isPortable
                              ? const Color(0xFF10B981).withOpacity(0.18)
                              : isCustom
                                  ? AppTheme.amberGold.withOpacity(0.18)
                                  : AppTheme.darkSurfaceVariant,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isPortable
                                ? const Color(0xFF10B981)
                                : isCustom
                                    ? AppTheme.amberGold
                                    : AppTheme.darkBorder,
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
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isPortable
                                ? const Color(0xFF10B981)
                                : isCustom
                                    ? AppTheme.amberGold
                                    : AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 当前存储路径状态卡片
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.darkSurfaceVariant,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isPortable
                            ? const Color(0xFF10B981).withOpacity(0.4)
                            : isCustom
                                ? AppTheme.amberGold.withOpacity(0.4)
                                : AppTheme.darkBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                                  effectivePath.isEmpty ? '正在获取路径...' : effectivePath,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    color: isPortable
                                        ? const Color(0xFF34D399)
                                        : isCustom
                                            ? AppTheme.amberGold
                                            : AppTheme.textSecondary,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.copy_outlined, size: 16, color: AppTheme.textSecondary),
                                tooltip: '复制路径到剪贴板',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: effectivePath));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppTheme.darkSurfaceVariant,
                                      content: Text('已复制存储路径到剪贴板', style: TextStyle(color: AppTheme.textPrimary)),
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.photo_library_outlined, size: 13, color: AppTheme.textMuted.withOpacity(0.7)),
                            const SizedBox(width: 5),
                            Text(
                              '当前底片库: ${provider.rolls.length} 卷胶卷 · 共 $totalPhotos 张底片',
                              style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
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
                            Text('正在迁移底片文件，请稍候...', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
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
                              color: const Color(0xFF10B981).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF10B981).withOpacity(0.6)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle, size: 15, color: Color(0xFF10B981)),
                                SizedBox(width: 6),
                                Text(
                                  '已是便携模式 (随拷随走)',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                                ),
                              ],
                            ),
                          )
                        else
                          ElevatedButton.icon(
                            onPressed: () => _enablePortableMode(context, provider),
                            icon: const Icon(Icons.backpack_outlined, size: 16),
                            label: const Text('一键开启便携模式'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.amberGold,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),

                        // 自定义存储文件夹按钮
                        OutlinedButton.icon(
                          onPressed: () => _pickAndChangeStoragePath(context, provider),
                          icon: Icon(Icons.folder_open, size: 15, color: AppTheme.textPrimary),
                          label: Text('自定义存储文件夹...', style: TextStyle(fontSize: 12, color: AppTheme.textPrimary)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: AppTheme.darkBorder),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),

                        // 在文件管理器中打开
                        OutlinedButton.icon(
                          onPressed: () => _openInFileManager(effectivePath),
                          icon: Icon(Icons.open_in_new, size: 15, color: AppTheme.textSecondary),
                          label: Text(
                            Platform.isMacOS ? '在访达中打开' : '在资源管理器中打开',
                            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: AppTheme.darkBorder),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),

                        // 恢复系统默认路径 (仅非默认模式时显示)
                        if (!isDefault)
                          TextButton.icon(
                            onPressed: () async {
                              await provider.resetStoragePath();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppTheme.darkSurfaceVariant,
                                    content: Text('已恢复为系统默认存储路径', style: TextStyle(color: AppTheme.textPrimary)),
                                  ),
                                );
                              }
                            },
                            icon: Icon(Icons.restore, size: 15, color: AppTheme.textMuted),
                            label: Text('恢复系统默认路径', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                          ),
                      ],
                    ),

                  const SizedBox(height: 14),

                  // 5. 温馨提示卡片
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.amberGold.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.amberGold.withOpacity(0.18)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.lightbulb_outline, size: 15, color: AppTheme.amberGold),
                            SizedBox(width: 6),
                            Text(
                              '存储方案指南',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.amberGold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '• 🎒 绿色便携模式：底片库自动保存在软件执行目录旁的 FilmVaultData/photos。无论把软件放在 D 盘还是直接放进移动硬盘或 U 盘，插到任何电脑都能随拷随走，绝不占用系统盘！\n• 📁 自定义文件夹：可将底片单独指定存放在电脑任意指定分区或外接 NAS / 高速移动固态硬盘（PSSD）中。',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
