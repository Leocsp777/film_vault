import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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

  void _openCreate() {
    if (_selectedTab == 0) {
      NewRollSheet.show(context);
    } else {
      AddCameraDialog.show(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < AppBreakpoints.compactMax;
    final isExpanded = width >= AppBreakpoints.expandedMin;
    final hPad = isCompact
        ? AppSpacing.lg
        : (isExpanded ? AppSpacing.xl : AppSpacing.legacy20);

    return Scaffold(
      backgroundColor: colors.bg,
      bottomNavigationBar: isCompact ? _buildBottomNav(context) : null,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Consumer<VaultProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return Center(
                child: CircularProgressIndicator(color: colors.accent),
              );
            }

            if (provider.errorMessage != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: colors.danger,
                        size: 32,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        provider.errorMessage!,
                        textAlign: TextAlign.center,
                        style: AppType.base(color: colors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ElevatedButton(
                        onPressed: () => provider.initialize(),
                        style: _primaryActionStyle(
                          colors,
                          compact: isCompact,
                        ),
                        child: const Text('重试加载'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final rolls = provider.rolls;
            final cameras = provider.cameras;

            return ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, searchVal, _) {
                final query = searchVal.text.trim().toLowerCase();
                final count = _selectedTab == 0 ? rolls.length : cameras.length;
                final content = _selectedTab == 0
                    ? _buildRollsView(
                        context,
                        provider,
                        rolls,
                        query,
                        compact: isCompact,
                        expanded: isExpanded,
                        hPad: hPad,
                      )
                    : _buildCamerasView(
                        context,
                        provider,
                        cameras,
                        query,
                        compact: isCompact,
                        expanded: isExpanded,
                        hPad: hPad,
                      );

                if (isCompact) {
                  return Column(
                    children: [
                      _buildTopBar(
                        context,
                        compact: true,
                        hPad: hPad,
                        count: count,
                      ),
                      if (_showSearchBar)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.sm,
                          ),
                          child: _buildSearchField(context, compact: true),
                        ),
                      Expanded(child: content),
                    ],
                  );
                }

                return Row(
                  children: [
                    if (isExpanded)
                      _buildSideNav(
                        context,
                        rollCount: rolls.length,
                        cameraCount: cameras.length,
                      )
                    else
                      _buildIconRail(context),
                    Expanded(
                      child: Column(
                        children: [
                          _buildTopBar(
                            context,
                            compact: false,
                            hPad: hPad,
                            count: count,
                          ),
                          Expanded(child: content),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 导航骨架：宽屏侧栏（220）/ 平板图标轨（56）/ 移动底部导航（56 + 安全区）
  // ---------------------------------------------------------------------------

  Widget _buildSideNav(
    BuildContext context, {
    required int rollCount,
    required int cameraCount,
  }) {
    final colors = AppTheme.of(context);
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          right: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border,
                  width: AppStroke.hairline,
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.camera_roll_outlined,
                  size: 18,
                  color: colors.accent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'FilmVault',
                  style: AppType.sm(
                    desktop: true,
                    color: colors.textPrimary,
                    fontWeight: AppType.wSemiBold,
                  ).copyWith(letterSpacing: 0.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildSideNavItem(
            colors,
            icon: Icons.camera_roll_outlined,
            label: '胶卷',
            countLabel: '$rollCount 卷',
            selected: _selectedTab == 0,
            onTap: () => setState(() => _selectedTab = 0),
          ),
          _buildSideNavItem(
            colors,
            icon: Icons.photo_camera_outlined,
            label: '相机',
            countLabel: '$cameraCount 台',
            selected: _selectedTab == 1,
            onTap: () => setState(() => _selectedTab = 1),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _buildSideNavItem(
              colors,
              icon: Icons.settings_outlined,
              label: '设置',
              selected: false,
              onTap: () => SettingsDialog.show(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSideNavItem(
    AppColors colors, {
    required IconData icon,
    required String label,
    String? countLabel,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tint = selected
        ? colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.10)
        : Colors.transparent;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm, top: 1, bottom: 1),
      child: Material(
        color: tint,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.03),
          child: SizedBox(
            height: 38,
            child: Stack(
              children: [
                if (selected)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: colors.accent),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: selected ? colors.accent : colors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.base(
                            color: selected
                                ? colors.textPrimary
                                : colors.textSecondary,
                          ).copyWith(
                            fontWeight: selected
                                ? AppType.wMedium
                                : AppType.wRegular,
                          ),
                        ),
                      ),
                      if (countLabel != null)
                        Text(
                          countLabel,
                          style: AppType.monoSm(color: colors.textMuted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconRail(BuildContext context) {
    final colors = AppTheme.of(context);
    return Container(
      width: 56,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          right: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: Column(
        children: [
          Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border,
                  width: AppStroke.hairline,
                ),
              ),
            ),
            child: Icon(
              Icons.camera_roll_outlined,
              size: 20,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildRailItem(
            colors,
            icon: Icons.camera_roll_outlined,
            tooltip: '胶卷',
            selected: _selectedTab == 0,
            onTap: () => setState(() => _selectedTab = 0),
          ),
          const SizedBox(height: AppSpacing.xs),
          _buildRailItem(
            colors,
            icon: Icons.photo_camera_outlined,
            tooltip: '相机',
            selected: _selectedTab == 1,
            onTap: () => setState(() => _selectedTab = 1),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _buildRailItem(
              colors,
              icon: Icons.settings_outlined,
              tooltip: '设置',
              selected: false,
              onTap: () => SettingsDialog.show(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRailItem(
    AppColors colors, {
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tint = selected
        ? colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.10)
        : Colors.transparent;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tint,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.03),
          child: SizedBox(
            width: 56,
            height: 44,
            child: Stack(
              children: [
                if (selected)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: colors.accent),
                  ),
                Center(
                  child: Icon(
                    icon,
                    size: 20,
                    color: selected ? colors.accent : colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final colors = AppTheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.border, width: AppStroke.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              Expanded(
                child: _buildBottomNavItem(
                  colors,
                  icon: Icons.camera_roll_outlined,
                  label: '胶卷',
                  selected: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
              ),
              Expanded(
                child: _buildBottomNavItem(
                  colors,
                  icon: Icons.photo_camera_outlined,
                  label: '相机',
                  selected: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ),
              Expanded(
                child: _buildBottomNavItem(
                  colors,
                  icon: Icons.settings_outlined,
                  label: '设置',
                  selected: false,
                  onTap: () => SettingsDialog.show(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(
    AppColors colors, {
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                Positioned(
                  top: 0,
                  child: Container(
                    width: 32,
                    height: 2,
                    color: colors.accent,
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? colors.accent : colors.textSecondary,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: AppType.xs(
                      color: selected ? colors.accentText : colors.textSecondary,
                    ).copyWith(
                      fontWeight: selected
                          ? AppType.wSemiBold
                          : AppType.wRegular,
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

  // ---------------------------------------------------------------------------
  // 顶栏与搜索
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(
    BuildContext context, {
    required bool compact,
    required double hPad,
    required int count,
  }) {
    final colors = AppTheme.of(context);
    final title = _selectedTab == 0 ? '胶卷' : '相机';
    final countLabel = _selectedTab == 0 ? '$count 卷' : '$count 台';
    final bottomBorder = Border(
      bottom: BorderSide(color: colors.border, width: AppStroke.hairline),
    );

    if (compact) {
      return Container(
        height: 56,
        padding: EdgeInsets.symmetric(horizontal: hPad),
        decoration: BoxDecoration(color: colors.bg, border: bottomBorder),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.lg(color: colors.textPrimary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(countLabel, style: AppType.monoSm(color: colors.textMuted)),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() {
                  _showSearchBar = !_showSearchBar;
                  if (!_showSearchBar) {
                    _searchController.clear();
                  }
                });
              },
              tooltip: _showSearchBar ? '收起搜索' : '搜索胶卷或相机',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                maximumSize: const Size.square(48),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                _showSearchBar ? Icons.search_off : Icons.search,
                size: 22,
                color: (_showSearchBar || _searchController.text.isNotEmpty)
                    ? colors.accentText
                    : colors.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              onPressed: _openCreate,
              tooltip: _selectedTab == 0 ? '打开新卷' : '添加相机',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                maximumSize: const Size.square(48),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(Icons.add, size: 24, color: colors.accent),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: hPad),
      decoration: BoxDecoration(color: colors.bg, border: bottomBorder),
      child: Row(
        children: [
          Text(
            title,
            style: AppType.lg(desktop: true, color: colors.textPrimary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(countLabel, style: AppType.monoSm(color: colors.textMuted)),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: _buildSearchField(context, compact: false),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                _buildPrimaryButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context, {required bool compact}) {
    final colors = AppTheme.of(context);
    final fieldHeight = compact ? 40.0 : 32.0;
    final idleBorder = OutlineInputBorder(
      borderRadius: AppRadius.smAll,
      borderSide: BorderSide(color: colors.border, width: AppStroke.hairline),
    );
    final hint = compact
        ? (_selectedTab == 0
            ? '搜索胶卷、相机、地点或备注...'
            : '搜索相机型号、品牌或画幅...')
        : (_selectedTab == 0
            ? '搜索胶卷型号、相机、地点、冲洗店或备注...'
            : '搜索相机型号、品牌或画幅...');

    return SizedBox(
      height: fieldHeight,
      child: TextField(
        controller: _searchController,
        autofocus: compact,
        style: AppType.base(color: colors.textPrimary),
        cursorColor: colors.accent,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppType.base(color: colors.textMuted),
          hintMaxLines: 1,
          filled: true,
          fillColor: colors.surfaceVariant,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: compact ? AppSpacing.sm : 0,
          ),
          prefixIcon: Icon(Icons.search, size: 16, color: colors.textMuted),
          prefixIconConstraints: BoxConstraints(
            minWidth: 30,
            minHeight: fieldHeight,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () => _searchController.clear(),
                  tooltip: '清空搜索',
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints.tightFor(
                    width: 32,
                    height: fieldHeight,
                  ),
                  icon: Icon(Icons.close, size: 16, color: colors.textMuted),
                )
              : null,
          suffixIconConstraints: BoxConstraints(
            minWidth: 32,
            minHeight: fieldHeight,
          ),
          border: idleBorder,
          enabledBorder: idleBorder,
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.smAll,
            borderSide: BorderSide(color: colors.accent, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton(BuildContext context) {
    final colors = AppTheme.of(context);
    return ElevatedButton.icon(
      onPressed: _openCreate,
      icon: Icon(
        _selectedTab == 0 ? Icons.add : Icons.add_a_photo_outlined,
        size: 16,
        color: colors.onAccent,
      ),
      label: Text(_selectedTab == 0 ? '新建胶卷' : '添加相机'),
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        elevation: 0,
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: AppType.sm(
          desktop: true,
          fontWeight: AppType.wSemiBold,
        ),
      ),
    );
  }

  ButtonStyle _primaryActionStyle(AppColors colors, {required bool compact}) {
    return ElevatedButton.styleFrom(
      backgroundColor: colors.accent,
      foregroundColor: colors.onAccent,
      elevation: 0,
      minimumSize: Size(0, compact ? AppBreakpoints.minTouch : 36),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: AppType.base(
        color: colors.onAccent,
      ).copyWith(fontWeight: AppType.wMedium),
    );
  }

  // ---------------------------------------------------------------------------
  // 按胶卷分类查看
  // ---------------------------------------------------------------------------

  Widget _buildRollsView(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> rolls,
    String query, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
    if (rolls.isEmpty) {
      return _buildEmptyRollsState(context, desktop: !compact);
    }

    final colors = AppTheme.of(context);
    final shootingCount =
        rolls.where((r) => r.status == RollStatus.shooting).length;
    final developedCount =
        rolls.where((r) => r.status == RollStatus.developed).length;
    final archivedCount =
        rolls.where((r) => r.status == RollStatus.archived).length;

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

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth =
            (constraints.maxWidth - hPad * 2).clamp(0.0, double.infinity);
        final maxExtent = expanded ? 320.0 : 300.0;
        final columns = compact
            ? 1
            : (innerWidth / (maxExtent + AppSpacing.md))
                .ceil()
                .clamp(1, 64)
                .toInt();
        final cardWidth = compact
            ? innerWidth
            : (innerWidth - AppSpacing.md * (columns - 1)) / columns;
        final mainAxisExtent = _gridMainAxisExtent(
          cardWidth: cardWidth,
          textScale: textScale,
          desktop: !compact,
        );

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  AppSpacing.md,
                  hPad,
                  AppSpacing.sm,
                ),
                child: _buildFilterBar(
                  context,
                  provider,
                  colors,
                  compact: compact,
                  totalCount: rolls.length,
                  shootingCount: shootingCount,
                  developedCount: developedCount,
                  archivedCount: archivedCount,
                  filteredCount: filteredRolls.length,
                ),
              ),
            ),
            if (filteredRolls.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildNoMatchState(
                  context,
                  desktop: !compact,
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
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: compact
                    ? SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: _buildRollCard(
                              context,
                              provider,
                              filteredRolls[index],
                            ),
                          ),
                          childCount: filteredRolls.length,
                        ),
                      )
                    : SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: AppSpacing.md,
                          mainAxisSpacing: AppSpacing.md,
                          mainAxisExtent: mainAxisExtent,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildRollCard(
                            context,
                            provider,
                            filteredRolls[index],
                          ),
                          childCount: filteredRolls.length,
                        ),
                      ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: compact ? AppSpacing.xl : AppSpacing.xxl,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRollCard(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
  ) {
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
  }

  /// 网格卡片高度：封面 4:3 + 信息区（随系统字号缩放自适应，避免 1.3x 溢出）
  double _gridMainAxisExtent({
    required double cardWidth,
    required double textScale,
    required bool desktop,
  }) {
    final coverHeight = cardWidth * 3 / 4;
    final baseSize = desktop ? AppType.baseDesktop : AppType.baseMobile;
    final smSize = desktop ? AppType.smDesktop : AppType.smMobile;
    final row1 = desktop
        ? (baseSize * 1.45 * textScale > 32.0
            ? baseSize * 1.45 * textScale
            : 32.0)
        : baseSize * 1.45 * textScale;
    final row2 = smSize * 1.3 * textScale;
    final row3 = AppType.smMobile * 1.3 * textScale;
    final infoHeight =
        AppSpacing.md * 2 + row1 + row2 + AppSpacing.sm + row3 + 6.0;
    return coverHeight + AppStroke.hairline + infoHeight;
  }

  // ---------------------------------------------------------------------------
  // 筛选行（单行圆角 4 Chip + 排序）
  // ---------------------------------------------------------------------------

  Widget _buildFilterBar(
    BuildContext context,
    VaultProvider provider,
    AppColors colors, {
    required bool compact,
    required int totalCount,
    required int shootingCount,
    required int developedCount,
    required int archivedCount,
    required int filteredCount,
  }) {
    final segments = <({RollStatus? status, String label, int count})>[
      (status: null, label: '全部', count: totalCount),
      (status: RollStatus.shooting, label: '拍摄中', count: shootingCount),
      (status: RollStatus.developed, label: '已冲洗', count: developedCount),
      if (archivedCount > 0)
        (status: RollStatus.archived, label: '已归档', count: archivedCount),
    ];

    final chips = <Widget>[];
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      if (i > 0) {
        chips.add(SizedBox(width: compact ? AppSpacing.sm : 6));
      }
      final chip = _buildFilterChip(
        colors,
        label: seg.label,
        count: seg.count,
        selected: _statusFilter == seg.status,
        compact: compact,
        isZero: seg.status != null && seg.count == 0,
        onTap: () => setState(() => _statusFilter = seg.status),
      );
      chips.add(compact ? Expanded(child: chip) : chip);
    }

    final chipRow = Row(
      key: const ValueKey('roll_status_segmented_control'),
      mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
      children: chips,
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          chipRow,
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Text(
                '共 $filteredCount 卷胶卷',
                style: AppType.monoSm(color: colors.textMuted),
              ),
              const Spacer(),
              _buildSortMenuButton(context, provider, colors, compact: true),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: chipRow,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        _buildSortMenuButton(context, provider, colors, compact: false),
      ],
    );
  }

  Widget _buildFilterChip(
    AppColors colors, {
    required String label,
    required int count,
    required bool selected,
    required bool compact,
    required bool isZero,
    required VoidCallback onTap,
  }) {
    final desktop = !compact;
    final height = compact ? 40.0 : 28.0;
    final radius = BorderRadius.circular(AppRadius.sm);
    final bg = selected
        ? colors.accent.withValues(alpha: colors.isDark ? 0.16 : 0.12)
        : Colors.transparent;
    final labelColor = selected
        ? colors.accentText
        : (isZero ? colors.textMuted : colors.textSecondary);

    final chip = Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        hoverColor: colors.isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        child: AnimatedContainer(
          duration: AppMotion.micro,
          curve: AppMotion.curve,
          height: height,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? AppSpacing.sm : 10,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? colors.accent : colors.border,
              width: AppStroke.hairline,
            ),
          ),
          child: Row(
            mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.sm(
                  desktop: desktop,
                  color: labelColor,
                  fontWeight:
                      selected ? AppType.wSemiBold : AppType.wMedium,
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppType.monoSm(
                    color: selected ? colors.accentText : colors.textMuted,
                    fontWeight:
                        selected ? AppType.wMedium : AppType.wRegular,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return compact ? SizedBox(height: height, child: chip) : chip;
  }

  Widget _buildSortMenuButton(
    BuildContext context,
    VaultProvider provider,
    AppColors colors, {
    required bool compact,
  }) {
    final height = compact ? 40.0 : 28.0;
    return PopupMenuButton<RollSortOrder>(
      initialValue: provider.rollSortOrder,
      tooltip: '更改排序方式',
      color: colors.surfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.borderStrong, width: AppStroke.hairline),
      ),
      onSelected: (order) async {
        try {
          await provider.setRollSortOrder(order);
        } catch (e) {
          if (context.mounted) {
            _showAppSnack(
              context,
              message: '保存排序偏好失败: $e',
              isError: true,
            );
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: RollSortOrder.dateDesc,
          child: Row(
            children: [
              Icon(Icons.calendar_month, size: 16, color: colors.accentText),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '拍摄/添加日期 (从晚到早 · 默认)',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: RollSortOrder.dateAsc,
          child: Row(
            children: [
              Icon(Icons.history, size: 16, color: colors.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '拍摄/添加日期 (从早到晚)',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem(
          value: RollSortOrder.createdDesc,
          child: Row(
            children: [
              Icon(
                Icons.add_circle_outline,
                size: 16,
                color: colors.accentText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '胶卷录入时间 (最新在先)',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: RollSortOrder.createdAsc,
          child: Row(
            children: [
              Icon(Icons.timelapse, size: 16, color: colors.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '胶卷录入时间 (最早在先)',
                style: AppType.base(color: colors.textPrimary),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: colors.border, width: AppStroke.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_vert, size: 14, color: colors.textMuted),
            const SizedBox(width: AppSpacing.xs),
            Text(
              provider.rollSortOrderLabel,
              style: AppType.sm(
                desktop: !compact,
                color: colors.textSecondary,
                fontWeight: AppType.wMedium,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 16, color: colors.textMuted),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 按相机分类查看
  // ---------------------------------------------------------------------------

  Widget _buildCamerasView(
    BuildContext context,
    VaultProvider provider,
    List<UserCamera> cameras,
    String query, {
    required bool compact,
    required bool expanded,
    required double hPad,
  }) {
    if (cameras.isEmpty) {
      return _buildEmptyCamerasState(context, desktop: !compact);
    }

    final filteredCameras = query.isEmpty
        ? cameras
        : cameras.where((c) {
            final searchable =
                '${c.fullName} ${c.name} ${c.brand ?? ''} ${c.format ?? ''}'
                    .toLowerCase();
            return searchable.contains(query);
          }).toList();

    if (filteredCameras.isEmpty) {
      return _buildNoMatchState(
        context,
        desktop: !compact,
        message: '没有符合搜索条件的相机',
        onReset: () => _searchController.clear(),
      );
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth =
            (constraints.maxWidth - hPad * 2).clamp(0.0, double.infinity);
        final maxExtent = expanded ? 320.0 : 300.0;
        final columns = compact
            ? 1
            : (innerWidth / (maxExtent + AppSpacing.md))
                .ceil()
                .clamp(1, 64)
                .toInt();
        final cardWidth = compact
            ? innerWidth
            : (innerWidth - AppSpacing.md * (columns - 1)) / columns;
        final mainAxisExtent = _gridMainAxisExtent(
          cardWidth: cardWidth,
          textScale: textScale,
          desktop: !compact,
        );

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                AppSpacing.md,
                hPad,
                0,
              ),
              sliver: compact
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.md,
                          ),
                          child: _buildCameraCard(
                            context,
                            provider,
                            filteredCameras[index],
                          ),
                        ),
                        childCount: filteredCameras.length,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: AppSpacing.md,
                        mainAxisSpacing: AppSpacing.md,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildCameraCard(
                          context,
                          provider,
                          filteredCameras[index],
                        ),
                        childCount: filteredCameras.length,
                      ),
                    ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: compact ? AppSpacing.xl : AppSpacing.xxl,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCameraCard(
    BuildContext context,
    VaultProvider provider,
    UserCamera camera,
  ) {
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
  }

  // ---------------------------------------------------------------------------
  // 空态与无匹配态
  // ---------------------------------------------------------------------------

  Widget _buildNoMatchState(
    BuildContext context, {
    required bool desktop,
    required String message,
    required VoidCallback onReset,
  }) {
    final colors = AppTheme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_off_outlined,
              size: 32,
              color: colors.textMuted,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppType.base(
                desktop: desktop,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onReset,
              icon: Icon(Icons.refresh, size: 16, color: colors.accentText),
              label: Text(
                '清除筛选条件',
                style: AppType.base(
                  desktop: desktop,
                  color: colors.accentText,
                ).copyWith(fontWeight: AppType.wMedium),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppBreakpoints.minTouch),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                side: BorderSide(color: colors.borderStrong),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyRollsState(BuildContext context, {required bool desktop}) {
    final colors = AppTheme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.camera_roll_outlined,
              size: 32,
              color: colors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '还没有开启任何胶卷',
              textAlign: TextAlign.center,
              style: AppType.lg(desktop: desktop, color: colors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '点击“打开新卷”，归档你的第一卷胶片',
              textAlign: TextAlign.center,
              style: AppType.base(
                desktop: desktop,
                color: colors.textSecondary,
              ).copyWith(height: 1.5),
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => NewRollSheet.show(context),
              icon: Icon(Icons.add, size: 16, color: colors.onAccent),
              label: const Text('打开新卷'),
              style: _primaryActionStyle(colors, compact: !desktop),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCamerasState(
    BuildContext context, {
    required bool desktop,
  }) {
    final colors = AppTheme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_camera_outlined,
              size: 32,
              color: colors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '还没有添加任何相机',
              textAlign: TextAlign.center,
              style: AppType.lg(desktop: desktop, color: colors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '添加你的相机，即可按相机归类查看底片，并在开启新卷时一键点选快捷标签',
              textAlign: TextAlign.center,
              style: AppType.base(
                desktop: desktop,
                color: colors.textSecondary,
              ).copyWith(height: 1.5),
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => AddCameraDialog.show(context),
              icon: Icon(
                Icons.add_a_photo_outlined,
                size: 16,
                color: colors.onAccent,
              ),
              label: const Text('添加相机'),
              style: _primaryActionStyle(colors, compact: !desktop),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 多卷选择弹窗（相机卡片导入底片时）：compact 底部抽屉 / >=720 居中 Dialog
  // ---------------------------------------------------------------------------

  void _handleImportForCamera(BuildContext context, List<FilmRoll> rolls) {
    if (rolls.isEmpty) return;
    if (rolls.length == 1) {
      ImportSourceDialog.show(context: context, roll: rolls.first);
      return;
    }
    _showRollPicker(context, rolls);
  }

  void _showRollPicker(BuildContext context, List<FilmRoll> rolls) {
    final compact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final screenHeight = MediaQuery.sizeOf(context).height;

    void pick(BuildContext dialogCtx, FilmRoll roll) {
      Navigator.of(dialogCtx).pop();
      ImportSourceDialog.show(context: context, roll: roll);
    }

    if (compact) {
      showModalBottomSheet<void>(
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
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: screenHeight * 0.6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        width: 32,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.borderStrong,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: AppType.lg(color: colors.textPrimary),
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.border,
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.border,
                        ),
                        itemBuilder: (_, index) => _RollPickerRow(
                          roll: rolls[index],
                          compact: true,
                          onTap: () => pick(ctx, rolls[index]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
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
            constraints: const BoxConstraints(maxWidth: 320),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: AppType.lg(color: colors.textPrimary),
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.border,
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.border,
                        ),
                        itemBuilder: (_, index) => _RollPickerRow(
                          roll: rolls[index],
                          compact: false,
                          onTap: () => pick(ctx, rolls[index]),
                        ),
                      ),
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

  // ---------------------------------------------------------------------------
  // 业务逻辑（保持原有行为不变）
  // ---------------------------------------------------------------------------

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
        _showAppSnack(
          context,
          message: '已将【${roll.filmStock}】标记为${nextStatus.label}',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (context.mounted) {
        _showAppSnack(
          context,
          message: '更新胶卷状态失败: $e',
          isError: true,
        );
      }
    }
  }

  void _showAppSnack(
    BuildContext context, {
    required String message,
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final colors = AppTheme.of(context);
    final barColor = isError ? colors.danger : colors.accent;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: colors.surfaceElevated,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: colors.borderStrong,
            width: AppStroke.hairline,
          ),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: barColor, width: 2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                size: 16,
                color: barColor,
              ),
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
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 删除确认弹窗（宽 360 桌面 / 视口-48 移动，圆角 8，内距 16）
  // ---------------------------------------------------------------------------

  Future<void> _showDeleteConfirmDialog(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget Function(AppColors colors) bodyBuilder,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
    required String errorPrefix,
  }) async {
    final compact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final buttonHeight = compact ? AppBreakpoints.minTouch : 32.0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = AppTheme.of(ctx);
        final dangerFg =
            colors.isDark ? const Color(0xFF111112) : const Color(0xFFFFFFFF);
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
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 360,
            ),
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
                          Icon(icon, size: 20, color: colors.danger),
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
                      bodyBuilder(colors),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              side: BorderSide(
                                color: colors.borderStrong,
                                width: AppStroke.hairline,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.smAll,
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: AppType.base(color: colors.textPrimary)
                                  .copyWith(fontWeight: AppType.wMedium),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.danger,
                              foregroundColor: dangerFg,
                              elevation: 0,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.smAll,
                              ),
                            ),
                            child: Text(
                              confirmLabel,
                              style: AppType.base(color: dangerFg)
                                  .copyWith(fontWeight: AppType.wMedium),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await onConfirm();
    } catch (e) {
      if (context.mounted) {
        _showAppSnack(
          context,
          message: '$errorPrefix: $e',
          isError: true,
        );
      }
    }
  }

  void _confirmDeleteRoll(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
  ) {
    _showDeleteConfirmDialog(
      context,
      icon: Icons.delete_outline,
      title: '确认删除该卷？',
      bodyBuilder: (colors) {
        final base = AppType.base(color: colors.textSecondary).copyWith(
          height: 1.5,
        );
        return Text.rich(
          TextSpan(
            style: base,
            children: [
              const TextSpan(text: '删除【'),
              TextSpan(
                text: roll.filmStock,
                style: base.copyWith(
                  color: colors.textPrimary,
                  fontWeight: AppType.wMedium,
                ),
              ),
              const TextSpan(text: '】将移除该胶卷及内部关联的 '),
              TextSpan(
                text: '${roll.photoCount}',
                style: AppType.monoBase(
                  color: colors.textPrimary,
                  fontWeight: AppType.wMedium,
                ),
              ),
              const TextSpan(text: ' 张底片记录。'),
            ],
          ),
        );
      },
      confirmLabel: '确认删除',
      onConfirm: () => provider.deleteRoll(roll.id),
      errorPrefix: '删除胶卷失败',
    );
  }

  void _confirmDeleteCamera(
    BuildContext context,
    VaultProvider provider,
    UserCamera camera,
  ) {
    _showDeleteConfirmDialog(
      context,
      icon: Icons.delete_outline,
      title: '确认删除该相机？',
      bodyBuilder: (colors) => Text(
        '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
        style: AppType.base(color: colors.textSecondary).copyWith(height: 1.5),
      ),
      confirmLabel: '确认删除',
      onConfirm: () => provider.deleteCamera(camera.id),
      errorPrefix: '删除相机失败',
    );
  }
}

/// 多卷选择弹窗中的单行选项（左 6px 分类色点 + 右等宽日期与张数 + 悬停左侧 2px accent 竖条）
class _RollPickerRow extends StatefulWidget {
  final FilmRoll roll;
  final bool compact;
  final VoidCallback onTap;

  const _RollPickerRow({
    required this.roll,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_RollPickerRow> createState() => _RollPickerRowState();
}

class _RollPickerRowState extends State<_RollPickerRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final roll = widget.roll;
    final dotColor = colors.brandTextColorForStock(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final height = widget.compact ? 48.0 : 36.0;
    final hoverTint = colors.isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? hoverTint : Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: SizedBox(
            height: height,
            child: Stack(
              children: [
                if (_hovered)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: colors.accent),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact
                        ? AppSpacing.lg
                        : AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          roll.filmStock,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.base(
                            desktop: !widget.compact,
                            color: colors.textPrimary,
                          ).copyWith(fontWeight: AppType.wMedium),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '$dateStr · ${roll.photoCount} 张',
                        style: AppType.monoSm(color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
