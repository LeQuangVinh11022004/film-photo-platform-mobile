import 'dart:async';

import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/booking/presentation/booking_flow_screen.dart';
import 'package:film_photography_platform/features/booking/presentation/payment_screen.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/services/payment_api_service.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _BookingApi implements BookingApiService {
  int creates = 0;
  BookingCreateRequestDTO? lastRequest;
  List<ProviderSpaceAvailabilityResponseDTO> slots = [];
  List<PhotographerPackageSubscriptionResponseDTO> subscriptions = [];
  Map<String, dynamic> result = {
    'success': true,
    'booking': BookingResponseDTO.fromJson({
      'bookingId': 'created-booking',
      'depositAmount': 30000,
      'depositDueAt': '2027-01-01T04:30:00Z',
    }),
  };
  Completer<Map<String, dynamic>>? pending;

  @override
  Future<Map<String, dynamic>> createBooking(BookingCreateRequestDTO request) {
    creates++;
    lastRequest = request;
    return pending?.future ?? Future.value(result);
  }

  @override
  Future<List<ProviderSpaceAvailabilityResponseDTO>> getAvailableSlots({
    required String spaceId,
    String? fromDate,
    String? toDate,
    bool throwOnError = false,
  }) async => slots;

  @override
  Future<List<PhotographerPackageSubscriptionResponseDTO>>
      getPackageSubscriptions() async => subscriptions;

  @override
  Future<PagedResponseDTO<PhotographerEquipmentResponseDTO>?>
      getEquipmentForSpace({
    required String spaceId,
    String? availabilityId,
    HourlyBookingPeriodDTO? hourlyPeriod,
    int page = 1,
    int pageSize = 20,
  }) async => PagedResponseDTO(totalCount: 0, page: 1, pageSize: 20, items: []);

  @override
  Future<List<HourlyAvailabilityWindowDTO>> getHourlyAvailabilityForLocalDate({
    required String spaceId,
    required DateTime localDate,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PaymentApi implements PaymentApiService {
  final List<String> bookings = [];
  int purchases = 0;

  @override
  Future<Map<String, dynamic>> initiateDepositPayment({
    required String bookingId,
    String paymentMethod = 'VNPAY',
  }) async {
    bookings.add(bookingId);
    return {'success': false, 'message': 'Gateway unavailable'};
  }

  @override
  Future<Map<String, dynamic>> initiatePackagePurchasePayment({
    required String packageId,
  }) async {
    purchases++;
    return {'success': false, 'message': 'Gateway unavailable'};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MaterialApp _app(Widget child) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(builder: (context) {
          return TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => child),
            ),
            child: const Text('Open'),
          );
        }),
      ),
    );

