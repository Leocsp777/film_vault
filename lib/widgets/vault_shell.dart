import 'package:flutter/material.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../theme/film_vault_tokens.dart';
import 'aperture_logo.dart';
import 'glass/ambient_canvas.dart';
import 'glass/glass_surface.dart';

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
    final liquid = tokens.isLiquidGlass;
    if (breakpoint.isMobile) {
      // 液态玻璃：移动端主框架底层铺静态冷银盐氛围底衬（悬浮 Dock 由 HomeScreen 挂载）
      return liquid ? AmbientCanvas(intensity: 1.0, child: child) : child;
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
    // 液态玻璃：整体主框架底层铺 AmbientCanvas(1.0)，内容区透明让冷银盐微光透出，
    // 悬浮侧栏 / 导览轨的 GlassSurface(chrome) 对其产生真实模糊折射。
    if (liquid) {
      return AmbientCanvas(
        intensity: 1.0,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            nav,
            Expanded(child: child),
          ],
        ),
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
// 液态玻璃高亮片（T0 无模糊，严禁二次 BackdropFilter）
// -----------------------------------------------------------------------------

/// 导航选中项 / 导览轨选中片共用的液态高亮装饰：
/// - 浅色：`#21006CE6` 底 + 顶沿柔光；
/// - 深色：`#2E64B2FF` 底 + 顶沿柔光。
BoxDecoration _liquidHighlightDecoration(
  FilmVaultTokens tokens, {
  BorderRadius? radius,
  bool circle = false,
}) {
  final base =
      tokens.isDark ? const Color(0x2E64B2FF) : const Color(0x21006CE6);
  final sheen =
      tokens.isDark ? const Color(0x14FFFFFF) : const Color(0x66FFFFFF);
  final gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.alphaBlend(sheen, base), base],
    stops: const [0.0, 0.55],
  );
  return circle
      ? BoxDecoration(shape: BoxShape.circle, gradient: gradient)
      : BoxDecoration(borderRadius: radius, gradient: gradient);
}

