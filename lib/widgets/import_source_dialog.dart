import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../services/photo_import_service.dart';
import '../theme/app_theme.dart';
import 'glass/glass_surface.dart';

/// 导入底片来源弹窗：
/// - >=720px（桌面 / 平板）：居中弹窗
/// - <720px（移动）：底部抽屉
///
/// 采用双大触控卡片（「从本地相册导入」/「从文件管理导入」），全量使用 [FilmVaultTokens]。
class ImportSourceDialog {
  static const double _dialogBreakpoint = 720.0;

  static Future<void> show({
    required BuildContext context,
    required FilmRoll roll,
  }) async {
    final tokens = FilmVaultTokens.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < _dialogBreakpoint;

    if (isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: tokens.isLiquidGlass ? tokens.bgScrim : null,
        elevation: 0,
        isScrollControlled: true,
        builder: (sheetCtx) {
          final tokens = FilmVaultTokens.of(sheetCtx);
          final sheetBody = SafeArea(
            top: false,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        key: const ValueKey('import_source_sheet_handle'),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: tokens.borderDefault,
                          borderRadius: FilmVaultRadii.fullAll,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildContent(
                      context,
                      sheetCtx,
                      tokens,
                      roll,
                      isCompact: true,
                    ),
                  ],
                ),
              ),
            ),
          );
          // Liquid Glass：底部抽屉 T3 玻璃外壳（顶部圆角 26）
          if (tokens.isLiquidGlass) {
            return GlassSurface(
              key: const ValueKey('import_source_sheet'),
              tier: GlassTier.modal,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(tokens.glass.radiusModal),
              ),
              child: sheetBody,
            );
          }
          return Container(
            key: const ValueKey('import_source_sheet'),
            decoration: BoxDecoration(
              color: tokens.bgSurfaceElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FilmVaultRadii.rLg),
              ),
              border: Border(
                top: BorderSide(color: tokens.borderDefault, width: 1),
              ),
            ),
            child: sheetBody,
          );
        },
      );
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: FilmVaultTokens.of(context).bgScrim,
      builder: (dialogCtx) {
        final tokens = FilmVaultTokens.of(dialogCtx);
        final panelBody = Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _buildContent(
              context,
              dialogCtx,
              tokens,
              roll,
              isCompact: false,
            ),
          ),
        );
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 468),
            child: tokens.isLiquidGlass
                ? GlassSurface(
                    key: const ValueKey('import_source_dialog'),
                    tier: GlassTier.modal,
                    borderRadius:
                        BorderRadius.circular(tokens.glass.radiusModal),
                    child: panelBody,
                  )
                : Container(
                    key: const ValueKey('import_source_dialog'),
                    decoration: BoxDecoration(
                      color: tokens.bgSurfaceElevated,
                      borderRadius: FilmVaultRadii.lgAll,
                      border: Border.all(color: tokens.borderDefault, width: 1),
                      boxShadow: tokens.modalShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: panelBody,
                  ),
          ),
        );
      },
    );
  }

  static Widget _buildContent(
    BuildContext context,
    BuildContext modalContext,
    FilmVaultTokens tokens,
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
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tokens.accentSoft,
                borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
              ),
              child: Icon(
                Icons.add_photo_alternate_outlined,
                color: tokens.accentText,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '导入底片照片',
                    style: FilmVaultType.pageTitle(
                      desktop: desktop,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '为「${roll.filmStock}」添加扫描底片',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.caption(color: tokens.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(modalContext).pop(),
              tooltip: '关闭',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                Icons.close_rounded,
                color: tokens.textSecondary,
                size: 20,
              ),
            ),
          ],
        ),
        // Liquid Glass：顶栏自然融入玻璃主体，1px borderSubtle 轻分隔
        if (tokens.isLiquidGlass) ...[
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
          const SizedBox(height: 14),
        ] else
          const SizedBox(height: 14),

        // 安全备份说明条
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.bgSurfaceSubtle,
            borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 16,
                color: tokens.accentText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '照片将复制至专属底片库，原图删除或移动不影响本卷',
                  style: FilmVaultType.caption(color: tokens.textSecondary)
                      .copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 双触控卡片（宽屏横排双列 / 移动纵排全宽）
        if (isCompact) ...[
          _ImportSourceCard(
            key: const ValueKey('import_option_gallery'),
            tokens: tokens,
            icon: Icons.photo_library_outlined,
            title: '从本地相册导入',
            subtitle: '多选手机或电脑相册中的照片',
            desktop: false,
            accentTint: tokens.accentSoft,
            iconColor: tokens.accentText,
            onTap: () async {
              Navigator.of(modalContext).pop();
              await _executeImport(context, roll, ImportSource.gallery);
            },
          ),
          const SizedBox(height: 10),
          _ImportSourceCard(
            key: const ValueKey('import_option_files'),
            tokens: tokens,
            icon: Icons.folder_open_outlined,
            title: '从文件管理导入',
            subtitle: '支持底片扫描文件夹，JPG / PNG / HEIC / WebP',
            desktop: false,
            accentTint: tokens.statusShootingBg,
            iconColor: tokens.statusShooting,
            onTap: () async {
              Navigator.of(modalContext).pop();
              await _executeImport(context, roll, ImportSource.files);
            },
          ),
        ] else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ImportSourceCard(
                    key: const ValueKey('import_option_gallery'),
                    tokens: tokens,
                    icon: Icons.photo_library_outlined,
                    title: '从本地相册导入',
                    subtitle: '多选手机或电脑相册中的照片',
                    desktop: true,
                    stacked: true,
                    accentTint: tokens.accentSoft,
                    iconColor: tokens.accentText,
                    onTap: () async {
                      Navigator.of(modalContext).pop();
                      await _executeImport(context, roll, ImportSource.gallery);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ImportSourceCard(
                    key: const ValueKey('import_option_files'),
                    tokens: tokens,
                    icon: Icons.folder_open_outlined,
                    title: '从文件管理导入',
                    subtitle: '扫描仪导出文件夹，支持 JPG / PNG / HEIC / WebP',
                    desktop: true,
                    stacked: true,
                    accentTint: tokens.statusShootingBg,
                    iconColor: tokens.statusShooting,
                    onTap: () async {
                      Navigator.of(modalContext).pop();
                      await _executeImport(context, roll, ImportSource.files);
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static Future<void> _executeImport(
    BuildContext context,
    FilmRoll roll,
    ImportSource source,
  ) async {
    final tokens = FilmVaultTokens.of(context);
    final scaffold = ScaffoldMessenger.of(context);
    scaffold.hideCurrentSnackBar();
    scaffold.showSnackBar(
      SnackBar(
        key: const ValueKey('import_progress_pill'),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: tokens.bgSurfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.mdAll,
          side: BorderSide(color: tokens.borderDefault, width: 1),
        ),
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                color: tokens.accentText,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '正在导入并归档照片底片…',
                style: FilmVaultType.body(
                  desktop: true,
                  color: tokens.textPrimary,
                ),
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
            behavior: SnackBarBehavior.floating,
            elevation: 0,
            backgroundColor: tokens.bgSurfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: FilmVaultRadii.mdAll,
              side: BorderSide(color: tokens.borderDefault, width: 1),
            ),
            content: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: tokens.statusShooting,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '成功为「${roll.filmStock}」导入 $count 张底片照片',
                    style: FilmVaultType.body(
                      desktop: true,
                      color: tokens.textPrimary,
                    ),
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
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          backgroundColor: tokens.danger,
          shape: const RoundedRectangleBorder(
            borderRadius: FilmVaultRadii.mdAll,
          ),
          content: Text(
            '导入底片失败: $e',
            style: FilmVaultType.body(
              desktop: true,
              color: tokens.textOnAccent,
            ),
          ),
        ),
      );
    }
  }
}

