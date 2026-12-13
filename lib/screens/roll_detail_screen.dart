import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/film_image.dart';
import '../widgets/film_sprocket_bar.dart';
import '../widgets/import_source_dialog.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';

class RollDetailScreen extends StatelessWidget {
  final String rollId;

  const RollDetailScreen({
    super.key,
    required this.rollId,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        final roll = provider.getRollById(rollId);
        if (roll == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('胶卷详情')),
            body: const Center(child: Text('该胶卷不存在或已被删除')),
          );
        }

        final colors = AppTheme.of(context);
        final brandColor = AppTheme.getBrandColorForStock(roll.filmStock);
        final brandTextColor = colors.brandTextColorForStock(roll.filmStock);
        final dateStr = DateFormat('yyyy年MM月dd日').format(roll.startDate);
        final photos = List<FilmPhoto>.from(roll.photos)
          ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            title: Text(roll.filmStock, style: TextStyle(color: colors.textPrimary)),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: '编辑胶卷档案',
                onPressed: () => NewRollSheet.show(context, roll: roll),
              ),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              // 胶卷头部档案卡
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: AppRadius.xlAll,
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: colors.border, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 5, color: brandColor),
                      const FilmSprocketBar(holeCount: 16, height: 12),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    roll.filmStock,
                                    style: TextStyle(
                                      fontSize: AppFontSize.title,
                                      fontWeight: FontWeight.bold,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm + 2,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: brandTextColor.withValues(alpha: 0.12),
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: brandTextColor.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    roll.format.displayName,
                                    style: TextStyle(
                                      color: brandTextColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: AppFontSize.caption,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _buildInfoRow(colors, Icons.camera_alt_outlined, '使用相机', roll.cameraModel),
                            const SizedBox(height: AppSpacing.xs + 2),
                            _buildInfoRow(colors, Icons.calendar_today_outlined, '开始拍摄', dateStr),
                            if (roll.endLocation.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs + 2),
                              _buildInfoRow(colors, Icons.place_outlined, '拍摄地点', roll.endLocation),
                            ],
                            if (roll.scanner.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs + 2),
                              _buildInfoRow(colors, Icons.scanner_outlined, '扫描仪', roll.scanner),
                            ],
                            if (roll.filmLab.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs + 2),
                              _buildInfoRow(colors, Icons.storefront_outlined, '冲洗暗房', roll.filmLab),
                            ],
                            if (roll.notes.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Divider(color: colors.border, height: AppSpacing.lg),
                              Text(
                                '备注: ${roll.notes}',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: AppFontSize.body,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const FilmSprocketBar(holeCount: 16, height: 12),
                    ],
                  ),
                ),
              ),

              // 底片列表标题与统计
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.grid_view_rounded, size: 18, color: AppTheme.amberGold),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '底片夹 (${roll.photos.length} 张)',
                        style: TextStyle(
                          fontSize: AppFontSize.title,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          ImportSourceDialog.show(context: context, roll: roll);
                        },
                        icon: Icon(Icons.add, size: 16, color: colors.accentText),
                        label: Text(
                          '导入更多',
                          style: TextStyle(color: colors.accentText, fontSize: AppFontSize.body),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 照片列表或空状态
              if (roll.photos.isEmpty)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.all(AppSpacing.xl),
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadius.lgAll,
                      border: Border.all(color: colors.border),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.photo_library_outlined, size: 48, color: colors.textMuted),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            '这一卷还没有导入任何照片',
                            style: TextStyle(color: colors.textSecondary, fontSize: AppFontSize.section),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ElevatedButton.icon(
                            onPressed: () {
                              ImportSourceDialog.show(context: context, roll: roll);
                            },
                            icon: const Icon(Icons.add_photo_alternate, size: 18),
                            label: const Text('立即导入底片照片'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      mainAxisSpacing: AppSpacing.md,
                      crossAxisSpacing: AppSpacing.md,
                      childAspectRatio: 0.8,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final photo = photos[index];
                        final isCover = roll.coverPhotoPath == photo.filePath;
                        Offset tapPosition = Offset.zero;

                        return InkWell(
                          onTapDown: (details) => tapPosition = details.globalPosition,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
                              ),
                            );
                          },
                          onSecondaryTapDown: (details) {
                            _showPhotoContextMenu(
                              context: context,
                              globalPosition: details.globalPosition,
                              roll: roll,
                              photo: photo,
                              isCover: isCover,
                            );
                          },
                          onLongPress: () {
                            _showPhotoContextMenu(
                              context: context,
                              globalPosition: tapPosition,
                              roll: roll,
                              photo: photo,
                              isCover: isCover,
                            );
                          },
                          borderRadius: AppRadius.lgAll,
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: AppRadius.lgAll,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                FilmImage(
                                  path: photo.filePath,
                                  fit: BoxFit.cover,
                                  cacheWidth: 400,
                                  quarterTurns: photo.rotation,
                                ),
                                // 帧号指示徽标
                                Positioned(
                                  top: AppSpacing.sm,
                                  left: AppSpacing.sm,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.75),
                                      borderRadius: AppRadius.smAll,
                                    ),
                                    child: Text(
                                      '#${photo.frameNumber.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        color: AppTheme.amberGold,
                                        fontSize: AppFontSize.badge,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                if (isCover)
                                  Positioned(
                                    top: AppSpacing.sm,
                                    right: AppSpacing.sm,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.amberGold,
                                        borderRadius: AppRadius.smAll,
                                      ),
                                      child: const Text(
                                        '封面',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: AppFontSize.badge,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                // 顶层边框覆盖层：确保封面琥珀色高亮边框和四角圆弧 100% 完整显示，不被底片照片遮盖导致圆角缺失
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: AppRadius.lgAll,
                                        border: Border.all(
                                          color: isCover ? AppTheme.amberGold : colors.border,
                                          width: isCover ? 2.0 : 1.0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: photos.length,
                    ),
                  ),
                ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 40),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(AppColors colors, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: colors.textMuted),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: TextStyle(fontSize: 12, color: colors.textMuted),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  /// 弹出底片右键/长按快捷操作菜单
  void _showPhotoContextMenu({
    required BuildContext context,
    required Offset globalPosition,
    required FilmRoll roll,
    required FilmPhoto photo,
    required bool isCover,
  }) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;

    Offset targetPosition = globalPosition;
    if (targetPosition == Offset.zero) {
      final itemBox = context.findRenderObject() as RenderBox?;
      if (itemBox != null) {
        targetPosition = itemBox.localToGlobal(itemBox.size.center(Offset.zero));
      }
    }

    final position = RelativeRect.fromRect(
      Rect.fromPoints(targetPosition, targetPosition),
      Offset.zero & overlay.size,
    );

    final colors = AppTheme.of(context);
    final selected = await showMenu<String>(
      context: context,
      position: position,
      color: colors.surfaceVariant,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(color: colors.border),
      ),
      elevation: 8,
      items: [
        PopupMenuItem<String>(
          value: 'set_cover',
          enabled: !isCover,
          child: Row(
            children: [
              Icon(
                isCover ? Icons.bookmark : Icons.bookmark_add_outlined,
                size: 18,
                color: AppTheme.amberGold,
              ),
              const SizedBox(width: 10),
              Text(
                isCover ? '已是胶卷封面' : '设为胶卷封面',
                style: TextStyle(
                  color: isCover ? AppTheme.amberGold : colors.textPrimary,
                  fontSize: 13,
                  fontWeight: isCover ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem<String>(
          value: 'view',
          child: Row(
            children: [
              Icon(Icons.fullscreen_outlined, size: 18, color: colors.textSecondary),
              const SizedBox(width: 10),
              Text('全屏查看底片', style: TextStyle(color: colors.textPrimary, fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
              SizedBox(width: 10),
              Text('删除此底片', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
            ],
          ),
        ),
      ],
    );

    if (!context.mounted || selected == null) return;

    final provider = context.read<VaultProvider>();
    if (selected == 'set_cover') {
      try {
        await provider.setCoverPhoto(rollId: roll.id, photoPath: photo.filePath);
        if (context.mounted) {
          final innerColors = AppTheme.of(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: innerColors.surfaceVariant,
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: innerColors.accentText, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '已将 #${photo.frameNumber.toString().padLeft(2, '0')} 设为胶卷封面，将在主页卡片呈现',
                      style: TextStyle(color: innerColors.textPrimary),
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text('设置封面失败: $e'),
            ),
          );
        }
      }
    } else if (selected == 'view') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
        ),
      );
    } else if (selected == 'delete') {
      _confirmDeletePhoto(context, provider, roll, photo);
    }
  }

  void _confirmDeletePhoto(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    FilmPhoto photo,
  ) {
    final colors = AppTheme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('确认删除此底片？', style: TextStyle(color: colors.textPrimary)),
        content: Text(
          '将从本卷中删除 #${photo.frameNumber.toString().padLeft(2, '0')} 底片。\n此操作不可撤销。',
          style: TextStyle(color: colors.textSecondary, fontSize: 13, height: 1.5),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: colors.border),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: colors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await provider.deletePhoto(rollId: roll.id, photoId: photo.id);
                if (context.mounted) {
                  final innerColors = AppTheme.of(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: innerColors.surfaceVariant,
                      content: Text(
                        '已删除底片 #${photo.frameNumber.toString().padLeft(2, '0')}',
                        style: TextStyle(color: innerColors.textPrimary),
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text('删除底片失败: $e'),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
