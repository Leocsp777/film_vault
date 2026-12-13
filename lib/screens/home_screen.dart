import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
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
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  RollStatus? _statusFilter; // null = 全部

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final isNarrow = MediaQuery.sizeOf(context).width < AppLayout.wideBreakpoint;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.amberGold,
                borderRadius: AppRadius.mdAll,
              ),
              child: const Icon(Icons.camera_roll, color: Colors.black, size: 20),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'FilmVault',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    '胶片相机档案与底片管理',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.badge,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // 搜索开关
          IconButton(
            icon: Icon(
              _showSearchBar ? Icons.search_off_rounded : Icons.search_rounded,
              color: (_showSearchBar || _searchController.text.isNotEmpty)
                  ? colors.accentText
                  : colors.textSecondary,
              size: 22,
            ),
            tooltip: _showSearchBar ? '收起搜索' : '搜索胶卷或相机',
            onPressed: () {
              setState(() {
                _showSearchBar = !_showSearchBar;
                if (!_showSearchBar) {
                  _searchController.clear();
                }
              });
            },
          ),
          // 设置（外观主题与底片存储）
          IconButton(
            icon: Icon(
              Icons.settings,
              color: colors.accentText,
              size: 21,
            ),
            tooltip: '设置 (外观主题与底片存储)',
            onPressed: () => SettingsDialog.show(context),
          ),
          // 宽屏在顶栏展示主操作按钮；窄屏下沉至右下角 FAB 避免挤压顶栏
          if (!isNarrow)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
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
                  minimumSize: const Size(0, AppLayout.minTouchTarget),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: isNarrow
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.amberGold,
              foregroundColor: Colors.black,
              onPressed: () {
                if (_selectedTab == 0) {
                  NewRollSheet.show(context);
                } else {
                  AddCameraDialog.show(context);
                }
              },
              icon: _selectedTab == 0
                  ? const Icon(Icons.camera_roll, size: 20)
                  : const Icon(Icons.add_a_photo, size: 20),
              label: Text(
                _selectedTab == 0 ? '打开新卷' : '添加相机',
                style: const TextStyle(
                  fontSize: AppFontSize.section,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : null,
      body: Consumer<VaultProvider>(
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
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    provider.errorMessage!,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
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

          return ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, searchVal, _) {
              final query = searchVal.text.trim().toLowerCase();
              return Column(
                children: [
                  // 模式切换控制器：按胶卷分类 vs 按相机分类 (物理滑动琥珀金色块)
                  _buildSlidingModeBar(context, rolls.length, cameras.length),

                  // 可折叠搜索栏
                  if (_showSearchBar) _buildSearchBar(context),

                  Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.border,
                  ),

                  // 主内容展示区
                  Expanded(
                    child: _selectedTab == 0
                        ? _buildRollsView(context, provider, rolls, query)
                        : _buildCamerasView(context, provider, cameras, query),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final colors = AppTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: TextField(
          controller: _searchController,
          autofocus: true,
          style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.body),
          decoration: InputDecoration(
            hintText: _selectedTab == 0
                ? '搜索胶卷型号、相机、地点、冲洗店或备注...'
                : '搜索相机型号、品牌或画幅...',
            prefixIcon: Icon(Icons.search_rounded, size: 20, color: colors.accentText),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear_rounded, size: 18, color: colors.textMuted),
                    tooltip: '清空搜索',
                    onPressed: () => _searchController.clear(),
                  )
                : null,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
          ),
        ),
      ),
    );
  }

  /// 琥珀金色块左右平滑物理滑动的模式选择栏
  Widget _buildSlidingModeBar(BuildContext context, int rollCount, int cameraCount) {
    final colors = AppTheme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          height: AppLayout.minTouchTarget,
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.lgAll,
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
                      borderRadius: AppRadius.mdAll,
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
                              Icons.camera_roll,
                              size: 16,
                              color: _selectedTab == 0 ? Colors.black : colors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '胶卷',
                              style: TextStyle(
                                fontSize: AppFontSize.body,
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
                                borderRadius: AppRadius.mdAll,
                              ),
                              child: Text(
                                '$rollCount 卷',
                                style: TextStyle(
                                  fontSize: AppFontSize.badge,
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
                              Icons.camera_alt,
                              size: 16,
                              color: _selectedTab == 1 ? Colors.black : colors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '相机',
                              style: TextStyle(
                                fontSize: AppFontSize.body,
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
                                borderRadius: AppRadius.mdAll,
                              ),
                              child: Text(
                                '$cameraCount 台',
                                style: TextStyle(
                                  fontSize: AppFontSize.badge,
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
        ),
      ),
    );
  }

  /// 1. 按胶卷分类查看（支持状态筛选与关键字搜索）
  Widget _buildRollsView(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> rolls,
    String query,
  ) {
    if (rolls.isEmpty) {
      return _buildEmptyRollsState(context);
    }

    final colors = AppTheme.of(context);
    final shootingCount = rolls.where((r) => r.status == RollStatus.shooting).length;
    final developedCount = rolls.where((r) => r.status == RollStatus.developed).length;
    final archivedCount = rolls.where((r) => r.status == RollStatus.archived).length;

    final filteredRolls = rolls.where((r) {
      if (_statusFilter != null && r.status != _statusFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final searchable =
            '${r.filmStock} ${r.cameraModel} ${r.endLocation} ${r.filmLab} ${r.scanner} ${r.notes}'
                .toLowerCase();
        if (!searchable.contains(query)) return false;
      }
      return true;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppLayout.wideBreakpoint;
        final gridExtent = AppLayout.cardGridMainAxisExtent(context);

        return CustomScrollView(
          slivers: [
            // 状态筛选（方案 B 分段控件）与排序选择栏
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: isWide
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: _buildStatusSegmentedControl(
                              colors: colors,
                              isCompact: false,
                              totalCount: rolls.length,
                              shootingCount: shootingCount,
                              developedCount: developedCount,
                              archivedCount: archivedCount,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          _buildSortMenuButton(context, provider, colors),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildStatusSegmentedControl(
                            colors: colors,
                            isCompact: true,
                            totalCount: rolls.length,
                            shootingCount: shootingCount,
                            developedCount: developedCount,
                            archivedCount: archivedCount,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '共 ${filteredRolls.length} 卷胶卷',
                                style: TextStyle(
                                  fontSize: AppFontSize.caption,
                                  color: colors.textMuted,
                                ),
                              ),
                              _buildSortMenuButton(context, provider, colors),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
            if (filteredRolls.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildNoMatchState(
                  context,
                  message: '没有符合当前筛选或搜索条件的胶卷',
                  onReset: () {
                    setState(() {
                      _statusFilter = null;
                      _searchController.clear();
                    });
                  },
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                sliver: !isWide
                    ? SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final roll = filteredRolls[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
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
                          childCount: filteredRolls.length,
                        ),
                      )
                    : SliverGrid(
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 380,
                          crossAxisSpacing: AppSpacing.lg,
                          mainAxisSpacing: AppSpacing.lg,
                          mainAxisExtent: gridExtent,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final roll = filteredRolls[index];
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
                          childCount: filteredRolls.length,
                        ),
                      ),
              ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 88),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSortMenuButton(
    BuildContext context,
    VaultProvider provider,
    AppColors colors,
  ) {
    return PopupMenuButton<RollSortOrder>(
      initialValue: provider.rollSortOrder,
      tooltip: '更改排序方式',
      color: colors.surfaceVariant,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: BorderSide(color: colors.border),
      ),
      onSelected: (order) async {
        try {
          await provider.setRollSortOrder(order);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Colors.redAccent,
                content: Text('保存排序偏好失败: $e'),
              ),
            );
          }
        }
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert_rounded, size: 16, color: colors.accentText),
              const SizedBox(width: AppSpacing.xs),
              Text(
                provider.rollSortOrderLabel,
                style: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.arrow_drop_down, size: 18, color: colors.textMuted),
            ],
          ),
        ),
      ),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: RollSortOrder.dateDesc,
          child: Row(
            children: [
              Icon(Icons.calendar_month, size: 15, color: colors.accentText),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '拍摄/添加日期 (从晚到早 · 默认)',
                style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.caption),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: RollSortOrder.dateAsc,
          child: Row(
            children: [
              Icon(Icons.history, size: 15, color: colors.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '拍摄/添加日期 (从早到晚)',
                style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.caption),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem(
          value: RollSortOrder.createdDesc,
          child: Row(
            children: [
              Icon(Icons.add_circle_outline, size: 15, color: colors.accentText),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '胶卷录入时间 (最新在先)',
                style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.caption),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: RollSortOrder.createdAsc,
          child: Row(
            children: [
              Icon(Icons.timelapse, size: 15, color: colors.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '胶卷录入时间 (最早在先)',
                style: TextStyle(color: colors.textPrimary, fontSize: AppFontSize.caption),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 方案 B：分段状态筛选控件（宽屏展示数量，窄屏/手机端隐藏数量并等宽占满整行）
  Widget _buildStatusSegmentedControl({
    required AppColors colors,
    required bool isCompact,
    required int totalCount,
    required int shootingCount,
    required int developedCount,
    required int archivedCount,
  }) {
    final segments = <({RollStatus? status, String label, int count})>[
      (status: null, label: '全部', count: totalCount),
      (status: RollStatus.shooting, label: '拍摄中', count: shootingCount),
      (status: RollStatus.developed, label: '已冲洗', count: developedCount),
      if (archivedCount > 0)
        (status: RollStatus.archived, label: '已归档', count: archivedCount),
    ];

    Widget buildSegment(({RollStatus? status, String label, int count}) seg) {
      final selected = _statusFilter == seg.status;
      final isZeroOption = seg.status != null && seg.count == 0;
      final labelColor = selected
          ? colors.accentText
          : (isZeroOption ? colors.textMuted : colors.textSecondary);

      final item = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _statusFilter = seg.status),
          borderRadius: AppRadius.mdAll,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 36),
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? AppSpacing.sm : AppSpacing.md + 2,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? colors.surface : Colors.transparent,
              borderRadius: AppRadius.mdAll,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: colors.isDark ? 0.28 : 0.07,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  seg.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: labelColor,
                  ),
                ),
                if (!isCompact) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${seg.count}',
                    style: TextStyle(
                      fontSize: AppFontSize.badge,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      color: selected
                          ? colors.accentText
                          : colors.textMuted.withValues(
                              alpha: isZeroOption ? 0.65 : 1.0,
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

      return isCompact ? Expanded(child: item) : item;
    }

    return Container(
      key: const ValueKey('roll_status_segmented_control'),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
        children: segments.map(buildSegment).toList(),
      ),
    );
  }

  Widget _buildNoMatchState(
    BuildContext context, {
    required String message,
    required VoidCallback onReset,
  }) {
    final colors = AppTheme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_alt_off_outlined, size: 40, color: colors.textMuted),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppFontSize.body, color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onReset,
              icon: Icon(Icons.refresh_rounded, size: 16, color: colors.accentText),
              label: Text('清除筛选条件', style: TextStyle(color: colors.accentText)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.accentText),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 2. 按相机分类查看
  Widget _buildCamerasView(
    BuildContext context,
    VaultProvider provider,
    List<UserCamera> cameras,
    String query,
  ) {
    if (cameras.isEmpty) {
      return _buildEmptyCamerasState(context);
    }

    final filteredCameras = query.isEmpty
        ? cameras
        : cameras.where((c) {
            final searchable = '${c.fullName} ${c.name} ${c.brand ?? ''} ${c.format ?? ''}'.toLowerCase();
            return searchable.contains(query);
          }).toList();

    if (filteredCameras.isEmpty) {
      return _buildNoMatchState(
        context,
        message: '没有符合搜索条件的相机',
        onReset: () => _searchController.clear(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppLayout.wideBreakpoint;
        final gridExtent = AppLayout.cardGridMainAxisExtent(context);

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              sliver: !isWide
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final camera = filteredCameras[index];
                          final rolls = provider.getRollsByCamera(
                            camera.name,
                            fullName: camera.fullName,
                            cameraId: camera.id,
                          );
                          final photos = provider.getPhotosByCamera(
                            camera.name,
                            fullName: camera.fullName,
                            cameraId: camera.id,
                          );

                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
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
                        childCount: filteredCameras.length,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 380,
                        crossAxisSpacing: AppSpacing.lg,
                        mainAxisSpacing: AppSpacing.lg,
                        mainAxisExtent: gridExtent,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final camera = filteredCameras[index];
                          final rolls = provider.getRollsByCamera(
                            camera.name,
                            fullName: camera.fullName,
                            cameraId: camera.id,
                          );
                          final photos = provider.getPhotosByCamera(
                            camera.name,
                            fullName: camera.fullName,
                            cameraId: camera.id,
                          );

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
                        childCount: filteredCameras.length,
                      ),
                    ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 88),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyRollsState(BuildContext context) {
    final colors = AppTheme.of(context);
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
                color: colors.surfaceVariant,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border, width: 2),
              ),
              child: const Icon(Icons.camera_roll_outlined, size: 44, color: AppTheme.amberGold),
            ),
            const SizedBox(height: 20),
            Text(
              '还没有开启任何胶卷',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '点击下方“打开新卷”，开始你的胶片之旅吧',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.textMuted, height: 1.5),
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
    final colors = AppTheme.of(context);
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
                color: colors.surfaceVariant,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border, width: 2),
              ),
              child: const Icon(Icons.camera_alt_outlined, size: 44, color: AppTheme.amberGold),
            ),
            const SizedBox(height: 20),
            Text(
              '还没有添加任何相机',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '添加你的相机，即可按相机归类查看底片，并在开启新卷时一键点选快捷标签',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.textMuted, height: 1.5),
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
    final colors = AppTheme.of(context);
    if (rolls.length == 1) {
      ImportSourceDialog.show(context: context, roll: rolls.first);
    } else {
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
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.accentText, size: 18),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '已将【${roll.filmStock}】标记为${nextStatus.label}',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ),
              ],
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
}
