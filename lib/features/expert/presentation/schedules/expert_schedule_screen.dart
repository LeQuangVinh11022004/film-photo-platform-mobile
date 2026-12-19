import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/app_data_sync_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/utils/timezone_utils.dart';
import '../../models/expert_workshop.dart';
import '../../models/workshop_api_models.dart';
import '../../services/workshop_api_service.dart';
import 'widgets/workshop_card.dart';
import 'widgets/workshop_form_sheet.dart';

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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.65,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ctx.tr(
                    'Danh sách đăng ký (${regs?.length ?? 0})',
                    'Registrations (${regs?.length ?? 0})',
                  ),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ws.title,
                  style: TextStyle(fontSize: 13, color: context.textSecColor),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: regs == null
                      ? Center(
                          child: Text(
                            ctx.tr(
                              'Không thể tải danh sách đăng ký.',
                              'Could not load registrations.',
                            ),
                          ),
                        )
                      : regs.isEmpty
                          ? Center(
                              child: Text(
                                ctx.tr(
                                  'Chưa có nhiếp ảnh gia nào đăng ký.',
                                  'No photographers registered yet.',
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: regs.length,
                              separatorBuilder: (_, _) =>
                                  Divider(color: context.borderColor),
                              itemBuilder: (_, i) {
                                final r = regs[i];
                                final avatarProvider =
                                    SafeNetworkImage.resolveAvatarProvider(
                                      r.photographerAvatarUrl,
                                    );
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        AppColors.primary.withValues(alpha: 0.14),
                                    backgroundImage: avatarProvider,
                                    child: avatarProvider == null
                                        ? Text(
                                            r.photographerName.isNotEmpty
                                                ? r.photographerName[0]
                                                    .toUpperCase()
                                                : 'P',
                                            style: const TextStyle(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          )
                                        : null,
                                  ),
                                  title: Text(
                                    r.photographerName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: context.textColor,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '@${r.photographerUsername} • ${r.status}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.textSecColor,
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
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
    final days = [
      context.tr('T2', 'Mon'),
      context.tr('T3', 'Tue'),
      context.tr('T4', 'Wed'),
      context.tr('T5', 'Thu'),
      context.tr('T6', 'Fri'),
      context.tr('T7', 'Sat'),
      context.tr('CN', 'Sun'),
    ];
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
              onRefresh: _loadWorkshops,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 150),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_monthName(context, _monday.month)} ${_monday.year}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _monday = _monday.subtract(const Duration(days: 7));
                        _selected = _monday;
                      }),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _monday = _monday.add(const Duration(days: 7));
                        _selected = _monday;
                      }),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: context.tr('Về hôm nay', 'Go to today'),
                      onPressed: () => setState(() {
                        _monday = _startOfWeek(today);
                        _selected = DateTime(
                          today.year,
                          today.month,
                          today.day,
                        );
                      }),
                      icon: const Icon(Icons.today_rounded),
                    ),
                  ],
                ),
                Row(
                  children: List.generate(7, (i) {
                    final d = _monday.add(Duration(days: i));
                    final selected = _sameDay(d, _selected);
                    final has = _items.any((e) => _sameDay(e.date, d));
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _selected = d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFF7C5CFC)
                                  : context.cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _sameDay(d, today) && !selected
                                    ? const Color(0xFF7C5CFC)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  days[i],
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : context.textSecColor,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  '${d.day}',
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : context.textColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: has
                                        ? (selected
                                              ? Colors.white
                                              : const Color(0xFF7C5CFC))
                                        : Colors.transparent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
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
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          size: 42,
                          color: context.textSecColor,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr('Chưa có lịch nào', 'No sessions scheduled'),
                          style: TextStyle(
                            color: context.textColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          context.tr(
                            'Tạo workshop hoặc thêm lịch tư vấn cho ngày này.',
                            'Create a workshop or add a session for this day.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.textSecColor),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _edit(),
                          icon: const Icon(Icons.add),
                          label: Text(
                            context.tr('Tạo lịch mới', 'Create new session'),
                          ),
                        ),
                      ],
                    ),
                  )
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
              bottom: 108,
              child: FloatingActionButton(
                heroTag: 'expert_schedule_add',
                backgroundColor: const Color(0xFF7C5CFC),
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

  String _monthName(BuildContext context, int month) => [
    context.tr('Tháng 1', 'January'),
    context.tr('Tháng 2', 'February'),
    context.tr('Tháng 3', 'March'),
    context.tr('Tháng 4', 'April'),
    context.tr('Tháng 5', 'May'),
    context.tr('Tháng 6', 'June'),
    context.tr('Tháng 7', 'July'),
    context.tr('Tháng 8', 'August'),
    context.tr('Tháng 9', 'September'),
    context.tr('Tháng 10', 'October'),
    context.tr('Tháng 11', 'November'),
    context.tr('Tháng 12', 'December'),
  ][month - 1];
}
