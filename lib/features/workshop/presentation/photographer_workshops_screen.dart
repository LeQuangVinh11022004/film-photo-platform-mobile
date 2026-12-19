import 'dart:math' as math;

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/pagination_bar.dart';
import '../models/workshop_api_models.dart';
import '../services/workshop_api_service.dart';
import '../widgets/photographer_workshop_card.dart';
import '../widgets/photographer_workshop_detail_sheet.dart';
import '../widgets/photographer_workshop_empty_state.dart';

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

    await PhotographerWorkshopDetailSheet.show(
      context: context,
      workshop: workshop,
      scheduleLabel: _formatSchedule(workshop.startsAt, workshop.endsAt),
      onToggleRegistration: () => _toggleRegistration(workshop),
    );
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
      return WorkshopEmptyState(
        icon: Icons.school_outlined,
        message: context.tr(
          'Hiện chưa có workshop nào sắp diễn ra',
          'No upcoming workshops right now',
        ),
        bottomInset: bottomInset,
        onRefresh: () => _loadUpcoming(page: 1),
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
          final workshop = _upcoming[index];
          return PhotographerWorkshopCard(
            workshop: workshop,
            isBusy: _busyWorkshopIds.contains(workshop.workshopId),
            scheduleLabel: _formatSchedule(workshop.startsAt, workshop.endsAt),
            onTap: () => _openWorkshopDetail(workshop),
            onToggleRegistration: () => _toggleRegistration(workshop),
          );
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
      return WorkshopEmptyState(
        icon: Icons.event_note_outlined,
        message: context.tr(
          'Bạn chưa đăng ký workshop nào',
          'You have not registered for any workshops yet',
        ),
        bottomInset: bottomInset,
        onRefresh: () => _loadMine(page: 1),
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
          return PhotographerWorkshopCard(
            workshop: registeredWorkshop,
            isBusy: _busyWorkshopIds.contains(registeredWorkshop.workshopId),
            scheduleLabel: _formatSchedule(
              registeredWorkshop.startsAt,
              registeredWorkshop.endsAt,
            ),
            onTap: () => _openWorkshopDetail(registeredWorkshop),
            onToggleRegistration: () => _toggleRegistration(registeredWorkshop),
          );
        },
      ),
    );
  }
}
