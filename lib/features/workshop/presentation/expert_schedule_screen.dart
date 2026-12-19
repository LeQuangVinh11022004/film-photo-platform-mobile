import 'dart:math' as math;

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/expert_workshop.dart';
import '../models/workshop_api_models.dart';
import '../services/workshop_api_service.dart';
import '../widgets/expert_schedule_empty_day_card.dart';
import '../widgets/expert_schedule_week_strip.dart';
import '../widgets/expert_workshop_card.dart';
import '../widgets/expert_workshop_form_sheet.dart';
import '../widgets/expert_workshop_registrations_sheet.dart';

class ExpertScheduleScreen extends StatefulWidget {
  const ExpertScheduleScreen({super.key});
  @override
  State<ExpertScheduleScreen> createState() => _ExpertScheduleScreenState();
}

class _ExpertScheduleScreenState extends State<ExpertScheduleScreen> {
  final WorkshopApiService _workshopApi = WorkshopApiService();
  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.workshops];

  late DateTime _monday, _selected;
  List<ExpertWorkshop> _items = [];
  Map<String, WorkshopResponseDTO> _rawById = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final now = TimezoneUtils.vietnamNow();
    _monday = _startOfWeek(now);
    _selected = DateTime(now.year, now.month, now.day);
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _loadWorkshops();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSync);
    super.dispose();
  }

  void _onDataSync() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _loadWorkshops();
    }
  }

  DateTime _startOfWeek(DateTime d) {
    final x = DateTime(d.year, d.month, d.day);
    return x.subtract(Duration(days: x.weekday - 1));
  }

  ExpertWorkshop _mapDtoToWorkshop(WorkshopResponseDTO dto) {
    final startLocal = TimezoneUtils.vietnamTime(dto.startsAt);
    final endLocal = TimezoneUtils.vietnamTime(dto.endsAt);
    return ExpertWorkshop(
      id: dto.workshopId,
      title: dto.title,
      description: dto.description,
      date: DateTime(startLocal.year, startLocal.month, startLocal.day),
      startTime: DateFormat('HH:mm').format(startLocal),
      endTime: DateFormat('HH:mm').format(endLocal),
      location: dto.location,
      capacity: dto.capacity ?? 0,
      category: dto.status,
      workshopCategory: dto.category,
      coverImageUrl: dto.coverImageUrl,
      price: dto.price,
      spaceId: dto.spaceId,
      spaceName: dto.spaceName,
    );
  }

  DateTime _combineDateAndTime(DateTime date, String hhmm) {
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return TimezoneUtils.vietnamDateTime(date.year, date.month, date.day, h, m);
  }

  Future<void> _loadWorkshops() async {
    if (mounted) setState(() => _isLoading = true);
    final page = await _workshopApi.getExpertWorkshops(page: 1, pageSize: 100);
    if (!mounted) return;
    final list = page?.items ?? [];
    setState(() {
      _rawById = {for (final w in list) w.workshopId: w};
      _items = list.map(_mapDtoToWorkshop).toList();
      _isLoading = false;
    });
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<ExpertWorkshop> get _forSelected =>
      _items.where((e) => _sameDay(e.date, _selected)).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  Future<void> _edit({ExpertWorkshop? item}) async {
    final existingRaw = item != null ? _rawById[item.id] : null;
    final isExisting = existingRaw != null;
    final result = await showModalBottomSheet<ExpertWorkshop>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => WorkshopFormSheet(
        initial: item,
        date: _selected,
        minCapacity: existingRaw?.registeredCount ?? 0,
        onSubmit: (draft) async {
          final fallbackError = sheetCtx.tr(
            'Không thể lưu workshop.',
            'Could not save workshop.',
          );
          final req = WorkshopWriteRequestDTO(
            title: draft.title,
            description: draft.description,
            category: draft.workshopCategory,
            coverImageUrl:
                draft.coverImageUrl.isNotEmpty ? draft.coverImageUrl : null,
            price: draft.price,
            startsAt: _combineDateAndTime(draft.date, draft.startTime),
            endsAt: _combineDateAndTime(draft.date, draft.endTime),
            location: draft.location,
            spaceId: draft.spaceId,
            capacity: draft.capacity > 0 ? draft.capacity : null,
          );
          final res = isExisting
              ? await _workshopApi.updateWorkshop(
                  workshopId: item!.id,
                  request: req,
                )
              : await _workshopApi.createWorkshop(req);
          if (res['success'] == true) return null;
          return res['message']?.toString() ?? fallbackError;
        },
      ),
    );
    if (result == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isExisting
              ? context.tr('Đã cập nhật workshop!', 'Workshop updated!')
              : context.tr('Đã tạo workshop mới!', 'New workshop created!'),
        ),
        backgroundColor: Colors.green,
      ),
    );
    setState(() {
      _selected = DateTime(
        result.date.year,
        result.date.month,
        result.date.day,
      );
      _monday = _startOfWeek(result.date);
    });
    await _loadWorkshops();
  }

  Future<void> _showRegistrationsModal(WorkshopResponseDTO ws) async {
    final regs = await _workshopApi.getWorkshopRegistrations(ws.workshopId);
    if (!mounted) return;
    await WorkshopRegistrationsSheet.show(
      context: context,
      workshopTitle: ws.title,
      registrations: regs,
    );
  }

  Future<void> _details(ExpertWorkshop item) async {
    WorkshopResponseDTO? raw = _rawById[item.id];
    ExpertWorkshop displayItem = item;
    if (item.id.length >= 32) {
      final fresh = await _workshopApi.getExpertWorkshopById(item.id);
      if (fresh != null && mounted) {
        raw = fresh;
        _rawById[fresh.workshopId] = fresh;
        displayItem = _mapDtoToWorkshop(fresh);
      }
    }
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WorkshopDetailSheet(
        item: displayItem,
        rawStartsAt: raw?.startsAt,
        rawEndsAt: raw?.endsAt,
        registeredCount: raw?.registeredCount,
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'edit') {
      await _edit(item: item);
    } else if ((action == 'delete' || action == 'complete') && raw != null) {
      final targetStatus = action == 'complete' ? 'COMPLETED' : 'CANCELLED';
      final res = await _workshopApi.updateWorkshopStatus(
        workshopId: raw.workshopId,
        status: targetStatus,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'complete'
                  ? context.tr(
                      'Đã đánh dấu hoàn thành workshop!',
                      'Workshop marked as completed!',
                    )
                  : context.tr('Đã hủy workshop!', 'Workshop cancelled!'),
            ),
            backgroundColor:
                action == 'complete' ? Colors.green : Colors.orange,
          ),
        );
        await _loadWorkshops();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ??
                  context.tr(
                    'Không thể cập nhật trạng thái workshop.',
                    'Could not update workshop status.',
                  ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } else if (action == 'registrations' && raw != null) {
      await _showRegistrationsModal(raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = TimezoneUtils.vietnamNow();
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final fullDays = [
      context.tr('Thứ 2', 'Monday'),
      context.tr('Thứ 3', 'Tuesday'),
      context.tr('Thứ 4', 'Wednesday'),
      context.tr('Thứ 5', 'Thursday'),
      context.tr('Thứ 6', 'Friday'),
      context.tr('Thứ 7', 'Saturday'),
      context.tr('Chủ nhật', 'Sunday'),
    ];

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.expertPrimary,
              onRefresh: _loadWorkshops,
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, 18, 20, bottomInset + 96),
                children: [
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  Text(
                    context.tr('Lịch trình', 'Schedule'),
                    style: TextStyle(
                      color: context.textColor,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    context.tr(
                      'Quản lý lịch tổ chức workshop của bạn',
                      'Manage your workshop schedule',
                    ),
                    style: TextStyle(color: context.textSecColor, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  ExpertScheduleWeekStrip(
                    monday: _monday,
                    selectedDate: _selected,
                    today: today,
                    hasWorkshopOnDay: (d) =>
                        _items.any((e) => _sameDay(e.date, d)),
                    onSelectDate: (d) => setState(() => _selected = d),
                    onPreviousWeek: () => setState(() {
                      _monday = _monday.subtract(const Duration(days: 7));
                      _selected = _monday;
                    }),
                    onNextWeek: () => setState(() {
                      _monday = _monday.add(const Duration(days: 7));
                      _selected = _monday;
                    }),
                    onGoToToday: () => setState(() {
                      _monday = _startOfWeek(today);
                      _selected = DateTime(today.year, today.month, today.day);
                    }),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_sameDay(_selected, today) ? context.tr('Hôm nay', 'Today') : fullDays[_selected.weekday - 1]} · ${_date(_selected)}',
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        context.tr(
                          '${_forSelected.length} lịch',
                          '${_forSelected.length} sessions',
                        ),
                        style: TextStyle(
                          color: context.textSecColor,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_forSelected.isEmpty)
                    ExpertScheduleEmptyDayCard(onCreateTap: () => _edit())
                  else
                    ..._forSelected.map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: WorkshopCard(
                          workshop: e,
                          registeredCount: _rawById[e.id]?.registeredCount,
                          onTap: () => _details(e),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    context.tr(
                      'Các lịch khác trong tuần',
                      'Other sessions this week',
                    ),
                    style: TextStyle(
                      color: context.textColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...List.generate(7, (i) {
                    final d = _monday.add(Duration(days: i));
                    final events = _items
                        .where(
                          (e) => _sameDay(e.date, d) && !_sameDay(d, _selected),
                        )
                        .toList();
                    if (events.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 4),
                          child: Text(
                            '${fullDays[i]} · ${_date(d)}',
                            style: TextStyle(
                              color: context.textSecColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        ...events.map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: WorkshopCard(
                              workshop: e,
                              registeredCount: _rawById[e.id]?.registeredCount,
                              onTap: () {
                                setState(() => _selected = d);
                                _details(e);
                              },
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
            Positioned(
              right: 20,
              bottom: bottomInset + 16,
              child: FloatingActionButton(
                heroTag: 'expert_schedule_add',
                backgroundColor: AppColors.expertPrimary,
                foregroundColor: Colors.white,
                onPressed: () => _edit(),
                child: const Icon(Icons.add_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
