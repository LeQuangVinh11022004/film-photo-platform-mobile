import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';

class BookingFlowDateTimeStep extends StatelessWidget {
  final DateTime selectedDate;
  final List<Map<String, dynamic>> slots;
  final int selectedTimeSlotIndex;
  final Future<void> Function() onRefresh;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<int> onSlotSelected;

  // Chế độ Đặt linh hoạt theo giờ (Hourly Booking — Backend v10)
  final bool isHourlyMode;
  final bool showModeToggle;
  final List<HourlyAvailabilityWindowDTO> hourlyWindows;
  final int selectedHourlyWindowIndex;
  final DateTime? selectedHourlyStartUtc;
  final DateTime? selectedHourlyEndUtc;
  final HourlySpaceQuoteDTO? hourlyQuote;
  final String? hourlyQuoteError;
  final bool isLoadingHourly;
  final bool isQuotingHourly;
  final ValueChanged<bool>? onBookingModeChanged;
  final ValueChanged<int>? onHourlyWindowSelected;
  final void Function(DateTime startUtc, DateTime endUtc)? onHourlyRangeChanged;

  const BookingFlowDateTimeStep({
    super.key,
    required this.selectedDate,
    required this.slots,
    required this.selectedTimeSlotIndex,
    required this.onRefresh,
    required this.onDateSelected,
    required this.onSlotSelected,
    this.isHourlyMode = false,
    this.showModeToggle = false,
    this.hourlyWindows = const [],
    this.selectedHourlyWindowIndex = 0,
    this.selectedHourlyStartUtc,
    this.selectedHourlyEndUtc,
    this.hourlyQuote,
    this.hourlyQuoteError,
    this.isLoadingHourly = false,
    this.isQuotingHourly = false,
    this.onBookingModeChanged,
    this.onHourlyWindowSelected,
    this.onHourlyRangeChanged,
  });

  List<DateTime> _generateStepTimes(
    DateTime fromUtc,
    DateTime toUtc, {
    int stepMinutes = 30,
  }) {
    final points = <DateTime>[];
    var cursor = fromUtc;
    while (!cursor.isAfter(toUtc)) {
      points.add(cursor);
      cursor = cursor.add(Duration(minutes: stepMinutes));
    }
    if (points.isEmpty || points.last != toUtc) {
      if (toUtc.difference(fromUtc).inMinutes % 1 == 0 &&
          (points.isEmpty || points.last.isBefore(toUtc))) {
        points.add(toUtc);
      }
    }
    return points;
  }

  String _fmtHm(DateTime utc) =>
      DateFormat('HH:mm').format(TimezoneUtils.vietnamTime(utc));

