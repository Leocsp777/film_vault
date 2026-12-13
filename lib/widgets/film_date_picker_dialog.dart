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
    final initialOffset = (initialRow * 50.0) - 80.0;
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
        final offset = (row * 50.0) - 80.0;
        final max = _yearScrollController.position.maxScrollExtent;
        _yearScrollController.jumpTo(offset.clamp(0.0, max));
      }
    });
  }

  void _goToPreviousMonth() {
    setState(() {
      _displayedMonth = DateTime(_displayedMonth.year, _displayedMonth.month - 1, 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _displayedMonth = DateTime(_displayedMonth.year, _displayedMonth.month + 1, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final weekdayStr = _weekdays[_selectedDate.weekday - 1];
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < AppLayout.compactDialogBreakpoint;

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: BorderSide(color: colors.border),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? AppSpacing.lg : AppSpacing.xxl,
        vertical: AppSpacing.xxl,
      ),
      clipBehavior: Clip.antiAlias,
      child: isCompact
          ? ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildCompactHeader(colors, weekdayStr),
                    Divider(height: 1, color: colors.border),
                    _buildCalendarPanel(colors, width: null),
                  ],
                ),
              ),
            )
          : IntrinsicHeight(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 左侧日期预览栏（桌面宽屏双栏）
                  Container(
                    width: 168,
                    color: colors.surfaceVariant,
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '选择日期',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          '${_selectedDate.year}年',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${_selectedDate.month}月${_selectedDate.day}日',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                              letterSpacing: 0.3,
                            ),
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          weekdayStr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: colors.accentText,
                          ),
                        ),
                        const Spacer(),
                        Icon(Icons.edit_calendar_outlined, size: 20, color: colors.textMuted),
                      ],
                    ),
                  ),

                  // 中间分割线
                  VerticalDivider(width: 1, color: colors.border),

                  // 右侧日历面板与操作按钮
                  _buildCalendarPanel(colors, width: 336),
                ],
              ),
            ),
    );
  }

  Widget _buildCompactHeader(AppColors colors, String weekdayStr) {
    return Container(
      color: colors.surfaceVariant,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择日期',
            style: TextStyle(
              fontSize: 12,
              color: colors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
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
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                weekdayStr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: colors.accentText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarPanel(AppColors colors, {double? width}) {
    return Container(
      width: width,
      color: colors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部导航栏 (年月下拉切换与快捷翻月)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    if (_mode == _PickerMode.day) {
                      _switchToYearMode();
                    } else if (_mode == _PickerMode.year) {
                      setState(() => _mode = _PickerMode.day);
                    } else {
                      _switchToYearMode();
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _mode == _PickerMode.year
                              ? '${_displayedMonth.year}年'
                              : _mode == _PickerMode.month
                                  ? '${_displayedMonth.year}年 选择月份'
                                  : '${_displayedMonth.year}年${_displayedMonth.month}月',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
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
                const Spacer(),
                if (_mode == _PickerMode.day) ...[
                  IconButton(
                    icon: Icon(Icons.chevron_left, color: colors.textSecondary, size: 22),
                    tooltip: '上一月',
                    onPressed: _goToPreviousMonth,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: AppLayout.minTouchTarget,
                      minHeight: AppLayout.minTouchTarget,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_right, color: colors.textSecondary, size: 22),
                    tooltip: '下一月',
                    onPressed: _goToNextMonth,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: AppLayout.minTouchTarget,
                      minHeight: AppLayout.minTouchTarget,
                    ),
                  ),
                ] else if (_mode == _PickerMode.month) ...[
                  TextButton.icon(
                    onPressed: _switchToYearMode,
                    icon: Icon(Icons.arrow_back, size: 14, color: colors.accentText),
                    label: Text('重选年份', style: TextStyle(color: colors.accentText, fontSize: 12)),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                  ),
                ],
              ],
            ),
          ),

          Divider(color: colors.border, height: 1),

          // 内容主体区域（固定高度 260px，切换模式丝滑平稳）
          SizedBox(
            height: 260,
            child: _buildBody(),
          ),

          Divider(color: colors.border, height: 1),

          // 底部操作按钮：取消采用次级样式，确定采用实心琥珀金主按钮拉开主次层级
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
                    minimumSize: const Size(64, AppLayout.minTouchTarget),
                    foregroundColor: colors.textSecondary,
                  ),
                  child: Text(
                    '取消',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: AppFontSize.body,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_selectedDate),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.amberGold,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(84, AppLayout.minTouchTarget),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.sm,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.mdAll,
                    ),
                  ),
                  child: const Text(
                    '确定',
                    style: TextStyle(
                      fontSize: AppFontSize.section,
                      fontWeight: FontWeight.bold,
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

  Widget _buildBody() {
    switch (_mode) {
      case _PickerMode.year:
        return _buildYearGrid();
      case _PickerMode.month:
        return _buildMonthGrid();
      case _PickerMode.day:
        return _buildDayGrid();
    }
  }

  /// 1. 年份选择视图（点击年份直接跳转到月份选择）
  Widget _buildYearGrid() {
    final colors = AppTheme.of(context);
    final yearCount = widget.lastDate.year - widget.firstDate.year + 1;

    return Scrollbar(
      controller: _yearScrollController,
      child: GridView.builder(
        controller: _yearScrollController,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
        ),
        itemCount: yearCount,
        itemBuilder: (context, index) {
          final year = widget.firstDate.year + index;
          final isSelected = year == _displayedMonth.year;

          return InkWell(
            onTap: () {
              setState(() {
                _displayedMonth = DateTime(year, _displayedMonth.month, 1);
                // 选定年份后，直接跳转至月份选择！
                _mode = _PickerMode.month;
              });
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.amberGold : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: isSelected ? null : Border.all(color: colors.border.withValues(alpha: 0.4)),
              ),
              child: Text(
                '$year年',
                style: TextStyle(
                  color: isSelected ? Colors.black : colors.textPrimary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 2. 月份选择视图（点击月份直接跳转到具体日）
  Widget _buildMonthGrid() {
    final colors = AppTheme.of(context);
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.1,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        final month = index + 1;
        final isSelected = _displayedMonth.year == _selectedDate.year && month == _selectedDate.month;

        return InkWell(
          onTap: () {
            setState(() {
              _displayedMonth = DateTime(_displayedMonth.year, month, 1);
              // 同步更新选中日期，若原日期的日超出目标月总天数则取月末
              final maxDay = DateTime(_displayedMonth.year, month + 1, 0).day;
              final safeDay = _selectedDate.day.clamp(1, maxDay);
              _selectedDate = DateTime(_displayedMonth.year, month, safeDay);
              // 选定月份后，直接跳转至具体日选择！
              _mode = _PickerMode.day;
            });
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.amberGold : colors.surfaceVariant,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? AppTheme.amberGold : colors.border,
              ),
            ),
            child: Text(
              '$month月',
              style: TextStyle(
                color: isSelected ? Colors.black : colors.textPrimary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        );
      },
    );
  }

  /// 3. 具体日选择视图 (日历星期与天数)
  Widget _buildDayGrid() {
    final colors = AppTheme.of(context);
    final firstWeekday = DateTime(_displayedMonth.year, _displayedMonth.month, 1).weekday; // 1 = 周一, 7 = 周日
    final leadingEmptySlots = firstWeekday - 1;
    final daysInMonth = DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final totalSlots = leadingEmptySlots + daysInMonth;

    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        children: [
          // 星期表头
          Row(
            children: _weekdayHeaders.map((header) {
              return Expanded(
                child: Center(
                  child: Text(
                    header,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: colors.textMuted,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          // 天数矩阵
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 1.15,
              ),
              itemCount: totalSlots,
              itemBuilder: (context, index) {
                if (index < leadingEmptySlots) {
                  return const SizedBox.shrink();
                }

                final day = index - leadingEmptySlots + 1;
                final date = DateTime(_displayedMonth.year, _displayedMonth.month, day);
                final isSelected = date.year == _selectedDate.year &&
                    date.month == _selectedDate.month &&
                    date.day == _selectedDate.day;
                final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
                final isOutOfRange = date.isBefore(widget.firstDate) || date.isAfter(widget.lastDate);

                return InkWell(
                  onTap: isOutOfRange
                      ? null
                      : () {
                          setState(() {
                            _selectedDate = date;
                          });
                        },
                  borderRadius: BorderRadius.circular(16),
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? AppTheme.amberGold : Colors.transparent,
                        shape: BoxShape.circle,
                        border: isToday && !isSelected
                            ? Border.all(color: AppTheme.amberGold, width: 1.2)
                            : null,
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          color: isOutOfRange
                              ? colors.textMuted.withValues(alpha: 0.3)
                              : isSelected
                                  ? Colors.black
                                  : colors.textPrimary,
                          fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.normal,
                          fontSize: 13,
                        ),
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
