import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Timezone conversion utilities for availability slots and booking schedules.
///
/// The backend stores `availableDate`/`bookingDate` + `startTime`/`endTime` as UTC
/// and compares `segments[].startAt`/`endAt` against `DateTime.UtcNow`.
/// The UI uses Vietnam time (Asia/Ho_Chi_Minh), independently of the device.
class TimezoneUtils {
  TimezoneUtils._();

  static final tz.Location _vietnam = _loadVietnam();

  static tz.Location _loadVietnam() {
    tz_data.initializeTimeZones();
    return tz.getLocation('Asia/Ho_Chi_Minh');
  }

  static DateTime vietnamTime(DateTime instant) =>
      tz.TZDateTime.from(instant, _vietnam);

  static DateTime vietnamNow() => tz.TZDateTime.now(_vietnam);

  static DateTime vietnamDateTime(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
  ]) => tz.TZDateTime(_vietnam, year, month, day, hour, minute, second);

  static String _pad2(int value) => value.toString().padLeft(2, '0');

  static ({int year, int month, int day})? _parseDateParts(String date) {
    final clean = date.trim().split('T').first;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(clean);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    if (year < 1900) return null;
    return (
      year: year,
      month: int.parse(match.group(2)!),
      day: int.parse(match.group(3)!),
    );
  }

  static ({int hour, int minute, int second, bool hasSeconds})? _parseTimeParts(
    String time,
  ) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?').firstMatch(
      time.trim(),
    );
    if (match == null) return null;
    return (
      hour: int.parse(match.group(1)!),
      minute: int.parse(match.group(2)!),
      second: match.group(3) != null ? int.parse(match.group(3)!) : 0,
      hasSeconds: match.group(3) != null,
    );
  }

  static String _formatDate(int year, int month, int day) =>
      '$year-${_pad2(month)}-${_pad2(day)}';

  static String _formatTime(
    int hour,
    int minute,
    int second, {
    required bool includeSeconds,
  }) =>
      includeSeconds
          ? '${_pad2(hour)}:${_pad2(minute)}:${_pad2(second)}'
          : '${_pad2(hour)}:${_pad2(minute)}';

  static String formatUtcDate(DateTime date) {
    final utc = date.toUtc();
    return _formatDate(utc.year, utc.month, utc.day);
  }

  static String formatLocalDate(DateTime date) {
    final local = vietnamTime(date);
    return _formatDate(local.year, local.month, local.day);
  }

  /// Parses an ISO-8601 timestamp as UTC.
  /// If no explicit timezone suffix (`Z` or `±HH:mm`) is present, treats it as UTC.
  static DateTime? parseUtcIsoDate(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final hasZone = RegExp(r'([zZ]|[+-]\d{2}:?\d{2})$').hasMatch(trimmed);
    final parsed = DateTime.tryParse(hasZone ? trimmed : '${trimmed}Z');
    return parsed?.toUtc();
  }

  static ({String date, String time, String timeWithSeconds})?
      utcIsoToLocalParts(String value) {
    final parsed = parseUtcIsoDate(value);
    if (parsed == null) return null;
    final local = vietnamTime(parsed);
    return (
      date: formatLocalDate(local),
      time: _formatTime(
        local.hour,
        local.minute,
        local.second,
        includeSeconds: false,
      ),
      timeWithSeconds: _formatTime(
        local.hour,
        local.minute,
        local.second,
        includeSeconds: true,
      ),
    );
  }

  static String formatUtcIsoWindowLocal(String startAt, String endAt) {
    final start = utcIsoToLocalParts(startAt);
    final end = utcIsoToLocalParts(endAt);
    if (start == null || end == null) return '$startAt – $endAt';
    return start.date == end.date
        ? '${start.date} · ${start.time} – ${end.time}'
        : '${start.date} ${start.time} – ${end.date} ${end.time}';
  }

  static String formatUtcDateTimeWindowLocal(DateTime startAt, DateTime endAt) {
    final localStart = vietnamTime(startAt);
    final localEnd = vietnamTime(endAt);
    final startDate = formatLocalDate(localStart);
    final endDate = formatLocalDate(localEnd);
    final startTime = _formatTime(
      localStart.hour,
      localStart.minute,
      localStart.second,
      includeSeconds: false,
    );
    final endTime = _formatTime(
      localEnd.hour,
      localEnd.minute,
      localEnd.second,
      includeSeconds: false,
    );
    return startDate == endDate
        ? '$startDate · $startTime – $endTime'
        : '$startDate $startTime – $endDate $endTime';
  }

  /// Combines a UTC `date` (`YYYY-MM-DD`) and UTC `startTime`/`endTime` (`HH:mm(:ss)?`)
  /// into exact UTC [DateTime] bounds.
  static ({DateTime start, DateTime end})? utcSlotToUtcRange(
    String date,
    String startTime,
    String endTime,
  ) {
    final d = _parseDateParts(date);
    final s = _parseTimeParts(startTime);
    final e = _parseTimeParts(endTime);
    if (d == null || s == null || e == null) return null;

    final startUtc = DateTime.utc(
      d.year,
      d.month,
      d.day,
      s.hour,
      s.minute,
      s.second,
    );
    var endUtc = DateTime.utc(
      d.year,
      d.month,
      d.day,
      e.hour,
      e.minute,
      e.second,
    );
    if (endUtc.isBefore(startUtc)) {
      endUtc = endUtc.add(const Duration(days: 1));
    }
    return (start: startUtc, end: endUtc);
  }

  /// Converts a UTC slot into Vietnam-time [DateTime] bounds for UI rendering.
  static ({DateTime start, DateTime end})? utcSlotToLocalRange(
    String date,
    String startTime,
    String endTime,
  ) {
    final utcRange = utcSlotToUtcRange(date, startTime, endTime);
    if (utcRange == null) return null;
    return (
      start: vietnamTime(utcRange.start),
      end: vietnamTime(utcRange.end),
    );
  }

  /// Converts a UTC date and time range into Vietnam-time string parts.
  static ({String date, String startTime, String endTime}) utcSlotToLocal(
    String date,
    String startTime,
    String endTime,
  ) {
    final s = _parseTimeParts(startTime);
    final e = _parseTimeParts(endTime);
    final localRange = utcSlotToLocalRange(date, startTime, endTime);
    if (s == null || e == null || localRange == null) {
      return (date: date, startTime: startTime, endTime: endTime);
    }

    final localStart = localRange.start;
    final localEnd = localRange.end;
    return (
      date: formatLocalDate(localStart),
      startTime: _formatTime(
        localStart.hour,
        localStart.minute,
        localStart.second,
        includeSeconds: s.hasSeconds,
      ),
      endTime: _formatTime(
        localEnd.hour,
        localEnd.minute,
        localEnd.second,
        includeSeconds: e.hasSeconds,
      ),
    );
  }

  /// Converts a Vietnam date and time range into UTC for the backend.
  /// Throws a [FormatException] if the converted range crosses UTC midnight on
  /// a single-date API.
  static ({String date, String startTime, String endTime}) localSlotToUtc(
    String date,
    String startTime,
    String endTime,
  ) {
    final d = _parseDateParts(date);
    final s = _parseTimeParts(startTime);
    final e = _parseTimeParts(endTime);
    if (d == null || s == null || e == null) {
      return (date: date, startTime: startTime, endTime: endTime);
    }

    final startLocal = vietnamDateTime(
      d.year,
      d.month,
      d.day,
      s.hour,
      s.minute,
      s.second,
    );
    var endLocal = vietnamDateTime(
      d.year,
      d.month,
      d.day,
      e.hour,
      e.minute,
      e.second,
    );
    if (!endLocal.isAfter(startLocal)) {
      endLocal = endLocal.add(const Duration(days: 1));
    }

    final startUtc = startLocal.toUtc();
    final endUtc = endLocal.toUtc();
    final utcStartDate = formatUtcDate(startUtc);
    final utcEndDate = formatUtcDate(endUtc);
    final endsExactlyAtNextUtcMidnight = endUtc.hour == 0 &&
        endUtc.minute == 0 &&
        endUtc.second == 0 &&
        utcEndDate == formatUtcDate(startUtc.add(const Duration(days: 1)));
    if (utcStartDate != utcEndDate && !endsExactlyAtNextUtcMidnight) {
      throw FormatException(
        appTr(
          'Khung giờ này vắt qua 00:00 UTC (07:00 giờ Việt Nam). Vui lòng tách thành 2 khung giờ quanh mốc 07:00.',
          'This time slot crosses 00:00 UTC (07:00 Vietnam time). Please split it into 2 slots around 07:00.',
        ),
      );
    }

    return (
      date: utcStartDate,
      startTime: _formatTime(
        startUtc.hour,
        startUtc.minute,
        startUtc.second,
        includeSeconds: s.hasSeconds,
      ),
      endTime: _formatTime(
        endUtc.hour,
        endUtc.minute,
        endUtc.second,
        includeSeconds: e.hasSeconds,
      ),
    );
  }

  /// Expands Vietnam calendar dates to the UTC dates covering those days.
  static ({String? fromDate, String? toDate}) expandLocalDateRangeToUtcQuery(
    String? fromDate,
    String? toDate,
  ) {
    if (fromDate == null ||
        toDate == null ||
        fromDate.trim().isEmpty ||
        toDate.trim().isEmpty ||
        fromDate.compareTo(toDate) > 0) {
      return (fromDate: null, toDate: null);
    }

    final fromParts = _parseDateParts(fromDate);
    final toParts = _parseDateParts(toDate);
    if (fromParts == null || toParts == null) {
      return (fromDate: fromDate, toDate: toDate);
    }

    final startLocal = vietnamDateTime(
      fromParts.year,
      fromParts.month,
      fromParts.day,
      0,
      0,
      0,
    );
    final endLocal = vietnamDateTime(
      toParts.year,
      toParts.month,
      toParts.day,
      23,
      59,
      59,
    );

    return (
      fromDate: formatUtcDate(startLocal.toUtc()),
      toDate: formatUtcDate(endLocal.toUtc()),
    );
  }

  /// Formats a duration in minutes into a concise localized label.
  static String formatDurationLabel(int diffMinutes, {bool compact = false}) {
    if (diffMinutes <= 0) {
      return compact ? appTr('0p', '0m') : appTr('0 phút', '0 min');
    }
    if (diffMinutes < 60) {
      return compact
          ? appTr('${diffMinutes}p', '${diffMinutes}m')
          : appTr('$diffMinutes phút', '$diffMinutes min');
    }
    if (diffMinutes % 60 == 0) {
      final h = diffMinutes ~/ 60;
      return compact
          ? '${h}h'
          : appTr('$h giờ', h == 1 ? '1 hr' : '$h hrs');
    }
    final hStr = (diffMinutes / 60).toStringAsFixed(1);
    return compact ? '${hStr}h' : appTr('$hStr giờ', '$hStr hrs');
  }
}
