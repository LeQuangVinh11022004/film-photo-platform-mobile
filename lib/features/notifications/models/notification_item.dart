enum NotificationType { booking, community, promo, system }

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String _fallbackTimeAgo;
  final DateTime? createdAt;
  final NotificationType type;
  bool isRead;
  final String? route;
  final dynamic routeArgs;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    String timeAgo = 'Vừa xong',
    this.createdAt,
    required this.type,
    this.isRead = false,
    this.route,
    this.routeArgs,
  }) : _fallbackTimeAgo = timeAgo;

  String get timeAgo {
    final ts = createdAt;
    if (ts == null) return _fallbackTimeAgo;
    final diff = DateTime.now().difference(ts);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
  }

  String get typeName {
    switch (type) {
      case NotificationType.booking:
        return 'Lịch đặt';
      case NotificationType.community:
        return 'Cộng đồng';
      case NotificationType.promo:
        return 'Khuyến mãi';
      case NotificationType.system:
        return 'Hệ thống';
    }
  }

  /// Danh sách thông báo thực phát sinh trong phiên làm việc (không dùng dữ liệu mẫu)
  static final List<NotificationItem> notifications = [];
}
