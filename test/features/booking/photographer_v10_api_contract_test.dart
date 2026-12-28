import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/services/app_data_sync_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/booking_case_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/services/booking_case_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/booking_case_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  Map<String, dynamic>? lastHourlyBookingPayload;
  Map<String, dynamic>? lastQuotePayload;
  Map<String, String>? lastEquipmentQuery;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiClient().baseUrl = 'http://${server.address.address}:${server.port}';
    ApiClient().setToken('v10-photographer-test-token');

    server.listen((HttpRequest req) async {
      final path = req.uri.path;
      final method = req.method;
      final query = req.uri.queryParameters;
      final rawBody = await utf8.decoder.bind(req).join();
      req.response.headers.contentType = ContentType.json;

      if (method == 'GET' &&
          path ==
              '/api/photographer/spaces/10000000-0000-0000-0000-000000000001/availability/hourly') {
        final date = query['date'];
        if (date == '2026-12-28') {
          // 18:00..21:00 UTC on Dec 28 = 01:00..04:00 ICT on Dec 29 (3 hours >= minBookingHours 2)
          req.response
            ..statusCode = 200
            ..write(jsonEncode([
              {
                'availabilityId': '20000000-0000-0000-0000-000000000001',
                'startAt': '2026-12-28T18:00:00Z',
                'endAt': '2026-12-28T21:00:00Z',
                'minBookingHours': 2,
              },
            ]));
        } else if (date == '2026-12-29') {
          // 02:00..08:00 UTC on Dec 29 = 09:00..15:00 ICT on Dec 29
          req.response
            ..statusCode = 200
            ..write(jsonEncode([
              {
                'availabilityId': '20000000-0000-0000-0000-000000000002',
                'startAt': '2026-12-29T02:00:00Z',
                'endAt': '2026-12-29T08:00:00Z',
                'minBookingHours': 2,
              },
            ]));
        } else {
          req.response
            ..statusCode = 200
            ..write(jsonEncode(const []));
        }
      } else if (method == 'POST' &&
          path == '/api/photographer/bookings/hourly/quote') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        lastQuotePayload = body;
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'spaceId': body['spaceId'],
            'startAt': '${body['date']}T${body['startTime']}Z',
            'endAt': '${body['date']}T${body['endTime']}Z',
            'spacePrice': 750000,
            'estimatedRoomTotal': 750000,
            'estimatedRoomDeposit': 225000,
          }));
      } else if (method == 'GET' &&
          path ==
              '/api/photographer/spaces/10000000-0000-0000-0000-000000000001/equipment') {
        lastEquipmentQuery = Map<String, String>.from(query);
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'page': 1,
            'pageSize': 20,
            'totalCount': 1,
            'totalPages': 1,
            'items': [
              {
                'equipmentId': '40000000-0000-0000-0000-000000000010',
                'equipmentUnitId': '41000000-0000-0000-0000-000000000010',
                'spaceId': '10000000-0000-0000-0000-000000000001',
                'spaceType': 'DARKROOM',
                'equipmentType': 'ENLARGER',
                'name': 'Beseler 23C III-XL Condenser Enlarger',
                'category': 'Enlarger',
                'rentalPrice': 90000,
                'isIncludedInSpaceRate': false,
                'priceForSelectedSlot': 270000,
              },
            ],
          }));
      } else if (method == 'POST' && path == '/api/photographer/bookings') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        lastHourlyBookingPayload = body;
        final hourly = body['hourly'] as Map<String, dynamic>;
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'bookingId': '50000000-0000-0000-0000-000000000088',
            'spaceType': 'DARKROOM',
            'spaceId': hourly['spaceId'],
            'spaceName': 'Saigon Analog Darkroom Lab',
            'startAt': '${hourly['date']}T${hourly['startTime']}Z',
            'endAt': '${hourly['date']}T${hourly['endTime']}Z',
            'spacePrice': 750000,
            'equipmentTotal': 270000,
            'chemicalTotal': 80000,
            'totalAmount': 1100000,
            'depositAmount': 330000,
            'remainingBalanceAmount': 770000,
            'depositDueAt': '2026-12-28T10:00:00Z',
            'status': 'PENDING_PAYMENT',
            'createdAt': '2026-12-28T09:30:00Z',
            'segments': [
              {
                'orderDetailId': '60000000-0000-0000-0000-000000000001',
                'scheduleId': '70000000-0000-0000-0000-000000000001',
                'resourceType': 'DARKROOM',
                'resourceId': hourly['spaceId'],
                'resourceName': 'Saigon Analog Darkroom Lab',
                'startAt': '${hourly['date']}T${hourly['startTime']}Z',
                'endAt': '${hourly['date']}T${hourly['endTime']}Z',
                'lineAmount': 750000,
              },
            ],
          }));
      } else if (method == 'GET' &&
          path == '/api/booking-cases/damage-reports') {
        final statusFilter = query['status'] ?? 'OPEN';
        req.response
          ..statusCode = 200
          ..write(jsonEncode([
            {
              'damageReportId': '80000000-0000-0000-0000-000000000001',
              'orderId': '50000000-0000-0000-0000-000000000088',
              'orderDetailId': '60000000-0000-0000-0000-000000000001',
              'scheduleId': '70000000-0000-0000-0000-000000000001',
              'reportedByUserId': '90000000-0000-0000-0000-000000000001',
              'severity': 'MODERATE',
              'description': 'Kính giữ film âm bản 120 bị xước góc trái.',
              'conditionBefore': 'Kính trong suốt, không trầy.',
              'conditionAfter': 'Vết xước 4mm ở mép ngoài vùng khung 6x6.',
              'evidenceUrl': '/uploads/posts/carrier-scratch-120.jpg',
              'status': statusFilter,
              'repairEstimate': 180000,
              'reportedAt': '2026-12-29T06:00:00Z',
            },
          ]));
      } else if (method == 'POST' &&
          path == '/api/booking-cases/damage-reports') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'damageReportId': '80000000-0000-0000-0000-000000000002',
            'orderId': '50000000-0000-0000-0000-000000000088',
            'orderDetailId': '60000000-0000-0000-0000-000000000001',
            'scheduleId': body['scheduleId'],
            'reportedByUserId': '90000000-0000-0000-0000-000000000001',
            'severity': body['severity'],
            'description': body['description'],
            'conditionBefore': body['conditionBefore'],
            'conditionAfter': body['conditionAfter'],
            'evidenceUrl': body['evidenceUrl'],
            'status': 'OPEN',
            'repairEstimate': body['repairEstimate'],
            'reportedAt': '2026-12-29T07:00:00Z',
          }));
      } else if (method == 'GET' && path == '/api/booking-cases/disputes') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode([
            {
              'disputeId': '81000000-0000-0000-0000-000000000001',
              'orderId': '50000000-0000-0000-0000-000000000088',
              'openedByUserId': '90000000-0000-0000-0000-000000000001',
              'againstUserId': '90000000-0000-0000-0000-000000000002',
              'category': 'REFUND',
              'subject': 'Đối soát hoàn cọc phiên tráng Ilford HP5 Plus',
              'description': 'Đề nghị kiểm tra lại khoản khấu trừ đặt cọc.',
              'status': 'UNDER_REVIEW',
              'openedAt': '2026-12-29T08:00:00Z',
            },
          ]));
      } else if (method == 'POST' && path == '/api/booking-cases/disputes') {
        final body = jsonDecode(rawBody) as Map<String, dynamic>;
        req.response
          ..statusCode = 201
          ..write(jsonEncode({
            'disputeId': '81000000-0000-0000-0000-000000000002',
            'orderId': body['orderId'],
            'openedByUserId': '90000000-0000-0000-0000-000000000001',
            'againstUserId': '90000000-0000-0000-0000-000000000002',
            'category': body['category'],
            'subject': body['subject'],
            'description': body['description'],
            'status': 'OPEN',
            'openedAt': '2026-12-29T08:30:00Z',
          }));
      } else {
        req.response
          ..statusCode = 404
          ..write(jsonEncode({'message': 'Not found: $method $path'}));
      }
      await req.response.close();
    });
  });

  tearDownAll(() async {
    ApiClient().baseUrl = ApiClient.defaultBaseUrl;
    ApiClient().clearToken();
    await server.close(force: true);
  });

  test(
    'Flexible hourly availability (Vietnam UTC+7), quote, equipment query, and hourly booking creation work end-to-end',
    () async {
      const spaceId = '10000000-0000-0000-0000-000000000001';
      final windows = await BookingApiService().getHourlyAvailabilityForLocalDate(
        spaceId: spaceId,
        localDate: DateTime(2026, 12, 29),
      );

      // Should merge both UTC Dec 28 (early morning ICT Dec 29) and UTC Dec 29 (daytime ICT Dec 29)
      expect(windows.length, 2);
      expect(windows.first.localStartAt.day, 29);
      expect(windows.first.localStartAt.hour, 1);
      expect(windows.last.localStartAt.hour, 9);
      expect(windows.last.localEndAt.hour, 15);

      // Choose 09:00..12:00 ICT on Dec 29 (= 02:00..05:00 UTC on Dec 29)
      final period = HourlyBookingPeriodDTO.fromUtcRange(
        spaceId: spaceId,
        startUtc: DateTime.utc(2026, 12, 29, 2, 0),
        endUtc: DateTime.utc(2026, 12, 29, 5, 0),
      );
      expect(period.date, '2026-12-29');
      expect(period.startTime, '02:00:00');
      expect(period.endTime, '05:00:00');

      final quoteRes = await BookingApiService().quoteHourlyBooking(period);
      expect(quoteRes['success'], isTrue);
      expect(lastQuotePayload?['startTime'], '02:00:00');
      final quote = quoteRes['quote'] as HourlySpaceQuoteDTO;
      expect(quote.estimatedRoomTotal, 750000);
      expect(quote.estimatedRoomDeposit, 225000);

      final eqPage = await BookingApiService().getEquipmentForSpace(
        spaceId: spaceId,
        hourlyPeriod: period,
      );
      expect(eqPage, isNotNull);
      expect(eqPage!.items.single.priceForSelectedSlot, 270000);
      expect(lastEquipmentQuery?['date'], '2026-12-29');
      expect(lastEquipmentQuery?['startTime'], '02:00:00');
      expect(lastEquipmentQuery?['endTime'], '05:00:00');
      expect(lastEquipmentQuery?.containsKey('availabilityId'), isFalse);

      final bookingReq = BookingCreateRequestDTO.fromHourly(
        hourly: period,
        equipmentIds: const ['40000000-0000-0000-0000-000000000010'],
        chemicals: [
          BookingChemicalRequestDTO(
            chemicalId: '30000000-0000-0000-0000-000000000005',
            quantity: 1,
          ),
        ],
      );
      final createRes = await BookingApiService().createBooking(bookingReq);
      expect(createRes['success'], isTrue);
      expect(lastHourlyBookingPayload?.containsKey('availabilityId'), isFalse);
      expect(
        (lastHourlyBookingPayload?['hourly'] as Map<String, dynamic>)['spaceId'],
        spaceId,
      );
      final created = createRes['booking'] as BookingResponseDTO;
      expect(created.totalAmount, 1100000);
      expect(created.depositAmount, 330000);
    },
  );

  test(
    'Booking cases (damage reports & disputes) CRUD, sync notifications, and bilingual helpers work',
    () async {
      final initialRevision =
          AppDataSyncService().revisionOf(DataSyncTopic.bookingCases);

      final damageList = await BookingCaseApiService().getDamageReports(
        status: 'OPEN',
      );
      expect(damageList, isNotNull);
      expect(damageList!.single.severity, 'MODERATE');
      expect(damageList.single.repairEstimate, 180000);

      final createdDamage = await BookingCaseApiService().createDamageReport(
        const DamageReportCreateRequestDTO(
          scheduleId: '70000000-0000-0000-0000-000000000001',
          severity: 'minor',
          description: 'Bóng đèn safelight Ilford SL1 nhấp nháy nhẹ.',
          conditionBefore: 'Sáng ổn định.',
          conditionAfter: 'Nhấp nháy sau 90 phút rọi.',
          evidenceUrl: '/uploads/posts/safelight-flicker.jpg',
          repairEstimate: 120000,
        ),
      );
      expect(createdDamage['success'], isTrue);
      final reportDto = createdDamage['report'] as DamageReportResponseDTO;
      expect(reportDto.severity, 'MINOR');
      expect(reportDto.status, 'OPEN');

      final disputes = await BookingCaseApiService().getDisputes();
      expect(disputes, isNotNull);
      expect(disputes!.single.category, 'REFUND');

      final createdDispute = await BookingCaseApiService().createDispute(
        const DisputeCreateRequestDTO(
          orderId: '50000000-0000-0000-0000-000000000088',
          category: 'equipment',
          subject: 'Thiết bị đồng hồ hẹn giờ phòng tối sai lệch 2 giây',
          description: 'Cần hỗ trợ điều chỉnh phí thuê thiết bị phụ trợ.',
        ),
      );
      expect(createdDispute['success'], isTrue);
      final disputeDto = createdDispute['dispute'] as DisputeResponseDTO;
      expect(disputeDto.category, 'EQUIPMENT');

      expect(
        AppDataSyncService().revisionOf(DataSyncTopic.bookingCases),
        greaterThanOrEqualTo(initialRevision + 2),
      );

      // Verify damage report eligibility rule (IN_PROGRESS or COMPLETED with valid scheduleId)
      final activeBooking = BookingResponseDTO.fromJson({
        'bookingId': '50000000-0000-0000-0000-000000000088',
        'status': 'IN_PROGRESS',
        'segments': [
          {
            'orderDetailId': '60000000-0000-0000-0000-000000000001',
            'scheduleId': '70000000-0000-0000-0000-000000000001',
            'resourceType': 'DARKROOM',
            'resourceName': 'Saigon Analog Darkroom Lab',
          },
        ],
      });
      final pendingBooking = BookingResponseDTO.fromJson({
        'bookingId': '50000000-0000-0000-0000-000000000089',
        'status': 'CONFIRMED',
        'segments': [
          {
            'orderDetailId': '60000000-0000-0000-0000-000000000002',
            'scheduleId': '70000000-0000-0000-0000-000000000002',
            'resourceType': 'STUDIO',
            'resourceName': 'Analog Daylight Studio',
          },
        ],
      });
      expect(canReportBookingDamage(activeBooking), isTrue);
      expect(canReportBookingDamage(pendingBooking), isFalse);

      // Verify bilingual formatting
      final prevLocale = localeNotifier.value;
      localeNotifier.value = const Locale('vi');
      expect(BookingCaseFormatters.severityLabel('CRITICAL'), 'Rất nghiêm trọng');
      localeNotifier.value = const Locale('en');
      expect(BookingCaseFormatters.severityLabel('CRITICAL'), 'Critical');
      localeNotifier.value = prevLocale;
    },
  );
}
