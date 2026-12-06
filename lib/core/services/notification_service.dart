import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../features/notifications/models/notification_item.dart';
import '../network/api_client.dart';
import 'app_data_sync_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String _recordSeparator = '\u001e';

  final ApiClient _apiClient = ApiClient();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  int _notifSequence = 0;

  /// Số lượng thông báo chưa đọc đồng bộ từ BE API & SignalR.
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  /// Tăng mỗi khi nhận thông báo realtime mới từ `/hubs/notifications`.
  final ValueNotifier<int> realtimeRevision = ValueNotifier<int>(0);

  WebSocket? _hubSocket;
  StreamSubscription<dynamic>? _hubSubscription;
  Timer? _reconnectTimer;
  bool _isConnectingRealtime = false;
  bool _realtimeDesired = false;
  int _reconnectAttempt = 0;

  static bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get isRealtimeConnected =>
      _hubSocket != null && _hubSocket!.readyState == WebSocket.open;

  Future<void> init() async {
    if (_isInitialized) return;

    const AndroidInitializationSettings initSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings initSettings = InitializationSettings(
      android: initSettingsAndroid,
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {},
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

  /// Kết nối SignalR Hub `/hubs/notifications` để nhận sự kiện `notificationReceived` theo thời gian thực.
  Future<void> connectRealtime({bool forceInTest = false}) async {
    if (kIsWeb || (_isFlutterTest && !forceInTest)) return;
    final token = _apiClient.authToken?.trim();
    if (token == null || token.isEmpty) return;

    _realtimeDesired = true;
    if (_isConnectingRealtime || isRealtimeConnected) return;

    _isConnectingRealtime = true;
    _reconnectTimer?.cancel();

    try {
      String? connectionToken;
      try {
        final negotiateRes = await _apiClient.post(
          '/hubs/notifications/negotiate?negotiateVersion=1',
          timeout: const Duration(seconds: 10),
        );
        if (negotiateRes.statusCode == 200) {
          final map = ApiClient.tryDecodeMap(negotiateRes);
          connectionToken = (map?['connectionToken'] ?? map?['connectionId'])
              ?.toString()
              .trim();
        } else if (negotiateRes.statusCode == 401 ||
            negotiateRes.statusCode == 403) {
          _realtimeDesired = false;
          return;
        }
      } catch (_) {
        // Nếu negotiate thất bại tạm thời, vẫn thử kết nối trực tiếp hoặc lên lịch thử lại.
      }

      if (!_realtimeDesired) return;
      final currentToken = _apiClient.authToken?.trim();
      if (currentToken == null || currentToken.isEmpty) return;

      final baseUri = Uri.parse(_apiClient.baseUrl);
      final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
      final basePath = baseUri.path.endsWith('/')
          ? baseUri.path.substring(0, baseUri.path.length - 1)
          : baseUri.path;
      final wsUri = baseUri.replace(
        scheme: wsScheme,
        path: '$basePath/hubs/notifications',
        queryParameters: {
          if (connectionToken != null && connectionToken.isNotEmpty)
            'id': connectionToken,
          'access_token': currentToken,
        },
      );

      final socket = await WebSocket.connect(
        wsUri.toString(),
      ).timeout(const Duration(seconds: 10));

      if (!_realtimeDesired) {
        await socket.close();
        return;
      }

      _hubSocket = socket;
      _reconnectAttempt = 0;

      // Gửi SignalR JSON Hub Protocol handshake
      socket.add('{"protocol":"json","version":1}$_recordSeparator');

      _hubSubscription = socket.listen(
        _onSignalRData,
        onError: (_) => _handleSocketDisconnected(forceInTest: forceInTest),
        onDone: () => _handleSocketDisconnected(forceInTest: forceInTest),
        cancelOnError: true,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SignalR notifications connect skipped/failed: $e');
      }
      _scheduleReconnect(forceInTest: forceInTest);
    } finally {
      _isConnectingRealtime = false;
    }
  }

  void _onSignalRData(dynamic rawData) {
    final text = rawData is String
        ? rawData
        : rawData is List<int>
            ? utf8.decode(rawData, allowMalformed: true)
            : '';
    if (text.isEmpty) return;

    final frames = text.split(_recordSeparator);
    for (final rawFrame in frames) {
      final trimmed = rawFrame.trim();
      if (trimmed.isEmpty) continue;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is! Map<String, dynamic>) continue;
        final frameType = (decoded['type'] as num?)?.toInt();

        // Ping (6) -> gửi lại Ping (6) để duy trì kết nối
        if (frameType == 6) {
          _hubSocket?.add('{"type":6}$_recordSeparator');
          continue;
        }

        // Close (7)
        if (frameType == 7) {
          _handleSocketDisconnected();
          continue;
        }

        // Invocation (1): target == "notificationReceived"
        if (frameType == 1 && decoded['target'] == 'notificationReceived') {
          final args = decoded['arguments'];
          if (args is List && args.isNotEmpty && args.first is Map) {
            final payload = Map<String, dynamic>.from(args.first as Map);
            handleRealtimeNotificationPayload(payload);
          }
        }
      } catch (_) {}
    }
  }

  /// Xử lý payload `NotificationResponseDTO` nhận từ SignalR `notificationReceived`.
  void handleRealtimeNotificationPayload(
    Map<String, dynamic> payload, {
    bool showBanner = true,
  }) {
    final item = NotificationItem.fromJson(payload);
    final existingIdx = NotificationItem.notifications.indexWhere(
      (n) => item.id.isNotEmpty && n.id == item.id,
    );

    if (existingIdx >= 0) {
      NotificationItem.notifications[existingIdx] = item;
    } else {
      NotificationItem.notifications.insert(0, item);
      if (!item.isRead) {
        unreadCount.value = unreadCount.value + 1;
        if (showBanner && !_isFlutterTest) {
          showNativeNotification(title: item.title, body: item.body);
        }
      }
    }

    realtimeRevision.value = realtimeRevision.value + 1;

    // Đồng bộ tự động dữ liệu các màn hình liên quan
    final entityUpper =
        '${item.rawType ?? ''} ${item.relatedEntityType ?? ''}'.toUpperCase();
    final topics = <DataSyncTopic>{};
    if (entityUpper.contains('WORKSHOP')) {
      topics.add(DataSyncTopic.workshops);
    } else if (entityUpper.contains('PACKAGE') ||
        entityUpper.contains('SUBSCRIPTION')) {
      topics.add(DataSyncTopic.packages);
    } else if (item.type == NotificationType.booking) {
      topics.add(DataSyncTopic.bookings);
    } else if (item.type == NotificationType.community) {
      topics.add(DataSyncTopic.community);
    }
    if (topics.isNotEmpty) {
      AppDataSyncService().notifyChanged(topics);
    }
  }

  void _handleSocketDisconnected({bool forceInTest = false}) {
    _hubSubscription?.cancel();
    _hubSubscription = null;
    try {
      _hubSocket?.close();
    } catch (_) {}
    _hubSocket = null;
    if (_realtimeDesired) {
      _scheduleReconnect(forceInTest: forceInTest);
    }
  }

  void _scheduleReconnect({bool forceInTest = false}) {
    if (!_realtimeDesired || (_isFlutterTest && !forceInTest)) return;
    final token = _apiClient.authToken?.trim();
    if (token == null || token.isEmpty) return;

    _reconnectTimer?.cancel();
    final seconds = (1 << _reconnectAttempt.clamp(0, 4)) * 3; // 3s..48s
    _reconnectAttempt++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (_realtimeDesired) {
        connectRealtime(forceInTest: forceInTest);
      }
    });
  }

  Future<void> disconnectRealtime() async {
    _realtimeDesired = false;
    _reconnectAttempt = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _hubSubscription?.cancel();
    _hubSubscription = null;
    final socket = _hubSocket;
    _hubSocket = null;
    if (socket != null) {
      try {
        await socket.close();
      } catch (_) {}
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
        final raw =
            utf8.decode(response.bodyBytes, allowMalformed: true).trim();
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
    showNativeNotification(title: title, body: body);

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
    realtimeRevision.value = realtimeRevision.value + 1;
  }

  /// Xóa thông báo & đóng kết nối realtime của phiên cũ khi đăng xuất.
  Future<void> clear() async {
    await disconnectRealtime();
    NotificationItem.notifications.clear();
    unreadCount.value = 0;
    if (_isInitialized) {
      try {
        await _localNotifications.cancelAll();
      } catch (_) {}
    }
  }
}
