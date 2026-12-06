import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';

class ScheduleHelpers {
  static List<String> get months => isAppEnglish
      ? const [
          'January',
          'February',
          'March',
          'April',
          'May',
          'June',
          'July',
          'August',
          'September',
          'October',
          'November',
          'December',
        ]
      : const [
          'Tháng 1',
          'Tháng 2',
          'Tháng 3',
          'Tháng 4',
          'Tháng 5',
          'Tháng 6',
          'Tháng 7',
          'Tháng 8',
          'Tháng 9',
          'Tháng 10',
          'Tháng 11',
          'Tháng 12',
        ];

  static DateTime? parseBookingDate(String rawDate) {
    final clean = rawDate.trim().split('T').first;
    final parts = clean.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && y >= 1900 && m != null && d != null) {
        return DateTime(y, m, d);
      }
      if (y != null && y < 1900) return null;
    }
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null || parsed.year < 1900) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// Trả về ngày đặt theo múi giờ local (quy đổi từ bookingDate + startTime UTC của BE).
  static DateTime? bookingLocalDate(BookingResponseDTO booking) {
    final localStart = booking.localStartAt;
    if (localStart != null && localStart.year >= 1900) {
      return DateTime(localStart.year, localStart.month, localStart.day);
    }
    return parseBookingDate(booking.bookingDate);
  }

  /// Trả về tất cả các ngày local của đơn đặt (bao gồm tất cả chặng của gói combo nhiều bước).
  static List<DateTime> bookingLocalDates(BookingResponseDTO booking) {
    final dates = <DateTime>[];
    final bookingStatusUpper = booking.status.toUpperCase();
    for (final seg in booking.segments) {
      final segStatusUpper = seg.status.toUpperCase();
      if (bookingStatusUpper != 'CANCELLED' &&
          bookingStatusUpper != 'NO_SHOW' &&
          (segStatusUpper == 'CANCELLED' || segStatusUpper == 'NO_SHOW')) {
        continue;
      }
      final start = seg.startAt == null
          ? null
          : TimezoneUtils.vietnamTime(seg.startAt!);
      if (start != null && start.year >= 1900) {
        final day = DateTime(start.year, start.month, start.day);
        if (!dates.any((d) => isSameDay(d, day))) {
          dates.add(day);
        }
      }
    }
    if (dates.isNotEmpty) return dates;
    final single = bookingLocalDate(booking);
    return single != null ? [single] : const [];
  }

  static bool isSameDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String formatTimeSlot(BookingResponseDTO booking) {
    final localRange = booking.localTimeRange;
    if (localRange != null) {
      final start =
          '${localRange.start.hour.toString().padLeft(2, '0')}:${localRange.start.minute.toString().padLeft(2, '0')}';
      final end =
          '${localRange.end.hour.toString().padLeft(2, '0')}:${localRange.end.minute.toString().padLeft(2, '0')}';
      final diffMinutes =
          localRange.end.difference(localRange.start).inMinutes;
      if (diffMinutes > 0) {
        return '$start - $end (${TimezoneUtils.formatDurationLabel(diffMinutes)})';
      }
      return '$start - $end';
    }

    String trimSec(String t) {
      final parts = t.split(':');
      if (parts.length >= 2) return '${parts[0]}:${parts[1]}';
      return t;
    }

    final start = trimSec(booking.startTime);
    final end = trimSec(booking.endTime);

    final startParts = booking.startTime.split(':');
    final endParts = booking.endTime.split(':');
    if (startParts.length >= 2 && endParts.length >= 2) {
      final startHour = int.tryParse(startParts[0]) ?? 0;
      final startMin = int.tryParse(startParts[1]) ?? 0;
      final endHour = int.tryParse(endParts[0]) ?? 0;
      final endMin = int.tryParse(endParts[1]) ?? 0;

      final diffMinutes = (endHour * 60 + endMin) - (startHour * 60 + startMin);
      if (diffMinutes > 0) {
        return '$start - $end (${TimezoneUtils.formatDurationLabel(diffMinutes)})';
      }
    }
    return '$start - $end';
  }

  static String formatBookingDateDisplay(BookingResponseDTO booking) {
    final dt = bookingLocalDate(booking);
    if (dt == null) return booking.bookingDate;
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  static String formatDateDisplay(String rawDate) {
    final dt = parseBookingDate(rawDate);
    if (dt == null) return rawDate;
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  static String formatCurrency(num amount) {
    final intVal = amount.round().toString();
    final formatted = intVal.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return '$formattedđ';
  }

  static String statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return appTr('Đã xác nhận', 'Confirmed');
      case 'IN_PROGRESS':
        return appTr('Đang diễn ra', 'In progress');
      case 'AWAITING_DEPOSIT':
        return appTr('Chờ đặt cọc', 'Awaiting deposit');
      case 'PENDING':
        return appTr('Chờ xác nhận', 'Pending');
      case 'COMPLETED':
        return appTr('Đã hoàn thành', 'Completed');
      case 'CANCELLED':
        return appTr('Đã hủy', 'Cancelled');
      case 'NO_SHOW':
        return appTr('Vắng mặt (No-show)', 'No-show');
      default:
        return status;
    }
  }

  static Color statusBgColor(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
      case 'COMPLETED':
        return Colors.green.shade50;
      case 'IN_PROGRESS':
        return Colors.blue.shade50;
      case 'CANCELLED':
        return Colors.red.shade50;
      case 'NO_SHOW':
        return Colors.deepOrange.shade50;
      case 'AWAITING_DEPOSIT':
      case 'PENDING':
      default:
        return AppColors.primary.withValues(alpha: 0.12);
    }
  }

  static Color statusTextColor(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
      case 'COMPLETED':
        return Colors.green.shade700;
      case 'IN_PROGRESS':
        return Colors.blue.shade700;
      case 'CANCELLED':
        return Colors.red.shade700;
      case 'NO_SHOW':
        return Colors.deepOrange.shade700;
      case 'AWAITING_DEPOSIT':
      case 'PENDING':
      default:
        return AppColors.primary;
    }
  }

  static bool canCancelBooking(BookingResponseDTO booking) {
    final s = booking.status.toUpperCase();
    final session = booking.sessionStatus.toUpperCase();
    if (booking.checkInAt != null ||
        s == 'IN_PROGRESS' ||
        session == 'IN_PROGRESS' ||
        session == 'COMPLETED') {
      return false;
    }
    if (s != 'AWAITING_DEPOSIT' && s != 'CONFIRMED') return false;
    final localStart = booking.localStartAt;
    if (localStart != null && !localStart.isAfter(DateTime.now())) {
      return false;
    }
    return true;
  }

  static bool canReviewBooking(BookingResponseDTO booking) {
    final s = booking.status.toUpperCase();
    if (s != 'CONFIRMED' && s != 'COMPLETED') return false;
    final dep = booking.depositStatus.toUpperCase();
    if (dep.isNotEmpty && dep != 'SUCCESS' && dep != 'NOT_REQUIRED') {
      return false;
    }
    if (s == 'COMPLETED' || booking.sessionStatus.toUpperCase() == 'COMPLETED') {
      return true;
    }
    final nowUtc = DateTime.now().toUtc();
    if (booking.segments.isNotEmpty) {
      final activeSegments = booking.segments.where(
        (seg) =>
            seg.status.toUpperCase() != 'CANCELLED' &&
            seg.status.toUpperCase() != 'NO_SHOW',
      );
      if (activeSegments.isEmpty) return false;
      return activeSegments.every(
        (seg) => seg.endAt != null && !seg.endAt!.toUtc().isAfter(nowUtc),
      );
    }
    final localEnd = booking.localEndAt;
    return localEnd != null && !localEnd.isAfter(DateTime.now());
  }

  static String resolveSpaceImage(
    BookingResponseDTO booking,
    Map<String, String> spaceImageMap,
  ) {
    final key = booking.spaceId.toLowerCase();
    final mapped = spaceImageMap[key];
    if (mapped != null && mapped.isNotEmpty) {
      return mapped;
    }
    final isDarkroom = booking.spaceName.toLowerCase().contains('darkroom') ||
        booking.spaceName.toLowerCase().contains('phòng tối');
    return isDarkroom
        ? 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80'
        : 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';
  }

  static String resolveSpaceType(
    BookingResponseDTO booking,
    Map<String, String> spaceTypeMap,
  ) {
    for (final seg in booking.segments) {
      if (seg.resourceId.toLowerCase() == booking.spaceId.toLowerCase()) {
        final t = seg.resourceType.trim().toUpperCase();
        if (t == 'STUDIO' || t == 'DARKROOM') return t;
      }
    }
    if (booking.segments.isNotEmpty) {
      final t = booking.segments.first.resourceType.trim().toUpperCase();
      if (t == 'STUDIO' || t == 'DARKROOM') return t;
    }
    final mapped = spaceTypeMap[booking.spaceId.toLowerCase()];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    final lowerName = booking.spaceName.toLowerCase();
    if (lowerName.contains('darkroom') || lowerName.contains('phòng tối')) {
      return 'DARKROOM';
    }
    return 'STUDIO';
  }
}
