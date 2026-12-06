import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/core/services/notification_service.dart';
import 'package:film_photography_platform/features/notifications/models/notification_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationService BE API', () {
    late HttpServer server;
    late String originalBaseUrl;
    String? originalToken;
    HttpOverrides? originalHttpOverrides;

    const notifId1 = '3fa85f64-5717-4562-b3fc-2c963f66afa6';
    const notifId2 = '4fa85f64-5717-4562-b3fc-2c963f66afb7';

    final readIds = <String>{};
    final requests = <String>[];

    setUpAll(() async {
      originalHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      originalBaseUrl = ApiClient().baseUrl;
      originalToken = ApiClient().authToken;
      ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';
      ApiClient().setToken('test-token');

      server.listen((request) async {
        requests.add('${request.method} ${request.uri}');
        request.response.headers.contentType = ContentType.json;

        if (request.method == 'GET' && request.uri.path == '/api/notifications') {
          final items = [
            {
              'notificationId': notifId1,
              'type': 'BOOKING_CONFIRMED',
              'title': 'Đặt lịch thành công',
              'message': 'Lịch đặt studio đã được xác nhận.',
              'relatedEntityType': 'BOOKING',
              'relatedEntityId': 'b-1',
              'isRead': readIds.contains(notifId1),
              'createdAt': '2026-12-03T10:27:39.069Z',
              'readAt': readIds.contains(notifId1)
                  ? '2026-12-03T10:30:00.000Z'
                  : null,
            },
            {
              'notificationId': notifId2,
              'type': 'COMMUNITY_COMMENT',
              'title': 'Bình luận mới',
              'message': 'Ai đó vừa bình luận vào bài viết của bạn.',
              'relatedEntityType': 'POST',
              'relatedEntityId': 'p-1',
              'isRead': readIds.contains(notifId2),
              'createdAt': '2026-12-03T10:20:00.000Z',
              'readAt': readIds.contains(notifId2)
                  ? '2026-12-03T10:30:00.000Z'
                  : null,
            },
          ];
          final unread = items.where((e) => e['isRead'] != true).length;
          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'items': items,
            'page': 1,
            'pageSize': 20,
            'totalItems': items.length,
            'totalPages': 1,
            'unreadCount': unread,
          }));
        } else if (request.method == 'GET' &&
            request.uri.path == '/api/notifications/unread-count') {
          final unread = 2 - readIds.length;
          request.response.statusCode = 200;
          request.response.write(jsonEncode({'unreadCount': unread}));
        } else if (request.method == 'PATCH' &&
            request.uri.path == '/api/notifications/$notifId1/read') {
          readIds.add(notifId1);
          request.response.statusCode = 204;
        } else if (request.method == 'POST' &&
            request.uri.path == '/hubs/notifications/negotiate') {
          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'negotiateVersion': 1,
            'connectionId': 'conn-1',
            'connectionToken': 'token-conn-1',
            'availableTransports': [
              {
                'transport': 'WebSockets',
                'transferFormats': ['Text', 'Binary'],
              }
            ],
          }));
        } else if (request.uri.path == '/hubs/notifications' &&
            WebSocketTransformer.isUpgradeRequest(request)) {
          final ws = await WebSocketTransformer.upgrade(request);
          ws.listen((data) {
            final text = data.toString();
            if (text.contains('"protocol":"json"')) {
              ws.add('{}\u001e');
              ws.add(
                '${jsonEncode({
                  'type': 1,
                  'target': 'notificationReceived',
                  'arguments': [
                    {
                      'notificationId': '5fa85f64-5717-4562-b3fc-2c963f66afc8',
                      'type': 'DEPOSIT_PAID',
                      'title': 'Deposit payment confirmed',
                      'message': 'The deposit for booking b-99 was confirmed.',
                      'relatedEntityType': 'BOOKING',
                      'relatedEntityId': 'b-99',
                      'isRead': false,
                      'createdAt': '2026-12-06T09:00:00Z',
                    }
                  ],
                })}\u001e',
              );
            }
          });
          return;
        } else if (request.method == 'PATCH' &&
            request.uri.path == '/api/notifications/read-all') {
          readIds.addAll([notifId1, notifId2]);
          request.response.statusCode = 200;
        } else {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'detail': 'Not found'}));
        }

        await request.response.close();
      });
    });

    setUp(() async {
      readIds.clear();
      requests.clear();
      await NotificationService().clear();
      ApiClient().setToken('test-token');
    });

    tearDownAll(() async {
      await NotificationService().clear();
      ApiClient().baseUrl = originalBaseUrl;
      ApiClient().setToken(originalToken);
      HttpOverrides.global = originalHttpOverrides;
      await server.close(force: true);
    });

    test('fetches notifications, unread count, marks single read, and marks all read',
        () async {
      final svc = NotificationService();

      final initialUnread = await svc.fetchUnreadCount();
      expect(initialUnread, 2);
      expect(svc.unreadCount.value, 2);

      final page = await svc.getNotifications(page: 1, pageSize: 20);
      expect(page, isNotNull);
      expect(page!.items.length, 2);
      expect(page.unreadCount, 2);
      expect(page.items[0].type, NotificationType.booking);
      expect(page.items[1].type, NotificationType.community);

      final markedSingle = await svc.markAsRead(notifId1);
      expect(markedSingle, isTrue);
      expect(svc.unreadCount.value, 1);
      expect(
        requests.last,
        'PATCH /api/notifications/$notifId1/read',
      );

      final markedAll = await svc.markAllAsRead();
      expect(markedAll, isTrue);
      expect(svc.unreadCount.value, 0);
      expect(
        requests.last,
        'PATCH /api/notifications/read-all',
      );
    });

    test('connects to SignalR /hubs/notifications and receives realtime notificationReceived events',
        () async {
      final svc = NotificationService();
      expect(svc.unreadCount.value, 0);

      await svc.connectRealtime(forceInTest: true);
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(svc.unreadCount.value, 1);
      expect(NotificationItem.notifications, isNotEmpty);
      final received = NotificationItem.notifications.first;
      expect(received.id, '5fa85f64-5717-4562-b3fc-2c963f66afc8');
      expect(received.rawType, 'DEPOSIT_PAID');
      expect(received.type, NotificationType.booking);
      expect(received.route, '/schedule');

      await svc.disconnectRealtime();
    });
  });
}
