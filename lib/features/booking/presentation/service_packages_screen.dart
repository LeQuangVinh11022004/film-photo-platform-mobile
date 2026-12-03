import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/service_package.dart';
import '../services/booking_api_service.dart';
import '../widgets/service_package_card.dart';
import '../widgets/service_redeem_subscription_sheet.dart';
import '../widgets/service_subscription_card.dart';
import '../widgets/service_subscription_detail_sheet.dart';
import '../widgets/service_subscription_empty_state.dart';
import 'payment_screen.dart';

class ServicePackagesScreen extends StatefulWidget {
  const ServicePackagesScreen({super.key});

  @override
  State<ServicePackagesScreen> createState() => _ServicePackagesScreenState();
}

class _ServicePackagesScreenState extends State<ServicePackagesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final BookingApiService _apiService = BookingApiService();

  bool _isLoadingPackages = true;
  bool _isLoadingSubscriptions = true;
  bool _packagesError = false;
  bool _subscriptionsError = false;

  List<PhotographerServicePackageResponseDTO> _rawPackageDtos = [];
  List<ServicePackage> _packages = [];
  List<PhotographerPackageSubscriptionResponseDTO> _subscriptions = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    await Future.wait([_fetchPackages(), _fetchSubscriptions()]);
  }

  Future<void> _fetchPackages() async {
    if (!mounted) return;
    setState(() {
      _isLoadingPackages = true;
      _packagesError = false;
    });

    try {
      final apiDtos = await _apiService.getServicePackages();
      if (!mounted) return;

      setState(() {
        _rawPackageDtos = apiDtos;
        _packages = apiDtos.map(ServicePackage.fromDto).toList();
        _isLoadingPackages = false;
      });
    } catch (e) {
      debugPrint('Không thể tải gói dịch vụ: $e');
      if (!mounted) return;
      setState(() {
        _rawPackageDtos = [];
        _packages = [];
        _packagesError = true;
        _isLoadingPackages = false;
      });
    }
  }

  Future<void> _fetchSubscriptions() async {
    if (!mounted) return;
    setState(() {
      _isLoadingSubscriptions = true;
      _subscriptionsError = false;
    });

    try {
      final subs = await _apiService.getPackageSubscriptions();
      if (!mounted) return;
      setState(() {
        _subscriptions = subs;
        _isLoadingSubscriptions = false;
      });
    } catch (e) {
      debugPrint('Không thể tải gói đã đăng ký: $e');
      if (!mounted) return;
      setState(() {
        _subscriptions = [];
        _subscriptionsError = true;
        _isLoadingSubscriptions = false;
      });
    }
  }

  String _formatCurrency(num value) {
    return '${value.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}đ';
  }

  String _formatDate(DateTime dt) {
    final local = TimezoneUtils.vietnamTime(dt);
    return DateFormat('dd/MM/yyyy').format(local);
  }

  Future<void> _handlePurchasePackage(ServicePackage pkg) async {
    NotificationService().triggerLocalNotification(
      context: context,
      title: context.tr(
        'Khởi Tạo Mua Gói Dịch Vụ! 📦',
        'Service Package Purchase Started! 📦',
      ),
      body: context.tr(
        'Combo ${pkg.name} đã được chọn. Chuyển sang thanh toán VNPay.',
        'Combo ${pkg.name} selected. Proceeding to VNPay checkout.',
      ),
      route: '/service-packages',
    );

    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentScreen(
          packageId: pkg.id,
          customItemName: pkg.name,
          totalAmount: pkg.price,
          timeSlot: pkg.durationText,
        ),
      ),
    );

    if (mounted) {
      await _fetchSubscriptions();
      if (paid == true && mounted) {
        _tabController.animateTo(1);
      }
    }
  }

  Future<void> _showSubscriptionDetailModal(
    PhotographerPackageSubscriptionResponseDTO sub,
  ) async {
    BuildContext? dialogCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        dialogCtx = ctx;
        return const PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        );
      },
    );

    PhotographerPackageSubscriptionResponseDTO detailed = sub;
    try {
      detailed =
          await _apiService.getPackageSubscriptionDetail(sub.subscriptionId) ??
          sub;
    } finally {
      if (dialogCtx != null && dialogCtx!.mounted) {
        Navigator.of(dialogCtx!).pop();
      }
    }

    if (!mounted) return;

    await showServiceSubscriptionDetailSheet(
      context: context,
      detailed: detailed,
      formatDate: _formatDate,
      onRedeemPressed: () => _showRedeemSubscriptionSheet(detailed),
    );
  }

  /// Slot phòng chỉ hợp lệ khi mỗi nhóm thiết bị của bước đều có lịch phủ trọn khung giờ đó (so sánh theo UTC).
  bool _isRoomSlotCoveredByEquipment(
    ProviderSpaceAvailabilityResponseDTO slot,
    List<List<PhotographerEquipmentAvailabilityResponseDTO>>
    equipmentAvailability,
  ) {
    final roomRange = slot.utcTimeRange;
    if (roomRange == null) return false;

    return equipmentAvailability.every(
      (availabilities) => availabilities.any((a) {
        final start = a.startAt?.toUtc();
        final end = a.endAt?.toUtc();
        if (start == null || end == null) return false;
        return !start.isAfter(roomRange.start) && !end.isBefore(roomRange.end);
      }),
    );
  }

  Future<void> _showRedeemSubscriptionSheet(
    PhotographerPackageSubscriptionResponseDTO sub,
  ) async {
    final stepNumbers = sub.items.map((e) => e.stepOrder).toSet().toList()
      ..sort();
    if (stepNumbers.isEmpty) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr(
            'Gói chưa có cấu hình bước',
            'Package has no configured steps',
          ),
        ),
        description: Text(
          context.tr(
            'Gói đăng ký này chưa có danh sách phòng hoặc thiết bị để đặt lịch.',
            'This subscription does not have any spaces or equipment configured for booking yet.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
      return;
    }

    BuildContext? dialogCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        dialogCtx = ctx;
        return const PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        );
      },
    );

    final Map<int, Map<String, List<ProviderSpaceAvailabilityResponseDTO>>>
    stepSlots = {};
    final Map<int, List<PhotographerPackageResourceOptionDTO>> stepResources =
        {};
    final Map<int, String?> selectedResourceByStep = {};
    final Map<int, String?> selectedAvailabilityByStep = {};
    final Map<int, List<String>> equipmentIdsByStep = {};
    String? loadError;

    try {
      for (final step in stepNumbers) {
        final stepItems = sub.items.where((i) => i.stepOrder == step).toList();
        final rooms = stepItems
            .where(
              (i) =>
                  i.componentType.toUpperCase() == 'STUDIO' ||
                  i.componentType.toUpperCase() == 'DARKROOM',
            )
            .toList();
        if (rooms.length != 1) {
          throw StateError(
            appTr(
              'Bước $step phải có đúng một phòng trong gói.',
              'Step $step must contain exactly one space in the package.',
            ),
          );
        }
        final roomItem = rooms.single;
        final equipItems = stepItems
            .where((i) => i.componentType.toUpperCase() == 'EQUIPMENT')
            .map((e) => e.resourceId)
            .where((id) => id.isNotEmpty)
            .toList();

        equipmentIdsByStep[step] = equipItems;

        final equipAvailability =
            <String, List<PhotographerEquipmentAvailabilityResponseDTO>>{};
        for (final eqId in equipItems) {
          equipAvailability[eqId] = await _apiService.getEquipmentAvailability(
            equipmentId: eqId,
            throwOnError: true,
          );
        }

        final resources =
            roomItem.availableResources ??
            [
              PhotographerPackageResourceOptionDTO(
                resourceId: roomItem.resourceId,
                resourceType: roomItem.componentType,
                name: roomItem.resourceName,
              ),
            ];
        stepResources[step] = resources;
        final slotsByResource =
            <String, List<ProviderSpaceAvailabilityResponseDTO>>{};
        for (final resource in resources) {
          final roomSlots = await _apiService.getAvailableSlots(
            spaceId: resource.resourceId,
            throwOnError: true,
          );
          slotsByResource[resource.resourceId] = roomSlots.where((slot) {
            final range = slot.utcTimeRange;
            if (range == null) return false;
            final duration = roomItem.includedDurationMinutes;
            if (duration != null &&
                range.end.difference(range.start) !=
                    Duration(minutes: duration)) {
              return false;
            }
            return equipItems.isEmpty ||
                _isRoomSlotCoveredByEquipment(
                  slot,
                  equipItems.map((id) => equipAvailability[id]!).toList(),
                );
          }).toList();
        }
        stepSlots[step] = slotsByResource;
      }

      // Tự động chọn mặc định các khung giờ theo thứ tự thời gian (UTC) giữa các bước
      DateTime? previousEnd;
      for (final step in stepNumbers) {
        final resources = stepResources[step] ?? const [];
        ProviderSpaceAvailabilityResponseDTO? chosen;
        String? selectedResource;
        for (final resource in resources) {
          for (final candidate in stepSlots[step]![resource.resourceId]!) {
            final cRange = candidate.utcTimeRange;
            if (previousEnd == null ||
                (cRange != null && !cRange.start.isBefore(previousEnd))) {
              selectedResource = resource.resourceId;
              chosen = candidate;
              break;
            }
          }
          if (chosen != null) break;
        }
        selectedResource ??= resources.isNotEmpty
            ? resources.first.resourceId
            : null;
        selectedResourceByStep[step] = selectedResource;
        selectedAvailabilityByStep[step] = chosen?.availabilityId;
        if (chosen != null) {
          previousEnd = chosen.utcTimeRange?.end ?? previousEnd;
        }
      }
    } catch (e) {
      debugPrint('Không thể tải lịch sử dụng gói: $e');
      loadError = appTr(
        'Không thể tải lịch sử dụng gói. Vui lòng thử lại.',
        'Unable to load package availability. Please try again.',
      );
    } finally {
      if (dialogCtx != null && dialogCtx!.mounted) {
        Navigator.of(dialogCtx!).pop();
      }
    }

    if (!mounted) return;
    if (loadError != null) {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr(
            'Không thể đặt lịch theo gói',
            'Unable to book with package',
          ),
        ),
        description: Text(loadError),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
      return;
    }

    final redeemed = await showServiceRedeemSubscriptionSheet(
      context: context,
      subscription: sub,
      stepNumbers: stepNumbers,
      stepSlots: stepSlots,
      stepResources: stepResources,
      initialSelectedResourceByStep: selectedResourceByStep,
      initialSelectedAvailabilityByStep: selectedAvailabilityByStep,
      equipmentIdsByStep: equipmentIdsByStep,
      apiService: _apiService,
    );

    if (redeemed == true && mounted) {
      await _fetchSubscriptions();
      if (!mounted) return;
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
            'Đơn đặt lịch đã được xác nhận ngay mà không cần đặt cọc.',
            'Your booking has been confirmed immediately without a deposit.',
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
    context.isEnglish;
    if (_rawPackageDtos.isNotEmpty) {
      _packages = _rawPackageDtos.map(ServicePackage.fromDto).toList();
    }
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          context.tr(
            'Gói Dịch Vụ & Subscription',
            'Service Packages & Subscriptions',
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: context.textSecColor,
          indicatorColor: AppColors.primary,
          dividerColor: context.borderColor,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
          tabs: [
            Tab(
              text: context.tr(
                'Gói Combo (${_packages.length})',
                'Combo Packages (${_packages.length})',
              ),
            ),
            Tab(
              text: context.tr(
                'Gói Đã Đăng Ký (${_subscriptions.length})',
                'My Subscriptions (${_subscriptions.length})',
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [_buildPackagesTab(), _buildSubscriptionsTab()],
        ),
      ),
    );
  }

  Widget _buildPackagesTab() {
    if (_isLoadingPackages) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_packagesError || _packages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _packagesError
                  ? context.tr(
                      'Không thể tải gói dịch vụ.',
                      'Unable to load service packages.',
                    )
                  : context.tr(
                      'Hiện chưa có gói dịch vụ khả dụng.',
                      'No service packages available right now.',
                    ),
              style: TextStyle(color: context.textSecColor),
            ),
            TextButton(
              onPressed: _fetchPackages,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              child: Text(context.tr('Thử lại', 'Retry')),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: context.cardColor,
      onRefresh: _fetchPackages,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: _packages.length,
        itemBuilder: (context, index) {
          final pkg = _packages[index];
          return ServicePackageCard(
            package: pkg,
            formattedPrice: _formatCurrency(pkg.price),
            onPurchase: () => _handlePurchasePackage(pkg),
          );
        },
      ),
    );
  }

  Widget _buildSubscriptionsTab() {
    if (_isLoadingSubscriptions) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_subscriptionsError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr(
                'Không thể tải gói đã đăng ký.',
                'Unable to load subscribed packages.',
              ),
              style: TextStyle(color: context.textSecColor),
            ),
            TextButton(
              onPressed: _fetchSubscriptions,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              child: Text(context.tr('Thử lại', 'Retry')),
            ),
          ],
        ),
      );
    }

    if (_subscriptions.isEmpty) {
      return ServiceSubscriptionEmptyState(
        onRefresh: _fetchSubscriptions,
        onExplorePressed: () => _tabController.animateTo(0),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: context.cardColor,
      onRefresh: _fetchSubscriptions,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: _subscriptions.length,
        itemBuilder: (context, index) {
          final sub = _subscriptions[index];
          return ServiceSubscriptionCard(
            subscription: sub,
            validityText:
                '${_formatDate(sub.startsAt)} - ${_formatDate(sub.endsAt)}',
            onDetailTap: () => _showSubscriptionDetailModal(sub),
            onRedeemTap: () => _showRedeemSubscriptionSheet(sub),
          );
        },
      ),
    );
  }
}
