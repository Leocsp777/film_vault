import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_photo.dart';
import '../models/film_roll.dart';
import '../providers/film_vault_provider.dart';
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
    return Consumer<FilmVaultProvider>(
      builder: (context, provider, child) {
        final roll = provider.getRollById(rollId);
        if (roll == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('胶卷详情')),
            body: const Center(child: Text('该胶卷不存在或已被删除')),
          );
        }

        final brandColor = AppTheme.getBrandColorForStock(roll.filmStock);
        final dateStr = DateFormat('yyyy年MM月dd日').format(roll.startDate);
        final photos = List<FilmPhoto>.from(roll.photos)
          ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));

        return Scaffold(
          backgroundColor: AppTheme.darkBg,
          appBar: AppBar(
            title: Text(roll.filmStock),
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
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.darkSurface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppTheme.darkBorder, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 5, color: brandColor),
                      const FilmSprocketBar(holeCount: 16, height: 12),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  roll.filmStock,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: brandColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: brandColor.withOpacity(0.4)),
                                  ),
                                  child: Text(
                                    roll.format.displayName,
                                    style: TextStyle(
                                      color: brandColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildInfoRow(Icons.camera_alt_outlined, '使用相机', roll.cameraModel),
                            const SizedBox(height: 6),
                            _buildInfoRow(Icons.calendar_today_outlined, '开始拍摄', dateStr),
                            if (roll.endLocation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _buildInfoRow(Icons.place_outlined, '拍摄地点', roll.endLocation),
                            ],
                            if (roll.scanner.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _buildInfoRow(Icons.scanner_outlined, '底片扫描', roll.scanner),
                            ],
                            if (roll.notes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              const Divider(color: AppTheme.darkBorder, height: 16),
                              Text(
                                '备注: ${roll.notes}',
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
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
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.grid_view_rounded, size: 18, color: AppTheme.amberGold),
                      const SizedBox(width: 8),
                      Text(
                        '底片夹 (${roll.photos.length} 张)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          ImportSourceDialog.show(context: context, roll: roll);
                        },
                        icon: const Icon(Icons.add, size: 16, color: AppTheme.amberGold),
                        label: const Text(
                          '导入更多',
                          style: TextStyle(color: AppTheme.amberGold, fontSize: 13),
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
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    decoration: BoxDecoration(
                      color: AppTheme.darkSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.darkBorder),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_library_outlined, size: 48, color: AppTheme.textMuted),
                          const SizedBox(height: 12),
                          const Text(
                            '这一卷还没有导入任何照片',
                            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
                          ),
                          const SizedBox(height: 16),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.8,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final photo = photos[index];
                        final isCover = roll.coverPhotoPath == photo.filePath;

                        return InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PhotoViewerScreen(roll: roll, photo: photo),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.darkSurface,
                              borderRadius: BorderRadius.circular(16),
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
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.75),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#${photo.frameNumber.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        color: AppTheme.amberGold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                if (isCover)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.amberGold,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        '封面',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: 10,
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
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isCover ? AppTheme.amberGold : AppTheme.darkBorder,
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

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.textMuted),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
