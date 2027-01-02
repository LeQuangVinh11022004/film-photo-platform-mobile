import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

enum NotificationType { booking, community, promo, system }

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String _fallbackTimeAgo;
  final DateTime? createdAt;
  final DateTime? readAt;
  final NotificationType type;
  final String? rawType;
  final String? relatedEntityType;
  final String? relatedEntityId;
  final bool isFromApi;
  bool isRead;
  final String? route;
  final dynamic routeArgs;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    String timeAgo = 'Vừa xong',
    this.createdAt,
    this.readAt,
    required this.type,
    this.rawType,
    this.relatedEntityType,
    this.relatedEntityId,
    this.isFromApi = false,
    this.isRead = false,
    this.route,
    this.routeArgs,
  }) : _fallbackTimeAgo = timeAgo;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString();
    final relatedEntityType = json['relatedEntityType']?.toString();
    final relatedEntityId = json['relatedEntityId']?.toString();
    final inferredType = _inferType(rawType, relatedEntityType);

    return NotificationItem(
      id: json['notificationId']?.toString() ?? '',
      title: json['title']?.toString() ?? appTr('Thông báo', 'Notification'),
      body: json['message']?.toString() ?? '',
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
      readAt: TimezoneUtils.parseUtcIsoDate(json['readAt']?.toString()),
      type: inferredType,
      rawType: rawType,
      relatedEntityType: relatedEntityType,
      relatedEntityId: relatedEntityId,
      isFromApi: true,
      isRead: json['isRead'] == true,
      route: _inferRoute(rawType, relatedEntityType),
    );
  }

  static NotificationType _inferType(String? type, String? entityType) {
    final combined = '${type ?? ''} ${entityType ?? ''}'.toUpperCase();
    if (combined.contains('BOOKING') ||
        combined.contains('DEPOSIT') ||
        combined.contains('NO_SHOW') ||
        combined.contains('CHECKIN') ||
        combined.contains('CHECKOUT') ||
        combined.contains('PAYMENT') ||
        combined.contains('SCHEDULE') ||
        combined.contains('WORKSHOP')) {
      return NotificationType.booking;
    }
    if (combined.contains('COMMUNITY') ||
        combined.contains('ARTICLE') ||
        combined.contains('POST') ||
        combined.contains('COMMENT') ||
        combined.contains('LIKE') ||
        combined.contains('REVIEW')) {
      return NotificationType.community;
    }
    if (combined.contains('PROMO') ||
        combined.contains('PACKAGE') ||
        combined.contains('SUBSCRIPTION') ||
        combined.contains('VOUCHER') ||
        combined.contains('DISCOUNT')) {
      return NotificationType.promo;
    }
    return NotificationType.system;
  }

  static String? _inferRoute(String? type, String? entityType) {
    final combined = '${type ?? ''} ${entityType ?? ''}'.toUpperCase();
    if (combined.contains('WORKSHOP')) return '/workshops';
    if (combined.contains('ARTICLE')) return '/articles';
    if (combined.contains('PACKAGE') || combined.contains('SUBSCRIPTION')) {
      return '/service-packages';
    }
    if (combined.contains('BOOKING') ||
        combined.contains('DEPOSIT') ||
        combined.contains('NO_SHOW') ||
        combined.contains('CHECKIN') ||
        combined.contains('CHECKOUT') ||
        combined.contains('SCHEDULE')) {
      return '/schedule';
    }
    if (combined.contains('COMMUNITY') ||
        combined.contains('POST') ||
        combined.contains('COMMENT') ||
        combined.contains('LIKE')) {
      return '/community';
    }
    return null;
  }

  String get timeAgo {
    final ts = createdAt;
    if (ts == null) {
      return _fallbackTimeAgo == 'Vừa xong'
          ? appTr('Vừa xong', 'Just now')
          : _fallbackTimeAgo;
    }
    final diff = DateTime.now().difference(ts.toLocal());
    if (diff.inMinutes < 1) return appTr('Vừa xong', 'Just now');
    if (diff.inMinutes < 60) {
      return appTr(
        '${diff.inMinutes} phút trước',
        '${diff.inMinutes} min ago',
      );
    }
    if (diff.inHours < 24) {
      return appTr(
        '${diff.inHours} giờ trước',
        diff.inHours == 1 ? '1 hr ago' : '${diff.inHours} hrs ago',
      );
    }
    if (diff.inDays < 30) {
      return appTr(
        '${diff.inDays} ngày trước',
        diff.inDays == 1 ? '1 day ago' : '${diff.inDays} days ago',
      );
    }
    final local = TimezoneUtils.vietnamTime(ts);
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  String get typeName {
    switch (type) {
      case NotificationType.booking:
        return appTr('Lịch đặt', 'Bookings');
      case NotificationType.community:
        return appTr('Cộng đồng', 'Community');
      case NotificationType.promo:
        return appTr('Khuyến mãi', 'Promotions');
      case NotificationType.system:
        return appTr('Hệ thống', 'System');
    }
  }

  /// Danh sách thông báo đồng bộ trong phiên làm việc.
  static final List<NotificationItem> notifications = [];
}

class NotificationPageResponse {
  final List<NotificationItem> items;
  final int page;
  final int pageSize;
  final int totalItems;
  final int totalPages;
  final int unreadCount;

  const NotificationPageResponse({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalItems,
    required this.totalPages,
    required this.unreadCount,
  });

  factory NotificationPageResponse.fromJson(Map<String, dynamic> json) {
    return NotificationPageResponse(
      items: (json['items'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NotificationItem.fromJson)
              .toList() ??
          const [],
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}
