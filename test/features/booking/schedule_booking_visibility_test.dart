import 'dart:async';

import 'package:film_photography_platform/core/services/app_data_sync_service.dart';
import 'package:film_photography_platform/core/utils/timezone_utils.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/presentation/schedule_screen.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/schedule_formatters.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _BookingApi implements BookingApiService {
  List<BookingResponseDTO> bookings = [];
  final List<Completer<PagedResponseDTO<BookingResponseDTO>?>> delayed = [];
  bool delayRequests = false;
  int cancellations = 0;

  @override
  Future<PagedResponseDTO<BookingResponseDTO>?> getMyBookings({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) {
    if (delayRequests) {
      final completer = Completer<PagedResponseDTO<BookingResponseDTO>?>();
      delayed.add(completer);
      return completer.future;
    }
    return Future.value(_page(bookings));
  }

  @override
  Future<List<ResourceItemResponseDTO>> getStudios({
    String? fromDate,
    String? toDate,
  }) async => [];

  @override
  Future<List<ResourceItemResponseDTO>> getDarkrooms({
    String? fromDate,
    String? toDate,
  }) async => [];

  @override
  Future<List<PhotographerSpaceDetailResponseDTO>> searchAllSpaces({
    String? spaceType,
    String? keyword,
    String? city,
    String? district,
    double? minHourlyRate,
    double? maxHourlyRate,
    int? minCapacity,
    String? styleOrProcess,
    String? sortBy,
    int pageSize = 50,
    bool throwOnError = false,
  }) async => const [];

  @override
  Future<BookingResponseDTO?> getBookingDetail(String bookingId) async =>
      bookings.where((b) => b.bookingId == bookingId).firstOrNull;

  @override
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    cancellations++;
    throw StateError('Cancellation was not expected');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PagedResponseDTO<BookingResponseDTO> _page(List<BookingResponseDTO> items) =>
    PagedResponseDTO(totalCount: items.length, page: 1, pageSize: 50, items: items);

BookingResponseDTO _booking(String id, DateTime day, {String status = 'AWAITING_DEPOSIT'}) {
  final utc = DateTime.utc(day.year, day.month, day.day, 2);
  return BookingResponseDTO.fromJson({
    'bookingId': id,
    'spaceName': 'Studio $id',
    'providerName': 'Provider',
    'bookingDate': utc.toIso8601String().substring(0, 10),
    'startTime': '02:00:00',
    'endTime': '03:00:00',
    'status': status,
    'depositStatus': 'PENDING',
    'depositDueAt': '2027-01-01T04:30:00Z',
    'depositAmount': 30000,
    'totalAmount': 100000,
  });
}

void main() {
  final sync = AppDataSyncService();
  setUp(sync.resetForTesting);
  tearDown(sync.resetForTesting);

  testWidgets('new unpaid booking is visible after leaving payment',
      (tester) async {
    final today = TimezoneUtils.vietnamNow();
    final old = _booking('old', today.add(const Duration(days: 3)));
    final created = _booking('new', today.add(const Duration(days: 12)));
    final api = _BookingApi()..bookings = [old];
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: ScheduleScreen(bookingApiService: api),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Studio old'), findsOneWidget);

    api.bookings = [created, old];
    sync.notifyBookingCreated('new');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Studio new'), findsOneWidget);
    expect(find.text('Chờ đặt cọc'), findsOneWidget);

    await tester.ensureVisible(find.text('Studio new'));
    await tester.tap(find.text('Studio new'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Hủy Lịch Đặt'));
    await tester.pump();
    await tester.tap(find.text('Hủy Lịch Đặt'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Quay lại'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(api.cancellations, 0);
    await tester.ensureVisible(find.text('Thanh Toán'));
    await tester.pump();
    await tester.tap(find.text('Thanh Toán'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Thanh Toán Đặt Chỗ'), findsOneWidget);
    expect(find.textContaining('01/01/2027 11:30'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(api.cancellations, 0);
    expect(find.text('Studio new'), findsOneWidget);
    expect(find.text('Chờ đặt cọc'), findsOneWidget);
  });

  testWidgets('late older refresh cannot remove a new booking',
      (tester) async {
    final today = TimezoneUtils.vietnamNow();
    final old = _booking('old', today.add(const Duration(days: 3)));
    final created = _booking('new', today.add(const Duration(days: 12)));
    final api = _BookingApi()..delayRequests = true;
    final key = GlobalKey<ScheduleScreenState>();
    await tester.pumpWidget(MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: ScheduleScreen(key: key, bookingApiService: api),
    ));
    await tester.pump();
    sync.notifyBookingCreated('new');
    await tester.pump();
    expect(api.delayed.length, 2);
    api.delayed[1].complete(_page([created, old]));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Studio new'), findsOneWidget);
    api.delayed[0].complete(_page([old]));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Studio new'), findsOneWidget);
  });

  test('cancelled package remains visible on every segment date', () {
    final booking = BookingResponseDTO.fromJson({
      'status': 'CANCELLED',
      'segments': [
        {'status': 'CANCELLED', 'startAt': '2027-01-01T20:00:00Z'},
        {'status': 'CANCELLED', 'startAt': '2027-01-02T20:00:00Z'},
      ],
    });
    expect(ScheduleHelpers.bookingLocalDates(booking), [
      DateTime(2027, 1, 2),
      DateTime(2027, 1, 3),
    ]);
  });
}
