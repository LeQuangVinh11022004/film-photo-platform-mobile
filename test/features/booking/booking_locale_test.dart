import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/booking/presentation/payment_screen.dart';
import 'package:film_photography_platform/features/booking/presentation/schedule_screen.dart';
import 'package:film_photography_platform/features/booking/widgets/booking_flow_checkout_step.dart';
import 'package:film_photography_platform/features/booking/widgets/schedule_calendar_card.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget localizedApp(Widget child) => ValueListenableBuilder<Locale>(
      valueListenable: localeNotifier,
      builder: (context, locale, _) => MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: child,
      ),
    );

void main() {
  setUp(() => localeNotifier.value = const Locale('vi'));
  tearDown(() => localeNotifier.value = const Locale('vi'));

  testWidgets('booking summary switches language without changing totals',
      (tester) async {
    await tester.pumpWidget(localizedApp(Scaffold(
      body: BookingFlowCheckoutStep(
        itemName: 'Studio A',
        selectedDate: DateTime(2027, 1, 15),
        selectedSlot: const {
          'slot': '09:00 - 10:00',
          'hours': 1,
          'durationHours': 1.0,
        },
        basePrice: 100000,
        totalPrice: 100000,
        selectedAddons: const [],
        availableAddons: const [],
        matchingSubscriptions: const [],
        selectedSubscription: null,
        onRefresh: () async {},
        onSubscriptionToggled: (_) {},
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Tổng quan Đơn đặt'), findsOneWidget);
    expect(find.textContaining('09:00 - 10:00'), findsOneWidget);

    localeNotifier.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('Booking Summary'), findsOneWidget);
    expect(find.text('Base rental fee'), findsOneWidget);
    expect(find.textContaining('09:00 - 10:00'), findsOneWidget);
    expect(find.textContaining('100.000'), findsWidgets);
  });

  testWidgets('payment screen switches language without changing order',
      (tester) async {
    await tester.pumpWidget(localizedApp(const PaymentScreen(
      bookingId: 'booking-123',
      customItemName: 'Studio A',
      totalAmount: 100000,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Thanh Toán Đặt Chỗ'), findsOneWidget);

    localeNotifier.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('Booking Payment'), findsOneWidget);
    expect(find.text('ORDER SUMMARY'), findsOneWidget);
    expect(find.text('Order ID: booking-123'), findsOneWidget);
    expect(find.text('Studio A'), findsOneWidget);
  });

  testWidgets('schedule calendar switches month and weekday labels',
      (tester) async {
    await tester.pumpWidget(localizedApp(Scaffold(
      body: SingleChildScrollView(
        child: ScheduleCalendarCard(
          currentMonth: DateTime(2027, 1),
          selectedDate: DateTime(2027, 1, 15),
          bookings: const [],
          onChangeMonth: (_) {},
          onSelectDate: (_) {},
        ),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Tháng 1, 2027'), findsOneWidget);

    localeNotifier.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('January, 2027'), findsOneWidget);
    expect(find.text('Sun'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets('a schedule loading error changes with the selected language',
      (tester) async {
    final api = ApiClient();
    final previousUrl = api.baseUrl;
    api.baseUrl = 'http://127.0.0.1:1';
    addTearDown(() => api.baseUrl = previousUrl);

    await tester.pumpWidget(localizedApp(const ScheduleScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Không thể tải danh sách lịch đặt.'), findsOneWidget);

    localeNotifier.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text('Unable to load bookings.'), findsOneWidget);
  });
}
