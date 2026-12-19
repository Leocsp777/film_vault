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
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;

    // 移动端（<720）：底部抽屉
    if (isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        elevation: 0,
        isScrollControlled: true,
        builder: (ctx) {
          final colors = AppTheme.of(ctx);
          return Container(
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.sheetTop),
              ),
              border: Border(
                top: BorderSide(
                  color: colors.borderStrong,
                  width: AppStroke.hairline,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 32,
                          height: 4,
                          decoration: BoxDecoration(
                            color: colors.borderStrong,
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _buildContent(
                        context,
                        ctx,
                        colors,
                        roll,
                        isCompact: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    // 平板 / 桌面（>=720）：居中弹窗
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xxl,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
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
                  child: _buildContent(
                    context,
                    ctx,
                    colors,
                    roll,
                    isCompact: false,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _buildContent(
    BuildContext context,
    BuildContext sheetContext,
    AppColors colors,
    FilmRoll roll, {
    required bool isCompact,
  }) {
    final desktop = !isCompact;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 标题行
        Row(
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              color: colors.accentText,
              size: 22,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '导入底片照片',
                    style: AppType.lg(
                      desktop: desktop,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '为【${roll.filmStock}】添加拍摄底片',
                    style: AppType.sm(
                      desktop: desktop,
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              tooltip: '关闭',
              icon: Icon(Icons.close, color: colors.textMuted, size: 20),
              constraints: const BoxConstraints(
                minWidth: AppBreakpoints.minTouch,
                minHeight: AppBreakpoints.minTouch,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // 安全存储机制说明（平铺注记，无嵌套圆角卡片）
        Row(
          children: [
            Icon(Icons.shield_outlined, size: 16, color: colors.accentText),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '照片将复制至软件专属底片库，原图删除或移动不影响本卷',
                style: AppType.sm(
                  desktop: desktop,
                  color: colors.accentText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        Container(height: AppStroke.hairline, color: colors.border),

        // 来源 1：本地相册
        _ImportOptionRow(
          icon: Icons.photo_library_outlined,
          iconColor: colors.accentText,
          title: '从本地相册导入',
          subtitle: '支持多选手机或电脑相册中的照片',
          compact: isCompact,
          colors: colors,
          showDivider: true,
          onTap: () async {
            Navigator.of(sheetContext).pop();
            await _executeImport(context, roll, ImportSource.gallery);
          },
        ),

        // 来源 2：文件管理
        _ImportOptionRow(
          icon: Icons.folder_open_outlined,
          iconColor: colors.success,
          title: '从文件管理导入',
          subtitle: '适用于导入底片扫描仪导出文件夹，支持 JPG / PNG / HEIC / WebP',
          compact: isCompact,
          colors: colors,
          showDivider: false,
          onTap: () async {
            Navigator.of(sheetContext).pop();
            await _executeImport(context, roll, ImportSource.files);
          },
        ),
      ],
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
        backgroundColor: colors.surfaceElevated,
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                color: colors.accent,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                '正在导入并归档照片底片...',
                style: AppType.base(color: colors.textPrimary),
              ),
            ),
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
            backgroundColor: colors.surfaceElevated,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.success, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '成功为【${roll.filmStock}】导入 $count 张底片照片！',
                    style: AppType.base(color: colors.textPrimary),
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
          backgroundColor: colors.danger,
          content: Text(
            '导入底片失败: $e',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }
}

/// 平铺导入来源行（触控高 56 / 指针高 40，按压整行叠 8%）
class _ImportOptionRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool compact;
  final AppColors colors;
  final bool showDivider;
  final VoidCallback onTap;

  const _ImportOptionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.compact,
    required this.colors,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final neutral = colors.isDark ? Colors.white : Colors.black;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return neutral.withValues(alpha: 0.08);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return neutral.withValues(alpha: 0.04);
          }
          return null;
        }),
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 56.0 : 40.0),
          padding: EdgeInsets.symmetric(
            vertical: compact ? AppSpacing.sm : AppSpacing.xs,
          ),
          decoration: showDivider
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: colors.border,
                      width: AppStroke.hairline,
                    ),
                  ),
                )
              : null,
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.base(
                        desktop: !compact,
                        color: colors.textPrimary,
                      ).copyWith(fontWeight: AppType.wMedium),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppType.sm(
                        desktop: !compact,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right, size: 20, color: colors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
