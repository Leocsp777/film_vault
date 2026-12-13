import 'package:flutter/material.dart';

/// 统一圆角阶梯（4 档）
class AppRadius {
  const AppRadius._();

  /// 徽标、小标签、内部角标
  static const double sm = 6.0;

  /// 按钮、输入框、菜单卡片
  static const double md = 10.0;

  /// 内嵌预览框、子卡片、列表项
  static const double lg = 12.0;

  /// 主卡片、弹窗、底部抽屉
  static const double xl = 20.0;

  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius xlAll = BorderRadius.circular(xl);
}

/// 统一字号阶梯（6 档，最低 11sp，废除不可读微缩字号）
class AppFontSize {
  const AppFontSize._();

  /// 徽标、底片帧号、最小可读辅助标签
  static const double badge = 11.0;

  /// 辅助元数据、次级按钮、时间戳
  static const double caption = 12.0;

  /// 正文、列表项、表单输入与选项
  static const double body = 13.0;

  /// 区块标题、主操作按钮、表单大标题
  static const double section = 14.0;

  /// 页面与卡片主标题、弹窗标题
  static const double title = 17.0;

  /// 突出展示数字与日期大标题
  static const double display = 24.0;
}

/// 统一间距节奏（4dp 基准网格）
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
}

/// 响应式断点与移动端最小触控规范
class AppLayout {
  const AppLayout._();

  /// 窄屏（手机竖屏）与宽屏（平板/桌面）切换断点
  static const double wideBreakpoint = 650.0;

  /// 弹窗双栏与单栏切换断点
  static const double compactDialogBreakpoint = 560.0;

  /// 移动端最小可点击触控高度/宽度（>= 44dp）
  static const double minTouchTarget = 44.0;

  /// 根据系统文字缩放计算宽屏卡片高度，避免大字号下发生 RenderFlex 溢出
  static double cardGridMainAxisExtent(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
    return 368.0 + (textScale - 1.0) * 120.0;
  }
}
