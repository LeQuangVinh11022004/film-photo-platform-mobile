import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/utils/timezone_utils.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/schedule_formatters.dart';
import 'package:film_photography_platform/features/workshop/models/workshop_api_models.dart';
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
      expect(local.date, '2026-12-01');
      expect(local.startTime, '15:40:00');
      expect(local.endTime, '15:50:00');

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
      expect(expanded.fromDate, '2026-11-30');
      expect(expanded.toDate, '2026-12-01');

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

      expect(
        ScheduleHelpers.bookingLocalDate(booking),
        DateTime(2026, 12, 1),
      );
      expect(
        ScheduleHelpers.formatBookingDateDisplay(booking),
        '01/12/2026',
      );
      expect(
        ScheduleHelpers.formatTimeSlot(booking),
        '15:40 - 15:50 (10 phút)',
      );
    });

    test('Vietnam time handles midnight and preserves the actual instant', () {
      final instant = DateTime.utc(2026, 12, 1, 18, 30);
      final vietnam = TimezoneUtils.vietnamTime(instant);
      expect('${vietnam.year}-${vietnam.month}-${vietnam.day}', '2026-12-2');
      expect('${vietnam.hour}:${vietnam.minute}', '1:30');
      expect(vietnam.toUtc(), instant);
      expect(
        TimezoneUtils.vietnamDateTime(2026, 12, 2, 1, 30).toUtc(),
        instant,
      );
      final slot = TimezoneUtils.utcSlotToLocal(
        '2026-12-01', '18:30', '20:00',
      );
      expect(slot.date, '2026-12-02');
      expect(slot.startTime, '01:30');
      expect(slot.endTime, '03:00');
      expect(
        () => TimezoneUtils.localSlotToUtc('2026-12-02', '06:30', '07:30'),
        throwsFormatException,
      );
    });

    test('expert workshop sends Vietnam wall times as UTC instants', () {
      final request = WorkshopWriteRequestDTO(
        title: 'Workshop',
        description: 'Film',
        location: 'HCM',
        startsAt: TimezoneUtils.vietnamDateTime(2026, 12, 2, 1, 30),
        endsAt: TimezoneUtils.vietnamDateTime(2026, 12, 2, 3),
      ).toJson();
      expect(request['startsAt'], '2026-12-01T18:30:00.000Z');
      expect(request['endsAt'], '2026-12-01T20:00:00.000Z');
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
        expect(queries.single['fromDate'], '2026-11-30');
        expect(queries.single['toDate'], '2026-12-01');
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
