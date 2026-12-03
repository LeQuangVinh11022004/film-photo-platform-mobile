import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../auth/services/auth_service.dart';
import '../../booking/models/booking_api_models.dart';
import '../../community/models/community_post_api_models.dart';
import '../../community/services/community_post_api_service.dart';
import '../models/workshop_api_models.dart';
import '../services/workshop_api_service.dart';
import './forum/expert_forum_screen.dart';
import './schedules/expert_schedule_screen.dart';

class ExpertHomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const ExpertHomeScreen({super.key, this.onSwitchTab});

  @override
  State<ExpertHomeScreen> createState() => _ExpertHomeScreenState();
}

class _ExpertHomeScreenState extends State<ExpertHomeScreen> {
  static const Color _accent = Color(0xFF7C5CFC);

  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [
    DataSyncTopic.community,
    DataSyncTopic.workshops,
    DataSyncTopic.profile,
  ];

  int? _articleCount;
  int? _workshopCount;
  int? _interactionCount;
  int? _attendeeCount;
  List<WorkshopResponseDTO> _upcomingWorkshops = [];

  @override
  void initState() {
    super.initState();
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _fetchDashboardStats();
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
      _fetchDashboardStats();
    }
  }

  Future<void> _fetchDashboardStats() async {
    try {
      final results = await Future.wait([
        CommunityPostApiService().getMyPosts(page: 1, pageSize: 50),
        WorkshopApiService().getExpertWorkshops(page: 1, pageSize: 50),
      ]);
      if (!mounted) return;

      final postsPage =
          results[0] as PagedResponseDTO<CommunityPostResponseDTO>?;
      final workshopsPage =
          results[1] as PagedResponseDTO<WorkshopResponseDTO>?;

      setState(() {
        if (postsPage != null) {
          _articleCount = postsPage.totalCount > 0
              ? postsPage.totalCount
              : postsPage.items.length;
          _interactionCount = postsPage.items.fold<int>(
            0,
            (sum, p) => sum + p.likeCount + p.commentCount,
          );
        }
        if (workshopsPage != null) {
          final allWorkshops = workshopsPage.items;
          final scheduled = allWorkshops
              .where((w) => w.status.toUpperCase() == 'SCHEDULED')
              .toList()
            ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
          _workshopCount = scheduled.length;
          _attendeeCount = allWorkshops.fold<int>(
            0,
            (sum, w) => sum + w.registeredCount,
          );
          final nowUtc = DateTime.now().toUtc();
          _upcomingWorkshops = scheduled
              .where((w) => w.endsAt.toUtc().isAfter(nowUtc))
              .take(3)
              .toList();
        }
      });
    } catch (_) {}
  }

  void _goToSchedule() {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(1);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ExpertScheduleScreen()),
      ).then((_) => _fetchDashboardStats());
    }
  }

  void _goToForum() {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(2);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ExpertForumScreen()),
      ).then((_) => _fetchDashboardStats());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: const Text('Expert Workspace'),
        actions: [
          IconButton(
            tooltip: 'Thông báo',
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _accent,
          onRefresh: _fetchDashboardStats,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWelcomeCard(context),
                const SizedBox(height: 24),
                _buildSectionTitle(
                  context,
                  'Tổng quan hoạt động',
                  'Số liệu thực tế từ bài viết & workshop của bạn',
                ),
                const SizedBox(height: 14),
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 122,
                  ),
                  children: [
                    _MetricCard(
                      title: 'Bài viết',
                      value: _articleCount?.toString() ?? '—',
                      subtitle: 'Đã xuất bản',
                      icon: Icons.article_outlined,
                      onTap: _goToForum,
                    ),
                    _MetricCard(
                      title: 'Workshop',
                      value: _workshopCount?.toString() ?? '—',
                      subtitle: 'Đang lên lịch',
                      icon: Icons.calendar_month_outlined,
                      onTap: _goToSchedule,
                    ),
                    _MetricCard(
                      title: 'Tương tác',
                      value: _interactionCount?.toString() ?? '—',
                      subtitle: 'Thích & bình luận',
                      icon: Icons.favorite_border_rounded,
                      onTap: _goToForum,
                    ),
                    _MetricCard(
                      title: 'Học viên',
                      value: _attendeeCount?.toString() ?? '—',
                      subtitle: 'Đã đăng ký workshop',
                      icon: Icons.groups_2_outlined,
                      onTap: _goToSchedule,
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: _buildSectionTitle(
                        context,
                        'Workshop sắp diễn ra',
                        'Các buổi hướng dẫn chuyên môn gần nhất của bạn',
                      ),
                    ),
                    TextButton(
                      onPressed: _goToSchedule,
                      child: const Text(
                        'Xem lịch',
                        style: TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_upcomingWorkshops.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          size: 38,
                          color: _accent.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Chưa có workshop nào sắp tới',
                          style: TextStyle(
                            color: context.textColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Mở mục Lịch trình để tạo buổi chia sẻ nhiếp ảnh film mới cho cộng đồng.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.textSecColor,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _goToSchedule,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accent,
                            side: const BorderSide(color: _accent),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Tạo workshop ngay'),
                        ),
                      ],
                    ),
                  )
                else
                  ..._upcomingWorkshops.map(
                    (ws) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _UpcomingWorkshopTile(
                        workshop: ws,
                        onTap: _goToSchedule,
                      ),
                    ),
                  ),
                const SizedBox(height: 26),
                _buildSectionTitle(
                  context,
                  'Truy cập nhanh',
                  'Công cụ làm việc dành cho Chuyên gia',
                ),
                const SizedBox(height: 14),
                _QuickAction(
                  icon: Icons.calendar_month_rounded,
                  title: 'Quản lý & Tạo Workshop',
                  subtitle:
                      'Lên lịch buổi hướng dẫn, chỉnh sửa thông tin và xem học viên đăng ký',
                  onTap: _goToSchedule,
                ),
                const SizedBox(height: 10),
                _QuickAction(
                  icon: Icons.forum_rounded,
                  title: 'Diễn đàn Chuyên gia & Bài viết',
                  subtitle:
                      'Xuất bản bài chia sẻ kỹ thuật và trao đổi trực tiếp cùng cộng đồng',
                  onTap: _goToForum,
                ),
                const SizedBox(height: 10),
                _QuickAction(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Trợ lý AI Nhiếp ảnh Film',
                  subtitle:
                      'Gợi ý thông số phơi sáng, ánh sáng & công thức tráng film',
                  onTap: () => Navigator.pushNamed(context, '/ai-assistant'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeCard(BuildContext context) {
    final expertName = AuthService().currentUser?.fullName.trim();
    final greetingName =
        (expertName != null && expertName.isNotEmpty) ? expertName : 'Chuyên gia';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C5CFC), Color(0xFF5A3BEA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_rounded, color: Colors.white, size: 16),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'VERIFIED EXPERT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Xin chào, $greetingName!',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Chia sẻ kiến thức chuyên sâu, tổ chức workshop và đồng hành cùng cộng đồng nhiếp ảnh film.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    BuildContext context,
    String title,
    String subtitle,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: context.textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: context.textSecColor),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: const Color(0xFF7C5CFC), size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    color: context.textColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.textSecColor, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingWorkshopTile extends StatelessWidget {
  final WorkshopResponseDTO workshop;
  final VoidCallback onTap;

  const _UpcomingWorkshopTile({required this.workshop, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF7C5CFC);
    final start = TimezoneUtils.vietnamTime(workshop.startsAt);
    final end = TimezoneUtils.vietnamTime(workshop.endsAt);
    final scheduleText =
        '${DateFormat('dd/MM/yyyy').format(start)} • ${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}';

    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.school_rounded, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workshop.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scheduleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workshop.capacity != null
                          ? '${workshop.registeredCount}/${workshop.capacity} học viên • ${workshop.location}'
                          : '${workshop.registeredCount} học viên • ${workshop.location}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.textSecColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C5CFC).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFF7C5CFC)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.textSecColor),
            ],
          ),
        ),
      ),
    );
  }
}
