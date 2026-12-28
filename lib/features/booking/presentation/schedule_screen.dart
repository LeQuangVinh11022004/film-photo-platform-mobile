import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../services/booking_api_service.dart';
import '../services/review_api_service.dart';
import '../widgets/schedule_all_bookings_sheet.dart';
import '../widgets/schedule_booking_card.dart';
import '../widgets/schedule_booking_detail_sheet.dart';
import '../widgets/schedule_calendar_card.dart';
import '../widgets/schedule_formatters.dart';
import '../widgets/schedule_review_sheet.dart';
import '../widgets/booking_case_sheets.dart';
import 'booking_cases_screen.dart';
import 'space_detail_screen.dart';
import 'payment_screen.dart';

void _cancelLog(String message) {
  if (kDebugMode) {
    debugPrint('[CANCEL_BOOKING_UI] $message');
  }
}

enum _BookingLoadError { unavailable, unexpected }

class ScheduleScreen extends StatefulWidget {
  final BookingApiService? bookingApiService;

  const ScheduleScreen({super.key, this.bookingApiService});

  @override
  State<ScheduleScreen> createState() => ScheduleScreenState();
}

class ScheduleScreenState extends State<ScheduleScreen> {
  late final BookingApiService _bookingApiService;
  final ReviewApiService _reviewApiService = ReviewApiService();
  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.bookings, DataSyncTopic.reviews];

  /// Cho phép làm mới lịch đặt mà không cần hủy/tạo lại toàn bộ State của tab.
  Future<void> refreshBookings({bool silent = true}) =>
      _fetchBookings(silent: silent);

  DateTime _currentMonth = DateTime(2026, 11, 1);
  DateTime _selectedDate = DateTime(2026, 11, 20);
  int _statusFilterIndex =
      0; // 0: All, 1: Confirmed, 2: Pending/Awaiting Deposit, 3: Cancelled

  List<BookingResponseDTO> _bookings = [];
  Map<String, String> _spaceImageMap = {};
  Map<String, String> _spaceTypeMap = {};
  bool _isLoading = true;
  _BookingLoadError? _loadError;
  bool _isCancelling = false;
  bool _hasAutoSelectedInitialDate = false;
  int _fetchGeneration = 0;
  String? _pendingCreatedBookingId;

  @override
  void initState() {
    super.initState();
    _bookingApiService = widget.bookingApiService ?? BookingApiService();
    final now = TimezoneUtils.vietnamNow();
    _currentMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSyncChanged);
    _fetchBookings();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSyncChanged);
    super.dispose();
  }

  void _onDataSyncChanged() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      if (_syncService.latestCreatedBookingRevision >
          (_seenSyncRevisions[DataSyncTopic.bookings] ?? 0)) {
        _pendingCreatedBookingId = _syncService.latestCreatedBookingId;
      }
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _fetchBookings(silent: true);
    }
  }

  String _bookingsSignature(List<BookingResponseDTO> list) => list
      .map((b) =>
          '${b.bookingId}|${b.status}|${b.sessionStatus}|${b.depositStatus}|${b.bookingDate}|${b.startTime}|${b.endTime}|${b.spaceId}|${b.totalAmount}')
      .join(';');

  Future<void> _fetchBookings({bool silent = false}) async {
    final generation = ++_fetchGeneration;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final results = await Future.wait([
        _bookingApiService.getMyBookings(page: 1, pageSize: 50),
        _bookingApiService.searchAllSpaces(),
      ]);
      if (!mounted || generation != _fetchGeneration) return;

      final result = results[0] as PagedResponseDTO<BookingResponseDTO>?;
      final spaces = results[1] as List<PhotographerSpaceDetailResponseDTO>;

      final imgMap = <String, String>{};
      final typeMap = <String, String>{};
      for (final s in spaces) {
        final idKey = s.spaceId.trim().toLowerCase();
        if (idKey.isEmpty) continue;
        typeMap[idKey] =
            s.spaceType.trim().toUpperCase() == 'DARKROOM' ? 'DARKROOM' : 'STUDIO';
        if (s.images.isNotEmpty) {
          imgMap[idKey] = s.images.first.imageUrl;
        }
      }

      if (result != null) {
        final loaded = result.items;
        DateTime nextSelected = _selectedDate;
        DateTime nextMonth = _currentMonth;
        final createdId = _pendingCreatedBookingId;
        final created = createdId == null
            ? null
            : loaded.where((booking) => booking.bookingId == createdId).firstOrNull;
        final createdDate =
            created == null ? null : ScheduleHelpers.bookingLocalDate(created);

        if (createdDate != null) {
          nextSelected = createdDate;
          nextMonth = DateTime(createdDate.year, createdDate.month, 1);
          _pendingCreatedBookingId = null;
          _hasAutoSelectedInitialDate = true;
        } else if (!_hasAutoSelectedInitialDate && loaded.isNotEmpty) {
          _hasAutoSelectedInitialDate = true;
          final calendarLoaded = loaded
              .where((b) => b.status.toUpperCase() != 'CANCELLED')
              .toList();
          final hasToday = calendarLoaded.any(
            (b) => ScheduleHelpers.bookingLocalDates(b).any(
              (d) => ScheduleHelpers.isSameDay(d, _selectedDate),
            ),
          );
          if (!hasToday) {
            final parsedDates = calendarLoaded
                .expand(ScheduleHelpers.bookingLocalDates)
                .toList()
              ..sort();
            if (parsedDates.isNotEmpty) {
              final now = TimezoneUtils.vietnamNow();
              final nowDay = DateTime(now.year, now.month, now.day);
              final upcoming = parsedDates.firstWhere(
                (d) => !d.isBefore(nowDay),
                orElse: () => parsedDates.last,
              );
              nextSelected = upcoming;
              nextMonth = DateTime(upcoming.year, upcoming.month, 1);
            }
          }
        }

        final changed = !silent || _isLoading || _loadError != null ||
            createdDate != null ||
            _bookingsSignature(loaded) != _bookingsSignature(_bookings);
        if (changed) {
          setState(() {
            _bookings = loaded;
            _spaceImageMap = imgMap;
            _spaceTypeMap = typeMap;
            _selectedDate = nextSelected;
            _currentMonth = nextMonth;
            _isLoading = false;
            _loadError = null;
          });
        }
      } else {
        setState(() {
          _spaceImageMap = imgMap;
          _spaceTypeMap = typeMap;
          _isLoading = false;
          _loadError = _BookingLoadError.unavailable;
        });
      }
    } catch (e) {
      if (!mounted || generation != _fetchGeneration) return;
      debugPrint('Không thể tải lịch đặt: $e');
      setState(() {
        _isLoading = false;
        _loadError = _BookingLoadError.unexpected;
      });
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _currentMonth =
          DateTime(_currentMonth.year, _currentMonth.month + offset, 1);
      final daysInMonth =
          DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
      final clampedDay = _selectedDate.day.clamp(1, daysInMonth);
      _selectedDate =
          DateTime(_currentMonth.year, _currentMonth.month, clampedDay);
    });
  }

  List<BookingResponseDTO> get _calendarBookings {
    return _bookings
        .where((b) => b.status.toUpperCase() != 'CANCELLED')
        .toList();
  }

  List<BookingResponseDTO> get _bookingsForSelectedDate {
    return _calendarBookings.where((b) {
      return ScheduleHelpers.bookingLocalDates(b).any(
        (d) => ScheduleHelpers.isSameDay(d, _selectedDate),
      );
    }).toList();
  }

  bool _isOpeningDetail = false;

  Future<void> _handleCancelBooking(
    BuildContext sheetContext,
    BookingResponseDTO booking,
  ) async {
    _cancelLog(
      'Tap Hủy Lịch Đặt | bookingId=${booking.bookingId} | '
      'status=${booking.status} | depositStatus=${booking.depositStatus} | '
      'date=${booking.bookingDate} | time=${booking.startTime}-${booking.endTime} | '
      'isCancelling=$_isCancelling',
    );
    if (_isCancelling) return;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.tr('Hủy lịch đặt?', 'Cancel booking?')),
          content: Text(
            dialogContext.tr(
              'Bạn chỉ có thể hủy trước khi bắt đầu và check-in. '
              'Tiền cọc đã thanh toán được hoàn 100% trước ít nhất 48 giờ, '
              '50% từ 24 đến dưới 48 giờ, và không hoàn dưới 24 giờ. '
              'Với đơn dùng gói, lượt sử dụng có thể được hoàn lại.',
              'You can only cancel before the session starts and before check-in. '
              'Paid deposits are refunded 100% if cancelled at least 48 hours in advance, '
              '50% from 24 to under 48 hours, and non-refundable under 24 hours. '
              'For package bookings, the package use may be restored.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.tr('Quay lại', 'Back')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.tr('Xác nhận hủy', 'Confirm cancel')),
            ),
          ],
        ),
      );
      _cancelLog('Dialog result: confirmed=$confirmed | mounted=$mounted');
      if (confirmed != true || !mounted) return;

      setState(() => _isCancelling = true);

      final result = await _bookingApiService.cancelBooking(booking.bookingId);
      _cancelLog(
        'API result | success=${result['success']} | source=${result['source']} | '
        'statusCode=${result['statusCode']} | message=${result['message']} | '
        'rawBody=${result['rawBody']} | error=${result['error']}',
      );

      if (!mounted) return;

      if (sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }

      if (result['success'] == true) {
        final cancellation =
            result['cancellation'] as BookingCancellationResponseDTO;
        await _fetchBookings();
        if (!mounted) return;
        final refundStatusText = cancellation.refundStatus == 'PENDING_MANUAL'
            ? context.tr('chờ xử lý thủ công', 'pending manual processing')
            : cancellation.refundStatus;
        final refundMessage = cancellation.packageUseRestored
            ? context.tr(
                ' Lượt sử dụng gói đã được hoàn lại.',
                ' Package use has been restored.',
              )
            : cancellation.refundAmount > 0
                ? context.tr(
                    ' Tiền hoàn: ${ScheduleHelpers.formatCurrency(cancellation.refundAmount)} ($refundStatusText).',
                    ' Refund: ${ScheduleHelpers.formatCurrency(cancellation.refundAmount)} ($refundStatusText).',
                  )
                : '';
        toastification.show(
          context: context,
          type: ToastificationType.success,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Đã hủy lịch đặt thành công!',
              'Booking cancelled successfully!',
            ),
          ),
          description:
              refundMessage.isNotEmpty ? Text(refundMessage.trim()) : null,
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 4),
          showProgressBar: false,
        );
      } else {
        final source = result['source']?.toString() ?? 'UNKNOWN';
        final statusCode = result['statusCode']?.toString() ?? '';
        final message = result['message']?.toString() ??
            context.tr('Không thể hủy lịch đặt.', 'Unable to cancel booking.');
        _cancelLog(
          'Cancel failed ($source${statusCode.isNotEmpty ? ' $statusCode' : ''}): $message',
        );
        toastification.show(
          context: context,
          type: ToastificationType.error,
          style: ToastificationStyle.flatColored,
          title: Text(
            source == 'BE' && statusCode.isNotEmpty
                ? context.tr(
                    'Hủy lịch thất bại (BE $statusCode)',
                    'Cancellation failed (BE $statusCode)',
                  )
                : context.tr(
                    'Hủy lịch thất bại ($source)',
                    'Cancellation failed ($source)',
                  ),
          ),
          description: Text(message),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 5),
          showProgressBar: false,
        );
      }
    } catch (e, stackTrace) {
      _cancelLog('FE Exception in _handleCancelBooking: $e\n$stackTrace');
      if (sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }
      if (mounted) {
        toastification.show(
          context: context,
          type: ToastificationType.error,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Lỗi FE khi hủy lịch đặt',
              'Client error cancelling booking',
            ),
          ),
          description: Text('$e'),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 5),
          showProgressBar: false,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCancelling = false);
      }
    }
  }

  Future<void> _showBookingDetailModal(BookingResponseDTO initialBooking) async {
    if (_isOpeningDetail) return;
    _isOpeningDetail = true;
    BookingResponseDTO booking = initialBooking;
    try {
      // Gọi API GET /api/photographer/bookings/{bookingId} để lấy chi tiết mới nhất
      final fresh =
          await _bookingApiService.getBookingDetail(initialBooking.bookingId);
      if (fresh != null) {
        booking = fresh;
      }
    } finally {
      _isOpeningDetail = false;
    }
    if (!mounted) return;

    await showScheduleBookingDetailSheet(
      context: context,
      booking: booking,
      spaceImageUrl:
          ScheduleHelpers.resolveSpaceImage(booking, _spaceImageMap),
      isCancelling: _isCancelling,
      onPayPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PaymentScreen(
              bookingId: booking.bookingId,
              customItemName: booking.spaceName.isNotEmpty
                  ? booking.spaceName
                  : null,
              totalAmount: booking.depositAmount > 0
                  ? booking.depositAmount
                  : booking.totalAmount,
              timeSlot: ScheduleHelpers.formatTimeSlot(booking),
              bookingDate: ScheduleHelpers.bookingLocalDate(booking),
              depositDueAt: booking.depositDueAt,
            ),
          ),
        ).then((_) => _fetchBookings());
      },
      onReviewPressed: () => _showReviewBookingModal(booking),
      onContactHostPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Đang kết nối tới ${booking.providerName}...',
                'Connecting to ${booking.providerName}...',
              ),
            ),
          ),
        );
      },
      onCancelPressed: (sheetContext) {
        _cancelLog(
          'Button Hủy Lịch Đặt pressed | bookingId=${booking.bookingId} | sheetMounted=${sheetContext.mounted}',
        );
        _handleCancelBooking(sheetContext, booking);
      },
      onReportDamagePressed: canReportBookingDamage(booking)
          ? () async {
              final report = await showReportDamageSheet(
                context: context,
                preselectedBooking: booking,
              );
              if (report != null && mounted) {
                toastification.show(
                  context: context,
                  type: ToastificationType.success,
                  style: ToastificationStyle.flatColored,
                  title: Text(
                    context.tr(
                      'Đã gửi báo cáo hư hỏng!',
                      'Damage report submitted!',
                    ),
                  ),
                  alignment: Alignment.topCenter,
                  autoCloseDuration: const Duration(seconds: 3),
                  showProgressBar: false,
                );
              }
            }
          : null,
      onOpenDisputePressed: () async {
        final dispute = await showOpenDisputeSheet(
          context: context,
          preselectedBooking: booking,
        );
        if (dispute != null && mounted) {
          toastification.show(
            context: context,
            type: ToastificationType.success,
            style: ToastificationStyle.flatColored,
            title: Text(
              context.tr(
                'Đã gửi khiếu nại!',
                'Dispute opened!',
              ),
            ),
            alignment: Alignment.topCenter,
            autoCloseDuration: const Duration(seconds: 3),
            showProgressBar: false,
          );
        }
      },
    );
  }

  /// POST /api/photographer/bookings/{bookingId}/review
  Future<void> _showReviewBookingModal(BookingResponseDTO booking) async {
    final spaceType = ScheduleHelpers.resolveSpaceType(booking, _spaceTypeMap);

    if (booking.spaceId.length >= 32) {
      final existingPage = spaceType == 'DARKROOM'
          ? await _reviewApiService.getDarkroomReviews(
              darkroomId: booking.spaceId,
              page: 1,
              pageSize: 100,
            )
          : await _reviewApiService.getStudioReviews(
              studioId: booking.spaceId,
              page: 1,
              pageSize: 100,
            );
      if (!mounted) return;
      final alreadyReviewed = (existingPage?.items ?? []).any(
        (r) =>
            r.bookingId.trim().toLowerCase() ==
            booking.bookingId.trim().toLowerCase(),
      );
      if (alreadyReviewed) {
        toastification.show(
          context: context,
          type: ToastificationType.info,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Đơn này đã được đánh giá',
              'This booking was already reviewed',
            ),
          ),
          description: Text(
            context.tr(
              'Bạn đã gửi đánh giá cho đơn đặt chỗ tại "${booking.spaceName}" rồi.',
              'You have already submitted a review for your booking at "${booking.spaceName}".',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 3),
          showProgressBar: false,
        );
        return;
      }
    }

    final submitted = await showScheduleReviewSheet(
      context: context,
      booking: booking,
      resolvedSpaceType: spaceType,
      reviewApiService: _reviewApiService,
    );

    if (submitted == true && mounted) {
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Đã gửi đánh giá!', 'Review submitted!')),
        description: Text(
          context.tr(
            'Cảm ơn bạn đã đánh giá ${booking.spaceName}.',
            'Thank you for reviewing ${booking.spaceName}.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
      final spaceItem = BookingItem.fromJson({
        'resourceId': booking.spaceId,
        'name': booking.spaceName,
        'resourceType': spaceType,
      });
      Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(arguments: spaceItem),
          builder: (_) => const SpaceDetailScreen(),
        ),
      );
    }
  }

  void _showAllSchedulesModal() {
    showScheduleAllBookingsSheet(
      context: context,
      bookings: _bookings,
      initialFilterIndex: _statusFilterIndex,
      resolveSpaceImage: (booking) =>
          ScheduleHelpers.resolveSpaceImage(booking, _spaceImageMap),
      onFilterChanged: (index) {
        setState(() => _statusFilterIndex = index);
      },
      onSelectBooking: _showBookingDetailModal,
    );
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    final dayBookings = _bookingsForSelectedDate;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          context.tr('Quản Lý Lịch Đặt Chỗ', 'Booking Schedule'),
        ),
        actions: [
          IconButton(
            tooltip: context.tr(
              'Khiếu nại & Báo cáo hư hỏng',
              'Disputes & Damage Reports',
            ),
            icon: const Icon(Icons.gavel_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingCasesScreen(
                    bookingApiService: _bookingApiService,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _fetchBookings,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScheduleCalendarCard(
                  currentMonth: _currentMonth,
                  selectedDate: _selectedDate,
                  bookings: _calendarBookings,
                  onChangeMonth: _changeMonth,
                  onSelectDate: (cellDate) {
                    setState(() => _selectedDate = cellDate);
                  },
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.tr(
                        'Lịch đặt ngày ${_selectedDate.day}/${_selectedDate.month}',
                        'Bookings for ${_selectedDate.day}/${_selectedDate.month}',
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                    GestureDetector(
                      onTap: _showAllSchedulesModal,
                      child: Text(
                        context.tr(
                          'Xem tất cả (${_bookings.length})',
                          'View all (${_bookings.length})',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_loadError != null)
                  Container(
                    padding: const EdgeInsets.all(24),
                    alignment: Alignment.center,
                    child: Column(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 44,
                          color: AppColors.textHint,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _loadError == _BookingLoadError.unavailable
                              ? context.tr(
                                  'Không thể tải danh sách lịch đặt.',
                                  'Unable to load bookings.',
                                )
                              : context.tr(
                                  'Đã xảy ra lỗi khi tải lịch đặt.',
                                  'An error occurred while loading bookings.',
                                ),
                          style: TextStyle(
                            color: context.textSecColor,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _fetchBookings,
                          child: Text(context.tr('Thử lại', 'Retry')),
                        ),
                      ],
                    ),
                  )
                else if (dayBookings.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    alignment: Alignment.center,
                    child: Column(
                      children: [
                        const Icon(
                          Icons.event_busy_rounded,
                          size: 48,
                          color: AppColors.textHint,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr(
                            'Ngày này chưa có lịch đặt',
                            'No bookings on this date',
                          ),
                          style: TextStyle(
                            color: context.textSecColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.builder(
                    key: ValueKey(
                      'day_${_selectedDate.year}_${_selectedDate.month}_${_selectedDate.day}',
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: dayBookings.length,
                    itemBuilder: (context, index) {
                      final booking = dayBookings[index];
                      return ScheduleBookingCard(
                        booking: booking,
                        spaceImageUrl: ScheduleHelpers.resolveSpaceImage(
                          booking,
                          _spaceImageMap,
                        ),
                        onTap: () => _showBookingDetailModal(booking),
                      );
                    },
                  )
                      .animate(
                        key: ValueKey(
                          'day_${_selectedDate.year}_${_selectedDate.month}_${_selectedDate.day}',
                        ),
                      )
                      .fadeIn(duration: 300.ms)
                      .slideY(begin: 0.08),
                const SizedBox(height: 120),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
