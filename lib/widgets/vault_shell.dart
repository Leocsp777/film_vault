import 'package:flutter/material.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../theme/film_vault_tokens.dart';
import 'aperture_logo.dart';

/// 4 档响应式壳层断点：
/// - Wide Desktop（>=1440）：左固定侧栏 232
/// - Desktop（1024–1439）：左固定侧栏 220
/// - Tablet（600–1023）：左导览轨 72
/// - Mobile（<600）：底部 60 + SafeArea 3 Tab
enum VaultBreakpoint {
  wideDesktop,
  desktop,
  tablet,
  mobile;

  static VaultBreakpoint fromWidth(double width) {
    if (width >= FilmVaultBreakpoints.wideDesktopMin) {
      return VaultBreakpoint.wideDesktop;
    }
    if (width >= FilmVaultBreakpoints.desktopMin) {
      return VaultBreakpoint.desktop;
    }
    if (width >= FilmVaultBreakpoints.tabletMin) {
      return VaultBreakpoint.tablet;
    }
    return VaultBreakpoint.mobile;
  }

  bool get isWideDesktop => this == VaultBreakpoint.wideDesktop;
  bool get isDesktop => this == VaultBreakpoint.desktop;

  /// 宽屏桌面 / 桌面（显示完整侧栏）
  bool get isSidebar => isWideDesktop || isDesktop;

  /// 平板（显示 72px 导览轨）
  bool get isTablet => this == VaultBreakpoint.tablet;

  /// 移动端（底部 3 Tab）
  bool get isMobile => this == VaultBreakpoint.mobile;

  double get sidebarWidth {
    switch (this) {
      case VaultBreakpoint.wideDesktop:
        return FilmVaultBreakpoints.sidebarWideWidth;
      case VaultBreakpoint.desktop:
        return FilmVaultBreakpoints.sidebarDesktopWidth;
      case VaultBreakpoint.tablet:
        return FilmVaultBreakpoints.railWidth;
      case VaultBreakpoint.mobile:
        return 0;
    }
  }

  /// 内容区水平留白：桌面 28 / 平板 20 / 移动 16
  double get pagePadding {
    switch (this) {
      case VaultBreakpoint.wideDesktop:
      case VaultBreakpoint.desktop:
        return 28.0;
      case VaultBreakpoint.tablet:
        return 20.0;
      case VaultBreakpoint.mobile:
        return 16.0;
    }
  }
}

/// 判断胶卷是否属于指定相机（与 VaultProvider 的匹配口径一致：
/// 优先 cameraId，其次型号名 / 品牌+型号全名）。
bool rollMatchesCamera(FilmRoll roll, UserCamera camera) {
  if (camera.id.isNotEmpty &&
      roll.cameraId != null &&
      roll.cameraId!.isNotEmpty) {
    return roll.cameraId == camera.id;
  }
  final model = roll.cameraModel.trim().toLowerCase();
  final name = camera.name.trim().toLowerCase();
  final full = camera.fullName.trim().toLowerCase();
  return (name.isNotEmpty && model == name) ||
      (full.isNotEmpty && model == full);
}

/// FilmVault 4 档响应式壳层骨架。
///
/// - Wide Desktop / Desktop：左侧 232 / 220 固定侧栏（品牌 + 主导航 + 3 态直达 +
///   常用机身快捷过滤 + 底部统计与设置）；
/// - Tablet：左侧 72 导览轨（品牌 + 图标导航 + 设置）；
/// - Mobile：仅承载内容区，底部 3 Tab 由 [VaultMobileTabBar] 挂在 Scaffold 上。
class VaultShell extends StatelessWidget {
  final VaultBreakpoint breakpoint;
  final int selectedTab; // 0 = 胶卷档案, 1 = 相机机身
  final RollStatus? statusFilter;
  final String? cameraFilterId;
  final List<FilmRoll> rolls;
  final List<UserCamera> cameras;
  final VoidCallback onSelectRollsAll;
  final ValueChanged<RollStatus?> onSelectStatus;
  final VoidCallback onSelectCameras;
  final ValueChanged<UserCamera> onToggleCameraFilter;
  final VoidCallback onOpenSettings;
  final VoidCallback onBrandTap;
  final Widget child;

