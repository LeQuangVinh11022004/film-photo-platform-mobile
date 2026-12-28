import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../services/booking_api_service.dart';
import '../widgets/booking_flow_addons_step.dart';
import '../widgets/booking_flow_checkout_step.dart';
import '../widgets/booking_flow_date_time_step.dart';
import '../widgets/booking_flow_step_header.dart';
import 'payment_screen.dart';

class BookingFlowScreen extends StatefulWidget {
  final BookingItem item;
  final BookingApiService? bookingApiService;
  const BookingFlowScreen({
    super.key,
    required this.item,
    this.bookingApiService,
  });

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  late final BookingApiService _bookingApiService;
  int _currentStep = 0;
  final PageController _pageController = PageController();
  bool _isSubmitting = false;

  // Step 1: Add-ons / Space Equipment & Darkroom Chemicals state
  final List<String> _selectedAddons = [];
  late List<Map<String, dynamic>> _availableAddons;
  List<PhotographerEquipmentResponseDTO> _liveEquipment = [];
  List<PhotographerAvailableChemicalResponseDTO> _liveChemicals = [];
  final Map<String, int> _selectedChemicalQuantities = {};
  bool _isLoadingEquipment = false;
  bool _hasLoadedLiveEquipment = false;
  final Map<String, int> _equipmentAvailabilityCounts = {};
  int _equipmentRequestGeneration = 0;

  // Step 2: Date & Time state
  DateTime _selectedDate = TimezoneUtils.vietnamNow().add(
    const Duration(days: 1),
  );
  int _selectedTimeSlotIndex = 0;
  List<Map<String, dynamic>> _liveAvailableSlots = [];
  List<PhotographerPackageSubscriptionResponseDTO> _matchingSubscriptions = [];
  PhotographerPackageSubscriptionResponseDTO? _selectedSubscription;

  // Hourly Booking mode state (Backend v10)
  bool _isHourlyMode = false;
  bool _isLoadingHourly = false;
  bool _isQuotingHourly = false;
  List<HourlyAvailabilityWindowDTO> _hourlyWindows = [];
  int _selectedHourlyWindowIndex = 0;
  DateTime? _selectedHourlyStartUtc;
  DateTime? _selectedHourlyEndUtc;
  HourlySpaceQuoteDTO? _hourlyQuote;
  String? _hourlyQuoteError;
  int _hourlyQuoteGeneration = 0;

  bool get _supportsHourlyBooking => _resolvedSpaceId.length >= 32;

  Map<String, dynamic>? get _activeHourlySlotMap {
    final startUtc = _selectedHourlyStartUtc;
    final endUtc = _selectedHourlyEndUtc;
    final quote = _hourlyQuote;
    if (startUtc == null ||
        endUtc == null ||
        quote == null ||
        !endUtc.isAfter(startUtc)) {
      return null;
    }
    final localStart = TimezoneUtils.vietnamTime(startUtc);
    final localEnd = TimezoneUtils.vietnamTime(endUtc);
    final diffMinutes = endUtc.difference(startUtc).inMinutes;
    final hours = (diffMinutes / 60).ceil();
    return {
      'slot':
          '${DateFormat('HH:mm').format(localStart)} - ${DateFormat('HH:mm').format(localEnd)}',
      'hours': hours > 0 ? hours : 1,
      'durationHours': diffMinutes / 60.0,
      'durationLabel':
          TimezoneUtils.formatDurationLabel(diffMinutes, compact: true),
      'durationText': TimezoneUtils.formatDurationLabel(diffMinutes),
      'price': quote.spacePrice,
      'availabilityId': '',
      'startAt': startUtc,
      'endAt': endUtc,
      'isHourly': true,
    };
  }

  List<Map<String, dynamic>> get _timeSlots {
    final sourceSlots = _liveAvailableSlots;
    if (sourceSlots.isEmpty) {
      return [];
    }

    final formattedSlots = <Map<String, dynamic>>[];
    for (int i = 0; i < sourceSlots.length; i++) {
      final slotMap = sourceSlots[i];
      final availabilityId = slotMap['availabilityId']?.toString() ?? '';

      DateTime? startAt;
      DateTime? endAt;

      final rawStart = slotMap['startAt'];
      if (rawStart is DateTime) {
        startAt = rawStart.isUtc ? rawStart : rawStart.toUtc();
      } else if (rawStart is String) {
        startAt = TimezoneUtils.parseUtcIsoDate(rawStart);
      }

      final rawEnd = slotMap['endAt'];
      if (rawEnd is DateTime) {
        endAt = rawEnd.isUtc ? rawEnd : rawEnd.toUtc();
      } else if (rawEnd is String) {
        endAt = TimezoneUtils.parseUtcIsoDate(rawEnd);
      }

      if (startAt != null && endAt != null) {
        final localStart = TimezoneUtils.vietnamTime(startAt);
        final localEnd = TimezoneUtils.vietnamTime(endAt);

        if (localStart.year == _selectedDate.year &&
            localStart.month == _selectedDate.month &&
            localStart.day == _selectedDate.day) {
          final startFormatted = DateFormat('HH:mm').format(localStart);
          final endFormatted = DateFormat('HH:mm').format(localEnd);
          final diffMinutes = localEnd.difference(localStart).inMinutes;
          final hours = (diffMinutes / 60).round();

          formattedSlots.add({
            'slot': '$startFormatted - $endFormatted',
            'hours': hours > 0 ? hours : 1,
            'durationHours': diffMinutes / 60,
            'durationLabel': TimezoneUtils.formatDurationLabel(
              diffMinutes,
              compact: true,
            ),
            'durationText': TimezoneUtils.formatDurationLabel(diffMinutes),
            'price': slotMap['price'],
            'availabilityId': availabilityId,
            'startAt': startAt.toUtc(),
            'endAt': endAt.toUtc(),
          });
        }
      }
    }

    formattedSlots.sort((a, b) {
      final aStart = a['startAt'] as DateTime?;
      final bStart = b['startAt'] as DateTime?;
      if (aStart == null || bStart == null) return 0;
      return aStart.compareTo(bStart);
    });

    return formattedSlots;
  }

