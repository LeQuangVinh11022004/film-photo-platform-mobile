import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_case_models.dart';
import '../services/booking_api_service.dart';
import '../services/booking_case_api_service.dart';
import '../widgets/booking_case_sheets.dart';

class BookingCasesScreen extends StatefulWidget {
  final int initialTabIndex;
  final BookingCaseApiService? caseApiService;
  final BookingApiService? bookingApiService;

  const BookingCasesScreen({
    super.key,
    this.initialTabIndex = 0,
    this.caseApiService,
    this.bookingApiService,
  });

  @override
  State<BookingCasesScreen> createState() => _BookingCasesScreenState();
}

class _BookingCasesScreenState extends State<BookingCasesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final BookingCaseApiService _caseApiService;
  late final BookingApiService _bookingApiService;

  bool _isLoading = true;
  String? _damageStatusFilter;
  List<DisputeResponseDTO> _disputes = [];
  List<DamageReportResponseDTO> _damageReports = [];
  List<BookingResponseDTO> _bookings = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _caseApiService = widget.caseApiService ?? BookingCaseApiService();
    _bookingApiService = widget.bookingApiService ?? BookingApiService();
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _caseApiService.getDisputes(page: 1, pageSize: 50),
      _caseApiService.getDamageReports(
        status: _damageStatusFilter,
        page: 1,
        pageSize: 50,
      ),
      _bookingApiService.getMyBookings(page: 1, pageSize: 50),
    ]);
    if (!mounted) return;
    setState(() {
      _disputes = (results[0] as List<DisputeResponseDTO>?) ?? [];
      _damageReports = (results[1] as List<DamageReportResponseDTO>?) ?? [];
      _bookings =
          (results[2] as PagedResponseDTO<BookingResponseDTO>?)?.items ?? [];
      _isLoading = false;
    });
  }

  Future<void> _loadDamageOnly() async {
    setState(() => _isLoading = true);
    final list = await _caseApiService.getDamageReports(
      status: _damageStatusFilter,
      page: 1,
      pageSize: 50,
    );
    if (!mounted) return;
    setState(() {
      _damageReports = list ?? [];
      _isLoading = false;
    });
  }

  String _formatVnd(double amount) {
    final formatted = NumberFormat('#,###', 'vi_VN').format(amount.round());
    return '${formatted.replaceAll(',', '.')}đ';
  }

  String _formatVnTime(DateTime utc) {
    final vn = TimezoneUtils.vietnamTime(utc);
    return DateFormat('dd/MM/yyyy • HH:mm').format(vn);
  }

  String _shortId(String? id) {
    final trimmed = (id ?? '').trim();
    if (trimmed.isEmpty) return '—';
    return trimmed.length > 8
        ? '#${trimmed.substring(0, 8).toUpperCase()}'
        : '#${trimmed.toUpperCase()}';
  }

  Future<void> _openCreateDispute() async {
    if (_bookings.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Bạn chưa có đơn đặt chỗ nào để gửi khiếu nại.',
              'You do not have any bookings to open a dispute.',
            ),
          ),
        ),
      );
      return;
    }
    final created = await showOpenDisputeSheet(
      context: context,
      availableBookings: _bookings,
      caseApiService: _caseApiService,
    );
    if (created != null && mounted) {
      AppDataSyncService().notifyChanged(const {DataSyncTopic.bookingCases});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã gửi khiếu nại thành công!',
              'Dispute submitted successfully!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
      _loadData();
    }
  }

  Future<void> _openCreateDamageReport() async {
    // Tải chi tiết các đơn IN_PROGRESS / COMPLETED để đảm bảo có segments[].scheduleId đầy đủ.
    final candidates = _bookings
        .where((b) {
          final st = b.status.trim().toUpperCase();
          return st == 'IN_PROGRESS' || st == 'COMPLETED';
        })
        .toList();

    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Chỉ có thể gửi báo cáo hư hỏng cho đơn đang diễn ra (IN_PROGRESS) hoặc đã hoàn tất (COMPLETED).',
              'Damage reports can only be submitted for active (IN_PROGRESS) or completed (COMPLETED) bookings.',
            ),
          ),
        ),
      );
      return;
    }

    final hydrated = await Future.wait(
      candidates.map((b) async {
        if (b.segments.any((s) => s.scheduleId.trim().isNotEmpty)) return b;
        return await _bookingApiService.getBookingDetail(b.bookingId) ?? b;
      }),
    );
    if (!mounted) return;
    final eligible = hydrated.where(canReportBookingDamage).toList();
    if (eligible.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Không tìm thấy lịch phân bổ hợp lệ để báo cáo hư hỏng.',
              'No eligible session schedules found to report damage.',
            ),
          ),
        ),
      );
      return;
    }

    final created = await showReportDamageSheet(
      context: context,
      eligibleBookings: eligible,
      caseApiService: _caseApiService,
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã gửi báo cáo hư hỏng thành công!',
              'Damage report submitted successfully!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDisputeTab = _tabController.index == 0;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          context.tr(
            'Khiếu Nại & Báo Cáo Hư Hỏng',
            'Disputes & Damage Reports',
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: context.textSecColor,
          indicatorColor: AppColors.primary,
          tabs: [
            Tab(
              text: context.tr(
                'Khiếu nại (${_disputes.length})',
                'Disputes (${_disputes.length})',
              ),
            ),
            Tab(
              text: context.tr(
                'Hư hỏng (${_damageReports.length})',
                'Damage (${_damageReports.length})',
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: isDisputeTab ? _openCreateDispute : _openCreateDamageReport,
        icon: Icon(
          isDisputeTab
              ? Icons.gavel_rounded
              : Icons.report_problem_outlined,
        ),
        label: Text(
          isDisputeTab
              ? context.tr('Gửi khiếu nại', 'Open dispute')
              : context.tr('Báo cáo hư hỏng', 'Report damage'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDisputesTab(context),
          _buildDamageReportsTab(context),
        ],
      ),
    );
  }

  Widget _buildDisputesTab(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_disputes.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 80),
            const Icon(
              Icons.verified_user_outlined,
              size: 56,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'Chưa có khiếu nại hay tranh chấp nào.',
                'No disputes have been recorded.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: context.textSecColor),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadData,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
        itemCount: _disputes.length,
        itemBuilder: (context, index) {
          final d = _disputes[index];
          final (statusLabel, statusColor) =
              BookingCaseFormatters.caseStatusStyle(d.status);
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        BookingCaseFormatters.disputeCategoryLabel(d.category),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  d.subject,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  d.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: context.textSecColor,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${context.tr('Đơn', 'Order')}: ${_shortId(d.orderId)} • ${_formatVnTime(d.openedAt)}',
                  style: TextStyle(fontSize: 12, color: context.textSecColor),
                ),
                if (d.resolutionNote != null &&
                    d.resolutionNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.inputColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${context.tr('Phản hồi từ Quản trị viên', 'Admin resolution')}: ${d.resolutionNote!.trim()}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: context.textColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDamageReportsTab(BuildContext context) {
    final filters = <(String?, String)>[
      (null, context.tr('Tất cả', 'All')),
      ('OPEN', context.tr('Mới gửi', 'Open')),
      ('UNDER_REVIEW', context.tr('Đang xem xét', 'Under review')),
      ('RESOLVED', context.tr('Đã giải quyết', 'Resolved')),
      ('REJECTED', context.tr('Từ chối', 'Rejected')),
    ];

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: filters.map((entry) {
              final selected = _damageStatusFilter == entry.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(entry.$2),
                  selected: selected,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : context.textColor,
                  ),
                  onSelected: (_) {
                    if (_damageStatusFilter == entry.$1) return;
                    setState(() => _damageStatusFilter = entry.$1);
                    _loadDamageOnly();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                )
              : _damageReports.isEmpty
                  ? RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _loadDamageOnly,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(32),
                        children: [
                          const SizedBox(height: 60),
                          const Icon(
                            Icons.handyman_outlined,
                            size: 54,
                            color: AppColors.textHint,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            context.tr(
                              'Chưa có báo cáo hư hỏng nào.',
                              'No damage reports found.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _loadDamageOnly,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
                        itemCount: _damageReports.length,
                        itemBuilder: (context, index) {
                          final r = _damageReports[index];
                          final (statusLabel, statusColor) =
                              BookingCaseFormatters.caseStatusStyle(r.status);
                          final sevColor =
                              BookingCaseFormatters.severityColor(r.severity);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: context.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sevColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        BookingCaseFormatters.severityLabel(
                                          r.severity,
                                        ),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: sevColor,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            statusColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  r.description,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: context.textColor,
                                    height: 1.4,
                                  ),
                                ),
                                if (r.conditionBefore != null &&
                                    r.conditionBefore!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${context.tr('Trước phiên', 'Before')}: ${r.conditionBefore}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.textSecColor,
                                    ),
                                  ),
                                ],
                                if (r.conditionAfter != null &&
                                    r.conditionAfter!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '${context.tr('Sau phiên', 'After')}: ${r.conditionAfter}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.textSecColor,
                                    ),
                                  ),
                                ],
                                if (r.evidenceUrl != null &&
                                    r.evidenceUrl!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  SafeNetworkImage(
                                    url: r.evidenceUrl!.trim(),
                                    height: 150,
                                    width: double.infinity,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      '${context.tr('Đơn', 'Order')}: ${_shortId(r.orderId)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecColor,
                                      ),
                                    ),
                                    if (r.repairEstimate != null)
                                      Text(
                                        '${context.tr('Ước tính', 'Estimate')}: ${_formatVnd(r.repairEstimate!)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: context.textColor,
                                        ),
                                      ),
                                    if (r.finalCost != null)
                                      Text(
                                        '${context.tr('Chi phí chốt', 'Final cost')}: ${_formatVnd(r.finalCost!)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatVnTime(r.reportedAt),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: context.textSecColor,
                                  ),
                                ),
                                if (r.resolutionNote != null &&
                                    r.resolutionNote!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: context.inputColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${context.tr('Kết luận xử lý', 'Resolution')}: ${r.resolutionNote!.trim()}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
