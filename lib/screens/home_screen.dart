import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/film_vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/add_film_roll_icon.dart';
import '../widgets/camera_card.dart';
import '../widgets/film_card.dart';
import '../widgets/import_source_dialog.dart';
import '../widgets/storage_settings_dialog.dart';
import 'camera_detail_screen.dart';
import 'new_roll_sheet.dart';
import 'roll_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // 0: 按胶卷分类查看, 1: 按相机分类查看
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.darkBg,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.amberGold,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.camera_roll, color: Colors.black, size: 20),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FilmVault',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  '胶片相机档案与底片管理',
                  style: TextStyle(fontSize: 10, color: AppTheme.textMuted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // 底片存储路径设置
          IconButton(
            icon: const Icon(
              Icons.storage_outlined,
              color: AppTheme.amberGold,
              size: 20,
            ),
            tooltip: '底片存储路径设置',
            onPressed: () => StorageSettingsDialog.show(context),
          ),
          // 互补的快捷小按钮：处于胶卷页时快捷添加相机，处于相机页时快捷打开新卷
          IconButton(
            icon: Icon(
              _selectedTab == 0 ? Icons.camera_alt_outlined : Icons.camera_roll_outlined,
              color: AppTheme.amberGold,
              size: 22,
            ),
            tooltip: _selectedTab == 0 ? '添加相机' : '打开新卷',
            onPressed: () {
              if (_selectedTab == 0) {
                AddCameraDialog.show(context);
              } else {
                NewRollSheet.show(context);
              }
            },
          ),
          // 顶部当前分类的主操作按钮
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: () {
                if (_selectedTab == 0) {
                  NewRollSheet.show(context);
                } else {
                  AddCameraDialog.show(context);
                }
              },
              icon: _selectedTab == 0
                  ? const Icon(Icons.camera_roll, size: 18, color: Colors.black)
                  : const Icon(Icons.add_a_photo, size: 18, color: Colors.black),
              label: Text(_selectedTab == 0 ? '打开新卷' : '添加相机'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
            ),
          ),
        ],
      ),
      body: Consumer<FilmVaultProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.amberGold),
            );
          }

          if (provider.errorMessage != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    provider.errorMessage!,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => provider.initialize(),
                    child: const Text('重试加载'),
                  ),
                ],
              ),
            );
          }

          final rolls = provider.rolls;
          final cameras = provider.cameras;

          return Column(
            children: [
              // 模式切换控制器：按胶卷分类 vs 按相机分类 (物理滑动琥珀金色块)
              _buildSlidingModeBar(rolls.length, cameras.length),

              const Divider(
                height: 1,
                thickness: 1,
                color: AppTheme.darkBorder,
              ),

              // 主内容展示区
              Expanded(
                child: _selectedTab == 0
                    ? _buildRollsView(context, provider, rolls)
                    : _buildCamerasView(context, provider, cameras),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 琥珀金色块左右平滑物理滑动的模式选择栏
  Widget _buildSlidingModeBar(int rollCount, int cameraCount) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.darkSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.darkBorder),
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
                          color: AppTheme.amberGold.withOpacity(0.35),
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
                              Icons.camera_roll,
                              size: 16,
                              color: _selectedTab == 0 ? Colors.black : AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '胶卷',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _selectedTab == 0 ? FontWeight.bold : FontWeight.w500,
                                color: _selectedTab == 0 ? Colors.black : AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _selectedTab == 0
                                    ? Colors.black.withOpacity(0.18)
                                    : AppTheme.darkSurfaceVariant,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$rollCount 卷',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedTab == 0 ? Colors.black : AppTheme.textMuted,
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
                              Icons.camera_alt,
                              size: 16,
                              color: _selectedTab == 1 ? Colors.black : AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '相机',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _selectedTab == 1 ? FontWeight.bold : FontWeight.w500,
                                color: _selectedTab == 1 ? Colors.black : AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _selectedTab == 1
                                    ? Colors.black.withOpacity(0.18)
                                    : AppTheme.darkSurfaceVariant,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$cameraCount 台',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedTab == 1 ? Colors.black : AppTheme.textMuted,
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
        ),
      ),
    );
  }

  /// 1. 按胶卷分类查看
  Widget _buildRollsView(BuildContext context, FilmVaultProvider provider, List<FilmRoll> rolls) {
    if (rolls.isEmpty) {
      return _buildEmptyRollsState(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 650;

        return CustomScrollView(
          slivers: [
            // 胶卷统计与排序选择栏
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Text(
                      '共 ${rolls.length} 卷胶卷',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    PopupMenuButton<RollSortOrder>(
                      initialValue: provider.rollSortOrder,
                      tooltip: '更改排序方式',
                      color: AppTheme.darkSurfaceVariant,
                      elevation: 8,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: AppTheme.darkBorder),
                      ),
                      onSelected: (order) => provider.setRollSortOrder(order),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.darkSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.darkBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.swap_vert_rounded, size: 15, color: AppTheme.amberGold),
                            const SizedBox(width: 4),
                            Text(
                              provider.rollSortOrderLabel,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.arrow_drop_down, size: 16, color: AppTheme.textMuted),
                          ],
                        ),
                      ),
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: RollSortOrder.dateDesc,
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month, size: 15, color: AppTheme.amberGold),
                              SizedBox(width: 8),
                              Text('拍摄/添加日期 (从晚到早 · 默认)', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: RollSortOrder.dateAsc,
                          child: Row(
                            children: [
                              Icon(Icons.history, size: 15, color: AppTheme.textMuted),
                              SizedBox(width: 8),
                              Text('拍摄/添加日期 (从早到晚)', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(height: 1),
                        const PopupMenuItem(
                          value: RollSortOrder.createdDesc,
                          child: Row(
                            children: [
                              Icon(Icons.add_circle_outline, size: 15, color: AppTheme.amberGold),
                              SizedBox(width: 8),
                              Text('胶卷录入时间 (最新在先)', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: RollSortOrder.createdAsc,
                          child: Row(
                            children: [
                              Icon(Icons.timelapse, size: 15, color: AppTheme.textMuted),
                              SizedBox(width: 8),
                              Text('胶卷录入时间 (最早在先)', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: !isWide
                  ? SliverList(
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
                              onDeletePressed: () {
                                _confirmDeleteRoll(context, provider, roll);
                              },
                            ),
                          );
                        },
                        childCount: rolls.length,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 380,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 325,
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
                            onDeletePressed: () {
                              _confirmDeleteRoll(context, provider, roll);
                            },
                          );
                        },
                        childCount: rolls.length,
                      ),
                    ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 80),
            ),
          ],
        );
      },
    );
  }

  /// 2. 按相机分类查看
  Widget _buildCamerasView(BuildContext context, FilmVaultProvider provider, List<UserCamera> cameras) {
    if (cameras.isEmpty) {
      return _buildEmptyCamerasState(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 650;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: !isWide
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final camera = cameras[index];
                          final rolls = provider.getRollsByCamera(camera.name, fullName: camera.fullName);
                          final photos = provider.getPhotosByCamera(camera.name, fullName: camera.fullName);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: CameraCard(
                              camera: camera,
                              rollCount: rolls.length,
                              photoItems: photos,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => CameraDetailScreen(camera: camera),
                                  ),
                                );
                              },
                              onAddRollPressed: () {
                                NewRollSheet.show(context, initialCameraModel: camera.name);
                              },
                              onEditPressed: () {
                                AddCameraDialog.show(context, camera: camera);
                              },
                              onDeletePressed: () {
                                _confirmDeleteCamera(context, provider, camera);
                              },
                              onImportPressed: () {
                                _handleImportForCamera(context, rolls);
                              },
                            ),
                          );
                        },
                        childCount: cameras.length,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 380,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 325,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final camera = cameras[index];
                          final rolls = provider.getRollsByCamera(camera.name, fullName: camera.fullName);
                          final photos = provider.getPhotosByCamera(camera.name, fullName: camera.fullName);

                          return CameraCard(
                            camera: camera,
                            rollCount: rolls.length,
                            photoItems: photos,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => CameraDetailScreen(camera: camera),
                                ),
                              );
                            },
                            onAddRollPressed: () {
                              NewRollSheet.show(context, initialCameraModel: camera.name);
                            },
                            onEditPressed: () {
                              AddCameraDialog.show(context, camera: camera);
                            },
                            onDeletePressed: () {
                              _confirmDeleteCamera(context, provider, camera);
                            },
                            onImportPressed: () {
                              _handleImportForCamera(context, rolls);
                            },
                          );
                        },
                        childCount: cameras.length,
                      ),
                    ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 80),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyRollsState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: AppTheme.darkSurfaceVariant,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.darkBorder, width: 2),
              ),
              child: const Icon(Icons.camera_roll_outlined, size: 44, color: AppTheme.amberGold),
            ),
            const SizedBox(height: 20),
            const Text(
              '还没有开启任何胶卷',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '点击下方“打开新卷”，开始你的胶片之旅吧',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.5),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => NewRollSheet.show(context),
              icon: const Icon(Icons.camera_roll, size: 18, color: Colors.black),
              label: const Text('打开新卷'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCamerasState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: AppTheme.darkSurfaceVariant,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.darkBorder, width: 2),
              ),
              child: const Icon(Icons.camera_alt_outlined, size: 44, color: AppTheme.amberGold),
            ),
            const SizedBox(height: 20),
            const Text(
              '还没有添加任何相机',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '添加你的相机，即可按相机归类查看底片，并在开启新卷时一键点选快捷标签',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.5),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => AddCameraDialog.show(context),
              icon: const Icon(Icons.add_a_photo, size: 18),
              label: const Text('添加相机'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleImportForCamera(BuildContext context, List<FilmRoll> rolls) {
    if (rolls.isEmpty) return;
    if (rolls.length == 1) {
      ImportSourceDialog.show(context: context, roll: rolls.first);
    } else {
      showModalBottomSheet(
        context: context,
        backgroundColor: AppTheme.darkSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: AppTheme.darkBorder),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    '选择要导入底片的胶卷',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const Divider(color: AppTheme.darkBorder),
                ...rolls.map((r) => ListTile(
                      leading: const Icon(Icons.camera_roll, color: AppTheme.amberGold),
                      title: Text(r.filmStock, style: const TextStyle(color: AppTheme.textPrimary)),
                      subtitle: Text('当前 ${r.photoCount} 张底片 · ${r.format.displayName}',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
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

  void _confirmDeleteRoll(BuildContext context, FilmVaultProvider provider, FilmRoll roll) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkSurface,
        title: const Text('确认删除该卷？', style: TextStyle(color: AppTheme.textPrimary)),
        content: Text(
          '删除【${roll.filmStock}】将移除该胶卷及内部关联的 ${roll.photoCount} 张底片记录。',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.of(ctx).pop();
              provider.deleteRoll(roll.id);
            },
            child: const Text('确认删除', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteCamera(BuildContext context, FilmVaultProvider provider, UserCamera camera) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkSurface,
        title: const Text('确认删除该相机？', style: TextStyle(color: AppTheme.textPrimary)),
        content: Text(
          '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.of(ctx).pop();
              provider.deleteCamera(camera.id);
            },
            child: const Text('确认删除', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
