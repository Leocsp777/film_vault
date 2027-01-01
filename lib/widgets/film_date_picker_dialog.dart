import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass/glass_surface.dart';

enum _PickerMode { day, month, year }

/// 自定义胶卷日期选择器，全量使用 [FilmVaultTokens]：
/// - 宽屏（>=720px）：双栏（左侧日期预览 + 右侧日历）
/// - 移动端（<720px）：单列紧凑布局（触控热区 >=44dp，无溢出）
/// - 光学钴蓝选中态与今日描边，日期数字开启等宽 `tabularFigures`
class FilmDatePickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const FilmDatePickerDialog({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  static Future<DateTime?> show({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  }) {
    return showDialog<DateTime>(
      context: context,
      barrierColor: FilmVaultTokens.of(context).bgScrim,
      builder: (ctx) => FilmDatePickerDialog(
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
      ),
    );
  }

  @override
  State<FilmDatePickerDialog> createState() => _FilmDatePickerDialogState();
}

class _FilmDatePickerDialogState extends State<FilmDatePickerDialog> {
  static const double _dialogBreakpoint = 720.0;
  static const double _yearRowExtent = 52.0;

  late DateTime _selectedDate;
  late DateTime _displayedMonth;
  late ScrollController _yearScrollController;
  _PickerMode _mode = _PickerMode.day;

  static const List<String> _weekdays = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  static const List<String> _weekdayHeaders = [
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '日',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);

    final initialYearIndex = _displayedMonth.year - widget.firstDate.year;
    final initialRow = (initialYearIndex / 3).floor();
    final initialOffset = (initialRow * _yearRowExtent) - 80.0;
    _yearScrollController = ScrollController(
      initialScrollOffset: initialOffset > 0 ? initialOffset : 0,
    );
  }

  @override
  void dispose() {
    _yearScrollController.dispose();
    super.dispose();
  }

  void _switchToYearMode() {
    setState(() => _mode = _PickerMode.year);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_yearScrollController.hasClients) {
        final yearIndex = _displayedMonth.year - widget.firstDate.year;
        final row = (yearIndex / 3).floor();
        final offset = (row * _yearRowExtent) - 80.0;
        final max = _yearScrollController.position.maxScrollExtent;
        _yearScrollController.jumpTo(offset.clamp(0.0, max));
      }
    });
  }

  void _goToPreviousMonth() {
    setState(() {
      _displayedMonth =
          DateTime(_displayedMonth.year, _displayedMonth.month - 1, 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _displayedMonth =
          DateTime(_displayedMonth.year, _displayedMonth.month + 1, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final weekdayStr = _weekdays[_selectedDate.weekday - 1];
    final isCompact = MediaQuery.sizeOf(context).width < _dialogBreakpoint;
    final touch = isCompact;

    final content = isCompact
        ? SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCompactHeader(tokens, weekdayStr),
                Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
                _buildCalendarPanel(tokens, touch: touch),
              ],
            ),
          )
        : IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPreviewPanel(tokens, weekdayStr),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: tokens.borderSubtle,
                ),
                _buildCalendarPanel(tokens, width: 340, touch: touch),
              ],
            ),
          );

    final panelBody = Material(
      type: MaterialType.transparency,
      child: content,
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 24,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isCompact ? 344 : 518),
        child: liquid
            ? GlassSurface(
                key: const ValueKey('film_date_picker_dialog'),
                tier: GlassTier.modal,
                borderRadius: BorderRadius.circular(tokens.glass.radiusModal),
                child: panelBody,
              )
            : Container(
                key: const ValueKey('film_date_picker_dialog'),
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceElevated,
                  borderRadius: FilmVaultRadii.lgAll,
                  border: Border.all(color: tokens.borderDefault, width: 1),
                  boxShadow: tokens.modalShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: panelBody,
              ),
      ),
    );
  }

  Widget _buildPreviewPanel(FilmVaultTokens tokens, String weekdayStr) {
    return Container(
      width: 174,
      color: tokens.isLiquidGlass ? Colors.transparent : tokens.bgSurfaceSubtle,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择日期',
            style: FilmVaultType.caption(color: tokens.textTertiary),
          ),
          const SizedBox(height: 20),
          Text(
            '${_selectedDate.year}年',
            style: FilmVaultType.mono(
              fontSize: 13.5,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${_selectedDate.month}月${_selectedDate.day}日',
              style: FilmVaultType.mono(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
                letterSpacing: -0.3,
              ),
              maxLines: 1,
              softWrap: false,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tokens.accentSoft,
              borderRadius: FilmVaultRadii.fullAll,
            ),
            child: Text(
              weekdayStr,
              style: FilmVaultType.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: tokens.accentText,
              ),
            ),
          ),
          const Spacer(),
          Icon(
            Icons.edit_calendar_outlined,
            size: 20,
            color: tokens.textTertiary,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactHeader(FilmVaultTokens tokens, String weekdayStr) {
    return Container(
      color: tokens.isLiquidGlass ? Colors.transparent : tokens.bgSurfaceSubtle,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择日期',
            style: FilmVaultType.caption(color: tokens.textTertiary),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_selectedDate.year}年${_selectedDate.month}月${_selectedDate.day}日',
                    style: FilmVaultType.mono(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: FilmVaultRadii.fullAll,
                ),
                child: Text(
                  weekdayStr,
                  style: FilmVaultType.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tokens.accentText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarPanel(
    FilmVaultTokens tokens, {
    double? width,
    required bool touch,
  }) {
    final navExtent = touch ? FilmVaultSpacing.minTouch : 38.0;
    final buttonHeight = touch ? FilmVaultSpacing.minTouch : 36.0;
    final bodyHeight = touch ? 336.0 : 292.0;

    return Container(
      width: width,
      color:
          tokens.isLiquidGlass ? Colors.transparent : tokens.bgSurfaceElevated,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部年月导航
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _buildMonthYearButton(tokens, navExtent),
                const Spacer(),
                if (_mode == _PickerMode.day) ...[
                  _buildNavIconButton(
                    tokens,
                    Icons.chevron_left_rounded,
                    '上一月',
                    _goToPreviousMonth,
                    navExtent,
                  ),
                  _buildNavIconButton(
                    tokens,
                    Icons.chevron_right_rounded,
                    '下一月',
                    _goToNextMonth,
                    navExtent,
                  ),
                ] else if (_mode == _PickerMode.month)
                  TextButton.icon(
                    onPressed: _switchToYearMode,
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      size: 14,
                      color: tokens.accentText,
                    ),
                    label: Text(
                      '重选年份',
                      style: FilmVaultType.caption(color: tokens.accentText),
                    ),
                    style: TextButton.styleFrom(
                      minimumSize: Size(0, navExtent),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foregroundColor: tokens.accentText,
                    ),
                  ),
              ],
            ),
          ),

          Divider(height: 1, thickness: 1, color: tokens.borderSubtle),

          SizedBox(
            height: bodyHeight,
            child: _buildBody(tokens, touch),
          ),

          Divider(height: 1, thickness: 1, color: tokens.borderSubtle),

          // 底部操作栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: Size(64, buttonHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    foregroundColor: tokens.textSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(tokens.glass.radiusControl),
                    ),
                  ),
                  child: Text(
                    '取消',
                    style: FilmVaultType.body(
                      desktop: !touch,
                      color: tokens.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_selectedDate),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.accentBg,
                    foregroundColor: tokens.textOnAccent,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    minimumSize: Size(84, buttonHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(tokens.glass.radiusControl),
                    ),
                  ),
                  child: Text(
                    '确定',
                    style: FilmVaultType.body(
                      desktop: !touch,
                      color: tokens.textOnAccent,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthYearButton(FilmVaultTokens tokens, double extent) {
    final label = _mode == _PickerMode.year
        ? '${_displayedMonth.year}年'
        : _mode == _PickerMode.month
            ? '${_displayedMonth.year}年 选择月份'
            : '${_displayedMonth.year}年${_displayedMonth.month}月';

    final controlRadius = BorderRadius.circular(tokens.glass.radiusControl);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: controlRadius,
        hoverColor: tokens.bgSurfaceSubtle,
        onTap: () {
          if (_mode == _PickerMode.day) {
            _switchToYearMode();
          } else if (_mode == _PickerMode.year) {
            setState(() => _mode = _PickerMode.day);
          } else {
            _switchToYearMode();
          }
        },
        child: Container(
          alignment: Alignment.center,
          constraints: BoxConstraints(minHeight: extent, minWidth: extent),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: FilmVaultType.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                _mode == _PickerMode.day
                    ? Icons.arrow_drop_down_rounded
                    : Icons.arrow_drop_up_rounded,
                color: tokens.accentText,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavIconButton(
    FilmVaultTokens tokens,
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
    double extent,
  ) {
    return IconButton(
      icon: Icon(icon, color: tokens.textSecondary, size: 22),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: extent, height: extent),
    );
  }

  Widget _buildBody(FilmVaultTokens tokens, bool touch) {
    switch (_mode) {
      case _PickerMode.year:
        return _buildYearGrid(tokens);
      case _PickerMode.month:
        return _buildMonthGrid(tokens);
      case _PickerMode.day:
        return _buildDayGrid(tokens, touch);
    }
  }

  Widget _buildYearGrid(FilmVaultTokens tokens) {
    final yearCount = widget.lastDate.year - widget.firstDate.year + 1;

    return Scrollbar(
      controller: _yearScrollController,
      child: GridView.builder(
        controller: _yearScrollController,
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.1,
        ),
        itemCount: yearCount,
        itemBuilder: (context, index) {
          final year = widget.firstDate.year + index;
          final isSelected = year == _displayedMonth.year;
          return _buildGridCell(
            tokens: tokens,
            label: '$year年',
            selected: isSelected,
            onTap: () {
              setState(() {
                _displayedMonth = DateTime(year, _displayedMonth.month, 1);
                _mode = _PickerMode.month;
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildMonthGrid(FilmVaultTokens tokens) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.1,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final isSelected = _displayedMonth.year == _selectedDate.year &&
            month == _selectedDate.month;
        return _buildGridCell(
          tokens: tokens,
          label: '$month月',
          selected: isSelected,
          onTap: () {
            setState(() {
              _displayedMonth = DateTime(_displayedMonth.year, month, 1);
              final maxDay = DateTime(_displayedMonth.year, month + 1, 0).day;
              final safeDay = _selectedDate.day.clamp(1, maxDay);
              _selectedDate = DateTime(_displayedMonth.year, month, safeDay);
              _mode = _PickerMode.day;
            });
          },
        );
      },
    );
  }

  Widget _buildGridCell({
    required FilmVaultTokens tokens,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final cellRadius = tokens.isLiquidGlass
        ? BorderRadius.circular(tokens.glass.radiusControl)
        : FilmVaultRadii.xsAll;
    return Material(
      color: selected ? tokens.accentBg : Colors.transparent,
      borderRadius: cellRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: cellRadius,
        hoverColor: tokens.bgSurfaceSubtle,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: cellRadius,
            border: Border.all(
              color: selected ? tokens.accentBg : tokens.borderSubtle,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: FilmVaultType.mono(
              fontSize: 12.5,
              color: selected ? tokens.textOnAccent : tokens.textPrimary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayGrid(FilmVaultTokens tokens, bool touch) {
    final firstWeekday =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1).weekday;
    final leadingEmptySlots = firstWeekday - 1;
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final totalSlots = leadingEmptySlots + daysInMonth;
    final now = DateTime.now();
    final cellHeight = touch ? FilmVaultSpacing.minTouch : 38.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        children: [
          Row(
            children: _weekdayHeaders.map((header) {
              return Expanded(
                child: Center(
                  child: Text(
                    header,
                    style: FilmVaultType.microMono(
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                mainAxisExtent: cellHeight,
              ),
              itemCount: totalSlots,
              itemBuilder: (context, index) {
                if (index < leadingEmptySlots) {
                  return const SizedBox.shrink();
                }

                final day = index - leadingEmptySlots + 1;
                final date = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  day,
                );
                final isSelected = date.year == _selectedDate.year &&
                    date.month == _selectedDate.month &&
                    date.day == _selectedDate.day;
                final isToday = date.year == now.year &&
                    date.month == now.month &&
                    date.day == now.day;
                final isOutOfRange = date.isBefore(widget.firstDate) ||
                    date.isAfter(widget.lastDate);

                final Color textColor;
                if (isOutOfRange) {
                  textColor = tokens.textTertiary.withValues(alpha: 0.35);
                } else if (isSelected) {
                  textColor = tokens.accentText;
                } else if (isToday) {
                  textColor = tokens.accentText;
                } else {
                  textColor = tokens.textPrimary;
                }

                final dayCellRadius = tokens.isLiquidGlass
                    ? BorderRadius.circular(tokens.glass.radiusControl)
                    : FilmVaultRadii.xsAll;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: isOutOfRange
                        ? null
                        : () => setState(() => _selectedDate = date),
                    borderRadius: dayCellRadius,
                    hoverColor: tokens.bgSurfaceSubtle,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? tokens.accentSoft
                            : Colors.transparent,
                        borderRadius: dayCellRadius,
                        border: isSelected
                            ? Border.all(color: tokens.accentBg, width: 1.5)
                            : isToday
                                ? Border.all(
                                    color: tokens.accentBg
                                        .withValues(alpha: 0.45),
                                    width: 1,
                                  )
                                : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$day',
                            style: FilmVaultType.mono(
                              fontSize: 12.5,
                              color: textColor,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          if (isToday && !isSelected)
                            Container(
                              width: 10,
                              height: 2,
                              margin: const EdgeInsets.only(top: 1),
                              decoration: BoxDecoration(
                                color: tokens.accentBg,
                                borderRadius: FilmVaultRadii.fullAll,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
