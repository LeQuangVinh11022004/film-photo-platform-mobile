import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/services/auth_service.dart';
import '../../booking/models/booking_api_models.dart';
import '../../booking/presentation/expert_equipment_reviews_screen.dart';
import '../../community/models/community_post_api_models.dart';
import '../../community/presentation/community_screen.dart';
import '../../community/presentation/expert_articles_screen.dart';
import '../../community/services/community_post_api_service.dart';
import '../../workshop/models/article_api_models.dart';
import '../../workshop/models/workshop_api_models.dart';
import '../../workshop/presentation/expert_schedule_screen.dart';
import '../../workshop/services/article_api_service.dart';
import '../../workshop/services/workshop_api_service.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../widgets/expert_metrics_grid.dart';
import '../widgets/expert_quick_actions_section.dart';
import '../widgets/expert_upcoming_workshops_section.dart';
import '../widgets/expert_welcome_card.dart';

class ExpertHomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSwitchTab;
  final NotificationService? notificationService;

  const ExpertHomeScreen({
    super.key,
    this.onSwitchTab,
    this.notificationService,
  });

  @override
  State<ExpertHomeScreen> createState() => _ExpertHomeScreenState();
}

class _ExpertHomeScreenState extends State<ExpertHomeScreen> {
  final AppDataSyncService _syncService = AppDataSyncService();
  late final NotificationService _notificationService;
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [
    DataSyncTopic.community,
    DataSyncTopic.workshops,
    DataSyncTopic.profile,
    DataSyncTopic.articles,
  ];

  int? _articleCount;
  int? _workshopCount;
  int? _interactionCount;
  int? _attendeeCount;
  List<WorkshopResponseDTO> _upcomingWorkshops = [];

  @override
  void initState() {
    super.initState();
    _notificationService = widget.notificationService ?? NotificationService();
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _fetchDashboardStats();
    _notificationService.fetchUnreadCount();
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
        ArticleApiService().getMyExpertArticles(page: 1, pageSize: 50),
      ]);
      if (!mounted) return;

      final postsPage =
          results[0] as PagedResponseDTO<CommunityPostResponseDTO>?;
      final workshopsPage =
          results[1] as PagedResponseDTO<WorkshopResponseDTO>?;
      final articlesPage = results[2] as PagedResponseDTO<ArticleResponseDTO>?;

      setState(() {
        final postsTotal = postsPage != null
            ? (postsPage.totalCount > 0
                ? postsPage.totalCount
                : postsPage.items.length)
            : null;
        final techArticlesTotal = articlesPage != null
            ? (articlesPage.totalCount > 0
                ? articlesPage.totalCount
                : articlesPage.items.length)
            : null;
        if (postsTotal != null || techArticlesTotal != null) {
          _articleCount = (postsTotal ?? 0) + (techArticlesTotal ?? 0);
        }
        if (postsPage != null) {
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
        MaterialPageRoute(builder: (_) => const CommunityScreen()),
      ).then((_) => _fetchDashboardStats());
    }
  }

  Future<void> _openNotifications() async {
    final destination = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(
          expertMode: true,
          notificationService: _notificationService,
        ),
      ),
    );
    if (!mounted) return;
    _notificationService.fetchUnreadCount();
    if (destination == 'workshops') {
      _goToSchedule();
    } else if (destination == 'community') {
      _goToForum();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('Expert Workspace', 'Expert Workspace')),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: _notificationService.unreadCount,
            builder: (context, unread, _) => IconButton(
              tooltip: context.tr('Thông báo', 'Notifications'),
              onPressed: _openNotifications,
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.expertPrimary,
          onRefresh: () async {
            await Future.wait([
              _fetchDashboardStats(),
              _notificationService.fetchUnreadCount(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 124),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExpertWelcomeCard(
                  expertName: AuthService().currentUser?.fullName,
                ),
                const SizedBox(height: 24),
                ExpertMetricsGrid(
                  articleCount: _articleCount,
                  workshopCount: _workshopCount,
                  interactionCount: _interactionCount,
                  attendeeCount: _attendeeCount,
                  onArticlesTap: _goToForum,
                  onWorkshopsTap: _goToSchedule,
                ),
                const SizedBox(height: 26),
                ExpertUpcomingWorkshopsSection(
                  upcomingWorkshops: _upcomingWorkshops,
                  onViewSchedule: _goToSchedule,
                ),
                const SizedBox(height: 26),
                ExpertQuickActionsSection(
                  onScheduleTap: _goToSchedule,
                  onForumTap: _goToForum,
                  onArticlesTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ExpertArticlesScreen(),
                      ),
                    ).then((_) => _fetchDashboardStats());
                  },
                  onEquipmentReviewsTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ExpertEquipmentReviewsScreen(),
                      ),
                    );
                  },
                  onAiAssistantTap: () =>
                      Navigator.pushNamed(context, '/ai-assistant'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
