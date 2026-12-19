import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/pagination_bar.dart';
import '../../expert/models/workshop_api_models.dart';
import '../../expert/services/workshop_api_service.dart';

class PhotographerWorkshopsScreen extends StatefulWidget {
  const PhotographerWorkshopsScreen({super.key});

  @override
  State<PhotographerWorkshopsScreen> createState() =>
      PhotographerWorkshopsScreenState();
}

class PhotographerWorkshopsScreenState
    extends State<PhotographerWorkshopsScreen>
    with SingleTickerProviderStateMixin {
  static const int _pageSize = 5;

  late final TabController _tabController;
  final WorkshopApiService _workshopApi = WorkshopApiService();
  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.workshops];

  bool _isLoadingUpcoming = true;
  bool _isLoadingMine = true;
  bool _upcomingError = false;
  bool _mineError = false;

  int _upcomingPage = 1;
  int _upcomingTotal = 0;
  List<WorkshopResponseDTO> _upcoming = [];

  int _minePage = 1;
  int _mineTotal = 0;
  List<WorkshopRegistrationResponseDTO> _myRegistrations = [];

  final Set<String> _busyWorkshopIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _loadUpcoming();
    _loadMine();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSync);
    _tabController.dispose();
    super.dispose();
  }

  void _onDataSync() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      refreshWorkshops();
    }
  }

  Future<void> refreshWorkshops() async {
    await Future.wait([_loadUpcoming(), _loadMine()]);
  }

  Future<void> _loadUpcoming({int? page}) async {
    final targetPage = page ?? _upcomingPage;
    setState(() {
      _isLoadingUpcoming = true;
      _upcomingError = false;
      _upcomingPage = targetPage;
    });
    final res = await _workshopApi.getUpcomingWorkshops(
      page: targetPage,
      pageSize: _pageSize,
    );
    if (!mounted) return;
    setState(() {
      _isLoadingUpcoming = false;
      if (res == null) {
        _upcomingError = true;
      } else {
        _upcoming = res.items;
        _upcomingTotal = res.totalCount > 0 ? res.totalCount : res.items.length;
      }
    });
  }

  Future<void> _loadMine({int? page}) async {
    final targetPage = page ?? _minePage;
    setState(() {
      _isLoadingMine = true;
      _mineError = false;
      _minePage = targetPage;
    });
    final res = await _workshopApi.getMyWorkshopRegistrations(
      page: targetPage,
      pageSize: _pageSize,
    );
    if (!mounted) return;
    setState(() {
      _isLoadingMine = false;
      if (res == null) {
        _mineError = true;
      } else {
        _myRegistrations = res.items;
        _mineTotal = res.totalCount > 0 ? res.totalCount : res.items.length;
      }
    });
  }

  Future<void> _toggleRegistration(WorkshopResponseDTO workshop) async {
    if (_busyWorkshopIds.contains(workshop.workshopId)) return;
    setState(() => _busyWorkshopIds.add(workshop.workshopId));

    final wasRegistered = workshop.isRegistered;
    final res = wasRegistered
        ? await _workshopApi.cancelWorkshopRegistration(workshop.workshopId)
        : await _workshopApi.registerWorkshop(workshop.workshopId);

    if (!mounted) return;
    setState(() => _busyWorkshopIds.remove(workshop.workshopId));

    if (res['success'] == true) {
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(
          wasRegistered
              ? context.tr(
                  'Đã hủy đăng ký workshop',
                  'Workshop registration cancelled',
                )
              : context.tr(
                  'Đăng ký workshop thành công!',
                  'Workshop registered successfully!',
                ),
        ),
        description: Text(workshop.title),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
      await Future.wait([_loadUpcoming(), _loadMine()]);
    } else {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Thao tác thất bại', 'Action failed')),
        description: Text(
          res['message']?.toString() ??
              context.tr('Vui lòng thử lại.', 'Please try again.'),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
    }
  }

  String _formatSchedule(DateTime start, DateTime end) {
    final s = TimezoneUtils.vietnamTime(start);
    final e = TimezoneUtils.vietnamTime(end);
    final dateStr = DateFormat('dd/MM/yyyy').format(s);
    final startStr = DateFormat('HH:mm').format(s);
    final endStr = DateFormat('HH:mm').format(e);
    return '$dateStr • $startStr - $endStr';
  }

  String _formatPriceLabel(BuildContext context, double price) {
    if (price <= 0) return context.tr('Miễn phí', 'Free');
    final formatted = price.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return '$formattedđ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(context.tr('Workshop Chuyên Gia', 'Expert Workshops')),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: context.textSecColor,
          tabs: [
            Tab(
              text: context.tr(
                'Sắp diễn ra ($_upcomingTotal)',
                'Upcoming ($_upcomingTotal)',
              ),
            ),
            Tab(
              text: context.tr(
                'Đã đăng ký ($_mineTotal)',
                'Registered ($_mineTotal)',
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildUpcomingTab(),
          _buildMineTab(),
        ],
      ),
    );
  }

  Widget _buildUpcomingTab() {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    if (_isLoadingUpcoming) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_upcomingError) {
      return Center(
        child: TextButton.icon(
          onPressed: () => _loadUpcoming(),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(
            context.tr(
              'Không thể tải workshop. Nhấn để thử lại',
              'Unable to load workshops. Tap to retry',
            ),
          ),
        ),
      );
    }
    if (_upcoming.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _loadUpcoming(page: 1),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(32, 32, 32, 110 + bottomInset),
          children: [
            const SizedBox(height: 80),
            const Icon(Icons.school_outlined, size: 60, color: AppColors.textHint),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Hiện chưa có workshop nào sắp diễn ra',
                'No upcoming workshops right now',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
          ],
        ),
      );
    }

    final totalPages = (_upcomingTotal / _pageSize).ceil().clamp(1, 9999);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadUpcoming(),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 110 + bottomInset),
        itemCount: _upcoming.length + 1,
        itemBuilder: (context, index) {
          if (index == _upcoming.length) {
            return PaginationBar(
              currentPage: _upcomingPage,
              totalPages: totalPages,
              totalItems: _upcomingTotal,
              pageSize: _pageSize,
              itemLabel: context.tr('workshop', 'workshops'),
              onPageChanged: (p) => _loadUpcoming(page: p),
            );
          }
          return _buildWorkshopCard(_upcoming[index]);
        },
      ),
    );
  }

  Widget _buildMineTab() {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    if (_isLoadingMine) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_mineError) {
      return Center(
        child: TextButton.icon(
          onPressed: () => _loadMine(),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(
            context.tr(
              'Không thể tải lịch đã đăng ký. Nhấn để thử lại',
              'Unable to load registrations. Tap to retry',
            ),
          ),
        ),
      );
    }
    if (_myRegistrations.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _loadMine(page: 1),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(32, 32, 32, 110 + bottomInset),
          children: [
            const SizedBox(height: 80),
            const Icon(Icons.event_note_outlined, size: 60, color: AppColors.textHint),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Bạn chưa đăng ký workshop nào',
                'You have not registered for any workshops yet',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
          ],
        ),
      );
    }

    final totalPages = (_mineTotal / _pageSize).ceil().clamp(1, 9999);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadMine(),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 110 + bottomInset),
        itemCount: _myRegistrations.length + 1,
        itemBuilder: (context, index) {
          if (index == _myRegistrations.length) {
            return PaginationBar(
              currentPage: _minePage,
              totalPages: totalPages,
              totalItems: _mineTotal,
              pageSize: _pageSize,
              itemLabel: context.tr('đăng ký', 'registrations'),
              onPageChanged: (p) => _loadMine(page: p),
            );
          }
          final reg = _myRegistrations[index];
          final ws = reg.workshop;
          if (ws == null) return const SizedBox.shrink();
          final registeredWorkshop = WorkshopResponseDTO(
            workshopId: ws.workshopId,
            expertUserId: ws.expertUserId,
            expertName: ws.expertName,
            expertAvatarUrl: ws.expertAvatarUrl,
            title: ws.title,
            description: ws.description,
            category: ws.category,
            coverImageUrl: ws.coverImageUrl,
            price: ws.price,
            startsAt: ws.startsAt,
            endsAt: ws.endsAt,
            location: ws.location,
            spaceId: ws.spaceId,
            spaceName: ws.spaceName,
            spaceType: ws.spaceType,
            capacity: ws.capacity,
            registeredCount: ws.registeredCount,
            remainingSpots: ws.remainingSpots,
            status: ws.status,
            myRegistrationStatus: reg.status,
            createdAt: ws.createdAt,
            updatedAt: ws.updatedAt,
          );
          return _buildWorkshopCard(registeredWorkshop);
        },
      ),
    );
  }

  Future<void> _openWorkshopDetail(WorkshopResponseDTO initialWorkshop) async {
    WorkshopResponseDTO workshop = initialWorkshop;
    if (initialWorkshop.workshopId.length >= 32) {
      final fresh = await _workshopApi.getPhotographerWorkshopById(
        initialWorkshop.workshopId,
      );
      if (fresh != null) {
        workshop = WorkshopResponseDTO(
          workshopId: fresh.workshopId,
          expertUserId: fresh.expertUserId,
          expertName: fresh.expertName,
          expertAvatarUrl: fresh.expertAvatarUrl,
          title: fresh.title,
          description: fresh.description,
          category: fresh.category,
          coverImageUrl: fresh.coverImageUrl,
          price: fresh.price,
          startsAt: fresh.startsAt,
          endsAt: fresh.endsAt,
          location: fresh.location,
          spaceId: fresh.spaceId,
          spaceName: fresh.spaceName,
          spaceType: fresh.spaceType,
          capacity: fresh.capacity,
          registeredCount: fresh.registeredCount,
          remainingSpots: fresh.remainingSpots,
          status: fresh.status,
          myRegistrationStatus:
              fresh.myRegistrationStatus ?? initialWorkshop.myRegistrationStatus,
          createdAt: fresh.createdAt,
          updatedAt: fresh.updatedAt,
        );
      }
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        final safeBottom = math.max(
          MediaQuery.paddingOf(sheetCtx).bottom,
          MediaQuery.viewPaddingOf(sheetCtx).bottom,
        );
        final upperStatus = workshop.status.trim().toUpperCase();
        final canModify =
            upperStatus == 'SCHEDULED' &&
            workshop.startsAt.toUtc().isAfter(DateTime.now().toUtc());
        final isFull =
            workshop.remainingSpots != null && workshop.remainingSpots! <= 0;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 16, 22, 24 + safeBottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (workshop.coverImageUrl.trim().isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SafeNetworkImage(
                      url: workshop.coverImageUrl,
                      width: double.infinity,
                      height: 170,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatPriceLabel(sheetCtx, workshop.price),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.teal,
                        ),
                      ),
                    ),
                    if (workshop.category != null &&
                        workshop.category!.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          workshop.category!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  workshop.title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  sheetCtx.tr(
                    'Chuyên gia: ${workshop.expertName}',
                    'Expert: ${workshop.expertName}',
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formatSchedule(workshop.startsAt, workshop.endsAt),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (workshop.spaceName != null &&
                                workshop.spaceName!.trim().isNotEmpty)
                            ? '${workshop.spaceName} • ${workshop.location}'
                            : workshop.location,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.textSecColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 16,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        workshop.capacity != null
                            ? sheetCtx.tr(
                                '${workshop.registeredCount}/${workshop.capacity} người (Còn ${workshop.remainingSpots ?? 0} chỗ)',
                                '${workshop.registeredCount}/${workshop.capacity} attendees (${workshop.remainingSpots ?? 0} spots left)',
                              )
                            : sheetCtx.tr(
                                '${workshop.registeredCount} người đã đăng ký',
                                '${workshop.registeredCount} registered',
                              ),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.textSecColor,
                        ),
                      ),
                    ),
                  ],
                ),
                if (workshop.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.bgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Text(
                      workshop.description,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: context.textColor,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (canModify)
                  SizedBox(
                    width: double.infinity,
                    child: workshop.isRegistered
                        ? OutlinedButton(
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _toggleRegistration(workshop);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              minimumSize: const Size(double.infinity, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              sheetCtx.tr('Hủy Đăng Ký', 'Cancel Registration'),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : ElevatedButton(
                            onPressed: isFull
                                ? null
                                : () {
                                    Navigator.pop(sheetCtx);
                                    _toggleRegistration(workshop);
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              isFull
                                  ? sheetCtx.tr('Đã hết chỗ', 'Full')
                                  : sheetCtx.tr(
                                      'Đăng Ký Tham Gia',
                                      'Register Now',
                                    ),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWorkshopCard(WorkshopResponseDTO w) {
    final isBusy = _busyWorkshopIds.contains(w.workshopId);
    final isFull = w.remainingSpots != null && w.remainingSpots! <= 0;
    final upperStatus = w.status.trim().toUpperCase();
    final canModify =
        upperStatus == 'SCHEDULED' &&
        w.startsAt.toUtc().isAfter(DateTime.now().toUtc());
    final regStatus = (w.myRegistrationStatus ?? '').trim().toUpperCase();
    final avatarProvider = SafeNetworkImage.resolveAvatarProvider(
      w.expertAvatarUrl,
    );

    String badgeText;
    Color badgeColor;
    if (w.isRegistered) {
      badgeText = context.tr('Đã đăng ký', 'Registered');
      badgeColor = Colors.green;
    } else if (regStatus == 'CANCELLED') {
      badgeText = context.tr('Đã hủy đăng ký', 'Registration cancelled');
      badgeColor = Colors.orange;
    } else if (upperStatus == 'CANCELLED') {
      badgeText = context.tr('Đã hủy', 'Cancelled');
      badgeColor = Colors.redAccent;
    } else if (upperStatus == 'COMPLETED') {
      badgeText = context.tr('Đã hoàn thành', 'Completed');
      badgeColor = Colors.blueGrey;
    } else {
      badgeText = context.tr('Sắp diễn ra', 'Upcoming');
      badgeColor = AppColors.primary;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openWorkshopDetail(w),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                backgroundImage: avatarProvider,
                child: avatarProvider == null
                    ? Text(
                        w.expertName.isNotEmpty
                            ? w.expertName[0].toUpperCase()
                            : 'E',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.expertName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: context.textColor,
                      ),
                    ),
                    Text(
                      context.tr('Chuyên gia hướng dẫn', 'Lead Expert'),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.textSecColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (w.coverImageUrl.trim().isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SafeNetworkImage(
                url: w.coverImageUrl,
                width: double.infinity,
                height: 145,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  _formatPriceLabel(context, w.price),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.teal,
                  ),
                ),
              ),
              if (w.category != null && w.category!.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    w.category!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            w.title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ),
          if (w.description.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              w.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: context.textSecColor,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: context.textSecColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _formatSchedule(w.startsAt, w.endsAt),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 15, color: context.textSecColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  w.location,
                  style: TextStyle(fontSize: 12.5, color: context.textSecColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.people_outline_rounded, size: 15, color: context.textSecColor),
              const SizedBox(width: 6),
              Text(
                w.capacity != null
                    ? context.tr(
                        '${w.registeredCount}/${w.capacity} người (Còn ${w.remainingSpots ?? 0} chỗ)',
                        '${w.registeredCount}/${w.capacity} attendees (${w.remainingSpots ?? 0} spots left)',
                      )
                    : context.tr(
                        '${w.registeredCount} người đã đăng ký',
                        '${w.registeredCount} registered',
                      ),
                style: TextStyle(fontSize: 12.5, color: context.textSecColor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: w.isRegistered
                ? OutlinedButton(
                    onPressed:
                        (isBusy || !canModify)
                            ? null
                            : () => _toggleRegistration(w),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(
                        color: canModify
                            ? Colors.redAccent
                            : context.borderColor,
                      ),
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            canModify
                                ? context.tr(
                                    'Hủy Đăng Ký',
                                    'Cancel Registration',
                                  )
                                : (upperStatus == 'COMPLETED'
                                      ? context.tr('Đã tham gia', 'Attended')
                                      : context.tr(
                                          'Đã chốt danh sách',
                                          'Registration closed',
                                        )),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  )
                : ElevatedButton(
                    onPressed:
                        (isBusy || isFull || !canModify)
                            ? null
                            : () => _toggleRegistration(w),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            !canModify
                                ? (upperStatus == 'CANCELLED'
                                      ? context.tr(
                                          'Workshop đã hủy',
                                          'Workshop cancelled',
                                        )
                                      : context.tr(
                                          'Đã đóng đăng ký',
                                          'Registration closed',
                                        ))
                                : (isFull
                                      ? context.tr('Đã hết chỗ', 'Full')
                                      : context.tr(
                                          'Đăng Ký Tham Gia',
                                          'Register Now',
                                        )),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
          ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