/// 侧栏导航选中态（1:1 复刻 HTML 预览版清爽白玻璃高亮卡片，T0 零二次模糊）：
/// - Liquid Light：高透白底 rgba(255,255,255,0.88) + 极细亮边 + 轻接触影
/// - Liquid Dark：高透亮灰玻璃 rgba(255,255,255,0.13) + 细亮边 + 深色微影
/// - Optical Light：纯净纸白卡片 + 发丝描边（对比 #EFECE6 侧栏）
/// - Optical Dark：#232630 柔和抬升卡片 + 发丝描边（对比 #17191E 侧栏）
BoxDecoration _sidebarSelectedDecoration(
  FilmVaultTokens tokens, {
  required BorderRadius radius,
}) {
  if (tokens.isLiquidGlass) {
    if (tokens.isDark) {
      // HTML --nav-active-bg: rgba(255, 255, 255, 0.115)
      return BoxDecoration(
        color: const Color(0x1DFFFFFF),
        borderRadius: radius,
        border: Border.all(color: const Color(0x26FFFFFF), width: 0.75),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            offset: Offset(0, 2),
            blurRadius: 10,
            spreadRadius: -2,
          ),
        ],
      );
    }
    // HTML --nav-active-bg: rgba(255, 255, 255, 0.92)
    return BoxDecoration(
      color: const Color(0xEBFFFFFF),
      borderRadius: radius,
      border: Border.all(color: const Color(0xFFFFFFFF), width: 0.75),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F0F172A),
          offset: Offset(0, 2),
          blurRadius: 8,
          spreadRadius: -2,
        ),
        BoxShadow(
          color: Color(0x080F172A),
          offset: Offset(0, 1),
          blurRadius: 2,
        ),
      ],
    );
  }
  return BoxDecoration(
    color: tokens.isDark ? const Color(0xFF232630) : tokens.bgSurface,
    borderRadius: radius,
    border: Border.all(color: tokens.borderSubtle, width: 0.75),
  );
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
    final isRollsTab = selectedTab == 0;
    final isCamerasTab = selectedTab == 1;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarBrandRow(onTap: onBrandTap),
        const SizedBox(height: 18),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionLabel(tokens, '胶卷状态'),
                _navItem(
                  context,
                  key: const ValueKey('vault_nav_rolls'),
                  leading: Icon(
                    Icons.grid_view_rounded,
                    size: 15.5,
                    color: (isRollsTab &&
                            statusFilter == null &&
                            cameraFilterId == null)
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                  ),
                  label: '全部',
                  count: totalRolls,
                  selected: isRollsTab &&
                      statusFilter == null &&
                      cameraFilterId == null,
                  onTap: onSelectRollsAll,
                ),
                _navItem(
                  context,
                  key: const ValueKey('vault_status_shooting'),
                  leading: Icon(
                    Icons.adjust_rounded,
                    size: 15.5,
                    color: (isRollsTab && statusFilter == RollStatus.shooting)
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                  ),
                  label: '拍摄中',
                  count: shootingCount,
                  selected: isRollsTab && statusFilter == RollStatus.shooting,
                  onTap: () => onSelectStatus(RollStatus.shooting),
                ),
                _navItem(
                  context,
                  key: const ValueKey('vault_status_developed'),
                  leading: Icon(
                    Icons.check_circle_outline_rounded,
                    size: 15.5,
                    color: (isRollsTab && statusFilter == RollStatus.developed)
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                  ),
                  label: '已冲洗',
                  count: developedCount,
                  selected: isRollsTab && statusFilter == RollStatus.developed,
                  onTap: () => onSelectStatus(RollStatus.developed),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 2, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '常用机身',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            color: tokens.textTertiary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _camerasManageAction(
                        context,
                        tokens,
                        count: cameras.length,
                        selected: isCamerasTab,
                        onTap: onSelectCameras,
                      ),
                    ],
                  ),
                ),
                for (final camera in cameras)
                  _navItem(
                    context,
                    key: ValueKey('vault_camera_filter_${camera.id}'),
                    leading: Icon(
                      Icons.photo_camera_outlined,
                      size: 15,
                      color: (isRollsTab && cameraFilterId == camera.id)
                          ? tokens.textPrimary
                          : tokens.textSecondary,
                    ),
                    label: camera.fullName,
                    count: rolls
                        .where((r) => rollMatchesCamera(r, camera))
                        .length,
                    selected: isRollsTab && cameraFilterId == camera.id,
                    tooltip: '按「${camera.fullName}」过滤胶卷（再次点击取消）',
                    onTap: () => onToggleCameraFilter(camera),
                  ),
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
          padding: const EdgeInsets.only(top: 10),
          child: _navItem(
            context,
            key: const ValueKey('vault_sidebar_settings'),
            leading: Icon(
              Icons.settings_outlined,
              size: 15.5,
              color: tokens.textSecondary,
            ),
            label: '设置',
            selected: false,
            onTap: onOpenSettings,
          ),
        ),
      ],
    );

    if (tokens.isLiquidGlass) {
      // 液态玻璃：四周内缩 12 / 0 / 12 的悬浮玻璃侧栏（T1 chrome σ20，r22）
      final inset = tokens.glass.shellInset;
      return Container(
        key: const ValueKey('vault_sidebar'),
        width: width,
        padding: EdgeInsets.fromLTRB(inset, inset, 0, inset),
        child: GlassSurface(
          tier: GlassTier.chrome,
          borderRadius: BorderRadius.circular(tokens.glass.radiusShell),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            child: body,
          ),
        ),
      );
    }

    // 光学画册：贴边实色侧栏（宽 232/220，bgSidebar + 右描边）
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
      child: body,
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
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: tokens.textTertiary,
        ),
      ),
    );
  }

  /// 「常用机身」分组右侧的轻巧相机管理入口（对齐 HTML 蓝色 `管理 N`，保留既有 Key 与完整管理页功能）
  Widget _camerasManageAction(
    BuildContext context,
    FilmVaultTokens tokens, {
    required int count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final radius = BorderRadius.circular(7);
    final fg = tokens.isLiquidGlass
        ? const Color(0xFF007AFF)
        : (selected ? tokens.accentText : tokens.textTertiary);
    return Tooltip(
      message: '管理相机机身',
      child: Semantics(
        button: true,
        selected: selected,
        label: '相机机身',
        child: Material(
          key: const ValueKey('vault_nav_cameras'),
          color: selected ? tokens.accentSoft : Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            hoverColor: tokens.isLiquidGlass
                ? (tokens.isDark
                    ? const Color(0x14FFFFFF)
                    : const Color(0x4DFFFFFF))
                : tokens.bgSurfaceSubtle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '管理',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '$count',
                    maxLines: 1,
                    style: FilmVaultType.microMono(
                      color: fg,
                      letterSpacing: 0,
                    ).copyWith(
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    BuildContext context, {
    Key? key,
    required Widget leading,
    required String label,
    int? count,
    required bool selected,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final radius = BorderRadius.circular(liquid ? 11.0 : 9.0);
    final fg = selected ? tokens.textPrimary : tokens.textSecondary;
    final countFg = selected ? tokens.textSecondary : tokens.textTertiary;
    final content = SizedBox(
      height: 36,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: Center(child: leading),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Text(
                '$count',
                style: FilmVaultType.microMono(
                  color: countFg,
                  letterSpacing: 0,
                ).copyWith(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    Widget item = Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        key: key,
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: liquid
              ? (tokens.isDark
                  ? const Color(0x14FFFFFF)
                  : const Color(0x4DFFFFFF))
              : tokens.bgSurfaceSubtle,
          child: Ink(
            decoration: selected
                ? _sidebarSelectedDecoration(tokens, radius: radius)
                : null,
            child: content,
          ),
        ),
      ),
    );
    if (tooltip != null) {
      item = Tooltip(message: tooltip, child: item);
    }
    return item;
  }
}

class _SidebarBrandRow extends StatelessWidget {
  final VoidCallback onTap;

  const _SidebarBrandRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final radius = BorderRadius.circular(
      liquid ? tokens.glass.radiusControl : FilmVaultRadii.rSm,
    );
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('vault_brand_row'),
        onTap: onTap,
        borderRadius: radius,
        hoverColor: liquid
            ? (tokens.isDark
                ? const Color(0x14FFFFFF)
                : const Color(0x4DFFFFFF))
            : tokens.bgSurfaceSubtle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              // 液态玻璃：32x32 轻量化玻璃微托盘 + 主题色光圈 Logo；光学画册保持原 32dp 反色 Logo
              if (liquid)
                _LiquidBrandBadge(tokens: tokens)
              else
                const ApertureLogo(size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'FilmVault',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        letterSpacing: -0.3,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      '35MM ARCHIVE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FilmVaultType.microMono(
                        color: tokens.textTertiary,
                        letterSpacing: 0.4,
                      ).copyWith(
                        fontSize: 10,
                        height: 1.15,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 液态玻璃品牌徽标：32x32 轻量化 T0 玻璃微托盘 + 主题色 6 叶片光圈 Logo
/// （底色 `tokens.accentBg`，描边 `tokens.textOnAccent`；无 BackdropFilter）。
class _LiquidBrandBadge extends StatelessWidget {
  final FilmVaultTokens tokens;

  const _LiquidBrandBadge({required this.tokens});

  @override
  Widget build(BuildContext context) {
    final glass = tokens.glass;
    return Container(
      key: const ValueKey('vault_brand_tray'),
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: GlassMaterialTokens.cardGradientBegin,
          end: GlassMaterialTokens.cardGradientEnd,
          colors: [glass.cardFillStart, glass.cardFillEnd],
        ),
        border: Border.all(color: tokens.borderSubtle, width: 1),
        boxShadow: [
          BoxShadow(
            color: tokens.isDark
                ? const Color(0x33000000)
                : const Color(0x140F172A),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ApertureLogo(
        size: 22,
        backgroundColor: tokens.accentBg,
        strokeColor: tokens.textOnAccent,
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
    final liquid = tokens.isLiquidGlass;
    final Widget brand;
    if (liquid) {
      final brandRadius = BorderRadius.circular(tokens.glass.radiusControl);
      brand = Tooltip(
        message: 'FilmVault',
        child: Material(
          color: Colors.transparent,
          borderRadius: brandRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('vault_brand_row'),
            onTap: onBrandTap,
            borderRadius: brandRadius,
            child: _LiquidBrandBadge(tokens: tokens),
          ),
        ),
      );
    } else {
      brand = Tooltip(
        message: 'FilmVault',
        child: InkWell(
          key: const ValueKey('vault_brand_row'),
          onTap: onBrandTap,
          borderRadius: BorderRadius.circular(FilmVaultRadii.rSm),
          child: const ApertureLogo(size: 32),
        ),
      );
    }
    final column = Column(
      children: [
        brand,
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
    );

    if (liquid) {
      // 液态玻璃：左内缩 10 / 上下 12 的悬浮玻璃导览轨（T1 chrome σ20，r22）
      return Container(
        key: const ValueKey('vault_rail'),
        width: FilmVaultBreakpoints.railWidth,
        padding: const EdgeInsets.fromLTRB(10, 12, 0, 12),
        child: GlassSurface(
          tier: GlassTier.chrome,
          borderRadius: BorderRadius.circular(tokens.glass.radiusShell),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 9),
            child: column,
          ),
        ),
      );
    }

    // 光学画册：100% 保留原贴边实色导览轨（宽 72，bgSidebar + 右描边）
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
      child: column,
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
    if (tokens.isLiquidGlass) {
      // 液态玻璃：44x44 圆形无模糊液态高亮片（T0，无二次 BackdropFilter）
      final fg = selected ? tokens.accentText : tokens.textSecondary;
      return Tooltip(
        message: tooltip,
        child: Material(
          key: key,
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            hoverColor: tokens.isDark
                ? const Color(0x14FFFFFF)
                : const Color(0x40FFFFFF),
            child: Ink(
              decoration: selected
                  ? _liquidHighlightDecoration(tokens, circle: true)
                  : null,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(icon, size: 20, color: fg),
              ),
            ),
          ),
        ),
      );
    }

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

/// 移动端底部导航：
/// - 光学画册：贴底 60px + SafeArea 的实色 3 Tab 底栏（原样保留）；
/// - 液态玻璃：居中悬浮的 T1 玻璃胶囊 Dock（高 60 / 全圆角 999 / 左右留白 20 / 最大宽 380 /
///   距底 SafeArea.bottom + 14），选中 Tab 为内距 5px 的同心胶囊指示器（T0 无模糊）。
///
/// 阶段 3b 接入约定：Liquid Glass 下 HomeScreen 的 Scaffold 需开启 `extendBody: true`
/// （让列表内容滚到 Dock 下方被实时模糊折射），列表底部留白使用
/// [VaultMobileTabBar.contentBottomInset]（液态玻璃 = [liquidDockBottomInset]，
/// 即 `60 + 14 + 底部安全区 + 22 呼吸留白`，安全区为 0 时恰为 96，与 HTML `pb-[96px]` 一致）。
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

  /// 液态玻璃悬浮 Dock 高度（px）
  static const double liquidDockHeight = 60.0;

  /// 液态玻璃悬浮 Dock 距底部（安全区之上）的间距（px）
  static const double liquidDockBottomGap = 14.0;

  /// 液态玻璃悬浮 Dock 左右留白（px）
  static const double liquidDockHorizontalMargin = 20.0;

  /// 液态玻璃悬浮 Dock 最大宽度（px）
  static const double liquidDockMaxWidth = 380.0;

  /// 液态玻璃选中指示器相对 Dock 外缘的内距（px）
  static const double liquidDockIndicatorInset = 5.0;

  /// 液态玻璃 Dock 下方呼吸留白（px）：HTML 移动端 `pb-[96px] = 14 + 60 + 22`
  static const double liquidDockContentBreathing = 22.0;

  /// 液态玻璃下移动端滚动内容需为悬浮 Dock 预留的底部安全占位高度：
  /// `Dock 高 60 + 距底 14 + 底部安全区 + 呼吸留白 22`（安全区为 0 时恰为 96）。
  static double liquidDockBottomInset(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return liquidDockHeight +
        liquidDockBottomGap +
        liquidDockContentBreathing +
        safeBottom;
  }

  /// 当前主题下移动端滚动列表应预留的底部留白：
  /// - 液态玻璃：返回 [liquidDockBottomInset]（配合 `Scaffold.extendBody = true` 让内容滚过 Dock）；
  /// - 光学画册：返回 `opticalExtra + 底部安全区`（光学底栏占据布局流，无需额外预留 Dock 高度）。
  static double contentBottomInset(
    BuildContext context, {
    double opticalExtra = 24.0,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    if (tokens.isLiquidGlass) return liquidDockBottomInset(context);
    return opticalExtra + safeBottom;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    if (tokens.isLiquidGlass) {
      return _buildLiquidDock(context, tokens);
    }
    // 光学画册：原贴底实色 3 Tab 底栏（零改动）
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

  Widget _buildLiquidDock(BuildContext context, FilmVaultTokens tokens) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final radius = BorderRadius.circular(tokens.glass.radiusPill);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        liquidDockHorizontalMargin,
        0,
        liquidDockHorizontalMargin,
        liquidDockBottomGap + safeBottom,
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: liquidDockMaxWidth),
          child: GlassSurface(
            key: const ValueKey('vault_mobile_tabbar'),
            tier: GlassTier.chrome,
            borderRadius: radius,
            padding: const EdgeInsets.all(liquidDockIndicatorInset),
            child: SizedBox(
              height: liquidDockHeight - liquidDockIndicatorInset * 2,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _MobileDockTabButton(
                      key: const ValueKey('vault_tab_rolls'),
                      icon: Icons.camera_roll_outlined,
                      label: '胶卷',
                      selected: selectedTab == 0,
                      onTap: () => onTabSelected(0),
                    ),
                  ),
                  Expanded(
                    child: _MobileDockTabButton(
                      key: const ValueKey('vault_tab_cameras'),
                      icon: Icons.photo_camera_outlined,
                      label: '相机',
                      selected: selectedTab == 1,
                      onTap: () => onTabSelected(1),
                    ),
                  ),
                  Expanded(
                    child: _MobileDockTabButton(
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
        ),
      ),
    );
  }
}

/// 液态玻璃悬浮 Dock 内的 Tab 项：选中态为内距 5px 的同心胶囊指示器
/// （浅色 `#D1FFFFFF` + accentText，深色 `#29FFFFFF` + `#64B2FF`，T0 无二次模糊）。
class _MobileDockTabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MobileDockTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final fg = selected ? tokens.accentText : tokens.textSecondary;
    final indicatorColor = selected
        ? (tokens.isDark ? const Color(0x29FFFFFF) : const Color(0xD1FFFFFF))
        : Colors.transparent;
    final radius = BorderRadius.circular(tokens.glass.radiusPill);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: tokens.bgSurfaceSubtle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: indicatorColor,
              borderRadius: radius,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 21, color: fg),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