  double _calculateBasePrice(Map<String, dynamic> slot, double durationHours) {
    final slotPrice = (slot['price'] as num?)?.toDouble();
    if (slotPrice != null) {
      return slotPrice;
    }
    return widget.item.pricePerHour * durationHours;
  }

  String _addonKey(Map<String, dynamic> addon) {
    final eqId = addon['equipmentId']?.toString() ?? '';
    return eqId.isNotEmpty ? eqId : (addon['name']?.toString() ?? '');
  }

  double _calculateAddonPrice([double durationHours = 1]) {
    double addonPrice = 0;
    for (var a in _availableAddons) {
      if (_selectedAddons.contains(_addonKey(a))) {
        final unitPrice = (a['price'] as num).toDouble();
        final isPerHour = a['isPerHour'] == true;
        addonPrice += isPerHour ? unitPrice * durationHours : unitPrice;
      }
    }
    return addonPrice;
  }

  double _calculateChemicalPrice() {
    double total = 0;
    for (final chem in _liveChemicals) {
      final qty = _selectedChemicalQuantities[chem.chemicalId] ?? 0;
      if (qty > 0) {
        final stockUnits = chem.stockUnitsForMilliliters(qty);
        if (stockUnits != null) total += chem.effectiveUnitPrice * stockUnits;
      }
    }
    return total;
  }

  List<BookingChemicalRequestDTO> _getSelectedChemicalRequests() {
    final list = <BookingChemicalRequestDTO>[];
    for (final chem in _liveChemicals) {
      final qty = _selectedChemicalQuantities[chem.chemicalId] ?? 0;
      final stockUnits = chem.stockUnitsForMilliliters(qty);
      if (qty > 0 && stockUnits != null && chem.chemicalId.length >= 32) {
        list.add(
          BookingChemicalRequestDTO(
            chemicalId: chem.chemicalId,
            quantity: stockUnits,
          ),
        );
      }
    }
    return list;
  }

  bool get _isDarkroomSpace =>
      widget.item.category == BookingCategory.darkroom ||
      widget.item.parentSpaceType?.toUpperCase() == 'DARKROOM';

  List<String> _getSelectedEquipmentIds() {
    final ids = <String>[];
    for (final a in _availableAddons) {
      if (_selectedAddons.contains(_addonKey(a))) {
        final eqId = a['equipmentId']?.toString() ?? '';
        if (eqId.length >= 32 && !ids.contains(eqId)) {
          ids.add(eqId);
        }
      }
    }
    return ids;
  }

  IconData _resolveEquipmentIcon(PhotographerEquipmentResponseDTO eq) {
    final lowerCat = eq.category.toLowerCase();
    final lowerType = eq.equipmentType.toLowerCase();
    final lowerName = eq.name.toLowerCase();
    if (lowerCat.contains('light') ||
        lowerType.contains('light') ||
        lowerName.contains('đèn') ||
        lowerName.contains('flash') ||
        lowerName.contains('strobe')) {
      return Icons.flash_on_rounded;
    }
    if (lowerCat.contains('camera') ||
        lowerType.contains('camera') ||
        lowerName.contains('máy ảnh') ||
        lowerName.contains('leica') ||
        lowerName.contains('hasselblad') ||
        lowerName.contains('nikon') ||
        lowerName.contains('canon')) {
      return Icons.camera_alt_rounded;
    }
    if (lowerCat.contains('lens') || lowerName.contains('lens')) {
      return Icons.camera_rounded;
    }
    if (lowerCat.contains('chemical') ||
        lowerCat.contains('darkroom') ||
        lowerType.contains('enlarger') ||
        lowerName.contains('enlarger') ||
        lowerName.contains('tráng') ||
        lowerName.contains('rọi')) {
      return Icons.science_rounded;
    }
    if (lowerCat.contains('backdrop') ||
        lowerName.contains('phông') ||
        lowerName.contains('background')) {
      return Icons.format_paint_rounded;
    }
    return Icons.precision_manufacturing_rounded;
  }

