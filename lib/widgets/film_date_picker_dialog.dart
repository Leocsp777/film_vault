import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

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

  static const List<String> _weekdays = [
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
  }

  @override
  Widget build(BuildContext context) {
    final weekdayStr = _weekdays[_selectedDate.weekday - 1];

    return Dialog(
      backgroundColor: AppTheme.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.darkBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左侧日期预览栏（月日第一行，周几第二行，第一行字号稍大）
            Container(
              width: 150,
              color: const Color(0xFF18181C),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '选择日期',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // 第一行：月日（字号稍大）
                  Text(
                    '${_selectedDate.month}月${_selectedDate.day}日',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // 第二行：周几
                  Text(
                    weekdayStr,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.edit_calendar_outlined, size: 20, color: AppTheme.textMuted),
                ],
              ),
            ),

            // 中间分割线
            const VerticalDivider(width: 1, color: AppTheme.darkBorder),

            // 右侧日历面板与操作按钮
            Container(
              width: 330,
              color: AppTheme.darkSurface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Theme(
                    data: AppTheme.darkTheme.copyWith(
                      colorScheme: const ColorScheme.dark(
                        primary: AppTheme.amberGold,
                        onPrimary: Colors.black,
                        surface: AppTheme.darkSurface,
                        onSurface: AppTheme.textPrimary,
                      ),
                      datePickerTheme: DatePickerThemeData(
                        headerBackgroundColor: Colors.transparent,
                        headerForegroundColor: AppTheme.textPrimary,
                        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.black;
                          }
                          return AppTheme.textPrimary;
                        }),
                        todayBorder: const BorderSide(color: AppTheme.amberGold, width: 1.2),
                      ),
                    ),
                    child: CalendarDatePicker(
                      initialDate: _selectedDate,
                      firstDate: widget.firstDate,
                      lastDate: widget.lastDate,
                      onDateChanged: (newDate) {
                        setState(() {
                          _selectedDate = newDate;
                        });
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 16, bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('取消', style: TextStyle(color: AppTheme.amberGold)),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(_selectedDate),
                          child: const Text(
                            '确定',
                            style: TextStyle(
                              color: AppTheme.amberGold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
