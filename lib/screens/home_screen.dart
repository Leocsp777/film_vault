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
import '../widgets/import_source_dialog.dart';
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
    final width = MediaQuery.sizeOf(context).width;
    final bp = VaultBreakpoint.fromWidth(width);

    return Scaffold(
      backgroundColor: tokens.bgCanvas,
      bottomNavigationBar: bp.isMobile
          ? VaultMobileTabBar(
              selectedTab: _selectedTab,
              onTabSelected: (index) => setState(() => _selectedTab = index),
              onOpenSettings: () => SettingsDialog.show(context),
            )
          : null,
      body: SafeArea(
        top: true,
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

                    final content = isRolls
                        ? _buildRollsView(
                            context,
                            provider,
                            rolls,
                            filteredRolls,
                            compact: bp.isMobile,
                            expanded: bp.isSidebar,
                            hPad: bp.pagePadding,
                          )
                        : _buildCamerasView(
                            context,
                            provider,
                            cameras,
                            query,
                            compact: bp.isMobile,
                            expanded: bp.isSidebar,
                            hPad: bp.pagePadding,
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
                      child: Column(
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
                          if (isRolls && rolls.isNotEmpty)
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
                              archivedCount: rolls
                                  .where((r) => r.status == RollStatus.archived)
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
  Widget _buildSearchField(BuildContext context, {required VaultBreakpoint bp}) {
    final tokens = FilmVaultTokens.of(context);
    final compact = bp.isMobile;
    final isRolls = _selectedTab == 0;
    final hint = isRolls
        ? '搜索型号、相机、地点、冲洗店或备注...'
        : '搜索相机型号、品牌或画幅...';
    final height = compact ? 40.0 : 36.0;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return ListenableBuilder(
          listenable: _searchFocusNode,
          builder: (context, _) {
            final focused = _searchFocusNode.hasFocus;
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
              child: Row(
                children: [
                  SizedBox(width: compact ? 12 : 11),
                  Icon(Icons.search, size: 16, color: tokens.textTertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('vault_search_field'),
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      autofocus: compact,
                      textAlignVertical: TextAlignVertical.center,
                      style: FilmVaultType.body(
                        desktop: !compact,
                        color: tokens.textPrimary,
                      ),
                      cursorColor: tokens.accentBg,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: FilmVaultType.body(
                          desktop: !compact,
                          color: tokens.textTertiary,
                        ),
                        hintMaxLines: 1,
                        filled: false,
                        isDense: true,
                        isCollapsed: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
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
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.bgSurfaceSubtle,
                        borderRadius:
                            BorderRadius.circular(FilmVaultRadii.rXs),
                      ),
                      child: Text(
                        _searchKbdLabel,
                        key: const ValueKey('vault_search_kbd'),
                        style: FilmVaultType.mono(
                          fontSize: 10.5,
                          color: tokens.textTertiary,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  SizedBox(width: hasText || compact ? 10 : 0),
                ],
              ),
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
  // 工具控制条：4 态筛选胶囊 + 视图分段切换（画册分组｜时间轴）+ 4 档排序
  // ---------------------------------------------------------------------------

  Color _statusColor(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShooting;
      case RollStatus.developed:
        return tokens.statusDeveloped;
      case RollStatus.archived:
        return tokens.statusArchived;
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
    required int archivedCount,
    required int filteredCount,
    required UserCamera? activeCamera,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final compact = bp.isMobile;
    final segments = <({RollStatus? status, String label, int count})>[
      (status: null, label: '全部', count: totalCount),
      (status: RollStatus.shooting, label: '拍摄中', count: shootingCount),
      (status: RollStatus.developed, label: '已冲洗', count: developedCount),
      (status: RollStatus.archived, label: '已归档', count: archivedCount),
    ];

    final pills = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        key: const ValueKey('roll_status_segmented_control'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _buildFilterPill(
              context,
              tokens,
              label: segments[i].label,
              status: segments[i].status,
              count: segments[i].count,
              selected: _statusFilter == segments[i].status,
              compact: compact,
              onTap: () => setState(() => _statusFilter = segments[i].status),
            ),
          ],
        ],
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
    final pill = Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? tokens.accentSoft : tokens.bgSurface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? tokens.accentText : tokens.borderSubtle,
            width: 1,
          ),
        ),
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
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.w500,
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
    // 移动端保证 >= 44dp 触控热区
    return compact
        ? SizedBox(height: FilmVaultSpacing.minTouch, child: Center(child: pill))
        : pill;
  }

  /// 视图分段切换：「画册分组」｜「时间轴」（默认「画册分组」）
  Widget _buildViewModeSwitch(
    BuildContext context,
    FilmVaultTokens tokens, {
    required bool compact,
  }) {
    return Container(
      key: const ValueKey('roll_view_mode_switch'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.bgSurfaceSubtle,
        borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
        border: Border.all(color: tokens.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildViewModeButton(tokens, mode: RollViewMode.grouped, compact: compact),
          const SizedBox(width: 2),
          _buildViewModeButton(tokens, mode: RollViewMode.timeline, compact: compact),
        ],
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
        color: selected ? tokens.bgSurfaceElevated : Colors.transparent,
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
  }) {
    if (rolls.isEmpty) {
      return _buildEmptyRollsState(context, desktop: !compact);
    }

    final textScaler = MediaQuery.textScalerOf(context);
    final gap = compact ? 6.0 : 12.0;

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

        final slivers = <Widget>[];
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
              child: SizedBox(height: compact ? 24 : 32),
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
      if (albumSizedRolls.isEmpty) {
        gridExtent = FilmCard.gridMainAxisExtent(
          variant: FilmCardVariant.cassette,
          cardWidth: cardWidth,
          textScaler: textScaler,
          rolls: cassetteRolls,
          desktop: desktop,
          baseStyle: baseStyle,
        );
      } else {
        gridExtent = FilmCard.gridMainAxisExtent(
          variant: FilmCardVariant.album,
          cardWidth: cardWidth,
          textScaler: textScaler,
          rolls: albumSizedRolls,
          desktop: desktop,
          baseStyle: baseStyle,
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
                height: compact ? FilmVaultSpacing.x20 : FilmVaultSpacing.x24,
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

  Widget _buildEmptyRollsState(BuildContext context, {required bool desktop}) {
    final tokens = FilmVaultTokens.of(context);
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
    final hoverTint = tokens.isDark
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