  const VaultShell({
    super.key,
    required this.breakpoint,
    required this.selectedTab,
    required this.statusFilter,
    required this.cameraFilterId,
    required this.rolls,
    required this.cameras,
    required this.onSelectRollsAll,
    required this.onSelectStatus,
    required this.onSelectCameras,
    required this.onToggleCameraFilter,
    required this.onOpenSettings,
    required this.onBrandTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    if (breakpoint.isMobile) {
      return child;
    }
    final Widget nav;
    if (breakpoint.isSidebar) {
      nav = _VaultSidebar(
        width: breakpoint.sidebarWidth,
        selectedTab: selectedTab,
        statusFilter: statusFilter,
        cameraFilterId: cameraFilterId,
        rolls: rolls,
        cameras: cameras,
        onSelectRollsAll: onSelectRollsAll,
        onSelectStatus: onSelectStatus,
        onSelectCameras: onSelectCameras,
        onToggleCameraFilter: onToggleCameraFilter,
        onOpenSettings: onOpenSettings,
        onBrandTap: onBrandTap,
      );
    } else {
      nav = _VaultRail(
        selectedTab: selectedTab,
        statusFilter: statusFilter,
        cameraFilterId: cameraFilterId,
        onSelectRollsAll: onSelectRollsAll,
        onSelectCameras: onSelectCameras,
        onOpenSettings: onOpenSettings,
        onBrandTap: onBrandTap,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        nav,
        Expanded(
          child: ColoredBox(
            color: tokens.bgCanvas,
            child: child,
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 桌面侧栏（232 / 220）
// -----------------------------------------------------------------------------

class _VaultSidebar extends StatelessWidget {
  final double width;
  final int selectedTab;
  final RollStatus? statusFilter;
  final String? cameraFilterId;
  final List<FilmRoll> rolls;
  final List<UserCamera> cameras;
  final VoidCallback onSelectRollsAll;
  final ValueChanged<RollStatus?> onSelectStatus;
  final VoidCallback onSelectCameras;
  final ValueChanged<UserCamera> onToggleCameraFilter;
  final VoidCallback onOpenSettings;
  final VoidCallback onBrandTap;

  const _VaultSidebar({
    required this.width,
    required this.selectedTab,
    required this.statusFilter,
    required this.cameraFilterId,
    required this.rolls,
    required this.cameras,
    required this.onSelectRollsAll,
    required this.onSelectStatus,
    required this.onSelectCameras,
    required this.onToggleCameraFilter,
    required this.onOpenSettings,
    required this.onBrandTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final totalRolls = rolls.length;
    final shootingCount =
        rolls.where((r) => r.status == RollStatus.shooting).length;
    final developedCount =
        rolls.where((r) => r.status == RollStatus.developed).length;
    final archivedCount =
        rolls.where((r) => r.status == RollStatus.archived).length;
    final totalPhotos =
        rolls.fold<int>(0, (sum, r) => sum + r.photos.length);
    final isRollsTab = selectedTab == 0;

    return Container(
      key: const ValueKey('vault_sidebar'),
      width: width,
      decoration: BoxDecoration(
        color: tokens.bgSidebar,
        border: Border(
          right: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarBrandRow(onTap: onBrandTap),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionLabel(tokens, '主视图'),
                  _navItem(
                    context,
                    key: const ValueKey('vault_nav_rolls'),
                    icon: Icons.camera_roll_outlined,
                    label: '胶卷档案',
                    count: totalRolls,
                    selected: isRollsTab &&
                        statusFilter == null &&
                        cameraFilterId == null,
                    onTap: onSelectRollsAll,
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _subNavItem(
                          context,
                          key: const ValueKey('vault_status_shooting'),
                          leading: _statusDot(tokens.statusShooting),
                          label: '拍摄中',
                          count: shootingCount,
                          selected: isRollsTab &&
                              statusFilter == RollStatus.shooting,
                          onTap: () => onSelectStatus(RollStatus.shooting),
                        ),
                        const SizedBox(height: 2),
                        _subNavItem(
                          context,
                          key: const ValueKey('vault_status_developed'),
                          leading: _statusDot(tokens.statusDeveloped),
                          label: '已冲洗',
                          count: developedCount,
                          selected: isRollsTab &&
                              statusFilter == RollStatus.developed,
                          onTap: () => onSelectStatus(RollStatus.developed),
                        ),
                        const SizedBox(height: 2),
                        _subNavItem(
                          context,
                          key: const ValueKey('vault_status_archived'),
                          leading: _statusDot(tokens.statusArchived),
                          label: '已归档',
                          count: archivedCount,
                          selected: isRollsTab &&
                              statusFilter == RollStatus.archived,
                          onTap: () => onSelectStatus(RollStatus.archived),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _navItem(
                    context,
                    key: const ValueKey('vault_nav_cameras'),
                    icon: Icons.photo_camera_outlined,
                    label: '相机机身',
                    count: cameras.length,
                    selected: selectedTab == 1,
                    onTap: onSelectCameras,
                  ),
                  if (cameras.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _sectionLabel(tokens, '常用机身快捷过滤'),
                    for (final camera in cameras) ...[
                      _subNavItem(
                        context,
                        key: ValueKey('vault_camera_filter_${camera.id}'),
                        label: camera.fullName,
                        count: rolls
                            .where((r) => rollMatchesCamera(r, camera))
                            .length,
                        selected: isRollsTab && cameraFilterId == camera.id,
                        tooltip: '按「${camera.fullName}」过滤胶卷（再次点击取消）',
                        onTap: () => onToggleCameraFilter(camera),
                      ),
                      const SizedBox(height: 2),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: tokens.borderSubtle, width: 1),
              ),
            ),
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  child: Text(
                    '$totalRolls 卷 · $totalPhotos 张底片',
                    key: const ValueKey('vault_sidebar_stats'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.microMono(
                      color: tokens.textTertiary,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
                _navItem(
                  context,
                  key: const ValueKey('vault_sidebar_settings'),
                  icon: Icons.settings_outlined,
                  label: '设置',
                  selected: false,
                  onTap: onOpenSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(FilmVaultTokens tokens, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: tokens.textTertiary,
        ),
      ),
    );
  }

  Widget _statusDot(Color color) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _navItem(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String label,
    int? count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(FilmVaultRadii.rSm);
    final fg = selected ? tokens.accentText : tokens.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        key: key,
        color: selected ? tokens.accentSoft : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: fg,
                      ),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '$count',
                      style: FilmVaultType.microMono(
                        color: fg,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _subNavItem(
    BuildContext context, {
    Key? key,
    Widget? leading,
    required String label,
    required int count,
    required bool selected,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(FilmVaultRadii.rXs);
    final fg = selected ? tokens.textPrimary : tokens.textSecondary;
    Widget item = Material(
      color: selected ? tokens.bgSurface : Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        hoverColor: tokens.bgSurfaceSubtle,
        child: SizedBox(
          height: 30,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                if (leading != null) ...[leading, const SizedBox(width: 8)],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: FilmVaultType.microMono(
                    color: selected ? tokens.textPrimary : tokens.textSecondary,
                    letterSpacing: 0,
                  ).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      item = Tooltip(message: tooltip, child: item);
    }
    return KeyedSubtree(key: key, child: item);
  }
}

class _SidebarBrandRow extends StatelessWidget {
  final VoidCallback onTap;

  const _SidebarBrandRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(FilmVaultRadii.rSm);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('vault_brand_row'),
        onTap: onTap,
        borderRadius: radius,
        hoverColor: tokens.bgSurfaceSubtle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              const ApertureLogo(size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'FilmVault',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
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
}

// -----------------------------------------------------------------------------
// 平板导览轨（72）
// -----------------------------------------------------------------------------

class _VaultRail extends StatelessWidget {
  final int selectedTab;
  final RollStatus? statusFilter;
  final String? cameraFilterId;
  final VoidCallback onSelectRollsAll;
  final VoidCallback onSelectCameras;
  final VoidCallback onOpenSettings;
  final VoidCallback onBrandTap;

  const _VaultRail({
    required this.selectedTab,
    required this.statusFilter,
    required this.cameraFilterId,
    required this.onSelectRollsAll,
    required this.onSelectCameras,
    required this.onOpenSettings,
    required this.onBrandTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return Container(
      key: const ValueKey('vault_rail'),
      width: FilmVaultBreakpoints.railWidth,
      decoration: BoxDecoration(
        color: tokens.bgSidebar,
        border: Border(
          right: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      child: Column(
        children: [
          Tooltip(
            message: 'FilmVault',
            child: InkWell(
              key: const ValueKey('vault_brand_row'),
              onTap: onBrandTap,
              borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
              child: const ApertureLogo(size: 32),
            ),
          ),
          const SizedBox(height: 16),
          _railItem(
            context,
            key: const ValueKey('vault_rail_rolls'),
            icon: Icons.camera_roll_outlined,
            tooltip: '胶卷档案',
            selected: selectedTab == 0 &&
                statusFilter == null &&
                cameraFilterId == null,
            onTap: onSelectRollsAll,
          ),
          const SizedBox(height: 4),
          _railItem(
            context,
            key: const ValueKey('vault_rail_cameras'),
            icon: Icons.photo_camera_outlined,
            tooltip: '相机机身',
            selected: selectedTab == 1,
            onTap: onSelectCameras,
          ),
          const Spacer(),
          _railItem(
            context,
            key: const ValueKey('vault_rail_settings'),
            icon: Icons.settings_outlined,
            tooltip: '设置',
            selected: false,
            onTap: onOpenSettings,
          ),
        ],
      ),
    );
  }

  Widget _railItem(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final radius = BorderRadius.circular(FilmVaultRadii.rSm);
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: selected ? tokens.accentSoft : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: selected ? tokens.accentText : tokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 移动端底部 3 Tab（60 + SafeArea）
// -----------------------------------------------------------------------------

class VaultMobileTabBar extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onOpenSettings;

  const VaultMobileTabBar({
    super.key,
    required this.selectedTab,
    required this.onTabSelected,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    return ColoredBox(
      key: const ValueKey('vault_mobile_tabbar'),
      color: tokens.bgSurface,
      child: SafeArea(
        top: false,
        child: Container(
          height: FilmVaultBreakpoints.mobileTabBarHeight,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: tokens.borderSubtle, width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: _MobileTabButton(
                  key: const ValueKey('vault_tab_rolls'),
                  icon: Icons.camera_roll_outlined,
                  label: '胶卷',
                  selected: selectedTab == 0,
                  onTap: () => onTabSelected(0),
                ),
              ),
              Expanded(
                child: _MobileTabButton(
                  key: const ValueKey('vault_tab_cameras'),
                  icon: Icons.photo_camera_outlined,
                  label: '相机',
                  selected: selectedTab == 1,
                  onTap: () => onTabSelected(1),
                ),
              ),
              Expanded(
                child: _MobileTabButton(
                  key: const ValueKey('vault_tab_settings'),
                  icon: Icons.settings_outlined,
                  label: '设置',
                  selected: false,
                  onTap: onOpenSettings,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileTabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MobileTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final fg = selected ? tokens.accentText : tokens.textTertiary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
          hoverColor: tokens.bgSurfaceSubtle,
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: fg),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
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
