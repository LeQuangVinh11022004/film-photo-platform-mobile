import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../home/presentation/main_navigation_screen.dart';
import '../models/notification_item.dart';

class NotificationsScreen extends StatefulWidget {
  final bool expertMode;
  final NotificationService? notificationService;

  const NotificationsScreen({
    super.key,
    this.expertMode = false,
    this.notificationService,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const int _pageSize = 20;
  late final NotificationService _notificationService;
  ValueNotifier<int>? _realtimeNotifier;

  List<NotificationItem> _notifications = [];
  int _selectedFilterIndex = 0; // 0: All, 1: Booking, 2: Community, 3: Promo, 4: System
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isMarkingAll = false;
  final Set<String> _markingIds = {};
  bool _hasError = false;
  int _page = 1;
  int _totalItems = 0;
  int _unreadCount = 0;

  List<String> _buildFilters(BuildContext context) {
    if (widget.expertMode) {
      return [
        context.tr('Tất cả', 'All'),
        context.tr('Workshop', 'Workshops'),
        context.tr('Cộng đồng & Bài viết', 'Community & Articles'),
        context.tr('Hệ thống', 'System'),
      ];
    }
    return [
      context.tr('Tất cả', 'All'),
      context.tr('Lịch đặt', 'Bookings'),
      context.tr('Cộng đồng', 'Community'),
      context.tr('Khuyến mãi', 'Promotions'),
      context.tr('Hệ thống', 'System'),
    ];
  }

  bool get _hasMore => _notifications.length < _totalItems;

  @override
  void initState() {
    super.initState();
    _notificationService = widget.notificationService ?? NotificationService();
    try {
      _realtimeNotifier = _notificationService.realtimeRevision;
      _realtimeNotifier?.addListener(_onRealtimeNotification);
    } catch (_) {
      _realtimeNotifier = null;
    }
    _loadNotifications(reset: true);
  }

  @override
  void dispose() {
    _realtimeNotifier?.removeListener(_onRealtimeNotification);
    super.dispose();
  }

  void _onRealtimeNotification() {
    if (!mounted) return;
    setState(() {
      final byId = {for (final n in _notifications) n.id: n};
      for (final incoming in NotificationItem.notifications.reversed) {
        byId.remove(incoming.id);
        _notifications.removeWhere((n) => n.id == incoming.id);
        _notifications.insert(0, incoming);
      }
      if (_notifications.length > _totalItems) {
        _totalItems = _notifications.length;
      }
      _unreadCount = _notificationService.unreadCount.value;
    });
  }

  Future<void> _loadNotifications({required bool reset}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _hasError = false;
        _page = 1;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() => _isLoadingMore = true);
    }

    final targetPage = reset ? 1 : _page + 1;
    final pageRes = await _notificationService.getNotifications(
      page: targetPage,
      pageSize: _pageSize,
    );

    if (!mounted) return;
    if (pageRes == null) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) {
          _hasError = NotificationItem.notifications.isEmpty;
          _notifications = List<NotificationItem>.from(
            NotificationItem.notifications,
          );
          _unreadCount = _notifications.where((n) => !n.isRead).length;
        }
      });
      return;
    }

    setState(() {
      if (reset) {
        _notifications = List<NotificationItem>.from(pageRes.items);
      } else {
        final existingIds = _notifications.map((e) => e.id).toSet();
        final next =
            pageRes.items.where((e) => !existingIds.contains(e.id)).toList();
        _notifications = [..._notifications, ...next];
      }
      _page = targetPage;
      _totalItems =
          pageRes.totalItems > 0 ? pageRes.totalItems : _notifications.length;
      _unreadCount = pageRes.unreadCount;
      _isLoading = false;
      _isLoadingMore = false;
      _hasError = false;
    });
  }

  List<NotificationItem> get _filteredNotifications {
    if (widget.expertMode) {
      if (_selectedFilterIndex == 1) {
        return _notifications
            .where(
              (n) =>
                  n.route == '/workshops' || n.type == NotificationType.booking,
            )
            .toList();
      }
      if (_selectedFilterIndex == 2) {
        return _notifications
            .where((n) => n.type == NotificationType.community)
            .toList();
      }
      if (_selectedFilterIndex == 3) {
        return _notifications
            .where(
              (n) =>
                  n.type == NotificationType.system ||
                  n.type == NotificationType.promo,
            )
            .toList();
      }
      return _notifications;
    }
    if (_selectedFilterIndex == 1) {
      return _notifications
          .where((n) => n.type == NotificationType.booking)
          .toList();
    }
    if (_selectedFilterIndex == 2) {
      return _notifications
          .where((n) => n.type == NotificationType.community)
          .toList();
    }
    if (_selectedFilterIndex == 3) {
      return _notifications
          .where((n) => n.type == NotificationType.promo)
          .toList();
    }
    if (_selectedFilterIndex == 4) {
      return _notifications
          .where((n) => n.type == NotificationType.system)
          .toList();
    }
    return _notifications;
  }

  Future<void> _markAllAsRead() async {
    if (_isMarkingAll || _markingIds.isNotEmpty) return;
    setState(() => _isMarkingAll = true);

    final ok = await _notificationService.markAllAsRead();
    if (!mounted) return;

    setState(() {
      _isMarkingAll = false;
      if (ok) {
        for (final n in _notifications) {
          n.isRead = true;
        }
        _unreadCount = 0;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? context.tr(
                  'Đã đánh dấu tất cả thông báo là đã đọc!',
                  'Marked all notifications as read!',
                )
              : context.tr(
                  'Không thể đánh dấu đã đọc. Vui lòng thử lại.',
                  'Unable to mark as read. Please try again.',
                ),
        ),
        backgroundColor: ok ? AppColors.success : Colors.redAccent,
      ),
    );
  }

  Future<void> _onNotificationTap(NotificationItem notif) async {
    if (_isMarkingAll || _markingIds.isNotEmpty) return;
    if (!notif.isRead) {
      if (notif.isFromApi) {
        setState(() => _markingIds.add(notif.id));
        final ok = await _notificationService.markAsRead(notif.id);
        if (!mounted) return;
        setState(() => _markingIds.remove(notif.id));
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.tr(
                'Không thể đánh dấu đã đọc. Vui lòng thử lại.',
                'Unable to mark as read. Please try again.',
              )),
            ),
          );
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        notif.isRead = true;
        if (_unreadCount > 0) _unreadCount--;
      });
      _notificationService.unreadCount.value = _unreadCount;
    }

    if (!mounted) return;
    if (widget.expertMode) {
      if (notif.route == '/workshops') {
        Navigator.pop(context, 'workshops');
      } else if (notif.route == '/articles') {
        Navigator.pop(context, 'articles');
      } else if (notif.type == NotificationType.community ||
          notif.route == '/community') {
        Navigator.pop(context, 'community');
      }
      return;
    }
    if (notif.route != null) {
      if (notif.route == '/schedule') {
        MainNavigationScreen.switchToTab(1);
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else if (notif.route == '/community') {
        MainNavigationScreen.switchToTab(4);
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else if (notif.route == '/home' ||
          notif.route == '/expert-workspace') {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        Navigator.pushNamed(
          context,
          notif.route!,
          arguments: notif.routeArgs,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final localUnread = _notifications.where((n) => !n.isRead).length;
    final unreadCount = _unreadCount > localUnread ? _unreadCount : localUnread;
    final filters = _buildFilters(context);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('Trung Tâm Thông Báo', 'Notification Center')),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _isMarkingAll || _markingIds.isNotEmpty
                  ? null
                  : _markAllAsRead,
              child: _isMarkingAll
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _accentColor,
                      ),
                    )
                  : Text(
                      context.tr('Đọc tất cả', 'Read all'),
                      style: TextStyle(
                        color: _accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Filter Category Chips Row
            SizedBox(
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                itemCount: filters.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedFilterIndex == index;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(filters[index]),
                      selected: isSelected,
                      selectedColor: _accentColor,
                      backgroundColor: context.cardColor,
                      checkmarkColor: Colors.white,
                      side: BorderSide(
                        color: isSelected
                            ? Colors.transparent
                            : context.borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : context.textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedFilterIndex = index;
                          });
                        }
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // Notifications List
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: _accentColor),
                    )
                  : _hasError
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                context.tr(
                                  'Không thể tải thông báo.',
                                  'Unable to load notifications.',
                                ),
                                style: TextStyle(
                                  color: context.textSecColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _loadNotifications(reset: true),
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 18),
                                label: Text(context.tr('Thử lại', 'Retry')),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _accentColor,
                          onRefresh: () => _loadNotifications(reset: true),
                          child: _filteredNotifications.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    SizedBox(
                                      height:
                                          MediaQuery.sizeOf(context).height *
                                              0.5,
                                      child: Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.notifications_off_outlined,
                                              size: 64,
                                              color: AppColors.textHint,
                                            ),
                                            const SizedBox(height: 16),
                                            Text(
                                              context.tr(
                                                'Chưa có thông báo nào',
                                                'No notifications yet',
                                              ),
                                              style: TextStyle(
                                                color: context.textSecColor,
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 8,
                                  ),
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  itemCount: _filteredNotifications.length +
                                      (_hasMore ? 1 : 0),
                                  itemBuilder: (context, index) {
                                    if (index >=
                                        _filteredNotifications.length) {
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Center(
                                          child: TextButton(
                                            onPressed: _isLoadingMore
                                                ? null
                                                : () => _loadNotifications(
                                                      reset: false,
                                                    ),
                                            child: _isLoadingMore
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : Text(
                                                    context.tr(
                                                      'Tải thêm',
                                                      'Load more',
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      );
                                    }
                                    final notif = _filteredNotifications[index];
                                    return _buildNotificationCard(notif);
                                  },
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Color get _accentColor =>
      widget.expertMode ? AppColors.expertPrimary : AppColors.primary;

  Color get _accentSoftColor =>
      widget.expertMode ? AppColors.expertPrimarySoft : AppColors.primarySoft;

  Widget _buildNotificationCard(NotificationItem notif) {
    IconData iconData;
    Color iconColor;

    switch (notif.type) {
      case NotificationType.booking:
        iconData = Icons.event_available_rounded;
        iconColor = _accentColor;
        break;
      case NotificationType.community:
        iconData = Icons.forum_rounded;
        iconColor = AppColors.info;
        break;
      case NotificationType.promo:
        iconData = Icons.local_offer_rounded;
        iconColor = AppColors.warning;
        break;
      case NotificationType.system:
        iconData = Icons.auto_awesome;
        iconColor = AppColors.aiGradient.colors.first;
        break;
    }

    return GestureDetector(
      onTap: () => _onNotificationTap(notif),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: notif.isRead
              ? context.cardColor
              : (context.isDark
                  ? _accentColor.withValues(alpha: 0.14)
                  : _accentSoftColor.withValues(alpha: 0.45)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: notif.isRead
                ? context.borderColor
                : _accentColor.withValues(alpha: 0.35),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black
                  .withValues(alpha: context.isDark ? 0.2 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon Badge
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(iconData, color: iconColor, size: 24),
            ),
            const SizedBox(width: 16),

            // Text Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          notif.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight:
                                notif.isRead ? FontWeight.w600 : FontWeight.bold,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      if (!notif.isRead)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: _accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    notif.body,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.textSecColor,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        notif.timeAgo,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textHint,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (notif.route != null)
                        Row(
                          children: [
                            Text(
                              context.tr('Xem chi tiết', 'View details'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: iconColor,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: iconColor,
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