  String _fmtVnd(double amount) =>
      NumberFormat.currency(locale: 'vi', symbol: 'đ').format(amount);

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            context.tr('Thời gian đặt chỗ', 'Booking Date & Time'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1),
          const SizedBox(height: 24),
          Text(
            context.tr('Chọn Ngày', 'Select Date'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2024),
                lastDate:
                    TimezoneUtils.vietnamNow().add(const Duration(days: 365 * 3)),
                builder: (pickerContext, child) {
                  final isDark = context.isDark;
                  return Theme(
                    data: Theme.of(pickerContext).copyWith(
                      colorScheme: isDark
                          ? ColorScheme.dark(
                              primary: AppColors.primary,
                              onPrimary: Colors.white,
                              surface: context.cardColor,
                              onSurface: context.textColor,
                            )
                          : const ColorScheme.light(
                              primary: AppColors.primary,
                              onPrimary: Colors.white,
                              surface: AppColors.cardBg,
                              onSurface: AppColors.textPrimary,
                            ),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                onDateSelected(picked);
              }
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: context.inputColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ).animate().fadeIn(delay: 100.ms),
          if (showModeToggle && onBookingModeChanged != null) ...[
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.inputColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTabButton(
                      label: context.tr('Theo ca có sẵn', 'Fixed Slots'),
                      icon: Icons.view_agenda_outlined,
                      selected: !isHourlyMode,
                      onTap: () => onBookingModeChanged!(false),
                    ),
                  ),
                  Expanded(
                    child: _ModeTabButton(
                      label: context.tr('Theo giờ linh hoạt', 'Flexible Hourly'),
                      icon: Icons.schedule_rounded,
                      selected: isHourlyMode,
                      onTap: () => onBookingModeChanged!(true),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (!isHourlyMode) ...[
            Text(
              context.tr('Chọn Khung Giờ', 'Select Time Slot'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 12),
            if (slots.isEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.borderColor),
                ),
                child: Center(
                  child: Text(
                    context.tr(
                      'Không có khung giờ trống cho ngày này',
                      'No available time slots for this date',
                    ),
                    style: TextStyle(
                      color: context.textSecColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 200.ms)
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: List.generate(slots.length, (index) {
                  final slot = slots[index];
                  final isSelected = selectedTimeSlotIndex == index;
                  return GestureDetector(
                    onTap: () => onSlotSelected(index),
                    child: AnimatedContainer(
                      duration: 200.ms,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isSelected ? AppColors.primary : context.cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : context.borderColor,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [],
                      ),
                      child: Text(
                        '${slot['slot']} (${slot['durationLabel'] ?? '${slot['hours']}h'})',
                        style: TextStyle(
                          color: isSelected ? Colors.white : context.textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }),
              ).animate().fadeIn(delay: 200.ms),
          ] else
            _buildHourlyBookingSection(context),
        ],
      ),
    );
  }

  Widget _buildHourlyBookingSection(BuildContext context) {
    if (isLoadingHourly) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (hourlyWindows.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        width: double.infinity,
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.borderColor),
        ),
        child: Center(
          child: Text(
            context.tr(
              'Không có dải giờ mở đặt linh hoạt cho ngày này',
              'No flexible hourly windows available for this date',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.textSecColor,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    final safeWinIdx = selectedHourlyWindowIndex < hourlyWindows.length
        ? selectedHourlyWindowIndex
        : 0;
    final activeWin = hourlyWindows[safeWinIdx];
    final minDuration = Duration(hours: activeWin.minBookingHours);
    final latestStart = activeWin.endAt.subtract(minDuration);
    final startOptions = _generateStepTimes(activeWin.startAt, latestStart);

    final currentStart = (selectedHourlyStartUtc != null &&
            !selectedHourlyStartUtc!.isBefore(activeWin.startAt) &&
            !selectedHourlyStartUtc!.isAfter(latestStart))
        ? selectedHourlyStartUtc!
        : startOptions.first;

    final earliestEnd = currentStart.add(minDuration);
    final endOptions = _generateStepTimes(earliestEnd, activeWin.endAt);
    final currentEnd = (selectedHourlyEndUtc != null &&
            !selectedHourlyEndUtc!.isBefore(earliestEnd) &&
            !selectedHourlyEndUtc!.isAfter(activeWin.endAt))
        ? selectedHourlyEndUtc!
        : endOptions.first;

    final selectedMinutes = currentEnd.difference(currentStart).inMinutes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'Dải giờ trống khả dụng',
            'Available open windows',
          ),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: context.textColor,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: List.generate(hourlyWindows.length, (i) {
            final w = hourlyWindows[i];
            final selected = i == safeWinIdx;
            return ChoiceChip(
              label: Text(
                '${_fmtHm(w.startAt)} - ${_fmtHm(w.endAt)} '
                '(${context.tr('tối thiểu ${w.minBookingHours}h', 'min ${w.minBookingHours}h')})',
              ),
              selected: selected,
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
                color: selected ? Colors.white : context.textColor,
              ),
              onSelected: (_) => onHourlyWindowSelected?.call(i),
            );
          }),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Giờ bắt đầu', 'Start time'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<DateTime>(
                    initialValue: startOptions.contains(currentStart)
                        ? currentStart
                        : startOptions.first,
                    dropdownColor: context.cardColor,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: context.inputColor,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: startOptions
                        .map(
                          (dt) => DropdownMenuItem<DateTime>(
                            value: dt,
                            child: Text(_fmtHm(dt)),
                          ),
                        )
                        .toList(),
                    onChanged: (pickedStart) {
                      if (pickedStart == null) return;
                      final minEnd = pickedStart.add(minDuration);
                      final nextEnd = currentEnd.isBefore(minEnd)
                          ? minEnd
                          : (currentEnd.isAfter(activeWin.endAt)
                              ? activeWin.endAt
                              : currentEnd);
                      onHourlyRangeChanged?.call(pickedStart, nextEnd);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Giờ kết thúc', 'End time'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<DateTime>(
                    initialValue: endOptions.contains(currentEnd)
                        ? currentEnd
                        : endOptions.first,
                    dropdownColor: context.cardColor,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: context.inputColor,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: endOptions
                        .map(
                          (dt) => DropdownMenuItem<DateTime>(
                            value: dt,
                            child: Text(_fmtHm(dt)),
                          ),
                        )
                        .toList(),
                    onChanged: (pickedEnd) {
                      if (pickedEnd == null) return;
                      onHourlyRangeChanged?.call(currentStart, pickedEnd);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.borderColor),
          ),
          child: isQuotingHourly
              ? Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      context.tr(
                        'Đang tính báo giá theo khung giờ...',
                        'Calculating live hourly quote...',
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: context.textSecColor,
                      ),
                    ),
                  ],
                )
              : hourlyQuoteError != null
                  ? Text(
                      hourlyQuoteError!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.tr('Thời lượng thuê:', 'Duration:'),
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textSecColor,
                              ),
                            ),
                            Text(
                              TimezoneUtils.formatDurationLabel(
                                selectedMinutes,
                              ),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: context.textColor,
                              ),
                            ),
                          ],
                        ),
                        if (hourlyQuote != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.tr(
                                  'Giá phòng tạm tính:',
                                  'Estimated room fee:',
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.textSecColor,
                                ),
                              ),
                              Text(
                                _fmtVnd(hourlyQuote!.estimatedRoomTotal),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.tr(
                                  'Đặt cọc phòng (30%):',
                                  'Room deposit (30%):',
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.textSecColor,
                                ),
                              ),
                              Text(
                                _fmtVnd(hourlyQuote!.estimatedRoomDeposit),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.textColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 180.ms,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : context.textSecColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : context.textSecColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