  @override
  void initState() {
    super.initState();
    _bookingApiService = widget.bookingApiService ?? BookingApiService();
    _liveAvailableSlots = List<Map<String, dynamic>>.from(
      widget.item.availableSlots,
    );
    _initAddons();
    _initSelectedDate();
    _syncLiveSlotsSubscriptionsAndEquipment(isInitial: true);
  }

  String get _resolvedSpaceId {
    if (widget.item.category == BookingCategory.equipment &&
        widget.item.parentSpaceId != null &&
        widget.item.parentSpaceId!.trim().isNotEmpty) {
      return widget.item.parentSpaceId!.trim();
    }
    return widget.item.id.trim();
  }

  Future<void> _syncLiveSlotsSubscriptionsAndEquipment({
    bool isInitial = false,
  }) async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) {
      await Future.delayed(const Duration(milliseconds: 300));
      return;
    }

    setState(() => _isLoadingEquipment = true);

    try {
      var subscriptionsFailed = false;
      final results = await Future.wait([
        _bookingApiService.getAvailableSlots(spaceId: spaceId),
        _bookingApiService.getPackageSubscriptions().catchError((Object e) {
          debugPrint('Không thể tải gói đã đăng ký: $e');
          subscriptionsFailed = true;
          return <PhotographerPackageSubscriptionResponseDTO>[];
        }),
        _bookingApiService.getEquipmentForSpace(
          spaceId: spaceId,
          page: 1,
          pageSize: 50,
        ),
        if (_isDarkroomSpace)
          _bookingApiService.getAvailableDarkroomChemicals(spaceId)
        else
          Future.value(<PhotographerAvailableChemicalResponseDTO>[]),
      ]);

      if (!mounted) return;
      if (subscriptionsFailed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Không thể tải gói đã đăng ký. Bạn vẫn có thể đặt lịch thông thường.',
                'Unable to load subscribed packages. You can still book normally.',
              ),
            ),
          ),
        );
      }

      final apiSlots = results[0] as List<ProviderSpaceAvailabilityResponseDTO>;
      final apiSubs =
          results[1] as List<PhotographerPackageSubscriptionResponseDTO>;
      final equipPage =
          results[2] as PagedResponseDTO<PhotographerEquipmentResponseDTO>?;
      final apiChemicals =
          results[3] as List<PhotographerAvailableChemicalResponseDTO>;

      setState(() {
        _liveChemicals = apiChemicals;
        _selectedChemicalQuantities.removeWhere(
          (id, qty) => !apiChemicals.any(
            (c) =>
                c.chemicalId == id &&
                c.availableMilliliterAmounts.contains(qty),
          ),
        );
      });

      final converted = <Map<String, dynamic>>[];
      for (final s in apiSlots) {
        final utcRange = s.utcTimeRange;
        if (utcRange == null) continue;
        converted.add({
          'availabilityId': s.availabilityId,
          'startAt': utcRange.start.toIso8601String(),
          'endAt': utcRange.end.toIso8601String(),
          'price': s.price,
        });
      }
      setState(() {
        _liveAvailableSlots = converted;
      });
      if (isInitial && _timeSlots.isEmpty && converted.isNotEmpty) {
        _initSelectedDateFromSource(converted);
      }

      if (equipPage != null) {
        _applyLiveEquipmentList(equipPage.items);
      }

      final currentSlots = _timeSlots;
      if (_selectedTimeSlotIndex >= currentSlots.length) {
        setState(() {
          _selectedTimeSlotIndex = 0;
        });
      }
      if (currentSlots.isNotEmpty) {
        final safeIdx = _selectedTimeSlotIndex < currentSlots.length
            ? _selectedTimeSlotIndex
            : 0;
        final currentAvailId =
            currentSlots[safeIdx]['availabilityId']?.toString() ?? '';
        if (currentAvailId.length >= 32) {
          await _refreshEquipmentForAvailabilitySlot(currentAvailId);
        }
      }

      final activeMatching = apiSubs.where((sub) {
        if (sub.status.toUpperCase() != 'ACTIVE' ||
            sub.remainingUsesThisPeriod <= 0) {
          return false;
        }
        // Luồng đặt nhanh 1 phòng chỉ áp dụng trực tiếp cho gói 1 bước (stepOrder duy nhất).
        // Các gói combo nhiều bước được đặt tại màn Gói Dịch Vụ để chọn đủ các bước theo thứ tự.
        final distinctSteps = sub.items.map((i) => i.stepOrder).toSet();
        if (distinctSteps.length != 1) {
          return false;
        }
        return sub.items.any((i) => i.matchesSpace(spaceId));
      }).toList();

      if (mounted) {
        setState(() {
          _matchingSubscriptions = activeMatching;
          if (_selectedSubscription != null) {
            _selectedSubscription = activeMatching
                .where(
                  (s) =>
                      s.subscriptionId == _selectedSubscription!.subscriptionId,
                )
                .firstOrNull;
          }
        });
      }
      if (_isHourlyMode) {
        await _loadHourlyWindowsForSelectedDate();
      }
    } catch (e) {
      debugPrint('Không thể đồng bộ dữ liệu đặt lịch: $e');
      if (mounted) {
        setState(() => _liveAvailableSlots = []);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Không thể tải dữ liệu đặt lịch. Vui lòng thử lại.',
                'Unable to load booking data. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingEquipment = false);
      }
    }
  }

  void _applyLiveEquipmentList(List<PhotographerEquipmentResponseDTO> items) {
    if (!mounted) return;
    if (items.isEmpty) {
      setState(() {
        _liveEquipment = [];
        _initAddons();
        _selectedAddons.clear();
        _hasLoadedLiveEquipment = true;
      });
      return;
    }

    final mapped = items.map((eq) {
      final price = eq.effectiveHourlyPrice;
      return <String, dynamic>{
        'equipmentId': eq.equipmentId,
        'equipmentUnitId': eq.equipmentUnitId,
        'equipmentAvailabilityId': eq.equipmentAvailabilityId,
        'name': eq.name,
        'category': eq.category,
        'equipmentType': eq.equipmentType,
        'variant': eq.variant,
        'description': eq.description,
        'price': price,
        'isIncludedInSpaceRate': eq.isIncludedInSpaceRate,
        'isPerHour': true,
        'icon': _resolveEquipmentIcon(eq),
      };
    }).toList();

    setState(() {
      _liveEquipment = items;
      _availableAddons = mapped;
      _hasLoadedLiveEquipment = true;
      final validKeys = mapped.map(_addonKey).toSet();
      _selectedAddons.removeWhere((k) => !validKeys.contains(k));
      if (widget.item.category == BookingCategory.equipment) {
        for (final m in mapped) {
          final key = _addonKey(m);
          if (m['equipmentId']?.toString().toLowerCase() ==
                  widget.item.id.trim().toLowerCase() &&
              !_selectedAddons.contains(key)) {
            _selectedAddons.add(key);
          }
        }
      }
    });
  }

  /// Gọi GET /api/photographer/spaces/{spaceId}/equipment?availabilityId={availabilityId}
  /// và GET /api/photographer/equipment/{equipmentId}/availability để đồng bộ thiết bị trống theo khung giờ
  Future<void> _refreshEquipmentForAvailabilitySlot(
    String availabilityId,
  ) async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32 || availabilityId.length < 32) return;
    final generation = ++_equipmentRequestGeneration;
    final fromDate = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final toDate = DateFormat('yyyy-MM-dd')
        .format(_selectedDate.add(const Duration(days: 7)));
    setState(() => _equipmentAvailabilityCounts.clear());

    try {
      final equipPage = await _bookingApiService.getEquipmentForSpace(
        spaceId: spaceId,
        availabilityId: availabilityId,
        page: 1,
        pageSize: 50,
      );
      if (!mounted || generation != _equipmentRequestGeneration) return;
      if (equipPage != null) {
        _applyLiveEquipmentList(equipPage.items);
        final startWindow = TimezoneUtils.vietnamDateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
        );
        final endWindow = startWindow.add(const Duration(days: 8));
        final counts = await Future.wait(
          equipPage.items.map((eq) async {
            final slots = await _bookingApiService.getEquipmentAvailability(
              equipmentId: eq.equipmentId,
              fromDate: fromDate,
              toDate: toDate,
            );
            final localFiltered = slots.where((s) {
              final localStart = s.startAt == null
                  ? null
                  : TimezoneUtils.vietnamTime(s.startAt!);
              if (localStart == null) return false;
              return !localStart.isBefore(startWindow) &&
                  localStart.isBefore(endWindow);
            }).length;
            return MapEntry(eq.equipmentId, localFiltered);
          }),
        );
        if (!mounted || generation != _equipmentRequestGeneration) return;
        setState(() => _equipmentAvailabilityCounts.addEntries(counts));
      }
    } catch (e) {
      debugPrint('Error refreshing space equipment: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _initSelectedDate() {
    _initSelectedDateFromSource(
      _liveAvailableSlots.isNotEmpty
          ? _liveAvailableSlots
          : widget.item.availableSlots,
    );
  }

  void _initSelectedDateFromSource(List<Map<String, dynamic>> source) {
    if (source.isNotEmpty) {
      final firstSlot = source.first;
      final rawStart = firstSlot['startAt'];
      DateTime? startAt;
      if (rawStart is DateTime) {
        startAt = rawStart.isUtc ? rawStart : rawStart.toUtc();
      } else if (rawStart is String) {
        startAt = TimezoneUtils.parseUtcIsoDate(rawStart);
      }
      if (startAt != null) {
        final localStart = TimezoneUtils.vietnamTime(startAt);
        setState(() {
          _selectedDate = DateTime(
            localStart.year,
            localStart.month,
            localStart.day,
          );
        });
      }
    }
  }

  void _initAddons() {
    if (widget.item.id.trim().length >= 32) {
      _availableAddons = [];
      return;
    }
    if (widget.item.category == BookingCategory.studio) {
      _availableAddons = [
        {
          'name': appTr('Đèn Flash Profoto B10', 'Profoto B10 Flash'),
          'price': 150000,
          'icon': Icons.flash_on_rounded,
        },
        {
          'name': appTr(
            'Background Vải Canvas (Nhiều màu)',
            'Canvas Backdrop (Multi-color)',
          ),
          'price': 50000,
          'icon': Icons.format_paint_rounded,
        },
        {
          'name': appTr(
            'Máy ảnh Leica M6 (Kèm lens)',
            'Leica M6 Camera (With lens)',
          ),
          'price': 200000,
          'icon': Icons.camera_alt_rounded,
        },
        {
          'name': appTr(
            'Kỹ thuật viên hỗ trợ ánh sáng',
            'Lighting Assistant Technician',
          ),
          'price': 300000,
          'icon': Icons.person_rounded,
        },
      ];
    } else if (widget.item.category == BookingCategory.darkroom) {
      _availableAddons = [
        {
          'name': appTr('Hóa chất tráng màu C41', 'C-41 Color Chemicals'),
          'price': 100000,
          'icon': Icons.science_rounded,
        },
        {
          'name': appTr('Hóa chất đen trắng D-76', 'D-76 B&W Chemicals'),
          'price': 80000,
          'icon': Icons.science_outlined,
        },
        {
          'name': appTr(
            'Giấy rọi ảnh Ilford (10 tờ)',
            'Ilford Photo Paper (10 sheets)',
          ),
          'price': 150000,
          'icon': Icons.insert_drive_file_rounded,
        },
      ];
    } else {
      _availableAddons = [
        {
          'name': appTr('Chân máy Manfrotto', 'Manfrotto Tripod'),
          'price': 50000,
          'icon': Icons.camera_rounded,
        },
        {
          'name': appTr('Dây bấm mềm', 'Cable Shutter Release'),
          'price': 20000,
          'icon': Icons.settings_input_component_rounded,
        },
      ];
    }
  }

  Future<void> _loadHourlyWindowsForSelectedDate() async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) return;
    setState(() {
      _isLoadingHourly = true;
      _hourlyQuoteError = null;
    });
    final windows = await _bookingApiService.getHourlyAvailabilityForLocalDate(
      spaceId: spaceId,
      localDate: _selectedDate,
    );
    if (!mounted) return;
    if (windows.isEmpty) {
      setState(() {
        _hourlyWindows = [];
        _selectedHourlyWindowIndex = 0;
        _selectedHourlyStartUtc = null;
        _selectedHourlyEndUtc = null;
        _hourlyQuote = null;
        _isLoadingHourly = false;
      });
      return;
    }
    final first = windows.first;
    final defaultEnd =
        first.startAt.add(Duration(hours: first.minBookingHours));
    final clampedEnd =
        defaultEnd.isAfter(first.endAt) ? first.endAt : defaultEnd;
    setState(() {
      _hourlyWindows = windows;
      _selectedHourlyWindowIndex = 0;
      _selectedHourlyStartUtc = first.startAt;
      _selectedHourlyEndUtc = clampedEnd;
      _isLoadingHourly = false;
    });
    await _refreshHourlyQuoteAndEquipment(first.startAt, clampedEnd);
  }

  Future<void> _refreshHourlyQuoteAndEquipment(
    DateTime startUtc,
    DateTime endUtc,
  ) async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32 ||
        !HourlyBookingPeriodDTO.isValidSameUtcDayRange(startUtc, endUtc)) {
      return;
    }
    final gen = ++_hourlyQuoteGeneration;
    final eqGen = ++_equipmentRequestGeneration;
    final period = HourlyBookingPeriodDTO.fromUtcRange(
      spaceId: spaceId,
      startUtc: startUtc,
      endUtc: endUtc,
    );
    setState(() {
      _selectedHourlyStartUtc = startUtc;
      _selectedHourlyEndUtc = endUtc;
      _isQuotingHourly = true;
      _hourlyQuoteError = null;
    });

    final results = await Future.wait([
      _bookingApiService.quoteHourlyBooking(period),
      _bookingApiService.getEquipmentForSpace(
        spaceId: spaceId,
        hourlyPeriod: period,
        page: 1,
        pageSize: 50,
      ),
    ]);
    if (!mounted || gen != _hourlyQuoteGeneration) return;

    final quoteRes = results[0] as Map<String, dynamic>;
    final equipPage =
        results[1] as PagedResponseDTO<PhotographerEquipmentResponseDTO>?;

    if (equipPage != null && eqGen == _equipmentRequestGeneration) {
      _applyLiveEquipmentList(equipPage.items);
    }

    setState(() {
      _isQuotingHourly = false;
      if (quoteRes['success'] == true &&
          quoteRes['quote'] is HourlySpaceQuoteDTO) {
        _hourlyQuote = quoteRes['quote'] as HourlySpaceQuoteDTO;
        _hourlyQuoteError = null;
      } else {
        _hourlyQuote = null;
        _hourlyQuoteError = quoteRes['message']?.toString();
      }
    });
  }

  void _nextStep() {
    if (_isLoadingEquipment || _isLoadingHourly || _isQuotingHourly) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đang tải dữ liệu đặt lịch, vui lòng chờ.',
              'Loading booking data, please wait.',
            ),
          ),
        ),
      );
      return;
    }
    if (_currentStep == 0) {
      if (_isHourlyMode) {
        if (_activeHourlySlotMap == null) {
          toastification.show(
            context: context,
            type: ToastificationType.warning,
            style: ToastificationStyle.flatColored,
            title: Text(
              context.tr(
                'Khung giờ linh hoạt chưa khả dụng',
                'Hourly time range unavailable',
              ),
            ),
            description: Text(
              _hourlyQuoteError ??
                  context.tr(
                    'Vui lòng chọn dải giờ hợp lệ có báo giá trước khi tiếp tục.',
                    'Please select a valid hourly range with a quote before continuing.',
                  ),
            ),
            alignment: Alignment.topCenter,
            autoCloseDuration: const Duration(seconds: 3),
            showProgressBar: false,
          );
          return;
        }
      } else if (_timeSlots.isEmpty) {
        toastification.show(
          context: context,
          type: ToastificationType.warning,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Không có khung giờ khả dụng',
              'No available time slots',
            ),
          ),
          description: Text(
            context.tr(
              'Ngày bạn chọn hiện không có khung giờ trống. Vui lòng chọn ngày khác.',
              'There are no open time slots for the selected date. Please choose another date.',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 3),
          showProgressBar: false,
        );
        return;
      }
    }

    if (_currentStep < 2) {
      _pageController.nextPage(duration: 300.ms, curve: Curves.easeInOut);
      setState(() => _currentStep++);
    } else {
      _submitBooking();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageController.previousPage(duration: 300.ms, curve: Curves.easeInOut);
      setState(() => _currentStep--);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _submitBooking() async {
    final slots = _timeSlots;
    final hourlySlot = _isHourlyMode ? _activeHourlySlotMap : null;
    if (_isHourlyMode ? hourlySlot == null : slots.isEmpty) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Không có khung giờ khả dụng', 'No available time slots'),
        ),
        description: Text(
          context.tr(
            'Vui lòng chọn ngày có khung giờ khả dụng trước khi tiếp tục.',
            'Please select a date with available time slots before continuing.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    if (_selectedSubscription == null &&
        _selectedChemicalQuantities.isNotEmpty) {
      try {
        final latest = await _bookingApiService.getAvailableDarkroomChemicals(
          _resolvedSpaceId,
          throwOnError: true,
        );
        if (!mounted) return;
        final previousById = {for (final c in _liveChemicals) c.chemicalId: c};
        final changed = _selectedChemicalQuantities.entries.any((entry) {
          final current =
              latest.where((c) => c.chemicalId == entry.key).firstOrNull;
          final previous = previousById[entry.key];
          return current == null ||
              previous == null ||
              current.stockUnit != previous.stockUnit ||
              current.unitSellingPrice != previous.unitSellingPrice ||
              !current.availableMilliliterAmounts.contains(entry.value);
        });
        if (changed) {
          setState(() {
            _liveChemicals = latest;
            _selectedChemicalQuantities.removeWhere(
              (id, qty) => !latest.any(
                (c) =>
                    c.chemicalId == id &&
                    c.availableMilliliterAmounts.contains(qty),
              ),
            );
            _isSubmitting = false;
          });
          toastification.show(
            context: context,
            type: ToastificationType.warning,
            style: ToastificationStyle.flatColored,
            title: Text(
              context.tr('Hóa chất đã thay đổi', 'Chemicals updated'),
            ),
            description: Text(
              context.tr(
                'Tồn kho hoặc giá đã thay đổi. Vui lòng kiểm tra lại trước khi đặt.',
                'Stock or pricing has changed. Please review before booking.',
              ),
            ),
            alignment: Alignment.topCenter,
            autoCloseDuration: const Duration(seconds: 4),
            showProgressBar: false,
          );
          return;
        }
      } catch (e) {
        debugPrint('Không thể kiểm tra tồn kho hóa chất: $e');
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        toastification.show(
          context: context,
          type: ToastificationType.error,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Không thể kiểm tra tồn kho hóa chất',
              'Unable to verify chemical stock',
            ),
          ),
          description: Text(
            context.tr(
              'Vui lòng thử lại trước khi đặt lịch.',
              'Please try again before booking.',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 4),
          showProgressBar: false,
        );
        return;
      }
    }

    final safeIndex =
        _selectedTimeSlotIndex < slots.length ? _selectedTimeSlotIndex : 0;
    final slot = _isHourlyMode ? hourlySlot! : slots[safeIndex];
    final hours = slot['hours'] as int;
    final availabilityId = slot['availabilityId'] as String;

    final durationHours = slot['durationHours'] as double;
    final basePrice = _calculateBasePrice(slot, durationHours);
    final addonPrice = _calculateAddonPrice(durationHours);
    final chemicalPrice = _calculateChemicalPrice();
    final totalPrice = roundUpVndToThousand(
      basePrice + addonPrice + chemicalPrice,
    );
    final depositAmount = roundUpVndToThousand(totalPrice * 0.30);
    final selectedEquipmentIds = _getSelectedEquipmentIds();
    final selectedChemicals = _getSelectedChemicalRequests();

    final BookingCreateRequestDTO request;
    if (_isHourlyMode) {
      final period = HourlyBookingPeriodDTO.fromUtcRange(
        spaceId: _resolvedSpaceId,
        startUtc: _selectedHourlyStartUtc!,
        endUtc: _selectedHourlyEndUtc!,
      );
      request = BookingCreateRequestDTO.fromHourly(
        hourly: period,
        equipmentIds: selectedEquipmentIds,
        chemicals: selectedChemicals,
      );
    } else if (_selectedSubscription != null) {
      final stepItem = _selectedSubscription!.items.firstWhere(
        (i) => i.matchesSpace(_resolvedSpaceId),
        orElse: () => _selectedSubscription!.items.first,
      );
      final slotMinutes = (durationHours * 60).round();
      if (stepItem.includedDurationMinutes != null &&
          stepItem.includedDurationMinutes! > 0 &&
          slotMinutes != stepItem.includedDurationMinutes!) {
        setState(() => _isSubmitting = false);
        toastification.show(
          context: context,
          type: ToastificationType.warning,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Khung giờ không khớp gói',
              'Time slot does not match package',
            ),
          ),
          description: Text(
            context.tr(
              'Gói "${_selectedSubscription!.packageName}" yêu cầu khung giờ đúng ${stepItem.includedDurationMinutes} phút.',
              'Package "${_selectedSubscription!.packageName}" requires an exact ${stepItem.includedDurationMinutes}-minute slot.',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 4),
          showProgressBar: false,
        );
        return;
      }
      final equipIds = _selectedSubscription!.items
          .where(
            (i) =>
                i.stepOrder == stepItem.stepOrder &&
                i.componentType.toUpperCase() == 'EQUIPMENT',
          )
          .map((e) => e.resourceId)
          .where((id) => id.isNotEmpty)
          .toList();
      request = BookingCreateRequestDTO.fromSubscription(
        subscriptionId: _selectedSubscription!.subscriptionId,
        segments: [
          PackageBookingSegmentRequestDTO(
            stepOrder: stepItem.stepOrder,
            availabilityId: availabilityId,
            equipmentIds: equipIds,
          ),
        ],
      );
    } else {
      request = BookingCreateRequestDTO(
        availabilityId: availabilityId,
        equipmentIds: selectedEquipmentIds,
        chemicals: selectedChemicals,
      );
    }

    if (_selectedSubscription == null) {
      setState(() => _isSubmitting = false);
      final durationFallback = context.tr('$hours giờ', '$hours hrs');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            bookingRequest: request,
            bookingApiService: _bookingApiService,
            item: widget.item,
            totalAmount: depositAmount,
            bookingDate: _selectedDate,
            timeSlot:
                '${slot['slot']} (${slot['durationText'] ?? durationFallback})',
          ),
        ),
      );
      return;
    }

    final result = await _bookingApiService.createBooking(request);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result['success'] == true) {
      final createdBooking = result['booking'] as BookingResponseDTO?;
      final bookingId = createdBooking?.bookingId;
      if (bookingId == null || bookingId.isEmpty) {
        toastification.show(
          context: context,
          type: ToastificationType.error,
          style: ToastificationStyle.flatColored,
          title: Text(context.tr('Đặt lịch thất bại', 'Booking failed')),
          description: Text(
            context.tr(
              'Backend không trả về mã đơn đặt chỗ hợp lệ.',
              'Backend did not return a valid booking ID.',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 4),
          showProgressBar: false,
        );
        return;
      }

      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr(
            'Đặt lịch theo gói thành công!',
            'Package booking confirmed!',
          ),
        ),
        description: Text(
          context.tr(
            'Đơn đặt lịch của bạn đã được xác nhận ngay từ Gói Subscription.',
            'Your booking has been confirmed immediately via your subscription package.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
      Navigator.pop(context);
      return;
    } else {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Đặt lịch thất bại', 'Booking failed')),
        description: Text(
          result['message'] ??
              context.tr(
                'Không thể tạo đơn đặt chỗ.',
                'Unable to create booking.',
              ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = _timeSlots;
    final selectedSlot = _isHourlyMode
        ? _activeHourlySlotMap
        : (slots.isEmpty
            ? null
            : slots[_selectedTimeSlotIndex < slots.length
                ? _selectedTimeSlotIndex
                : 0]);
    final durationHours = (selectedSlot?['durationHours'] as double?) ?? 1.0;
    final basePrice = selectedSlot == null
        ? 0.0
        : _calculateBasePrice(selectedSlot, durationHours);
    final totalPrice = roundUpVndToThousand(
      basePrice +
          _calculateAddonPrice(durationHours) +
          _calculateChemicalPrice(),
    );

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: context.textColor),
          onPressed: _prevStep,
        ),
        title: Text(context.tr('Tiến trình Đặt chỗ', 'Booking Flow')),
        bottom: BookingFlowStepHeader(currentStep: _currentStep),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                BookingFlowDateTimeStep(
                  selectedDate: _selectedDate,
                  slots: slots,
                  selectedTimeSlotIndex: _selectedTimeSlotIndex,
                  isHourlyMode: _isHourlyMode,
                  showModeToggle: _supportsHourlyBooking,
                  hourlyWindows: _hourlyWindows,
                  selectedHourlyWindowIndex: _selectedHourlyWindowIndex,
                  selectedHourlyStartUtc: _selectedHourlyStartUtc,
                  selectedHourlyEndUtc: _selectedHourlyEndUtc,
                  hourlyQuote: _hourlyQuote,
                  hourlyQuoteError: _hourlyQuoteError,
                  isLoadingHourly: _isLoadingHourly,
                  isQuotingHourly: _isQuotingHourly,
                  onRefresh: _syncLiveSlotsSubscriptionsAndEquipment,
                  onBookingModeChanged: (hourly) {
                    if (_isHourlyMode == hourly) return;
                    setState(() {
                      _isHourlyMode = hourly;
                      if (hourly) {
                        _selectedSubscription = null;
                      }
                    });
                    if (hourly) {
                      _loadHourlyWindowsForSelectedDate();
                    } else {
                      final currentSlots = _timeSlots;
                      if (currentSlots.isNotEmpty) {
                        final safeIdx =
                            _selectedTimeSlotIndex < currentSlots.length
                                ? _selectedTimeSlotIndex
                                : 0;
                        final availId = currentSlots[safeIdx]['availabilityId']
                                ?.toString() ??
                            '';
                        if (availId.length >= 32) {
                          _refreshEquipmentForAvailabilitySlot(availId);
                        }
                      }
                    }
                  },
                  onHourlyWindowSelected: (winIdx) {
                    if (winIdx < 0 || winIdx >= _hourlyWindows.length) return;
                    final w = _hourlyWindows[winIdx];
                    final defEnd =
                        w.startAt.add(Duration(hours: w.minBookingHours));
                    final clamped = defEnd.isAfter(w.endAt) ? w.endAt : defEnd;
                    setState(() => _selectedHourlyWindowIndex = winIdx);
                    _refreshHourlyQuoteAndEquipment(w.startAt, clamped);
                  },
                  onHourlyRangeChanged: (startUtc, endUtc) {
                    _refreshHourlyQuoteAndEquipment(startUtc, endUtc);
                  },
                  onDateSelected: (picked) {
                    setState(() {
                      _selectedDate = picked;
                      _selectedTimeSlotIndex = 0;
                      _equipmentRequestGeneration++;
                      _equipmentAvailabilityCounts.clear();
                    });
                    if (_isHourlyMode) {
                      _loadHourlyWindowsForSelectedDate();
                    } else {
                      final nextSlots = _timeSlots;
                      if (nextSlots.isNotEmpty) {
                        final availId =
                            nextSlots.first['availabilityId']?.toString() ?? '';
                        if (availId.length >= 32) {
                          _refreshEquipmentForAvailabilitySlot(availId);
                        }
                      }
                    }
                  },
                  onSlotSelected: (index) {
                    setState(() => _selectedTimeSlotIndex = index);
                    final availId =
                        slots[index]['availabilityId']?.toString() ?? '';
                    if (availId.length >= 32) {
                      _refreshEquipmentForAvailabilitySlot(availId);
                    }
                  },
                ),
                BookingFlowAddonsStep(
                  itemId: widget.item.id,
                  isLoadingEquipment: _isLoadingEquipment,
                  hasLoadedLiveEquipment: _hasLoadedLiveEquipment,
                  liveEquipmentCount: _liveEquipment.length,
                  availableAddons: _availableAddons,
                  selectedAddons: _selectedAddons,
                  equipmentAvailabilityCounts: _equipmentAvailabilityCounts,
                  availableChemicals: _liveChemicals,
                  selectedChemicalQuantities: _selectedChemicalQuantities,
                  onRefresh: _syncLiveSlotsSubscriptionsAndEquipment,
                  onToggleAddon: (name) {
                    setState(() {
                      if (_selectedAddons.contains(name)) {
                        _selectedAddons.remove(name);
                      } else {
                        _selectedAddons.add(name);
                      }
                    });
                  },
                  onChemicalQuantityChanged: (chemicalId, qty) {
                    setState(() {
                      if (qty <= 0) {
                        _selectedChemicalQuantities.remove(chemicalId);
                      } else {
                        _selectedChemicalQuantities[chemicalId] = qty;
                      }
                    });
                  },
                ),
                BookingFlowCheckoutStep(
                  itemName: widget.item.name,
                  selectedDate: _selectedDate,
                  selectedSlot: selectedSlot,
                  basePrice: basePrice,
                  totalPrice: totalPrice,
                  selectedAddons: _selectedAddons,
                  availableAddons: _availableAddons,
                  availableChemicals: _liveChemicals,
                  selectedChemicalQuantities: _selectedChemicalQuantities,
                  matchingSubscriptions: _matchingSubscriptions,
                  selectedSubscription: _selectedSubscription,
                  isHourlyMode: _isHourlyMode,
                  onRefresh: _syncLiveSlotsSubscriptionsAndEquipment,
                  onSubscriptionToggled: (val) {
                    setState(() {
                      _selectedSubscription =
                          val ? _matchingSubscriptions.first : null;
                    });
                  },
                ),
              ],
            ),
          ),
          BookingFlowBottomBar(
            currentStep: _currentStep,
            isSubmitting: _isSubmitting,
            onNextPressed: _nextStep,
          ),
        ],
      ),
    );
  }
}
