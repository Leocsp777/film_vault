import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum _PickerMode { day, month, year }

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
  late DateTime _selectedDate;
  late DateTime _displayedMonth;
  late ScrollController _yearScrollController;
  _PickerMode _mode = _PickerMode.day;

  static const double _yearRowExtent = 52.0;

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
    final colors = AppTheme.of(context);
    final weekdayStr = _weekdays[_selectedDate.weekday - 1];
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final touch = isCompact;

    final content = isCompact
        ? SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCompactHeader(colors, weekdayStr),
                Container(height: AppStroke.hairline, color: colors.border),
                _buildCalendarPanel(colors, touch: touch),
              ],
            ),
          )
        : IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 左侧日期预览栏（宽屏双栏）
                _buildPreviewPanel(colors, weekdayStr),
                VerticalDivider(
                  width: AppStroke.hairline,
                  thickness: AppStroke.hairline,
                  color: colors.border,
                ),
                // 右侧日历面板与操作按钮
                _buildCalendarPanel(colors, width: 335, touch: touch),
              ],
            ),
          );

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? AppSpacing.lg : AppSpacing.xl,
        vertical: AppSpacing.xl,
      ),
      child: ConstrainedBox(
        // 内容区 168 + 1 + 335 = 504，外框左右各 1px 描边共 506
        constraints: BoxConstraints(maxWidth: isCompact ? 340 : 506),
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
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewPanel(AppColors colors, String weekdayStr) {
    return Container(
      width: 168,
      color: colors.surfaceVariant,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择日期',
            style: AppType.sm(
              color: colors.textMuted,
              fontWeight: AppType.wMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            '${_selectedDate.year}年',
            style: AppType.monoBase(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${_selectedDate.month}月${_selectedDate.day}日',
              style: AppType.monoXl(color: colors.textPrimary),
              maxLines: 1,
              softWrap: false,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            weekdayStr,
            style: AppType.monoBase(
              color: colors.accentText,
              fontWeight: AppType.wMedium,
            ),
          ),
          const Spacer(),
          Icon(
            Icons.edit_calendar_outlined,
            size: 20,
            color: colors.textMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactHeader(AppColors colors, String weekdayStr) {
    return Container(
      color: colors.surfaceVariant,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        14,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择日期',
            style: AppType.sm(
              color: colors.textMuted,
              fontWeight: AppType.wMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_selectedDate.year}年${_selectedDate.month}月${_selectedDate.day}日',
                    style: AppType.monoXl(color: colors.textPrimary),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                weekdayStr,
                style: AppType.monoBase(
                  color: colors.accentText,
                  fontWeight: AppType.wMedium,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarPanel(
    AppColors colors, {
    double? width,
    required bool touch,
  }) {
    final navExtent = touch ? AppBreakpoints.minTouch : 40.0;
    final buttonHeight = touch ? AppBreakpoints.minTouch : 32.0;
    final bodyHeight = touch ? 344.0 : 300.0;

    return Container(
      width: width,
      color: colors.surfaceElevated,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部导航栏（年月切换与快捷翻月）
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                _buildMonthYearButton(colors, navExtent),
                const Spacer(),
                if (_mode == _PickerMode.day) ...[
                  _buildNavIconButton(
                    colors,
                    Icons.chevron_left,
                    '上一月',
                    _goToPreviousMonth,
                    navExtent,
                  ),
                  _buildNavIconButton(
                    colors,
                    Icons.chevron_right,
                    '下一月',
                    _goToNextMonth,
                    navExtent,
                  ),
                ] else if (_mode == _PickerMode.month) ...[
                  TextButton.icon(
                    onPressed: _switchToYearMode,
                    icon: Icon(
                      Icons.arrow_back,
                      size: 14,
                      color: colors.accentText,
                    ),
                    label: Text(
                      '重选年份',
                      style: AppType.sm(color: colors.accentText),
                    ),
                    style: TextButton.styleFrom(
                      minimumSize: Size(0, navExtent),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      foregroundColor: colors.accentText,
                    ),
                  ),
                ],
              ],
            ),
          ),

          Container(height: AppStroke.hairline, color: colors.border),

          // 内容主体区域（固定高度，切换模式平稳）
          SizedBox(
            height: bodyHeight,
            child: _buildBody(colors, touch),
          ),

          Container(height: AppStroke.hairline, color: colors.border),

          // 底部操作按钮
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: Size(64, buttonHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    foregroundColor: colors.textSecondary,
                  ),
                  child: Text(
                    '取消',
                    style: AppType.base(color: colors.textSecondary),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_selectedDate),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    elevation: 0,
                    minimumSize: Size(84, buttonHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.smAll,
                    ),
                  ),
                  child: Text(
                    '确定',
                    style: AppType.base(color: colors.onAccent).copyWith(
                      fontWeight: AppType.wMedium,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthYearButton(AppColors colors, double extent) {
    final label = _mode == _PickerMode.year
        ? '${_displayedMonth.year}年'
        : _mode == _PickerMode.month
            ? '${_displayedMonth.year}年 选择月份'
            : '${_displayedMonth.year}年${_displayedMonth.month}月';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.smAll,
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
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppType.monoBase(
                  color: colors.textPrimary,
                  fontWeight: AppType.wMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                _mode == _PickerMode.day
                    ? Icons.arrow_drop_down
                    : Icons.arrow_drop_up,
                color: colors.accentText,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavIconButton(
    AppColors colors,
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
    double extent,
  ) {
    return IconButton(
      icon: Icon(icon, color: colors.textSecondary, size: 22),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: extent, height: extent),
    );
  }

  Widget _buildBody(AppColors colors, bool touch) {
    switch (_mode) {
      case _PickerMode.year:
        return _buildYearGrid(colors);
      case _PickerMode.month:
        return _buildMonthGrid(colors);
      case _PickerMode.day:
        return _buildDayGrid(colors, touch);
    }
  }

  /// 1. 年份选择视图（点击年份直接跳转到月份选择）
  Widget _buildYearGrid(AppColors colors) {
    final yearCount = widget.lastDate.year - widget.firstDate.year + 1;

    return Scrollbar(
      controller: _yearScrollController,
      child: GridView.builder(
        controller: _yearScrollController,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 2.1,
        ),
        itemCount: yearCount,
        itemBuilder: (context, index) {
          final year = widget.firstDate.year + index;
          final isSelected = year == _displayedMonth.year;

          return _buildGridCell(
            colors: colors,
            label: '$year年',
            selected: isSelected,
            onTap: () {
              setState(() {
                _displayedMonth = DateTime(year, _displayedMonth.month, 1);
                // 选定年份后，直接跳转至月份选择
                _mode = _PickerMode.month;
              });
            },
          );
        },
      ),
    );
  }

  /// 2. 月份选择视图（点击月份直接跳转到具体日）
  Widget _buildMonthGrid(AppColors colors) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 2.1,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final isSelected = _displayedMonth.year == _selectedDate.year &&
            month == _selectedDate.month;

        return _buildGridCell(
          colors: colors,
          label: '$month月',
          selected: isSelected,
          onTap: () {
            setState(() {
              _displayedMonth = DateTime(_displayedMonth.year, month, 1);
              // 同步更新选中日期，若原日期的日超出目标月总天数则取月末
              final maxDay = DateTime(_displayedMonth.year, month + 1, 0).day;
              final safeDay = _selectedDate.day.clamp(1, maxDay);
              _selectedDate =
                  DateTime(_displayedMonth.year, month, safeDay);
              // 选定月份后，直接跳转至具体日选择
              _mode = _PickerMode.day;
            });
          },
        );
      },
    );
  }

  Widget _buildGridCell({
    required AppColors colors,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.xsAll,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colors.accent : Colors.transparent,
            borderRadius: AppRadius.xsAll,
            border: Border.all(
              color: selected ? colors.accent : colors.border,
              width: selected ? AppStroke.selectStroke : AppStroke.hairline,
            ),
          ),
          child: Text(
            label,
            style: AppType.monoBase(
              color: selected ? colors.onAccent : colors.textPrimary,
              fontWeight:
                  selected ? AppType.wMedium : AppType.wRegular,
            ),
          ),
        ),
      ),
    );
  }

  /// 3. 具体日选择视图（日历星期与天数）
  Widget _buildDayGrid(AppColors colors, bool touch) {
    final firstWeekday =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1).weekday;
    final leadingEmptySlots = firstWeekday - 1;
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final totalSlots = leadingEmptySlots + daysInMonth;
    final now = DateTime.now();
    final cellHeight = touch ? AppBreakpoints.minTouch : 40.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          // 星期表头
          Row(
            children: _weekdayHeaders.map((header) {
              return Expanded(
                child: Center(
                  child: Text(
                    header,
                    style: AppType.monoSm(
                      color: colors.textMuted,
                      fontWeight: AppType.wMedium,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xs),
          // 天数矩阵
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
                final isOutOfRange =
                    date.isBefore(widget.firstDate) ||
                    date.isAfter(widget.lastDate);

                final textColor = isOutOfRange
                    ? colors.textMuted.withValues(alpha: 0.3)
                    : (isSelected || isToday)
                        ? colors.accentText
                        : colors.textPrimary;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: isOutOfRange
                        ? null
                        : () {
                            setState(() {
                              _selectedDate = date;
                            });
                          },
                    borderRadius: AppRadius.xsAll,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colors.accent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: AppRadius.xsAll,
                        border: isSelected
                            ? Border.all(
                                color: colors.accent,
                                width: AppStroke.selectStroke,
                              )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$day',
                            style: AppType.monoBase(
                              color: textColor,
                              fontWeight: isSelected || isToday
                                  ? AppType.wMedium
                                  : AppType.wRegular,
                            ),
                          ),
                          if (isToday && !isSelected)
                            Container(
                              width: 12,
                              height: 2,
                              margin: const EdgeInsets.only(top: 2),
                              color: colors.accent,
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
