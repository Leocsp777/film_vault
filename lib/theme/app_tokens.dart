import 'package:flutter/material.dart';

/// 统一圆角阶梯（锐利克制：2 / 4 / 6 / 8，底部抽屉 12）
class AppRadius {
  const AppRadius._();

  /// 极小徽标、齿孔、内部角标
  static const double xs = 2.0;

  /// 按钮、输入框、小标签
  static const double sm = 4.0;

  /// 卡片、菜单、小容器
  static const double md = 6.0;

  /// 弹窗、次级容器
  static const double lg = 8.0;

  /// 旧版大圆角常量名，统一收敛至 lg（8）
  static const double xl = lg;

  /// 底部抽屉顶部圆角
  static const double sheetTop = 12.0;

  static final BorderRadius xsAll = BorderRadius.circular(xs);
  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius xlAll = BorderRadius.circular(xl);
  static final BorderRadius sheetTopAll = BorderRadius.circular(sheetTop);
}

/// 描边与聚焦环规格
class AppStroke {
  const AppStroke._();

  /// 默认发丝描边
  static const double hairline = 1.0;

  /// 选中态描边
  static const double selectStroke = 2.0;

  /// 键盘聚焦环
  static const double focusStroke = 2.0;

  /// 聚焦环外偏移
  static const double focusOffset = 2.0;
}

/// 旧版字号阶梯常量（名称保留，数值映射到新阶梯，确保存量页面 0 编译错误）
class AppFontSize {
  const AppFontSize._();

  /// xs：徽标、底片帧号、最小可读辅助标签
  static const double badge = 11.0;

  /// sm：辅助元数据、次级按钮、时间戳
  static const double caption = 12.0;

  /// base：正文、列表项、表单输入与选项
  static const double body = 13.0;

  /// lg（移动）：区块标题、主操作按钮、表单大标题
  static const double section = 15.0;

  /// lg（桌面）：页面与卡片主标题、弹窗标题
  static const double title = 17.0;

  /// xl（桌面）：突出展示数字与日期大标题
  static const double display = 22.0;
}

/// 新字号阶梯（移动 / 桌面双值）与等宽数字排版工具
class AppType {
  const AppType._();

  // 字号阶梯：移动端 / 桌面端
  static const double xsMobile = 11.0;
  static const double xsDesktop = 12.0;
  static const double smMobile = 12.0;
  static const double smDesktop = 13.0;
  static const double baseMobile = 13.0;
  static const double baseDesktop = 15.0;
  static const double lgMobile = 15.0;
  static const double lgDesktop = 17.0;
  static const double xlMobile = 20.0;
  static const double xlDesktop = 22.0;

  // 字重（全库禁用 w700 / w800）
  static const FontWeight wRegular = FontWeight.w400;
  static const FontWeight wMedium = FontWeight.w500;
  static const FontWeight wSemiBold = FontWeight.w600;

  // 等宽字体与表格数字
  static const String monoFamily = 'monospace';
  static const List<String> monoFallback = [
    'SF Mono',
    'JetBrains Mono',
    'Consolas',
    'Menlo',
    'Roboto Mono',
  ];
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static const TextStyle _monoBase = TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    fontFeatures: tabularFigures,
  );

  /// xs 级文本样式：11（移动）/ 12（桌面），w500
  static TextStyle xs({bool desktop = false, Color? color}) => TextStyle(
        fontSize: desktop ? xsDesktop : xsMobile,
        fontWeight: wMedium,
        color: color,
      );

  /// sm 级文本样式：12（移动）/ 13（桌面），w400–w500
  static TextStyle sm({
    bool desktop = false,
    Color? color,
    FontWeight fontWeight = wRegular,
  }) =>
      TextStyle(
        fontSize: desktop ? smDesktop : smMobile,
        fontWeight: fontWeight,
        color: color,
      );

  /// base 级文本样式：13（移动）/ 15（桌面），w400
  static TextStyle base({bool desktop = false, Color? color}) => TextStyle(
        fontSize: desktop ? baseDesktop : baseMobile,
        fontWeight: wRegular,
        color: color,
      );

  /// lg 级文本样式：15（移动）/ 17（桌面），w600
  static TextStyle lg({bool desktop = false, Color? color}) => TextStyle(
        fontSize: desktop ? lgDesktop : lgMobile,
        fontWeight: wSemiBold,
        color: color,
      );

  /// xl 级文本样式：20（移动）/ 22（桌面），w600
  static TextStyle xl({bool desktop = false, Color? color}) => TextStyle(
        fontSize: desktop ? xlDesktop : xlMobile,
        fontWeight: wSemiBold,
        color: color,
      );

  /// 通用等宽样式（用于帧号、日期、计数、路径、旋转角等）
  static TextStyle mono({
    double fontSize = smMobile,
    Color? color,
    FontWeight fontWeight = wRegular,
  }) =>
      _monoBase.copyWith(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
      );

  /// 等宽 xs：11 / w500
  static TextStyle monoXs({
    Color? color,
    FontWeight fontWeight = wMedium,
  }) =>
      mono(fontSize: xsMobile, color: color, fontWeight: fontWeight);

  /// 等宽 sm：12 / w400
  static TextStyle monoSm({
    Color? color,
    FontWeight fontWeight = wRegular,
  }) =>
      mono(fontSize: smMobile, color: color, fontWeight: fontWeight);

  /// 等宽 base：13 / w400
  static TextStyle monoBase({
    Color? color,
    FontWeight fontWeight = wRegular,
  }) =>
      mono(fontSize: baseMobile, color: color, fontWeight: fontWeight);

  /// 等宽 xl：20 / w600
  static TextStyle monoXl({
    Color? color,
    FontWeight fontWeight = wSemiBold,
  }) =>
      mono(fontSize: xlMobile, color: color, fontWeight: fontWeight);
}

/// 统一间距节奏（4dp 基准网格：4 / 8 / 12 / 16 / 24 / 32）
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;

  /// 旧版 20dp 间距别名（存量页面过渡期保留）
  static const double legacy20 = 20.0;
}

/// 统一动效时长与曲线
class AppMotion {
  const AppMotion._();

  static const Duration micro = Duration(milliseconds: 120);
  static const Duration panelIn = Duration(milliseconds: 200);
  static const Duration panelOut = Duration(milliseconds: 150);
  static const Duration fade = Duration(milliseconds: 100);
  static const Cubic curve = Cubic(0.2, 0, 0, 1);
}

/// 三档响应式断点与热区规格
class AppBreakpoints {
  const AppBreakpoints._();

  /// < 720：移动端
  static const double compactMax = 720.0;

  /// >= 1120：宽屏桌面（720–1119 为平板）
  static const double expandedMin = 1120.0;

  /// 居中弹窗最大宽度
  static const double dialogMax = 480.0;

  /// 宽弹窗最大宽度
  static const double dialogWide = 640.0;

  /// 触控最小热区
  static const double minTouch = 48.0;

  /// 指针设备最小热区
  static const double minTouchDesktop = 28.0;
}

/// 旧版布局常量别名（批次 2/3 替换前保留，确保存量页面 0 编译错误）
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
