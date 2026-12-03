import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/services/app_data_sync_service.dart';
import 'package:film_photography_platform/features/ai_tools/services/ai_api_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/review_api_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/services/payment_api_service.dart';
import 'package:film_photography_platform/features/booking/services/review_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late String originalBaseUrl;
  final paths = <String>[];
  var statusCode = 200;
  Object responseBody = {};
  String requestBody = '';

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    originalBaseUrl = ApiClient().baseUrl;
    ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      paths.add(request.uri.path);
      requestBody = await utf8.decoder.bind(request).join();
      request.response.statusCode = statusCode;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(responseBody));
      await request.response.close();
    });
  });

  setUp(() {
    paths.clear();
    statusCode = 200;
    responseBody = {};
    requestBody = '';
  });

  tearDownAll(() async {
    ApiClient().baseUrl = originalBaseUrl;
    await server.close(force: true);
  });

  test(
    'cancellation accepts backend refund response and surfaces errors',
    () async {
      responseBody = {
        'bookingId': 'booking-id',
        'status': 'CANCELLED',
        'refundAmount': 150000,
        'refundStatus': 'PENDING_MANUAL',
        'packageUseRestored': false,
      };
      final success = await BookingApiService().cancelBooking('booking-id');
      expect(success['success'], isTrue);
      final cancellation =
          success['cancellation'] as BookingCancellationResponseDTO;
      expect(cancellation.refundAmount, 150000);
      expect(cancellation.refundStatus, 'PENDING_MANUAL');

      responseBody = {'bookingId': 'booking-id', 'status': 'CANCELLED'};
      final incomplete = await BookingApiService().cancelBooking('booking-id');
      expect(incomplete['success'], isFalse);

      statusCode = 409;
      responseBody = {'message': 'Cannot cancel'};
      final failure = await BookingApiService().cancelBooking('booking-id');
      expect(failure['success'], isFalse);
      expect(failure['message'], 'Cannot cancel');
    },
  );

  test('review failures and missing review ID never report success', () async {
    const request = SpaceReviewWriteRequestDTO(
      spaceType: 'STUDIO',
      spaceId: 'space-id',
      rating: 5,
    );
    for (final code in [409, 500, 201]) {
      statusCode = code;
      responseBody = {'message': 'Rejected'};
      final result = await ReviewApiService().createBookingReview(
        bookingId: 'booking-id',
        request: request,
      );
      expect(result['success'], isFalse, reason: 'HTTP $code');
    }
  });

  test('creating an unpaid booking publishes its ID for the schedule', () async {
    final sync = AppDataSyncService();
    sync.resetForTesting();
    addTearDown(sync.resetForTesting);
    statusCode = 201;
    responseBody = {'bookingId': 'new-booking', 'status': 'AWAITING_DEPOSIT'};

    final result = await BookingApiService().createBooking(
      BookingCreateRequestDTO(availabilityId: 'slot-id'),
    );

    expect(result['success'], isTrue);
    expect(sync.latestCreatedBookingId, 'new-booking');
    expect(sync.latestCreatedBookingRevision, sync.revisionOf(DataSyncTopic.bookings));
    expect(paths, ['/api/photographer/bookings']);
  });

  test('availability preserves absent price and explicit zero', () {
    expect(ProviderSpaceAvailabilityResponseDTO.fromJson({}).price, isNull);
    expect(
      ProviderSpaceAvailabilityResponseDTO.fromJson({'price': 0}).price,
      0,
    );
    expect(
      PhotographerEquipmentAvailabilityResponseDTO.fromJson({}).price,
      isNull,
    );
    expect(
      PhotographerEquipmentAvailabilityResponseDTO.fromJson({'price': 0}).price,
      0,
    );
  });

  test('chemical portions use stock units and respect available stock', () {
    PhotographerAvailableChemicalResponseDTO chemical(double stock, String unit) =>
        PhotographerAvailableChemicalResponseDTO.fromJson({
          'stockQuantity': stock,
          'stockUnit': unit,
          'unitSellingPrice': 100000,
        });

    expect(chemical(30, 'ml').availableMilliliterAmounts, [30]);
    expect(chemical(0, 'ml').availableMilliliterAmounts, isEmpty);
    expect(chemical(99, 'ml').availableMilliliterAmounts, [99]);
    expect(chemical(100, 'ml').availableMilliliterAmounts, [100]);
    expect(chemical(249, 'ml').availableMilliliterAmounts, [100]);
    expect(chemical(250, 'ml').availableMilliliterAmounts, [100, 250]);
    expect(chemical(499, 'ml').availableMilliliterAmounts, [100, 250]);
    expect(chemical(500, 'ml').availableMilliliterAmounts, [100, 250, 500]);
    expect(chemical(999, 'ml').availableMilliliterAmounts, [100, 250, 500]);
    expect(chemical(1000, 'ml').availableMilliliterAmounts, [100, 250, 500, 1000]);
    expect(chemical(1999, 'ml').availableMilliliterAmounts, [100, 250, 500, 1000]);
    expect(chemical(2000, 'ml').availableMilliliterAmounts, [100, 250, 500, 1000, 2000]);
    expect(chemical(4999, 'ml').availableMilliliterAmounts, [100, 250, 500, 1000, 2000]);
    expect(chemical(5, 'lít').availableMilliliterAmounts, [100, 250, 500, 1000, 2000, 5000]);
    expect(chemical(0.25, 'lít').stockUnitsForMilliliters(250), 0.25);
    final liters = chemical(0.25, 'lít');
    final amount = liters.stockUnitsForMilliliters(250)!;
    expect(liters.unitSellingPrice * amount, 25000);
    expect(
      BookingChemicalRequestDTO(chemicalId: 'chemical', quantity: amount).toJson(),
      {'chemicalId': 'chemical', 'quantity': 0.25},
    );
    expect(chemical(5, 'chai').availableMilliliterAmounts, isEmpty);
    expect(chemical(5, 'chai').stockUnitsForMilliliters(50), isNull);
  });

  test('chemical stock check surfaces API failures', () async {
    statusCode = 500;
    await expectLater(
      BookingApiService().getAvailableDarkroomChemicals(
        'darkroom',
        throwOnError: true,
      ),
      throwsStateError,
    );
  });

  test('package resources follow the backend response', () {
    final item = PhotographerServicePackageItemResponseDTO.fromJson({
      'componentType': 'STUDIO',
      'resourceId': 'room-a',
      'availableResources': [
        {'resourceId': 'room-b', 'resourceType': 'STUDIO', 'name': 'Room B'},
      ],
    });

    expect(item.availableResources!.single.resourceId, 'room-b');
    expect(item.availableResources!.single.name, 'Room B');
    expect(item.matchesSpace('room-b'), isTrue);
    expect(item.matchesSpace('room-a'), isFalse);
    expect(
      PhotographerServicePackageItemResponseDTO.fromJson({
        'componentType': 'STUDIO',
        'resourceId': 'room-a',
        'availableResources': [],
      }).availableResources,
      isEmpty,
    );
    expect(
      PhotographerServicePackageItemResponseDTO.fromJson({
        'componentType': 'STUDIO',
        'resourceId': 'room-a',
      }).matchesSpace('room-a'),
      isTrue,
    );
    expect(
      PhotographerServicePackageItemResponseDTO.fromJson({}).availableResources,
      isNull,
    );
  });

  test('package availability loading surfaces server failures', () async {
    statusCode = 500;
    await expectLater(
      BookingApiService().getAvailableSlots(
        spaceId: 'room',
        throwOnError: true,
      ),
      throwsStateError,
    );
    await expectLater(
      BookingApiService().getEquipmentAvailability(
        equipmentId: 'equipment',
        throwOnError: true,
      ),
      throwsStateError,
    );
  });

  test(
    'package booking sends the selected availability for each step',
    () async {
      statusCode = 201;
      final result = await BookingApiService().createPackageBooking(
        subscriptionId: 'sub',
        segments: [
          PackageBookingSegmentRequestDTO(
            stepOrder: 1,
            availabilityId: 'slot-b',
            equipmentIds: ['equipment'],
          ),
        ],
      );
      expect(result['success'], isTrue);
      final body = jsonDecode(requestBody) as Map<String, dynamic>;
      expect(body['subscriptionId'], 'sub');
      expect(body['segments'], [
        {
          'stepOrder': 1,
          'availabilityId': 'slot-b',
          'equipmentIds': ['equipment'],
        },
      ]);
    },
  );

  test('AI photography guide renders structured backend response', () {
    final result = formatPhotographyGuide({
      'concept': 'Chân dung',
      'compositionTips': ['Quy tắc một phần ba'],
      'lightingSetup': ['Ánh sáng cửa sổ'],
      'cameraSettings': {
        'aperture': 'f/2',
        'shutterSpeed': '1/125',
        'iso': '400',
      },
      'shotList': ['Toàn cảnh'],
      'safetyNote': 'Bảo vệ thiết bị',
    });
    expect(result, contains('Ý tưởng\nChân dung'));
    expect(result, contains('• Quy tắc một phần ba'));
    expect(result, contains('Khẩu độ: f/2'));
    expect(result, contains('ISO: 400'));
    expect(result, contains('Lưu ý an toàn\nBảo vệ thiết bị'));
  });

  test('pending VNPay return remains pending and does not call IPN', () async {
    responseBody = {'status': 'Pending', 'message': 'Browser return is valid'};
    final result = await PaymentApiService().verifyReturnEndpoint(
      Uri.parse(
        '${ApiClient().baseUrl}/api/payments/vnpay/return?vnp_ResponseCode=00&vnp_SecureHash=abc',
      ),
    );
    expect(result?.isConfirmed, isFalse);
    expect(paths, ['/api/payments/vnpay/return']);
    expect(
      PaymentConfirmationResult.fromJson({'status': 'Confirmed'}).isConfirmed,
      isTrue,
    );
  });

  test(
    'subscription confirmation matches purchase order, not package',
    () async {
      responseBody = [
        {
          'subscriptionId': 'old',
          'packageId': 'package',
          'purchaseOrderId': 'old-order',
          'status': 'ACTIVE',
        },
      ];
      expect(
        await PaymentApiService().refreshPackageSubscriptionStatus('new-order'),
        isNull,
      );
      (responseBody as List).add({
        'subscriptionId': 'new',
        'packageId': 'package',
        'purchaseOrderId': 'new-order',
        'status': 'ACTIVE',
      });
      final match = await PaymentApiService().refreshPackageSubscriptionStatus(
        'new-order',
      );
      expect(match?.subscriptionId, 'new');
    },
  );

  test(
    'package and subscription failures are not empty successful lists',
    () async {
      statusCode = 500;
      await expectLater(
        BookingApiService().getServicePackages(),
        throwsStateError,
      );
      await expectLater(
        BookingApiService().getPackageSubscriptions(),
        throwsStateError,
      );
      statusCode = 200;
      responseBody = {'unexpected': 'shape'};
      await expectLater(
        BookingApiService().getServicePackages(),
        throwsFormatException,
      );
      responseBody = [];
      expect(await BookingApiService().getServicePackages(), isEmpty);
    },
  );
}