PaymentScreen _draft(_BookingApi booking, _PaymentApi payment) => PaymentScreen(
      bookingRequest: BookingCreateRequestDTO(availabilityId: 'slot'),
      bookingApiService: booking,
      paymentApiService: payment,
      totalAmount: 30000,
    );

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(_app(screen));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  final button = find.text('CONFIRM PAYMENT');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _clearToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('booking flow opens and exits payment without creating a booking',
      (tester) async {
    final booking = _BookingApi();
    final start = DateTime.now().toUtc().add(const Duration(days: 3));
    final item = BookingItem(
      id: 'local',
      name: 'Studio',
      category: BookingCategory.studio,
      location: 'Hanoi',
      pricePerHour: 100000,
      rating: 0,
      imageUrl: '',
      description: '',
      amenities: [],
      previewImages: [],
      availableSlots: [
        {
          'availabilityId': '00000000-0000-0000-0000-000000000001',
          'startAt': start,
          'endAt': start.add(const Duration(hours: 1)),
          'price': 100000,
        },
      ],
    );
    await _open(tester, BookingFlowScreen(item: item, bookingApiService: booking));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm & Proceed to Payment'));
    await tester.pumpAndSettle();
    expect(find.byType(PaymentScreen), findsOneWidget);
    expect(find.text('Estimated deposit (30%):'), findsOneWidget);
    expect(find.textContaining('Order ID:'), findsNothing);
    expect(booking.creates, 0);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(booking.creates, 0);
  });

  testWidgets('retry after gateway failure uses the original booking',
      (tester) async {
    final booking = _BookingApi();
    final payment = _PaymentApi();
    await _open(tester, _draft(booking, payment));
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, ['created-booking']);
    expect(find.textContaining('Order ID: created-booking'), findsOneWidget);
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, ['created-booking', 'created-booking']);
    await _clearToasts(tester);
  });

  testWidgets('subscription booking is still created without payment',
      (tester) async {
    const space = '00000000-0000-0000-0000-000000000001';
    const slot = '00000000-0000-0000-0000-000000000002';
    final day = DateTime.now().toUtc().add(const Duration(days: 3));
    final booking = _BookingApi()
      ..slots = [
        ProviderSpaceAvailabilityResponseDTO(
          availabilityId: slot,
          spaceId: space,
          date: day.toIso8601String().substring(0, 10),
          startTime: '02:00:00',
          endTime: '03:00:00',
          price: 100000,
        ),
      ]
      ..subscriptions = [
        PhotographerPackageSubscriptionResponseDTO.fromJson({
          'subscriptionId': 'subscription',
          'status': 'ACTIVE',
          'remainingUsesThisPeriod': 1,
          'items': [
            {'componentType': 'STUDIO', 'resourceId': space, 'stepOrder': 1},
          ],
        }),
      ];
    final item = BookingItem(
      id: space,
      name: 'Studio',
      category: BookingCategory.studio,
      location: 'Hanoi',
      pricePerHour: 100000,
      rating: 0,
      imageUrl: '',
      description: '',
      amenities: [],
      previewImages: [],
    );
    await _open(tester, BookingFlowScreen(item: item, bookingApiService: booking));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm & Proceed to Payment'));
    await tester.pump();
    expect(booking.creates, 1);
    expect(booking.lastRequest?.subscriptionId, 'subscription');
    expect(find.byType(PaymentScreen), findsNothing);
    await _clearToasts(tester);
  });

  testWidgets('creation in progress blocks back and duplicate submission',
      (tester) async {
    final booking = _BookingApi()..pending = Completer();
    final payment = _PaymentApi();
    await _open(tester, _draft(booking, payment));
    await _confirm(tester);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(PaymentScreen), findsOneWidget);
    expect(booking.creates, 1);
    booking.pending!.complete(booking.result);
    await tester.pump();
    await tester.pump();
    expect(payment.bookings, ['created-booking']);
    await _clearToasts(tester);
  });

  testWidgets('changed deposit requires a second confirmation',
      (tester) async {
    final booking = _BookingApi()
      ..result = {
        'success': true,
        'booking': BookingResponseDTO.fromJson({
          'bookingId': 'changed',
          'depositAmount': 40000,
        }),
      };
    final payment = _PaymentApi();
    await _open(tester, _draft(booking, payment));
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, isEmpty);
    expect(find.textContaining('40.000'), findsWidgets);
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, ['changed']);
    await _clearToasts(tester);
  });

  testWidgets('unavailable slot does not initiate payment', (tester) async {
    final booking = _BookingApi()
      ..result = {'success': false, 'message': 'Slot unavailable'};
    final payment = _PaymentApi();
    await _open(tester, _draft(booking, payment));
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, isEmpty);
    expect(find.text('Slot unavailable'), findsOneWidget);
    await _clearToasts(tester);
  });

  testWidgets('unknown creation outcome cannot create a duplicate',
      (tester) async {
    final booking = _BookingApi()
      ..result = {'success': false, 'outcomeUnknown': true};
    final payment = _PaymentApi();
    await _open(tester, _draft(booking, payment));
    await _confirm(tester);
    await _confirm(tester);
    expect(booking.creates, 1);
    expect(payment.bookings, isEmpty);
    expect(find.textContaining('booking result is unknown'), findsWidgets);
    await _clearToasts(tester);
  });

  testWidgets('existing booking and package payments bypass booking creation',
      (tester) async {
    final booking = _BookingApi();
    final payment = _PaymentApi();
    await _open(
      tester,
      PaymentScreen(
        bookingId: 'existing',
        bookingApiService: booking,
        paymentApiService: payment,
        totalAmount: 30000,
      ),
    );
    await _confirm(tester);
    expect(payment.bookings, ['existing']);
    expect(booking.creates, 0);
    await _clearToasts(tester);
    await tester.pumpWidget(const SizedBox());
    await _open(
      tester,
      PaymentScreen(
        packageId: 'package',
        bookingApiService: booking,
        paymentApiService: payment,
        totalAmount: 100000,
      ),
    );
    await _confirm(tester);
    expect(payment.purchases, 1);
    expect(booking.creates, 0);
    await _clearToasts(tester);
  });
}
