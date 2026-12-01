import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/utils/timezone_utils.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/schedule_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimezoneUtils', () {
    test('parseUtcIsoDate parses timestamps with or without Z as UTC', () {
      final withZ = TimezoneUtils.parseUtcIsoDate('2026-12-01T08:40:00Z');
      final withoutZ = TimezoneUtils.parseUtcIsoDate('2026-12-01T08:40:00');
      final withOffset =
          TimezoneUtils.parseUtcIsoDate('2026-12-01T15:40:00+07:00');

      expect(withZ, DateTime.utc(2026, 12, 1, 8, 40, 0));
      expect(withoutZ, DateTime.utc(2026, 12, 1, 8, 40, 0));
      expect(withOffset, DateTime.utc(2026, 12, 1, 8, 40, 0));
      expect(TimezoneUtils.parseUtcIsoDate(''), isNull);
      expect(TimezoneUtils.parseUtcIsoDate(null), isNull);
    });

    test('utcSlotToLocal and localSlotToUtc round-trip consistently', () {
      final local = TimezoneUtils.utcSlotToLocal(
        '2026-12-01',
        '08:40:00',
        '08:50:00',
      );
      final expectedStart = DateTime.utc(2026, 12, 1, 8, 40, 0).toLocal();
      final expectedEnd = DateTime.utc(2026, 12, 1, 8, 50, 0).toLocal();

      expect(
        local.date,
        '${expectedStart.year}-${expectedStart.month.toString().padLeft(2, '0')}-${expectedStart.day.toString().padLeft(2, '0')}',
      );
      expect(
        local.startTime,
        '${expectedStart.hour.toString().padLeft(2, '0')}:${expectedStart.minute.toString().padLeft(2, '0')}:00',
      );
      expect(
        local.endTime,
        '${expectedEnd.hour.toString().padLeft(2, '0')}:${expectedEnd.minute.toString().padLeft(2, '0')}:00',
      );

      final backToUtc = TimezoneUtils.localSlotToUtc(
        local.date,
        local.startTime,
        local.endTime,
      );
      expect(backToUtc.date, '2026-12-01');
      expect(backToUtc.startTime, '08:40:00');
      expect(backToUtc.endTime, '08:50:00');
    });

    test('expandLocalDateRangeToUtcQuery covers full local day bounds in UTC',
        () {
      final expanded = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        '2026-12-01',
        '2026-12-01',
      );
      final expectedStartUtc = DateTime(2026, 12, 1, 0, 0, 0).toUtc();
      final expectedEndUtc = DateTime(2026, 12, 1, 23, 59, 59).toUtc();

      expect(expanded.fromDate, TimezoneUtils.formatUtcDate(expectedStartUtc));
      expect(expanded.toDate, TimezoneUtils.formatUtcDate(expectedEndUtc));

      final invalid = TimezoneUtils.expandLocalDateRangeToUtcQuery(
        '2026-12-05',
        '2026-12-01',
      );
      expect(invalid.fromDate, isNull);
      expect(invalid.toDate, isNull);
    });

    test('ScheduleHelpers displays local date and time from UTC booking DTO',
        () {
      final booking = BookingResponseDTO.fromJson({
        'bookingId': 'b-tz',
        'photographerId': 'u-1',
        'providerId': 'pr-1',
        'spaceId': 'sp-1',
        'bookingDate': '2026-12-01',
        'startTime': '08:40:00',
        'endTime': '08:50:00',
        'totalAmount': 266333.33,
        'depositAmount': 79900,
        'depositStatus': 'SUCCESS',
        'status': 'CONFIRMED',
        'sessionStatus': 'NOT_STARTED',
        'photographerName': 'Photographer',
        'providerName': 'Studio',
        'spaceName': 'Room A',
        'createdAt': '2026-12-01T08:37:12Z',
        'equipment': [],
      });

      // Raw UTC values on DTO stay untouched
      expect(booking.bookingDate, '2026-12-01');
      expect(booking.startTime, '08:40:00');
      expect(booking.endTime, '08:50:00');

      final expectedStart = DateTime.utc(2026, 12, 1, 8, 40, 0).toLocal();
      final expectedEnd = DateTime.utc(2026, 12, 1, 8, 50, 0).toLocal();

      expect(
        ScheduleHelpers.bookingLocalDate(booking),
        DateTime(expectedStart.year, expectedStart.month, expectedStart.day),
      );
      expect(
        ScheduleHelpers.formatBookingDateDisplay(booking),
        '${expectedStart.day.toString().padLeft(2, '0')}/${expectedStart.month.toString().padLeft(2, '0')}/${expectedStart.year}',
      );
      expect(
        ScheduleHelpers.formatTimeSlot(booking),
        '${expectedStart.hour.toString().padLeft(2, '0')}:${expectedStart.minute.toString().padLeft(2, '0')} - '
        '${expectedEnd.hour.toString().padLeft(2, '0')}:${expectedEnd.minute.toString().padLeft(2, '0')} (10 phút)',
      );
    });

    test('BookingApiService expands local fromDate/toDate to UTC query params',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final originalBaseUrl = ApiClient().baseUrl;
      final queries = <Map<String, String>>[];
      ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';

      server.listen((request) async {
        queries.add(Map<String, String>.from(request.uri.queryParameters));
        await request.drain<void>();
        request.response.statusCode = 200;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode([]));
        await request.response.close();
      });

      try {
        await BookingApiService().getAvailableSlots(
          spaceId: 'space-1',
          fromDate: '2026-12-01',
          toDate: '2026-12-01',
        );
        final expected = TimezoneUtils.expandLocalDateRangeToUtcQuery(
          '2026-12-01',
          '2026-12-01',
        );
        expect(queries.single['fromDate'], expected.fromDate);
        expect(queries.single['toDate'], expected.toDate);
      } finally {
        ApiClient().baseUrl = originalBaseUrl;
        await server.close(force: true);
      }
    });

    test('rejects sentinel 0001-01-01 dates and supports multi-segment dates',
        () {
      expect(
        TimezoneUtils.utcSlotToLocalRange('0001-01-01', '00:00:00', '00:00:00'),
        isNull,
      );
      expect(ScheduleHelpers.parseBookingDate('0001-01-01'), isNull);

      final multiBooking = BookingResponseDTO.fromJson({
        'bookingId': 'b-pkg',
        'photographerId': 'u-1',
        'providerId': 'pr-1',
        'spaceId': 'sp-1',
        'bookingDate': '0001-01-01',
        'startTime': '00:00:00',
        'endTime': '00:00:00',
        'totalAmount': 0,
        'depositAmount': 0,
        'depositStatus': 'NOT_REQUIRED',
        'status': 'CONFIRMED',
        'sessionStatus': 'NOT_STARTED',
        'photographerName': 'P',
        'providerName': 'Studio',
        'spaceName': 'Combo',
        'createdAt': '2026-12-01T08:00:00Z',
        'equipment': [],
        'segments': [
          {
            'scheduleId': 's-1',
            'availabilityId': 'a-1',
            'resourceType': 'STUDIO',
            'resourceId': 'sp-1',
            'resourceName': 'Studio 1',
            'startAt': '2026-12-05T02:00:00Z',
            'endAt': '2026-12-05T04:00:00Z',
            'status': 'CONFIRMED',
          },
          {
            'scheduleId': 's-2',
            'availabilityId': 'a-2',
            'resourceType': 'DARKROOM',
            'resourceId': 'dr-1',
            'resourceName': 'Darkroom 1',
            'startAt': '2026-12-07T06:00:00Z',
            'endAt': '2026-12-07T08:00:00Z',
            'status': 'CONFIRMED',
          },
        ],
      });

      final localDates = ScheduleHelpers.bookingLocalDates(multiBooking);
      expect(localDates.length, 2);
      expect(ScheduleHelpers.statusLabel('IN_PROGRESS'), 'Đang diễn ra');
    });
  });
}
