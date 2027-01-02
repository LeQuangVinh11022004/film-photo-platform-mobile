import 'package:film_photography_platform/core/services/notification_service.dart';
import 'package:film_photography_platform/features/home/presentation/expert_home_screen.dart';
import 'package:film_photography_platform/features/notifications/models/notification_item.dart';
import 'package:film_photography_platform/features/notifications/presentation/notifications_screen.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _NotificationService implements NotificationService {
  @override
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(3);
  @override
  final ValueNotifier<int> realtimeRevision = ValueNotifier<int>(0);
  bool failRead = false;
  final List<String> markedIds = [];
  final items = [
    NotificationItem.fromJson({
      'notificationId': 'workshop-id',
      'type': 'WORKSHOP_REGISTRATION',
      'title': 'Workshop registration',
      'relatedEntityType': 'WORKSHOP',
      'isRead': false,
    }),
    NotificationItem.fromJson({
      'notificationId': 'comment-id',
      'type': 'COMMUNITY_COMMENT',
      'title': 'New comment',
      'relatedEntityType': 'POST',
      'isRead': false,
    }),
    NotificationItem.fromJson({
      'notificationId': 'article-id',
      'type': 'ARTICLE_PUBLISHED',
      'title': 'Article status updated',
      'relatedEntityType': 'ARTICLE',
      'isRead': false,
    }),
  ];

  @override
  Future<int> fetchUnreadCount() async => unreadCount.value;

  @override
  Future<NotificationPageResponse?> getNotifications({
    int page = 1,
    int pageSize = 20,
  }) async => NotificationPageResponse(
        items: items,
        page: page,
        pageSize: pageSize,
        totalItems: items.length,
        totalPages: 1,
        unreadCount: unreadCount.value,
      );

  @override
  Future<bool> markAsRead(String notificationId) async {
    markedIds.add(notificationId);
    if (failRead) return false;
    final item = items.firstWhere((item) => item.id == notificationId);
    if (!item.isRead) {
      item.isRead = true;
      unreadCount.value--;
    }
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> openExpertNotifications(
    WidgetTester tester,
    _NotificationService service,
    ValueChanged<int> onSwitchTab,
  ) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: ExpertHomeScreen(
        onSwitchTab: onSwitchTab,
        notificationService: service,
      ),
    ));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('Workshops'), findsOneWidget);
    expect(find.text('Community & Articles'), findsOneWidget);
    expect(find.text('Bookings'), findsNothing);
    expect(find.text('Promotions'), findsNothing);
  }

  testWidgets('expert sees unread count and opens the workshop schedule',
      (tester) async {
    final service = _NotificationService();
    int? selectedTab;
    await openExpertNotifications(tester, service, (index) => selectedTab = index);
    await tester.tap(find.text('Workshop registration'));
    await tester.pumpAndSettle();
    expect(service.markedIds, ['workshop-id']);
    expect(service.unreadCount.value, 2);
    expect(find.text('2'), findsOneWidget);
    expect(selectedTab, 1);
  });

  testWidgets('expert community notifications open the forum', (tester) async {
    final service = _NotificationService();
    int? selectedTab;
    await openExpertNotifications(tester, service, (index) => selectedTab = index);
    await tester.tap(find.text('New comment'));
    await tester.pumpAndSettle();
    expect(service.markedIds, ['comment-id']);
    expect(selectedTab, 2);
  });

  testWidgets('expert article notifications open the articles tab',
      (tester) async {
    final service = _NotificationService();
    int? selectedTab;
    await openExpertNotifications(tester, service, (index) => selectedTab = index);
    await tester.tap(find.text('Article status updated'));
    await tester.pumpAndSettle();
    expect(service.markedIds, ['article-id']);
    expect(selectedTab, 3);
  });

  testWidgets('failed mark-read stays unread and shows an error', (tester) async {
    final service = _NotificationService()..failRead = true;
    int? selectedTab;
    await openExpertNotifications(tester, service, (index) => selectedTab = index);
    await tester.tap(find.text('Workshop registration'));
    await tester.pump();
    expect(find.text('Unable to mark as read. Please try again.'), findsOneWidget);
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(service.unreadCount.value, 3);
    expect(service.items.first.isRead, isFalse);
    expect(selectedTab, isNull);
  });
}
