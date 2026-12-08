import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ExpertScheduleWeekStrip extends StatelessWidget {
  final DateTime monday;
  final DateTime selectedDate;
  final DateTime today;
  final bool Function(DateTime day) hasWorkshopOnDay;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onPreviousWeek;
  final VoidCallback onNextWeek;
  final VoidCallback onGoToToday;

  const ExpertScheduleWeekStrip({
    super.key,
    required this.monday,
    required this.selectedDate,
    required this.today,
    required this.hasWorkshopOnDay,
    required this.onSelectDate,
    required this.onPreviousWeek,
    required this.onNextWeek,
    required this.onGoToToday,
  });

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _monthName(BuildContext context, int month) => [
    context.tr('Tháng 1', 'January'),
    context.tr('Tháng 2', 'February'),
    context.tr('Tháng 3', 'March'),
    context.tr('Tháng 4', 'April'),
    context.tr('Tháng 5', 'May'),
    context.tr('Tháng 6', 'June'),
    context.tr('Tháng 7', 'July'),
    context.tr('Tháng 8', 'August'),
    context.tr('Tháng 9', 'September'),
    context.tr('Tháng 10', 'October'),
    context.tr('Tháng 11', 'November'),
    context.tr('Tháng 12', 'December'),
  ][month - 1];

  @override
  Widget build(BuildContext context) {
    final days = [
      context.tr('T2', 'Mon'),
      context.tr('T3', 'Tue'),
      context.tr('T4', 'Wed'),
      context.tr('T5', 'Thu'),
      context.tr('T6', 'Fri'),
      context.tr('T7', 'Sat'),
      context.tr('CN', 'Sun'),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_monthName(context, monday.month)} ${monday.year}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onPreviousWeek,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onNextWeek,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: context.tr('Về hôm nay', 'Go to today'),
              onPressed: onGoToToday,
              icon: const Icon(Icons.today_rounded),
            ),
          ],
        ),
        Row(
          children: List.generate(7, (i) {
            final d = monday.add(Duration(days: i));
            final selected = _sameDay(d, selectedDate);
            final has = hasWorkshopOnDay(d);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onSelectDate(d),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.expertPrimary
                          : context.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _sameDay(d, today) && !selected
                            ? AppColors.expertPrimary
                            : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          days[i],
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : context.textSecColor,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '${d.day}',
                          style: TextStyle(
                            color: selected ? Colors.white : context.textColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: has
                                ? (selected
                                      ? Colors.white
                                      : AppColors.expertPrimary)
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
