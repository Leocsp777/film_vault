import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/settings_provider.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/aperture_logo.dart';
import '../widgets/camera_card.dart';
import '../widgets/film_card.dart';
import '../widgets/glass/glass_surface.dart';
import '../widgets/import_source_dialog.dart';
import '../widgets/sliding_segmented_control.dart';
import '../widgets/storage_settings_dialog.dart';
import '../widgets/vault_shell.dart';
import 'camera_detail_screen.dart';
import 'new_roll_sheet.dart';
import 'roll_detail_screen.dart';

/// 胶卷档案视图模式：「画册分组」（默认）｜「时间轴」
enum RollViewMode {
  grouped('画册分组'),
  timeline('时间轴');

  final String label;
  const RollViewMode(this.label);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // 0: 胶卷档案, 1: 相机机身
  int _selectedTab = 0;
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  RollStatus? _statusFilter; // null = 全部
  String? _cameraFilterId; // 常用机身快捷过滤（null = 未启用）
  RollViewMode _viewMode = RollViewMode.grouped;
  bool _cassetteGroupOpen = true; // 画册分组「待冲扫 · 0 张」折叠状态

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openCreate() {
    if (_selectedTab == 0) {
      NewRollSheet.show(context);
    } else {
      AddCameraDialog.show(context);
    }
  }

  // ---------------------------------------------------------------------------
  // 筛选与壳层回调
  // ---------------------------------------------------------------------------

  void _selectRollsAll() {
    setState(() {
      _selectedTab = 0;
      _statusFilter = null;
      _cameraFilterId = null;
    });
  }

  void _selectStatus(RollStatus? status) {
    setState(() {
      _selectedTab = 0;
      _statusFilter = status;
    });
  }

  void _selectCameras() {
    setState(() => _selectedTab = 1);
  }

  void _toggleCameraFilter(UserCamera camera) {
    setState(() {
      _selectedTab = 0;
      _cameraFilterId = _cameraFilterId == camera.id ? null : camera.id;
    });
  }

  UserCamera? _findCameraFilter(List<UserCamera> cameras) {
    final id = _cameraFilterId;
    if (id == null) return null;
    for (final camera in cameras) {
      if (camera.id == id) return camera;
    }
    return null;
  }

