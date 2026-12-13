import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/film_card.dart';
import '../widgets/film_image.dart';
import '../widgets/film_sprocket_bar.dart';
import '../widgets/import_source_dialog.dart';
import 'new_roll_sheet.dart';
import 'photo_viewer_screen.dart';
import 'roll_detail_screen.dart';

/// 相机详情与底片浏览页面
class CameraDetailScreen extends StatefulWidget {
  final UserCamera camera;

  const CameraDetailScreen({
    super.key,
    required this.camera,
  });

  @override
  State<CameraDetailScreen> createState() => _CameraDetailScreenState();
}

class _CameraDetailScreenState extends State<CameraDetailScreen> {
  // 0: 所有底片, 1: 拍摄胶卷
  int _selectedTab = 0;

  void _confirmDeleteCamera(BuildContext context, VaultProvider provider, UserCamera camera) {
    final colors = AppTheme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('确认删除该相机？', style: TextStyle(color: colors.textPrimary)),
        content: Text(
          '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: colors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await provider.deleteCamera(camera.id);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text('删除相机失败: $e'),
                    ),
                  );
                }
              }
            },
            child: const Text('确认删除', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _handleImportForCamera(BuildContext context, List<FilmRoll> rolls) {
    if (rolls.isEmpty) return;
    final colors = AppTheme.of(context);
    if (rolls.length == 1) {
      ImportSourceDialog.show(context: context, roll: rolls.first);
    } else {
      // 多个胶卷时弹出选择装卷底片
      showModalBottomSheet(
        context: context,
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: colors.border),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    '选择要导入底片的胶卷',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Divider(color: colors.border),
                ...rolls.map((r) => ListTile(
                      leading: const Icon(Icons.camera_roll, color: AppTheme.amberGold),
                      title: Text(r.filmStock, style: TextStyle(color: colors.textPrimary)),
                      subtitle: Text('当前 ${r.photoCount} 张底片 · ${r.format.displayName}',
                          style: TextStyle(color: colors.textMuted, fontSize: 12)),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        ImportSourceDialog.show(context: context, roll: r);
                      },
                    )),
              ],
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);

    return Consumer<VaultProvider>(
      builder: (context, provider, child) {
        // 获取最新相机数据（支持编辑后同步）
        final currentCamera = provider.cameras.firstWhere(
          (c) => c.id == widget.camera.id,
          orElse: () => widget.camera,
        );

        final rolls = provider.getRollsByCamera(
          currentCamera.name,
          fullName: currentCamera.fullName,
          cameraId: currentCamera.id,
        );
        final photoItems = provider.getPhotosByCamera(
          currentCamera.name,
          fullName: currentCamera.fullName,
          cameraId: currentCamera.id,
        );

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            title: Text(currentCamera.fullName, style: TextStyle(color: colors.textPrimary)),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                tooltip: '编辑相机',
                onPressed: () => AddCameraDialog.show(context, camera: currentCamera),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                tooltip: '删除相机',
                onPressed: () => _confirmDeleteCamera(context, provider, currentCamera),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              // 1. 相机头部档案卡
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: colors.isDark ? Colors.black.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: colors.border, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 5, color: AppTheme.amberGold),
                      const FilmSprocketBar(holeCount: 16, height: 12),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: AppTheme.amberGold.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppTheme.amberGold.withValues(alpha: 0.3)),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: AppTheme.amberGold,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        currentCamera.fullName,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: colors.textPrimary,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      if (currentCamera.format != null && currentCamera.format!.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppTheme.amberGold.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: colors.accentText.withValues(alpha: 0.35)),
                                          ),
                                          child: Text(
                                            currentCamera.format!,
                                            style: TextStyle(
                                              color: colors.accentText,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),
                            Divider(color: colors.border, height: 1),
                            const SizedBox(height: 14),

                            // 统计与快速装卷操作
                            Row(
                              children: [
                                _buildStatItem(colors, '拍摄胶卷', '${rolls.length} 卷'),
                                const SizedBox(width: 24),
                                _buildStatItem(colors, '已存底片', '${photoItems.length} 张'),
                                const Spacer(),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    NewRollSheet.show(context, initialCameraModel: currentCamera.name);
                                  },
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('为此机装卷'),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 2. 分类切换 Tab 栏 (琥珀金色块左右平滑物理滑动)
              SliverToBoxAdapter(
                child: _buildSlidingTabBar(context, photoItems.length, rolls.length),
              ),

              // 3. 内容展示区 (根据选中的 Tab 动态展示)
              if (_selectedTab == 0)
                ..._buildPhotosSection(context, photoItems, rolls, currentCamera)
              else
                ..._buildRollsSection(context, provider, rolls, currentCamera),

              const SliverToBoxAdapter(
                child: SizedBox(height: 80),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 琥珀金色块左右平滑滑动的选项卡
  Widget _buildSlidingTabBar(BuildContext context, int photoCount, int rollCount) {
    final colors = AppTheme.of(context);
    return Container(
      height: 46,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Stack(
        children: [
          // 1. 物理滑动的琥珀金色块
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.fastOutSlowIn,
            alignment: _selectedTab == 0 ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.amberGold,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.amberGold.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. 两个 Tab 选项内容
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _selectedTab = 0),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.photo_library_outlined,
                          size: 15,
                          color: _selectedTab == 0 ? Colors.black : colors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '所有底片',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedTab == 0 ? FontWeight.bold : FontWeight.w500,
                            color: _selectedTab == 0 ? Colors.black : colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _selectedTab == 0
                                ? Colors.black.withValues(alpha: 0.18)
                                : colors.surfaceVariant,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$photoCount 张',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _selectedTab == 0 ? Colors.black : colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _selectedTab = 1),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_roll_outlined,
                          size: 15,
                          color: _selectedTab == 1 ? Colors.black : colors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '拍摄胶卷',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedTab == 1 ? FontWeight.bold : FontWeight.w500,
                            color: _selectedTab == 1 ? Colors.black : colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _selectedTab == 1
                                ? Colors.black.withValues(alpha: 0.18)
                                : colors.surfaceVariant,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$rollCount 卷',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _selectedTab == 1 ? Colors.black : colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(AppColors colors, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: colors.textMuted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }

  /// 构筑底片网格展示 (或空状态)
  List<Widget> _buildPhotosSection(
    BuildContext context,
    List<CameraPhotoItem> items,
    List<FilmRoll> rolls,
    UserCamera camera,
  ) {
    final colors = AppTheme.of(context);
    if (items.isEmpty) {
      final hasRolls = rolls.isNotEmpty;
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border, width: 2),
                  ),
                  child: const Icon(Icons.photo_library_outlined, size: 38, color: AppTheme.amberGold),
                ),
                const SizedBox(height: 18),
                Text(
                  hasRolls
                      ? '已记录 ${rolls.length} 卷胶卷，但尚未导入底片'
                      : '这台【${camera.name}】还没有记录任何底片',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  hasRolls
                      ? '您可以直接为现有胶卷导入底片照片，或为此机开启新卷'
                      : '为此相机开启第一卷胶卷并导入底片，开启光影档案',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: colors.textMuted, height: 1.5),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (hasRolls)
                      ElevatedButton.icon(
                        onPressed: () => _handleImportForCamera(context, rolls),
                        icon: const Icon(Icons.add_photo_alternate, size: 16),
                        label: const Text('立即导入底片照片'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.accentText),
                      ),
                      onPressed: () {
                        NewRollSheet.show(context, initialCameraModel: camera.name);
                      },
                      icon: Icon(Icons.camera_roll, size: 16, color: colors.accentText),
                      label: Text('为此机开启新卷', style: TextStyle(color: colors.accentText)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ];
    }

    // 按底片序号从小到大升序排列（同卷内按 #01, #02... 递增，多卷时按最新卷优先）
    final sortedItems = List<CameraPhotoItem>.from(items)
      ..sort((a, b) {
        if (a.roll.id == b.roll.id) {
          final frameCompare = a.photo.frameNumber.compareTo(b.photo.frameNumber);
          if (frameCompare != 0) return frameCompare;
          final dateA = a.photo.captureDate ?? a.photo.importedAt;
          final dateB = b.photo.captureDate ?? b.photo.importedAt;
          return dateA.compareTo(dateB);
        }
        return b.roll.startDate.compareTo(a.roll.startDate);
      });

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 180,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.8,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final item = sortedItems[index];
              final photo = item.photo;
              final roll = item.roll;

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
                    color: colors.surface,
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

                      // 顶部：胶卷型号徽标
                      Positioned(
                        top: 8,
                        left: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            roll.filmStock,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),

                      // 底部：帧号与暗房边框阴影
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.8),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '#${photo.frameNumber.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: AppTheme.amberGold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (photo.rotation != 0)
                                Text(
                                  '${photo.rotation * 90}°',
                                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                                ),
                            ],
                          ),
                        ),
                      ),

                      // 顶层边框覆盖层
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: colors.border, width: 1.0),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            childCount: sortedItems.length,
          ),
        ),
      ),
    ];
  }

  /// 构筑胶卷列表展示 (或空状态)
  List<Widget> _buildRollsSection(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> rolls,
    UserCamera camera,
  ) {
    final colors = AppTheme.of(context);
    if (rolls.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border, width: 2),
                  ),
                  child: const Icon(Icons.camera_roll_outlined, size: 38, color: AppTheme.amberGold),
                ),
                const SizedBox(height: 18),
                Text(
                  '暂无使用【${camera.name}】拍摄的胶卷',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '为这台相机装填一卷胶卷，开始记录每次按动快门的光影',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: colors.textMuted, height: 1.5),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () {
                    NewRollSheet.show(context, initialCameraModel: camera.name);
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('装填新胶卷'),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= AppLayout.wideBreakpoint;
    final gridExtent = AppLayout.cardGridMainAxisExtent(context);

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        sliver: isWide
            ? SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 380,
                  crossAxisSpacing: AppSpacing.lg,
                  mainAxisSpacing: AppSpacing.lg,
                  mainAxisExtent: gridExtent,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final roll = rolls[index];
                    return FilmCard(
                      roll: roll,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RollDetailScreen(rollId: roll.id),
                          ),
                        );
                      },
                      onImportPressed: () {
                        ImportSourceDialog.show(context: context, roll: roll);
                      },
                      onEditPressed: () {
                        NewRollSheet.show(context, roll: roll);
                      },
                      onStatusChanged: (nextStatus) {
                        _changeRollStatus(context, provider, roll, nextStatus);
                      },
                      onDeletePressed: () {
                        _confirmDeleteRoll(context, provider, roll);
                      },
                    );
                  },
                  childCount: rolls.length,
                ),
              )
            : SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final roll = rolls[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: FilmCard(
                        roll: roll,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RollDetailScreen(rollId: roll.id),
                            ),
                          );
                        },
                        onImportPressed: () {
                          ImportSourceDialog.show(context: context, roll: roll);
                        },
                        onEditPressed: () {
                          NewRollSheet.show(context, roll: roll);
                        },
                        onStatusChanged: (nextStatus) {
                          _changeRollStatus(context, provider, roll, nextStatus);
                        },
                        onDeletePressed: () {
                          _confirmDeleteRoll(context, provider, roll);
                        },
                      ),
                    );
                  },
                  childCount: rolls.length,
                ),
              ),
      ),
      const SliverToBoxAdapter(
        child: SizedBox(height: 32),
      ),
    ];
  }

  Future<void> _changeRollStatus(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    RollStatus nextStatus,
  ) async {
    if (roll.status == nextStatus) return;
    try {
      await provider.updateRoll(roll.copyWith(status: nextStatus));
      if (context.mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceVariant,
            duration: const Duration(seconds: 2),
            content: Text(
              '已将【${roll.filmStock}】标记为${nextStatus.label}',
              style: TextStyle(color: colors.textPrimary),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('更新胶卷状态失败: $e'),
          ),
        );
      }
    }
  }

  void _confirmDeleteRoll(BuildContext context, VaultProvider provider, FilmRoll roll) {
    final colors = AppTheme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('确认删除该卷？', style: TextStyle(color: colors.textPrimary)),
        content: Text(
          '删除【${roll.filmStock}】将移除该胶卷及内部关联的 ${roll.photoCount} 张底片记录。',
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: colors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await provider.deleteRoll(roll.id);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text('删除胶卷失败: $e'),
                    ),
                  );
                }
              }
            },
            child: const Text('确认删除', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