class _ImportSourceCard extends StatefulWidget {
  final FilmVaultTokens tokens;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool desktop;
  final bool stacked;
  final Color accentTint;
  final Color iconColor;
  final VoidCallback onTap;

  const _ImportSourceCard({
    super.key,
    required this.tokens,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.desktop,
    this.stacked = false,
    required this.accentTint,
    required this.iconColor,
    required this.onTap,
  });

  @override
  State<_ImportSourceCard> createState() => _ImportSourceCardState();
}

class _ImportSourceCardState extends State<_ImportSourceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final bgColor = _hovered ? tokens.accentSoft : tokens.bgSurface;
    final borderColor = _hovered ? tokens.accentBg : tokens.borderSubtle;
    final cardRadius = BorderRadius.circular(tokens.glass.radiusCard);

    final iconBox = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _hovered ? tokens.bgSurfaceElevated : widget.accentTint,
        borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        border: Border.all(
          color: _hovered
              ? tokens.accentBg.withValues(alpha: 0.35)
              : Colors.transparent,
          width: 1,
        ),
      ),
      child: Icon(widget.icon, size: 22, color: widget.iconColor),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: bgColor,
        borderRadius: cardRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: cardRadius,
          hoverColor: Colors.transparent,
          splashColor: tokens.accentSoft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: BoxConstraints(
              minHeight: widget.stacked ? 132 : 76,
            ),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: cardRadius,
              border: Border.all(color: borderColor, width: 1),
            ),
            child: widget.stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          iconBox,
                          const Spacer(),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: _hovered
                                ? tokens.accentText
                                : tokens.textTertiary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.title,
                        style: FilmVaultType.cardTitle(
                          desktop: widget.desktop,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: FilmVaultType.caption(color: tokens.textSecondary)
                            .copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      iconBox,
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: FilmVaultType.cardTitle(
                                desktop: widget.desktop,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.subtitle,
                              style: FilmVaultType.caption(
                                color: tokens.textSecondary,
                              ).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: tokens.textTertiary,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