  List<FilmRoll> _applyRollFilters(
    List<FilmRoll> rolls,
    UserCamera? cameraFilter,
    String query,
  ) {
    return rolls.where((r) {
      if (_statusFilter != null && r.status != _statusFilter) {
        return false;
      }
      if (cameraFilter != null && !rollMatchesCamera(r, cameraFilter)) {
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
  }

  /// Cmd+K / Ctrl+K 聚焦搜索框（移动端自动展开搜索栏）
  void _focusSearch() {
    final width = MediaQuery.sizeOf(context).width;
    if (VaultBreakpoint.fromWidth(width).isMobile && !_showSearchBar) {
      setState(() => _showSearchBar = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _searchFocusNode.requestFocus();
    });
  }

  String get _searchKbdLabel =>
      defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl K';

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final pageContext = context;
    final width = MediaQuery.sizeOf(context).width;
    final bp = VaultBreakpoint.fromWidth(width);
    final topSafe = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: liquid ? Colors.transparent : tokens.bgCanvas,
      extendBody: liquid && bp.isMobile,
      bottomNavigationBar: bp.isMobile
          ? VaultMobileTabBar(
              selectedTab: _selectedTab,
              onTabSelected: (index) => setState(() => _selectedTab = index),
              onOpenSettings: () => SettingsDialog.show(context),
            )
          : null,
      body: SafeArea(
        // 液态玻璃：内容全幅铺到状态栏下，由 VaultShell 的 AmbientCanvas 覆盖整屏；
        // 光学画册：原顶部安全区缩进 100% 保留
        top: !liquid,
        bottom: false,
        child: Consumer<VaultProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return Center(
                child: CircularProgressIndicator(color: tokens.accentBg),
              );
            }

            if (provider.errorMessage != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, color: tokens.danger, size: 32),
                      const SizedBox(height: 12),
                      Text(
                        provider.errorMessage!,
                        textAlign: TextAlign.center,
                        style: FilmVaultType.body(
                          desktop: !bp.isMobile,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => provider.initialize(),
                        style: _primaryActionStyle(
                          tokens,
                          compact: bp.isMobile,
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

            return CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                    _focusSearch,
                const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                    _focusSearch,
              },
              child: Focus(
                autofocus: true,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, searchVal, _) {
                    final query = searchVal.text.trim().toLowerCase();
                    final isRolls = _selectedTab == 0;
                    final count = isRolls ? rolls.length : cameras.length;
                    final activeCamera = _findCameraFilter(cameras);
                    final filteredRolls = _applyRollFilters(
                      rolls,
                      activeCamera,
                      query,
                    );

                    final hasFilter = isRolls && rolls.isNotEmpty;
                    final liquidTopInset = liquid
                        ? _liquidContentTopInset(
                            bp,
                            hasFilter: hasFilter,
                            topSafe: topSafe,
                          )
                        : 0.0;
                    final liquidBottomInset = liquid && bp.isMobile
                        ? VaultMobileTabBar.contentBottomInset(pageContext)
                        : 0.0;

                    final content = isRolls
                        ? _buildRollsView(
                            context,
                            provider,
                            rolls,
                            filteredRolls,
                            compact: bp.isMobile,
                            expanded: bp.isSidebar,
                            hPad: bp.pagePadding,
                            liquidTopInset: liquidTopInset,
                            liquidBottomInset: liquidBottomInset,
                          )
                        : _buildCamerasView(
                            context,
                            provider,
                            cameras,
                            query,
                            compact: bp.isMobile,
                            expanded: bp.isSidebar,
                            hPad: bp.pagePadding,
                            liquidTopInset: liquidTopInset,
                            liquidBottomInset: liquidBottomInset,
                          );

                    return VaultShell(
                      breakpoint: bp,
                      selectedTab: _selectedTab,
                      statusFilter: _statusFilter,
                      cameraFilterId: _cameraFilterId,
                      rolls: rolls,
                      cameras: cameras,
                      onSelectRollsAll: _selectRollsAll,
                      onSelectStatus: _selectStatus,
                      onSelectCameras: _selectCameras,
                      onToggleCameraFilter: _toggleCameraFilter,
                      onOpenSettings: () => SettingsDialog.show(context),
                      onBrandTap: _selectRollsAll,
                      child: liquid
                          ? _buildLiquidHomeContent(
                              context,
                              bp: bp,
                              provider: provider,
                              rolls: rolls,
                              filteredRolls: filteredRolls,
                              count: count,
                              activeCamera: activeCamera,
                              isRolls: isRolls,
                              topSafe: topSafe,
                              content: content,
                            )
                          : Column(
                              children: [
                                if (bp.isMobile)
                                  _buildMobileHeader(
                                    context,
                                    bp: bp,
                                    count: count,
                                  )
                                else
                                  _buildDesktopTopBar(
                                    context,
                                    bp: bp,
                                    count: count,
                                    activeCamera: activeCamera,
                                  ),
                                if (bp.isMobile && _showSearchBar)
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      bp.pagePadding,
                                      0,
                                      bp.pagePadding,
                                      8,
                                    ),
                                    child: _buildSearchField(context, bp: bp),
                                  ),
                                if (hasFilter)
                                  _buildFilterBar(
                                    context,
                                    provider,
                                    bp: bp,
                                    totalCount: rolls.length,
                                    shootingCount: rolls
                                        .where(
                                          (r) =>
                                              r.status == RollStatus.shooting,
                                        )
                                        .length,
                                    developedCount: rolls
                                        .where(
                                          (r) =>
                                              r.status == RollStatus.developed,
                                        )
                                        .length,
                                    filteredCount: filteredRolls.length,
                                    activeCamera: activeCamera,
                                  ),
                                Expanded(child: content),
                              ],
                            ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Apple Liquid Glass 首页：全幅滚动内容 + 顶部渐隐遮罩 + 悬浮玻璃浮岛
  // ---------------------------------------------------------------------------

  // 顶部浮岛高度预算（滚动列表首屏内容下移量；不含状态栏安全区）
  static const double _liquidDesktopTopInset = 110; // 12 + 38 + 10 + (38 + 12)
  static const double _liquidTabletTopInset = 154; // 12 + 38 + 10 + (38 + 8 + 36 + 12)
  static const double _liquidMobileTopInset = 212; // 10 + 44 + 8 + 44 + 8 + (44 + 4 + 44 + 6)
  static const double _liquidNoFilterTopInset = 64; // 12 + 38 + 14
  static const double _liquidMobileNoFilterTopInset = 114; // 10 + 44 + 8 + 44 + 8

  double _liquidContentTopInset(
    VaultBreakpoint bp, {
    required bool hasFilter,
    required double topSafe,
  }) {
    if (bp.isMobile) {
      return topSafe +
          (hasFilter ? _liquidMobileTopInset : _liquidMobileNoFilterTopInset);
    }
    if (!hasFilter) return topSafe + _liquidNoFilterTopInset;
    return topSafe +
        (bp.isSidebar ? _liquidDesktopTopInset : _liquidTabletTopInset);
  }

  /// 液态玻璃内容区：Stack 叠放「滚动内容 → 顶部渐隐（零模糊、忽略指针）→ 悬浮玻璃浮岛」。
  /// 卡片可从浮岛与移动端 Dock 下方穿透滚动，由真实 BackdropFilter 产生折射。
  Widget _buildLiquidHomeContent(
    BuildContext context, {
    required VaultBreakpoint bp,
    required VaultProvider provider,
    required List<FilmRoll> rolls,
    required List<FilmRoll> filteredRolls,
    required int count,
    required UserCamera? activeCamera,
    required bool isRolls,
    required double topSafe,
    required Widget content,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final compact = bp.isMobile;
    final showFilter = isRolls && rolls.isNotEmpty;
    final islands = compact
        ? _buildLiquidMobileIslands(
            context,
            bp: bp,
            provider: provider,
            rolls: rolls,
            filteredRolls: filteredRolls,
            count: count,
            activeCamera: activeCamera,
            isRolls: isRolls,
            showFilter: showFilter,
            topSafe: topSafe,
          )
        : _buildLiquidDesktopIslands(
            context,
            bp: bp,
            provider: provider,
            rolls: rolls,
            filteredRolls: filteredRolls,
            count: count,
            activeCamera: activeCamera,
            isRolls: isRolls,
            showFilter: showFilter,
            topSafe: topSafe,
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: content),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('vault_top_fade'),
              height: topSafe + (compact ? 168 : 132),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    tokens.bgCanvas.withValues(alpha: 0.92),
                    tokens.bgCanvas.withValues(alpha: 0.65),
                    tokens.bgCanvas.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: islands,
        ),
      ],
    );
  }

  Widget _buildLiquidMobileIslands(
    BuildContext context, {
    required VaultBreakpoint bp,
    required VaultProvider provider,
    required List<FilmRoll> rolls,
    required List<FilmRoll> filteredRolls,
    required int count,
    required UserCamera? activeCamera,
    required bool isRolls,
    required bool showFilter,
    required double topSafe,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final isRollsTab = _selectedTab == 0;
    final title = isRollsTab ? '胶卷档案' : '相机机身';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        bp.pagePadding,
        topSafe + 10,
        bp.pagePadding,
        0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                ApertureLogo(
                  size: 24,
                  backgroundColor: tokens.accentBg,
                  strokeColor: tokens.textOnAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          key: const ValueKey('vault_topbar_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FilmVaultType.pageTitle(
                            desktop: false,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$count',
                        key: const ValueKey('vault_topbar_count'),
                        style: FilmVaultType.mono(
                          fontSize: 13,
                          color: tokens.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                _LiquidPrimaryButton(
                  key: const ValueKey('vault_mobile_create_button'),
                  icon: isRollsTab ? Icons.add : Icons.add_a_photo_outlined,
                  tooltip: isRollsTab ? '打开新卷' : '添加相机',
                  iconOnly: true,
                  onPressed: _openCreate,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _buildSearchField(context, bp: bp),
          if (showFilter) ...[
            const SizedBox(height: 8),
            _buildFilterBar(
              context,
              provider,
              bp: bp,
              totalCount: rolls.length,
              shootingCount: rolls
                  .where((r) => r.status == RollStatus.shooting)
                  .length,
              developedCount: rolls
                  .where((r) => r.status == RollStatus.developed)
                  .length,
              filteredCount: filteredRolls.length,
              activeCamera: activeCamera,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiquidDesktopIslands(
    BuildContext context, {
    required VaultBreakpoint bp,
    required VaultProvider provider,
    required List<FilmRoll> rolls,
    required List<FilmRoll> filteredRolls,
    required int count,
    required UserCamera? activeCamera,
    required bool isRolls,
    required bool showFilter,
    required double topSafe,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final isRollsTab = _selectedTab == 0;
    final title = isRollsTab ? '胶卷档案' : '相机机身';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        bp.pagePadding,
        topSafe + 12,
        bp.pagePadding,
        0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 38,
            child: Row(
              children: [
                Text(
                  title,
                  key: const ValueKey('vault_topbar_title'),
                  maxLines: 1,
                  style: FilmVaultType.pageTitle(
                    desktop: true,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  key: const ValueKey('vault_topbar_count'),
                  style: FilmVaultType.mono(
                    fontSize: 13,
                    color: tokens.textTertiary,
                  ),
                ),
                if (isRollsTab && activeCamera != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: _buildCameraFilterPill(
                      context,
                      tokens,
                      activeCamera,
                    ),
                  ),
                ],
                const SizedBox(width: 16),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: _buildSearchField(context, bp: bp),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _LiquidPrimaryButton(
                        key: const ValueKey('vault_primary_button'),
                        icon: isRollsTab
                            ? Icons.add
                            : Icons.add_a_photo_outlined,
                        label: isRollsTab ? '新建胶卷' : '添加相机',
                        tooltip: isRollsTab ? '新建胶卷' : '添加相机',
                        onPressed: _openCreate,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (showFilter) const SizedBox(height: 10),
          if (showFilter)
            _buildFilterBar(
              context,
              provider,
              bp: bp,
              totalCount: rolls.length,
              shootingCount: rolls
                  .where((r) => r.status == RollStatus.shooting)
                  .length,
              developedCount: rolls
                  .where((r) => r.status == RollStatus.developed)
                  .length,
              filteredCount: filteredRolls.length,
              activeCamera: activeCamera,
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 顶栏：桌面 / 平板单层；移动端 2 层（标题行 + 搜索/筛选行）
  // ---------------------------------------------------------------------------

  Widget _buildDesktopTopBar(
    BuildContext context, {
    required VaultBreakpoint bp,
    required int count,
    required UserCamera? activeCamera,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final isRolls = _selectedTab == 0;
    final title = isRolls ? '胶卷档案' : '相机机身';
    final pad = bp.pagePadding;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 18, pad, 12),
      child: Row(
        children: [
          Text(
            title,
            key: const ValueKey('vault_topbar_title'),
            maxLines: 1,
            style: FilmVaultType.pageTitle(
              desktop: true,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            key: const ValueKey('vault_topbar_count'),
            style: FilmVaultType.mono(fontSize: 13, color: tokens.textTertiary),
          ),
          if (isRolls && activeCamera != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: _buildCameraFilterPill(context, tokens, activeCamera),
            ),
          ],
          const SizedBox(width: 16),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: _buildSearchField(context, bp: bp),
                  ),
                ),
                const SizedBox(width: 10),
                _buildPrimaryButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader(
    BuildContext context, {
    required VaultBreakpoint bp,
    required int count,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final isRolls = _selectedTab == 0;
    final title = isRolls ? '胶卷档案' : '相机机身';
    return SizedBox(
      height: 44,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: bp.pagePadding),
        child: Row(
          children: [
            const ApertureLogo(size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                key: const ValueKey('vault_topbar_title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.pageTitle(
                  desktop: false,
                  color: tokens.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              key: const ValueKey('vault_topbar_count'),
              style: FilmVaultType.mono(
                fontSize: 13,
                color: tokens.textTertiary,
              ),
            ),
            const Spacer(),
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
                minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(
                _showSearchBar ? Icons.search_off : Icons.search,
                size: 22,
                color: (_showSearchBar || _searchController.text.isNotEmpty)
                    ? tokens.accentText
                    : tokens.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            _MobileCreateButton(isRolls: isRolls, onTap: _openCreate),
          ],
        ),
      ),
    );
  }

  /// 320px 搜索胶囊：桌面 / 平板常显，支持 Cmd+K / Ctrl+K 聚焦；移动端为全宽圆角搜索框
  ///
  /// 文字与光标垂直居中根治方案（macOS PingFang SC 实测）：
  /// - 彻底移除 `InputDecoration`（设 `decoration: null`），绕开 `InputDecorator` 包裹：
  ///   此前即便 `isDense: true, isCollapsed: true`，macOS 下 `InputDecorator` 仍会给内部
  ///   `RenderEditable` 叠加隐藏的 `+4px` 垂直偏移与 `+4px` 水平内缩，导致蓝色光标与输入文字
  ///   整体低于自绘提示文字；
  /// - 改为 `Stack` 覆盖层自绘提示 + 裸 `TextField(decoration: null)`，两者同处 `Row` 垂直中心、
  ///   共享同源行盒（[FilmVaultType.searchInput] + [FilmVaultType.searchStrut]）；
  /// - 显式指定跨平台对齐的 `cursorHeight`（Apple 端因 `RenderEditable._computeCaretPrototype`
  ///   会自动 `+2px`，传 13/14 使全五端实绘高度统一为桌面 15px / 移动 16px）。
  Widget _buildSearchField(BuildContext context, {required VaultBreakpoint bp}) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final compact = bp.isMobile;
    final isRolls = _selectedTab == 0;
    final hint = isRolls
        ? '搜索型号、相机、地点、冲洗店或备注...'
        : '搜索相机型号、品牌或画幅...';
    final height = liquid ? (compact ? 44.0 : 38.0) : (compact ? 40.0 : 36.0);
    final isApple = defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final cursorHeight = compact
        ? (isApple ? 14.0 : 16.0)
        : (isApple ? 13.0 : 15.0);
    final textStyle = FilmVaultType.searchInput(
      compact: compact,
      color: tokens.textPrimary,
    );
    final hintStyle = FilmVaultType.searchInput(
      compact: compact,
      color: tokens.textTertiary,
    );
    final strutStyle = FilmVaultType.searchStrut(compact: compact);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return ListenableBuilder(
          listenable: _searchFocusNode,
          builder: (context, _) {
            final focused = _searchFocusNode.hasFocus;
            final row = GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _searchFocusNode.requestFocus,
              child: Row(
                children: [
                  SizedBox(width: compact ? 12 : 11),
                  Icon(Icons.search, size: 16, color: tokens.textTertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // 提示覆盖层：与 TextField 共用 Row 垂直中心，零 InputDecorator 基线耦合
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              key: const ValueKey('vault_search_hint'),
                              opacity: hasText ? 0.0 : 1.0,
                              duration: const Duration(milliseconds: 120),
                              curve: Curves.easeOut,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  hint,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: hintStyle,
                                ),
                              ),
                            ),
                          ),
                        ),
                        TextField(
                          key: const ValueKey('vault_search_field'),
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          autofocus: compact && !liquid,
                          maxLines: 1,
                          textAlignVertical: TextAlignVertical.center,
                          style: textStyle,
                          strutStyle: strutStyle,
                          cursorColor: tokens.accentBg,
                          cursorWidth: 1.6,
                          cursorHeight: cursorHeight,
                          cursorRadius: const Radius.circular(1.0),
                          textInputAction: TextInputAction.search,
                          decoration: null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (hasText)
                    Tooltip(
                      message: '清空搜索',
                      child: InkWell(
                        onTap: () => _searchController.clear(),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: tokens.bgSurfaceSubtle,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close,
                            size: 12,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else if (!compact)
                    Container(
                      key: const ValueKey('vault_search_kbd'),
                      margin: const EdgeInsets.only(right: 8),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tokens.bgSurfaceSubtle,
                        borderRadius: BorderRadius.circular(FilmVaultRadii.rXs),
                      ),
                      child: Text(
                        _searchKbdLabel,
                        maxLines: 1,
                        style: FilmVaultType.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 1.0,
                          color: tokens.textTertiary,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  SizedBox(width: hasText || compact ? 10 : 0),
                ],
              ),
            );

            if (liquid) {
              final radius = BorderRadius.circular(tokens.glass.radiusPill);
              return AnimatedContainer(
                key: const ValueKey('vault_search_box'),
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: focused
                      ? [
                          BoxShadow(
                            color: tokens.accentSoft,
                            blurRadius: 10,
                          ),
                        ]
                      : const [],
                ),
                child: CustomPaint(
                  foregroundPainter: focused
                      ? SpecularRimPainter(
                          borderRadius: radius,
                          rimColors: [tokens.accentBg, tokens.accentBg],
                          rimStops: const [0.0, 1.0],
                          rimWidth: 1.5,
                        )
                      : null,
                  child: GlassSurface(
                    key: const ValueKey('vault_search_island'),
                    tier: GlassTier.pill,
                    borderRadius: radius,
                    padding: EdgeInsets.zero,
                    child: SizedBox(height: height, child: row),
                  ),
                ),
              );
            }

            final radius = BorderRadius.circular(
              compact ? FilmVaultRadii.rSm : FilmVaultRadii.rFull,
            );
            return AnimatedContainer(
              key: const ValueKey('vault_search_box'),
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              height: height,
              decoration: BoxDecoration(
                color: tokens.bgSurface,
                borderRadius: radius,
                border: Border.all(
                  color: focused ? tokens.accentText : tokens.borderSubtle,
                  width: 1,
                ),
                boxShadow: focused
                    ? [
                        BoxShadow(
                          color: tokens.accentSoft,
                          spreadRadius: 3,
                          blurRadius: 0,
                        ),
                      ]
                    : const [],
              ),
              child: row,
            );
          },
        );
      },
    );
  }

  /// 主操作按钮：光学钴蓝 accentBg（与「拍摄中」绿色彻底解耦）
  Widget _buildPrimaryButton(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final isRolls = _selectedTab == 0;
    return ElevatedButton.icon(
      key: const ValueKey('vault_primary_button'),
      onPressed: _openCreate,
      icon: Icon(
        isRolls ? Icons.add : Icons.add_a_photo_outlined,
        size: 16,
        color: tokens.textOnAccent,
      ),
      label: Text(isRolls ? '新建胶卷' : '添加相机'),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)) {
            return tokens.accentBgHover;
          }
          return tokens.accentBg;
        }),
        foregroundColor: WidgetStatePropertyAll(tokens.textOnAccent),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: FilmVaultRadii.smAll),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
        ),
        iconSize: const WidgetStatePropertyAll(16),
      ),
    );
  }

  ButtonStyle _primaryActionStyle(
    FilmVaultTokens tokens, {
    required bool compact,
  }) {
    return ElevatedButton.styleFrom(
      backgroundColor: tokens.accentBg,
      foregroundColor: tokens.textOnAccent,
      elevation: 0,
      minimumSize: Size(0, compact ? FilmVaultSpacing.minTouch : 36),
      padding: const EdgeInsets.symmetric(horizontal: FilmVaultSpacing.x16),
      shape: const RoundedRectangleBorder(borderRadius: FilmVaultRadii.smAll),
      textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
    );
  }

  Widget _buildCameraFilterPill(
    BuildContext context,
    FilmVaultTokens tokens,
    UserCamera camera,
  ) {
    return Tooltip(
      message: '取消机身过滤',
      child: Material(
        key: const ValueKey('vault_camera_filter_pill'),
        color: tokens.accentSoft,
        shape: StadiumBorder(
          side: BorderSide(color: tokens.accentText, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _cameraFilterId = null),
          customBorder: const StadiumBorder(),
          child: Container(
            height: 26,
            padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    camera.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.accentText,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.close, size: 12, color: tokens.accentText),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 工具控制条：3 态筛选胶囊（全部/拍摄中/已冲洗）+ 视图分段切换（画册分组｜时间轴）+ 4 档排序
  // ---------------------------------------------------------------------------

  Color _statusColor(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShooting;
      case RollStatus.developed:
        return tokens.statusDeveloped;
    }
  }

  String _shortSortLabel(RollSortOrder order) {
    switch (order) {
      case RollSortOrder.dateDesc:
        return '新→旧';
      case RollSortOrder.dateAsc:
        return '旧→新';
      case RollSortOrder.createdDesc:
        return '新录入';
      case RollSortOrder.createdAsc:
        return '旧录入';
    }
  }

  Widget _buildFilterBar(
    BuildContext context,
    VaultProvider provider, {
    required VaultBreakpoint bp,
    required int totalCount,
    required int shootingCount,
    required int developedCount,
    required int filteredCount,
    required UserCamera? activeCamera,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final compact = bp.isMobile;
    final segments = <({RollStatus? status, String label, int count})>[
      (status: null, label: '全部', count: totalCount),
      (status: RollStatus.shooting, label: '拍摄中', count: shootingCount),
      (status: RollStatus.developed, label: '已冲洗', count: developedCount),
    ];

    if (tokens.isLiquidGlass) {
      return _buildLiquidFilterBar(
        context,
        provider,
        tokens,
        bp: bp,
        segments: segments,
        compact: compact,
        filteredCount: filteredCount,
        activeCamera: activeCamera,
      );
    }

    final pillRadius = BorderRadius.circular(FilmVaultRadii.rFull);
    final selectedIndex =
        segments.indexWhere((s) => s.status == _statusFilter);
    final pills = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        height: compact ? FilmVaultSpacing.minTouch : 30.0,
        child: Center(
          widthFactor: 1,
          child: SlidingSegmentedControl(
            key: const ValueKey('roll_status_segmented_control'),
            sliderKey: const ValueKey('roll_status_slider'),
            itemCount: segments.length,
            selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
            gap: 8,
            // Optical 保持原独立胶囊视觉：未选中 bgSurface + borderSubtle 1px，
            // 选中滑块为 accentSoft + accentText 1px（静态观感与旧版一致，仅切换改为平移）。
            itemBackgrounds: <BoxDecoration>[
              for (var i = 0; i < segments.length; i++)
                BoxDecoration(
                  color: tokens.bgSurface,
                  borderRadius: pillRadius,
                  border: Border.all(color: tokens.borderSubtle, width: 1),
                ),
            ],
            sliderDecoration: BoxDecoration(
              color: tokens.accentSoft,
              borderRadius: pillRadius,
              border: Border.all(color: tokens.accentText, width: 1),
            ),
            itemBuilder: (context, i) => _buildFilterPill(
              context,
              tokens,
              label: segments[i].label,
              status: segments[i].status,
              count: segments[i].count,
              selected: _statusFilter == segments[i].status,
              compact: compact,
              onTap: () => setState(() => _statusFilter = segments[i].status),
            ),
          ),
        ),
      ),
    );

    final viewSwitch = _buildViewModeSwitch(context, tokens, compact: compact);
    final sort = _buildSortMenuButton(
      context,
      provider,
      tokens,
      compact: compact,
      shortLabel: !bp.isSidebar,
    );
    final countText = Text(
      '共 $filteredCount 卷胶卷',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FilmVaultType.mono(
        fontSize: 12,
        color: tokens.textTertiary,
        letterSpacing: 0.1,
      ),
    );

    if (bp.isSidebar) {
      return Padding(
        padding: EdgeInsets.fromLTRB(bp.pagePadding, 0, bp.pagePadding, 14),
        child: Row(
          children: [
            Expanded(child: pills),
            const SizedBox(width: 12),
            viewSwitch,
            const SizedBox(width: 8),
            sort,
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        bp.pagePadding,
        0,
        bp.pagePadding,
        compact ? 6 : 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pills,
          SizedBox(height: compact ? 4 : 8),
          Row(
            children: [
              Expanded(
                child: (compact && activeCamera != null)
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: _buildCameraFilterPill(
                          context,
                          tokens,
                          activeCamera,
                        ),
                      )
                    : countText,
              ),
              const SizedBox(width: 8),
              viewSwitch,
              const SizedBox(width: 8),
              sort,
            ],
          ),
        ],
      ),
    );
  }

  /// 液态玻璃筛选条：整条 T2 玻璃胶囊轨道（r999 / 内距 4px）+ 内层 T0 高亮选中胶囊
  /// （选中态零二次模糊），轨道可横向滚动；视图切换与排序保持轻量控件不额外占用模糊预算。
  Widget _buildLiquidFilterBar(
    BuildContext context,
    VaultProvider provider,
    FilmVaultTokens tokens, {
    required VaultBreakpoint bp,
    required List<({RollStatus? status, String label, int count})> segments,
    required bool compact,
    required int filteredCount,
    required UserCamera? activeCamera,
  }) {
    final track = _buildLiquidFilterTrack(
      context,
      tokens,
      segments: segments,
      compact: compact,
    );
    final viewSwitch = _buildViewModeSwitch(context, tokens, compact: compact);
    final sort = _buildSortMenuButton(
      context,
      provider,
      tokens,
      compact: compact,
      shortLabel: !bp.isSidebar,
    );
    final countText = Text(
      '共 $filteredCount 卷胶卷',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FilmVaultType.mono(
        fontSize: 12,
        color: tokens.textTertiary,
        letterSpacing: 0.1,
      ),
    );

    // 浮岛容器已统一施加 bp.pagePadding 水平内距，此处仅补底部留白
    if (bp.isSidebar) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Flexible(child: track),
            const SizedBox(width: 12),
            viewSwitch,
            const SizedBox(width: 8),
            sort,
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          track,
          SizedBox(height: compact ? 4 : 8),
          Row(
            children: [
              Expanded(
                child: (compact && activeCamera != null)
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: _buildCameraFilterPill(
                          context,
                          tokens,
                          activeCamera,
                        ),
                      )
                    : countText,
              ),
              const SizedBox(width: 8),
              viewSwitch,
              const SizedBox(width: 8),
              sort,
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiquidFilterTrack(
    BuildContext context,
    FilmVaultTokens tokens, {
    required List<({RollStatus? status, String label, int count})> segments,
    required bool compact,
  }) {
    final radius = BorderRadius.circular(tokens.glass.radiusPill);
    final selectedIndex =
        segments.indexWhere((s) => s.status == _statusFilter);
    return GlassSurface(
      key: const ValueKey('vault_filter_track'),
      tier: GlassTier.pill,
      borderRadius: radius,
      padding: const EdgeInsets.all(4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SlidingSegmentedControl(
          key: const ValueKey('roll_status_segmented_control'),
          sliderKey: const ValueKey('roll_status_slider'),
          itemCount: segments.length,
          selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
          gap: 2,
          sliderDecoration: _liquidSegmentSliderDecoration(tokens, radius),
          itemBuilder: (context, i) => _buildLiquidFilterPill(
            context,
            tokens,
            label: segments[i].label,
            status: segments[i].status,
            count: segments[i].count,
            selected: _statusFilter == segments[i].status,
            compact: compact,
            onTap: () => setState(() => _statusFilter = segments[i].status),
          ),
        ),
      ),
    );
  }

  /// 液态玻璃分段滑块：T0 亮白 / 半透玻璃胶囊（对齐 HTML --pill-active-bg：
  /// 浅色 #EBFFFFFF + 轻接触影，深色 #24FFFFFF + 顶部微光渐变），
  /// 纯绘制零 BackdropFilter，不占用模糊预算。
  BoxDecoration _liquidSegmentSliderDecoration(
    FilmVaultTokens tokens,
    BorderRadius borderRadius,
  ) {
    final activeBg = tokens.isDark
        ? const Color(0x24FFFFFF)
        : const Color(0xEBFFFFFF);
    final activeShadow = tokens.isDark
        ? const [
            BoxShadow(
              color: Color(0x59000000),
              offset: Offset(0, 2),
              blurRadius: 10,
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x140F172A),
              offset: Offset(0, 2),
              blurRadius: 8,
            ),
          ];
    return BoxDecoration(
      color: activeBg,
      borderRadius: borderRadius,
      boxShadow: activeShadow,
      gradient: tokens.isDark
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x24FFFFFF), Color(0x00FFFFFF)],
              stops: [0.0, 0.55],
            )
          : null,
    );
  }

  Widget _buildLiquidFilterPill(
    BuildContext context,
    FilmVaultTokens tokens, {
    required String label,
    required RollStatus? status,
    required int count,
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
  }) {
    final fg = selected ? tokens.accentText : tokens.textSecondary;
    final dotColor = status == null ? null : _statusColor(tokens, status);
    final radius = BorderRadius.circular(tokens.glass.radiusPill);
    // 高亮胶囊由外层 SlidingSegmentedControl 的独立滑块绘制（选中态零二次模糊），
    // 选项自身仅保留透明点击层与文字。
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: ValueKey('roll_filter_pill_${status?.name ?? 'all'}'),
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceSubtle,
          child: Container(
            height: compact ? 36 : 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: FilmVaultType.mono(
                    fontSize: 11,
                    color: fg,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill(
    BuildContext context,
    FilmVaultTokens tokens, {
    required String label,
    required RollStatus? status,
    required int count,
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
  }) {
    final fg = selected ? tokens.accentText : tokens.textSecondary;
    final dotColor = status == null ? null : _statusColor(tokens, status);
    // 胶囊底衬由外层 SlidingSegmentedControl 的 itemBackgrounds（未选中）与
    // 滑块（选中）分层绘制，本组件只保留透明点击层与文字内容。
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          hoverColor: tokens.bgSurfaceSubtle,
          child: Container(
            height: compact ? 40 : 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: FilmVaultType.mono(
                    fontSize: 11,
                    color: fg,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 视图分段切换：「画册分组」｜「时间轴」（默认「画册分组」）
  Widget _buildViewModeSwitch(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool compact,
  }) {
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    const modes = RollViewMode.values;
    final selectedIndex = modes.indexOf(_viewMode);
    return Container(
      key: const ValueKey('roll_view_mode_switch'),
      padding: const EdgeInsets.all(3),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tokens.bgSurfaceSubtle,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      child: SlidingSegmentedControl(
        sliderKey: const ValueKey('roll_view_slider'),
        itemCount: modes.length,
        selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
        gap: 2,
        sliderDecoration: tokens.isLiquidGlass
            ? _liquidSegmentSliderDecoration(tokens, radius)
            : BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: radius,
              ),
        itemBuilder: (context, i) => _buildViewModeButton(
          tokens,
          mode: modes[i],
          compact: compact,
        ),
      ),
    );
  }

  Widget _buildViewModeButton(
    FilmVaultTokens tokens, {
    required RollViewMode mode,
    required bool compact,
  }) {
    final selected = _viewMode == mode;
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: ValueKey('roll_view_mode_${mode.name}'),
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _viewMode = mode),
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceHover,
          child: SizedBox(
            height: compact ? 36 : 28,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  mode.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? tokens.textPrimary : tokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<RollSortOrder> _buildSortItem(
    FilmVaultTokens tokens, {
    required RollSortOrder value,
    required IconData icon,
    required String label,
  }) {
    return PopupMenuItem<RollSortOrder>(
      value: value,
      height: 40,
      child: Row(
        children: [
          Icon(icon, size: 16, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: FilmVaultType.body(desktop: true, color: tokens.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortMenuButton(
    BuildContext context,
    VaultProvider provider,
    FilmVaultTokens tokens, {
    required bool compact,
    required bool shortLabel,
  }) {
    final height = compact ? 40.0 : 30.0;
    final label = shortLabel
        ? _shortSortLabel(provider.rollSortOrder)
        : provider.rollSortOrderLabel;
    final button = PopupMenuButton<RollSortOrder>(
      initialValue: provider.rollSortOrder,
      tooltip: '更改排序方式',
      color: tokens.bgSurfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FilmVaultRadii.rMd),
        side: BorderSide(color: tokens.borderDefault, width: 1),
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
        _buildSortItem(
          tokens,
          value: RollSortOrder.dateDesc,
          icon: Icons.calendar_month_outlined,
          label: '拍摄日期：新到旧（默认）',
        ),
        _buildSortItem(
          tokens,
          value: RollSortOrder.dateAsc,
          icon: Icons.history,
          label: '拍摄日期：旧到新',
        ),
        const PopupMenuDivider(height: 1),
        _buildSortItem(
          tokens,
          value: RollSortOrder.createdDesc,
          icon: Icons.add_circle_outline,
          label: '录入时间：新到旧',
        ),
        _buildSortItem(
          tokens,
          value: RollSortOrder.createdAsc,
          icon: Icons.timelapse,
          label: '录入时间：旧到新',
        ),
      ],
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: tokens.bgSurface,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
          border: Border.all(color: tokens.borderSubtle, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_vert, size: 14, color: tokens.textTertiary),
            const SizedBox(width: 4),
            Text(
              label,
              maxLines: 1,
              style: FilmVaultType.caption(color: tokens.textSecondary),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more, size: 16, color: tokens.textTertiary),
          ],
        ),
      ),
    );
    return compact
        ? SizedBox(
            height: FilmVaultSpacing.minTouch,
            child: Center(child: button),
          )
        : button;
  }

  // ---------------------------------------------------------------------------
  // 按胶卷分类查看
  // ---------------------------------------------------------------------------

  Widget _buildRollsView(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> rolls,
    List<FilmRoll> filteredRolls, {
    required bool compact,
    required bool expanded,
    required double hPad,
    double liquidTopInset = 0,
    double liquidBottomInset = 0,
  }) {
    if (rolls.isEmpty) {
      return _buildEmptyRollsState(context, desktop: !compact);
    }

    final textScaler = MediaQuery.textScalerOf(context);
    final gap = compact ? 8.0 : 12.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth =
            (constraints.maxWidth - hPad * 2).clamp(0.0, double.infinity);
        final maxExtent = expanded ? 320.0 : 300.0;
        final columns = compact
            ? 1
            : (innerWidth / (maxExtent + gap)).ceil().clamp(1, 64).toInt();
        final cardWidth = compact
            ? innerWidth
            : (innerWidth - gap * (columns - 1)) / columns;
        final desktop = !compact && expanded;

        if (filteredRolls.isEmpty) {
          return CustomScrollView(
            key: ValueKey('rolls_view_${_viewMode.name}'),
            slivers: [
              if (liquidTopInset > 0)
                SliverToBoxAdapter(child: SizedBox(height: liquidTopInset)),
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildNoMatchState(
                  context,
                  desktop: !compact,
                  message: '没有符合当前筛选或搜索条件的胶卷',
                  onReset: () {
                    setState(() {
                      _statusFilter = null;
                      _cameraFilterId = null;
                      _searchController.clear();
                    });
                  },
                ),
              ),
            ],
          );
        }

        final slivers = <Widget>[
          if (liquidTopInset > 0)
            SliverToBoxAdapter(child: SizedBox(height: liquidTopInset)),
        ];
        if (_viewMode == RollViewMode.timeline) {
          // 时间轴：无分组标题，单网格严格按当前排序平铺；0 张胶卷渲染为等高排印封面卡
          slivers.add(
            _buildRollsSliver(
              context,
              provider,
              filteredRolls,
              variantFor: (roll) => roll.photoCount == 0
                  ? FilmCardVariant.typographicCover
                  : FilmCardVariant.album,
              compact: compact,
              desktop: desktop,
              columns: columns,
              cardWidth: cardWidth,
              textScaler: textScaler,
              gap: gap,
              hPad: hPad,
              topPadding: compact ? 2 : 6,
            ),
          );
        } else {
          final zeroRolls =
              filteredRolls.where((r) => r.photoCount == 0).toList();
          final scannedRolls =
              filteredRolls.where((r) => r.photoCount > 0).toList();
          final showHeaders = zeroRolls.isNotEmpty && scannedRolls.isNotEmpty;

          if (zeroRolls.isNotEmpty) {
            if (showHeaders) {
              slivers.add(
                SliverToBoxAdapter(
                  child: _buildRollGroupHeader(
                    context,
                    compact: compact,
                    hPad: hPad,
                    title: '待冲扫 · 0 张',
                    count: zeroRolls.length,
                    collapsible: true,
                    expanded: _cassetteGroupOpen,
                    onTap: () => setState(
                      () => _cassetteGroupOpen = !_cassetteGroupOpen,
                    ),
                    headerKey: const ValueKey('roll_group_cassette_header'),
                  ),
                ),
              );
            }
            if (_cassetteGroupOpen) {
              slivers.add(
                _buildRollsSliver(
                  context,
                  provider,
                  zeroRolls,
                  variantFor: (_) => FilmCardVariant.cassette,
                  compact: compact,
                  desktop: desktop,
                  columns: columns,
                  cardWidth: cardWidth,
                  textScaler: textScaler,
                  gap: gap,
                  hPad: hPad,
                  topPadding: showHeaders ? 0 : (compact ? 0 : 6),
                ),
              );
            }
          }

          if (scannedRolls.isNotEmpty) {
            if (showHeaders) {
              slivers.add(
                SliverToBoxAdapter(
                  child: _buildRollGroupHeader(
                    context,
                    compact: compact,
                    hPad: hPad,
                    title: '已成片 · 画册',
                    count: scannedRolls.length,
                    collapsible: false,
                    expanded: true,
                    headerKey: const ValueKey('roll_group_album_header'),
                  ),
                ),
              );
            }
            slivers.add(
              _buildRollsSliver(
                context,
                provider,
                scannedRolls,
                variantFor: (_) => FilmCardVariant.album,
                compact: compact,
                desktop: desktop,
                columns: columns,
                cardWidth: cardWidth,
                textScaler: textScaler,
                gap: gap,
                hPad: hPad,
                topPadding: showHeaders ? 0 : (compact ? 0 : 6),
              ),
            );
          }
        }

        return CustomScrollView(
          key: ValueKey('rolls_view_${_viewMode.name}'),
          slivers: [
            ...slivers,
            SliverToBoxAdapter(
              child: SizedBox(
                height: (compact ? 24 : 32) + liquidBottomInset,
              ),
            ),
          ],
        );
      },
    );
  }

  /// 按形态渲染一组胶卷（移动端单列列表 / 桌面与平板自适应网格）
  Widget _buildRollsSliver(
    BuildContext context,
    VaultProvider provider,
    List<FilmRoll> items, {
    required FilmCardVariant Function(FilmRoll roll) variantFor,
    required bool compact,
    required bool desktop,
    required int columns,
    required double cardWidth,
    required TextScaler textScaler,
    required double gap,
    required double hPad,
    required double topPadding,
  }) {
    double? gridExtent;
    if (!compact && items.isNotEmpty) {
      final cassetteRolls = <FilmRoll>[];
      final albumSizedRolls = <FilmRoll>[];
      for (final roll in items) {
        final variant = variantFor(roll);
        final effective = roll.photoCount > 0
            ? FilmCardVariant.album
            : (variant == FilmCardVariant.typographicCover
                ? FilmCardVariant.typographicCover
                : FilmCardVariant.cassette);
        if (effective == FilmCardVariant.cassette) {
          cassetteRolls.add(roll);
        } else {
          albumSizedRolls.add(roll);
        }
      }
      final baseStyle = DefaultTextStyle.of(context).style;
      final isLiquid = FilmVaultTokens.of(context).isLiquidGlass;
      if (albumSizedRolls.isEmpty) {
        gridExtent = FilmCard.gridMainAxisExtent(
          variant: FilmCardVariant.cassette,
          cardWidth: cardWidth,
          textScaler: textScaler,
          rolls: cassetteRolls,
          desktop: desktop,
          baseStyle: baseStyle,
          isLiquid: isLiquid,
        );
      } else {
        gridExtent = FilmCard.gridMainAxisExtent(
          variant: FilmCardVariant.album,
          cardWidth: cardWidth,
          textScaler: textScaler,
          rolls: albumSizedRolls,
          desktop: desktop,
          baseStyle: baseStyle,
          isLiquid: isLiquid,
        );
      }
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(hPad, topPadding, hPad, 0),
      sliver: compact
          ? SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => Padding(
                  padding: EdgeInsets.only(bottom: gap),
                  child: _buildRollCard(
                    context,
                    provider,
                    items[index],
                    variantFor(items[index]),
                  ),
                ),
                childCount: items.length,
              ),
            )
          : SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: gridExtent,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildRollCard(
                  context,
                  provider,
                  items[index],
                  variantFor(items[index]),
                ),
                childCount: items.length,
              ),
            ),
    );
  }

  /// 画册分组标题：「待冲扫 · 0 张」（可折叠）｜「已成片 · 画册」
  Widget _buildRollGroupHeader(
    BuildContext context, {
    required bool compact,
    required double hPad,
    required String title,
    required int count,
    required bool collapsible,
    required bool expanded,
    VoidCallback? onTap,
    Key? headerKey,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final row = Row(
      children: [
        if (collapsible) ...[
          Icon(
            expanded
                ? Icons.expand_more_rounded
                : Icons.chevron_right_rounded,
            size: 18,
            color: tokens.textSecondary,
          ),
          const SizedBox(width: 4),
        ],
        Text(
          title,
          maxLines: 1,
          style: TextStyle(
            fontSize: 12.5,
            height: 18 / 12.5,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count 卷',
          maxLines: 1,
          style: FilmVaultType.mono(
            fontSize: 11.5,
            height: 16 / 11.5,
            color: tokens.textTertiary,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, color: tokens.borderSubtle)),
      ],
    );

    final EdgeInsets padding = EdgeInsets.fromLTRB(
      hPad,
      compact ? 2 : 4,
      hPad,
      compact ? 8 : 12,
    );

    if (!collapsible) {
      return Padding(
        key: headerKey,
        padding: padding,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: row,
        ),
      );
    }

    return Padding(
      padding: padding,
      child: Material(
        key: headerKey,
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
          hoverColor: tokens.bgSurfaceSubtle,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? FilmVaultSpacing.minTouch : 32,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: row,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRollCard(
    BuildContext context,
    VaultProvider provider,
    FilmRoll roll,
    FilmCardVariant variant,
  ) {
    return FilmCard(
      roll: roll,
      variant: variant,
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
    double liquidTopInset = 0,
    double liquidBottomInset = 0,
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

    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth =
            (constraints.maxWidth - hPad * 2).clamp(0.0, double.infinity);
        // 对齐源码 .cards-grid：桌面 minmax(280, 1fr)、平板 minmax(250, 1fr)、移动 1 列，gap 12
        final minCardWidth = expanded ? 280.0 : 250.0;
        final columns = compact
            ? 1
            : ((innerWidth + FilmVaultSpacing.x12) /
                    (minCardWidth + FilmVaultSpacing.x12))
                .floor()
                .clamp(1, 64)
                .toInt();
        final cardWidth = compact
            ? innerWidth
            : (innerWidth - FilmVaultSpacing.x12 * (columns - 1)) / columns;
        final mainAxisExtent = CameraCard.gridMainAxisExtent(
          cardWidth: cardWidth,
          textScaler: textScaler,
          desktop: expanded,
        );
        // 末尾追加虚线「添加新相机」引导卡
        final itemCount = filteredCameras.length + 1;

        Widget itemAt(int index) {
          if (index >= filteredCameras.length) {
            return CameraAddGuideCard(
              onTap: () => AddCameraDialog.show(context),
            );
          }
          return _buildCameraCard(context, provider, filteredCameras[index]);
        }

        return CustomScrollView(
          slivers: [
            if (liquidTopInset > 0)
              SliverToBoxAdapter(child: SizedBox(height: liquidTopInset)),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                FilmVaultSpacing.x12,
                hPad,
                0,
              ),
              sliver: compact
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: FilmVaultSpacing.x12,
                          ),
                          child: itemAt(index),
                        ),
                        childCount: itemCount,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: FilmVaultSpacing.x12,
                        mainAxisSpacing: FilmVaultSpacing.x12,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => itemAt(index),
                        childCount: itemCount,
                      ),
                    ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: (compact
                        ? FilmVaultSpacing.x20
                        : FilmVaultSpacing.x24) +
                    liquidBottomInset,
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
    final tokens = FilmVaultTokens.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_off_outlined,
              size: 32,
              color: tokens.textTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: FilmVaultType.body(
                desktop: desktop,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onReset,
              icon: Icon(Icons.refresh, size: 16, color: tokens.accentText),
              label: Text(
                '清除筛选条件',
                style: FilmVaultType.body(
                  desktop: desktop,
                  color: tokens.accentText,
                ).copyWith(fontWeight: FontWeight.w500),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, FilmVaultSpacing.minTouch),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                side: BorderSide(color: tokens.borderDefault),
                shape: const RoundedRectangleBorder(
                  borderRadius: FilmVaultRadii.smAll,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 液态玻璃空态：居中 maxWidth 360 的 T0 轻量玻璃卡（零模糊，圆角 24）+
  /// 56×56 圆形主题色徽章 + 实色胶囊主按钮
  Widget _buildLiquidEmptyState(
    BuildContext context, {
    required bool desktop,
    required IconData icon,
    required String title,
    required String message,
    required IconData actionIcon,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final tokens = FilmVaultTokens.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            key: const ValueKey('vault_empty_card'),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            decoration: tokens.cardDecoration(radius: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  key: const ValueKey('vault_empty_badge'),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                          const Color(0x40FFFFFF),
                          tokens.accentBg,
                        ),
                        tokens.accentBg,
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tokens.accentBg.withValues(alpha: 0.30),
                        offset: const Offset(0, 8),
                        blurRadius: 18,
                        spreadRadius: -4,
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 26, color: tokens.textOnAccent),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: FilmVaultType.pageTitle(
                    desktop: desktop,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: FilmVaultType.body(
                    desktop: desktop,
                    color: tokens.textSecondary,
                  ).copyWith(height: 1.5),
                ),
                const SizedBox(height: 20),
                _LiquidPrimaryButton(
                  icon: actionIcon,
                  label: actionLabel,
                  tooltip: actionLabel,
                  onPressed: onAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyRollsState(BuildContext context, {required bool desktop}) {
    final tokens = FilmVaultTokens.of(context);
    if (tokens.isLiquidGlass) {
      return _buildLiquidEmptyState(
        context,
        desktop: desktop,
        icon: Icons.camera_roll_outlined,
        title: '还没有开启任何胶卷',
        message: '点击“打开新卷”，归档你的第一卷胶片',
        actionIcon: Icons.add,
        actionLabel: '打开新卷',
        onAction: () => NewRollSheet.show(context),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.camera_roll_outlined,
              size: 32,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              '还没有开启任何胶卷',
              textAlign: TextAlign.center,
              style: FilmVaultType.pageTitle(
                desktop: desktop,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '点击“打开新卷”，归档你的第一卷胶片',
              textAlign: TextAlign.center,
              style: FilmVaultType.body(
                desktop: desktop,
                color: tokens.textSecondary,
              ).copyWith(height: 1.5),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => NewRollSheet.show(context),
              icon: Icon(Icons.add, size: 16, color: tokens.textOnAccent),
              label: const Text('打开新卷'),
              style: _primaryActionStyle(tokens, compact: !desktop),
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
    final tokens = FilmVaultTokens.of(context);
    if (tokens.isLiquidGlass) {
      return _buildLiquidEmptyState(
        context,
        desktop: desktop,
        icon: Icons.photo_camera_outlined,
        title: '还没有添加任何相机',
        message: '添加你的相机，即可按相机归类查看底片，并在开启新卷时一键点选快捷标签',
        actionIcon: Icons.add_a_photo_outlined,
        actionLabel: '添加相机',
        onAction: () => AddCameraDialog.show(context),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_camera_outlined,
              size: 32,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              '还没有添加任何相机',
              textAlign: TextAlign.center,
              style: FilmVaultType.pageTitle(
                desktop: desktop,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '添加你的相机，即可按相机归类查看底片，并在开启新卷时一键点选快捷标签',
              textAlign: TextAlign.center,
              style: FilmVaultType.body(
                desktop: desktop,
                color: tokens.textSecondary,
              ).copyWith(height: 1.5),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => AddCameraDialog.show(context),
              icon: Icon(
                Icons.add_a_photo_outlined,
                size: 16,
                color: tokens.textOnAccent,
              ),
              label: const Text('添加相机'),
              style: _primaryActionStyle(tokens, compact: !desktop),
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
    final compact = MediaQuery.sizeOf(context).width < 720;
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
          final tokens = FilmVaultTokens.of(ctx);
          return Container(
            decoration: BoxDecoration(
              color: tokens.bgSurfaceElevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FilmVaultRadii.rLg),
              ),
              border: Border(
                top: BorderSide(color: tokens.borderDefault, width: 1),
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
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: tokens.borderDefault,
                          borderRadius: FilmVaultRadii.fullAll,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: FilmVaultType.sectionTitle(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: tokens.borderSubtle,
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: tokens.borderSubtle,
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
        final tokens = FilmVaultTokens.of(ctx);
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: FilmVaultRadii.lgAll,
                border: Border.all(color: tokens.borderDefault, width: 1),
                boxShadow: tokens.modalShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        '选择要导入底片的胶卷',
                        style: FilmVaultType.sectionTitle(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: tokens.borderSubtle,
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rolls.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 1,
                          color: tokens.borderSubtle,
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
    final tokens = FilmVaultTokens.of(context);
    final barColor = isError ? tokens.danger : tokens.accentBg;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: tokens.bgSurfaceElevated,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: FilmVaultRadii.mdAll,
          side: BorderSide(color: tokens.borderDefault, width: 1),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: barColor, width: 2)),
          ),
          child: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                size: 16,
                color: barColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: FilmVaultType.body(
                    desktop: true,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 删除确认弹窗
  // ---------------------------------------------------------------------------

  Future<void> _showDeleteConfirmDialog(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget Function(FilmVaultTokens tokens) bodyBuilder,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
    required String errorPrefix,
  }) async {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final buttonHeight = compact ? FilmVaultSpacing.minTouch : 36.0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final tokens = FilmVaultTokens.of(ctx);
        final dangerFg = tokens.isDark ? tokens.bgCanvas : tokens.textOnAccent;
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 380,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.bgSurfaceElevated,
                borderRadius: FilmVaultRadii.lgAll,
                border: Border.all(color: tokens.borderDefault, width: 1),
                boxShadow: tokens.modalShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 20, color: tokens.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: FilmVaultType.sectionTitle(
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      bodyBuilder(tokens),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: tokens.textPrimary,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              side: BorderSide(
                                color: tokens.borderDefault,
                                width: 1,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: FilmVaultRadii.smAll,
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: FilmVaultType.body(
                                desktop: !compact,
                                color: tokens.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: tokens.danger,
                              foregroundColor: dangerFg,
                              elevation: 0,
                              minimumSize: Size(0, buttonHeight),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: FilmVaultRadii.smAll,
                              ),
                            ),
                            child: Text(
                              confirmLabel,
                              style: FilmVaultType.body(
                                desktop: !compact,
                                color: dangerFg,
                              ).copyWith(fontWeight: FontWeight.w600),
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
      bodyBuilder: (tokens) {
        final base = FilmVaultType.body(
          desktop: true,
          color: tokens.textSecondary,
        ).copyWith(height: 1.5);
        return Text.rich(
          TextSpan(
            style: base,
            children: [
              const TextSpan(text: '删除【'),
              TextSpan(
                text: roll.filmStock,
                style: base.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: '】将移除该胶卷及内部关联的 '),
              TextSpan(
                text: '${roll.photoCount}',
                style: FilmVaultType.mono(
                  fontSize: 13.5,
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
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
      bodyBuilder: (tokens) => Text(
        '删除【${camera.name}】不会删除已拍摄的胶卷和底片，仅会从您的相机机库与快捷标签中移除。',
        style: FilmVaultType.body(
          desktop: true,
          color: tokens.textSecondary,
        ).copyWith(height: 1.5),
      ),
      confirmLabel: '确认删除',
      onConfirm: () => provider.deleteCamera(camera.id),
      errorPrefix: '删除相机失败',
    );
  }
}

/// 多卷选择弹窗中的单行选项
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
    final tokens = FilmVaultTokens.of(context);
    final roll = widget.roll;
    final dotColor = tokens.emulsionColor(roll.filmStock);
    final dateStr = DateFormat('yyyy-MM-dd').format(roll.startDate);
    final height = widget.compact ? 48.0 : 38.0;
    final hoverTint = tokens.bgSurfaceHover;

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
                    child: Container(width: 2, color: tokens.accentBg),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 16 : 12,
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
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          roll.filmStock,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FilmVaultType.body(
                            desktop: !widget.compact,
                            color: tokens.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$dateStr · ${roll.photoCount} 张',
                        style: FilmVaultType.microMono(
                          color: tokens.textTertiary,
                        ),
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


/// 移动端顶栏主操作按钮：36dp 光学钴蓝圆形 + 44dp 触控热区
class _MobileCreateButton extends StatelessWidget {
  final bool isRolls;
  final VoidCallback onTap;

  const _MobileCreateButton({required this.isRolls, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return Tooltip(
      message: isRolls ? '打开新卷' : '添加相机',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: FilmVaultSpacing.minTouch,
            height: FilmVaultSpacing.minTouch,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.accentBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.add, size: 20, color: tokens.textOnAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 液态玻璃主操作按钮：全圆角实色 accentBg 胶囊 + 顶沿白色柔光（0→45%，白 22%→0）
/// + 1px 内镜面环（白 35%）+ 按压 0.96 缩放回弹；[iconOnly] 用于移动端 44dp 圆形主按钮。
/// 纯实色 + 渐变，不含任何 BackdropFilter。
class _LiquidPrimaryButton extends StatefulWidget {
  final IconData icon;
  final String? label;
  final String tooltip;
  final VoidCallback onPressed;
  final bool iconOnly;

  const _LiquidPrimaryButton({
    super.key,
    required this.icon,
    this.label,
    required this.tooltip,
    required this.onPressed,
    this.iconOnly = false,
  });

  @override
  State<_LiquidPrimaryButton> createState() => _LiquidPrimaryButtonState();
}

class _LiquidPrimaryButtonState extends State<_LiquidPrimaryButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(tokens.glass.radiusPill);
    final sheenColor = Colors.white.withValues(alpha: 0.22);
    final ringColor = Colors.white.withValues(alpha: 0.35);
    final content = widget.iconOnly
        ? SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Icon(widget.icon, size: 20, color: tokens.textOnAccent),
            ),
          )
        : SizedBox(
            height: 38,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 16, color: tokens.textOnAccent),
                  const SizedBox(width: 6),
                  Text(
                    widget.label ?? '',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                      color: tokens.textOnAccent,
                    ),
                  ),
                ],
              ),
            ),
          );

    final button = AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.accentBg,
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: tokens.accentBg.withValues(alpha: 0.45),
              offset: const Offset(0, 6),
              blurRadius: 18,
              spreadRadius: -6,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: CustomPaint(
            foregroundPainter: SpecularRimPainter(
              borderRadius: radius,
              rimColors: [ringColor, ringColor],
              rimStops: const [0.0, 1.0],
              rimWidth: 1.0,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [sheenColor, sheenColor.withValues(alpha: 0.0)],
                  stops: const [0.0, 0.45],
                ),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: widget.label ?? widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            onTap: widget.onPressed,
            child: button,
          ),
        ),
      ),
    );
  }
}
