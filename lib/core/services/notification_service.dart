import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../features/notifications/models/notification_item.dart';
import '../network/api_client.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final ApiClient _apiClient = ApiClient();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  int _notifSequence = 0;

  /// Số lượng thông báo chưa đọc đồng bộ từ BE API.
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  Future<void> init() async {
    if (_isInitialized) return;

    // Khởi tạo thông báo cho Android dùng launcher_icon chuẩn
    const AndroidInitializationSettings initSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings initSettings = InitializationSettings(
      android: initSettingsAndroid,
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        // Handle notification click if needed
      },
    );
    _isInitialized = true;
  }

  /// Request permission on Android 13+ & iOS
  Future<bool?> requestPermission() async {
    await init();
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    final bool? grantedAndroid =
        await androidImplementation?.requestNotificationsPermission();

    final bool? grantedIOS = await _localNotifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    return grantedAndroid ?? grantedIOS;
  }

  /// Show REAL Native Android & iOS Notification
  Future<void> showNativeNotification({
    required String title,
    required String body,
  }) async {
    try {
      await init();

      // Ensure permission is granted before showing
      await requestPermission();

      final AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        'film_platform_booking_channel_v2',
        appTr('Lịch Đặt Chỗ Film Platform', 'Film Platform Bookings'),
        channelDescription: appTr(
          'Thông báo hệ thống cho lịch đặt studio, phòng tối và thiết bị',
          'System notifications for studio, darkroom, and equipment bookings',
        ),
        importance: Importance.max,
        priority: Priority.high,
        ticker: appTr('Lịch đặt chỗ mới', 'New booking'),
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(body),
      );

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
      );

      final int notifId =
          (DateTime.now().microsecondsSinceEpoch + (++_notifSequence))
              .remainder(2147483647);

      await _localNotifications.show(
        notifId,
        title,
        body,
        platformChannelSpecifics,
      );
    } catch (_) {
      // Bỏ qua lỗi plugin trên nền tảng không hỗ trợ hoặc môi trường test.
    }
  }

  /// Lấy danh sách thông báo phân trang (GET /api/notifications)
  Future<NotificationPageResponse?> getNotifications({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/notifications?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final decoded = ApiClient.tryDecodeMap(response);
        if (decoded == null) return null;
        final pageRes = NotificationPageResponse.fromJson(decoded);
        unreadCount.value = pageRes.unreadCount;
        if (page == 1) {
          NotificationItem.notifications
            ..clear()
            ..addAll(pageRes.items);
        }
        return pageRes;
      }
      debugPrint(
        'getNotifications failed (${response.statusCode}): ${response.body}',
      );
      return null;
    } catch (e) {
      debugPrint('getNotifications API Error: $e');
      return null;
    }
  }

  /// Lấy số thông báo chưa đọc (GET /api/notifications/unread-count)
  Future<int> fetchUnreadCount() async {
    final token = _apiClient.authToken;
    if (token == null || token.trim().isEmpty) {
      return unreadCount.value;
    }
    try {
      final response = await _apiClient.get('/api/notifications/unread-count');
      if (response.statusCode == 200) {
        final raw = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
        int? parsed = int.tryParse(raw);
        if (parsed == null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is num) {
            parsed = decoded.toInt();
          } else if (decoded is Map<String, dynamic>) {
            final value = decoded['unreadCount'] ??
                decoded['count'] ??
                decoded['data'];
            if (value is num) {
              parsed = value.toInt();
            } else if (value is String) {
              parsed = int.tryParse(value);
            }
          }
        }
        if (parsed != null) {
          unreadCount.value = parsed < 0 ? 0 : parsed;
        } else {
          debugPrint('fetchUnreadCount returned an invalid response: $raw');
        }
      } else {
        debugPrint(
          'fetchUnreadCount failed (${response.statusCode}): ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('fetchUnreadCount API Error: $e');
    }
    return unreadCount.value;
  }

  /// Đánh dấu 1 thông báo đã đọc (PATCH /api/notifications/{notificationId}/read)
  Future<bool> markAsRead(String notificationId) async {
    final trimmed = notificationId.trim();
    if (trimmed.isEmpty) return false;
    try {
      final response = await _apiClient.patch(
        '/api/notifications/$trimmed/read',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        var wasUnread = false;
        for (final item in NotificationItem.notifications) {
          if (item.id == trimmed) {
            if (!item.isRead) wasUnread = true;
            item.isRead = true;
            break;
          }
        }
        if (wasUnread && unreadCount.value > 0) {
          unreadCount.value = unreadCount.value - 1;
        }
        return true;
      }
      debugPrint(
        'markAsRead failed (${response.statusCode}): ${response.body}',
      );
      return false;
    } catch (e) {
      debugPrint('markAsRead API Error: $e');
      return false;
    }
  }

  /// Đánh dấu tất cả thông báo đã đọc (PATCH /api/notifications/read-all)
  Future<bool> markAllAsRead() async {
    try {
      final response = await _apiClient.patch('/api/notifications/read-all');
      if (response.statusCode == 200 || response.statusCode == 204) {
        for (final item in NotificationItem.notifications) {
          item.isRead = true;
        }
        unreadCount.value = 0;
        return true;
      }
      debugPrint(
        'markAllAsRead failed (${response.statusCode}): ${response.body}',
      );
      return false;
    } catch (e) {
      debugPrint('markAllAsRead API Error: $e');
      return false;
    }
  }

  /// Triggers device-level system notification banner when booking occurs
  void triggerLocalNotification({
    required BuildContext context,
    required String title,
    required String body,
    String? route,
    dynamic routeArgs,
  }) {
    // 1. Dispatch REAL native Android System Notification using package
    showNativeNotification(title: title, body: body);

    // 2. Insert into in-app notification model list
    final now = DateTime.now();
    final newNotif = NotificationItem(
      id: 'NOTIF-${now.microsecondsSinceEpoch}-${++_notifSequence}',
      title: title,
      body: body,
      createdAt: now,
      type: NotificationType.booking,
      isRead: false,
      route: route,
      routeArgs: routeArgs,
    );

    NotificationItem.notifications.insert(0, newNotif);
    unreadCount.value = unreadCount.value + 1;
  }

  /// Xóa thông báo của phiên cũ khi đăng xuất để tránh rò rỉ dữ liệu giữa các tài khoản.
  Future<void> clear() async {
    NotificationItem.notifications.clear();
    unreadCount.value = 0;
    if (_isInitialized) {
      try {
        await _localNotifications.cancelAll();
      } catch (_) {}
    }
  }
}
