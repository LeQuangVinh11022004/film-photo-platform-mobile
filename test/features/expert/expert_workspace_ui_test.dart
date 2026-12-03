import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/auth/models/auth_models.dart';
import 'package:film_photography_platform/features/auth/services/auth_service.dart';
import 'package:film_photography_platform/features/expert/models/expert_workshop.dart';
import 'package:film_photography_platform/features/expert/presentation/expert_navigation_screen.dart';
import 'package:film_photography_platform/features/expert/presentation/schedules/widgets/workshop_form_sheet.dart';
import 'package:film_photography_platform/features/home/presentation/main_navigation_screen.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiClient().baseUrl = 'http://${server.address.address}:${server.port}';
    ApiClient().setToken('expert-token');

    server.listen((HttpRequest req) async {
      final path = req.uri.path;
      req.response.headers.contentType = ContentType.json;

      if (path == '/api/community/posts' || path == '/api/community/posts/mine') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'totalItems': 1,
            'page': 1,
            'pageSize': 5,
            'items': [
              {
                'postId': '00000000-0000-0000-0000-000000000101',
                'userId': '00000000-0000-0000-0000-000000000001',
                'authorName': 'Chuyên gia Film',
                'authorRole': 'EXPERT',
                'authorAvatarUrl': '',
                'title': 'Hướng dẫn đo sáng Sunny 16 chi tiết',
                'content': 'Bài viết chia sẻ kinh nghiệm thực chiến ngoài trời.',
                'category': 'Kỹ thuật chụp Film',
                'status': 'PUBLISHED',
                'createdAt': '2026-12-01T01:00:00Z',
                'likeCount': 12,
                'commentCount': 3,
                'isLiked': false,
                'images': [],
              }
            ],
          }));
      } else if (path == '/api/expert/workshops') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'totalItems': 1,
            'page': 1,
            'pageSize': 50,
            'items': [
              {
                'workshopId': '00000000-0000-0000-0000-000000000201',
                'expertUserId': '00000000-0000-0000-0000-000000000001',
                'expertName': 'Chuyên gia Film',
                'expertAvatarUrl': '',
                'title': 'Workshop Tráng Film Đen Trắng D-76',
                'description': 'Thực hành tráng cuộn Ilford HP5 Plus tại phòng tối.',
                'startsAt': '2027-01-15T09:00:00Z',
                'endsAt': '2027-01-15T11:30:00Z',
                'location': 'Saigon Analog Lab - Q.1',
                'capacity': 15,
                'registeredCount': 6,
                'remainingSpots': 9,
                'status': 'SCHEDULED',
                'createdAt': '2026-12-01T00:00:00Z',
              }
            ],
          }));
      } else if (path == '/api/account/me') {
        req.response
          ..statusCode = 200
          ..write(jsonEncode({
            'userId': '00000000-0000-0000-0000-000000000001',
            'fullName': 'Chuyên gia Film',
            'username': 'expert_film',
            'email': 'expert@film.vn',
            'role': 'EXPERT',
            'avatarUrl': '',
          }));
      } else {
        req.response
          ..statusCode = 404
          ..write(jsonEncode({'message': 'Not found'}));
      }
      await req.response.close();
    });
  });

  tearDownAll(() async {
    ApiClient().baseUrl = ApiClient.defaultBaseUrl;
    ApiClient().clearToken();
    AuthService().currentUser = null;
    await server.close(force: true);
  });

  testWidgets(
    'ExpertNavigationScreen removes Q&A, renders Expert Forum, and has zero overflow on narrow screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      AuthService().currentUser = UserDTO(
        userId: '00000000-0000-0000-0000-000000000001',
        fullName: 'Nguyễn Minh Hoàng Chuyên Gia Film',
        username: 'expert_film',
        email: 'expert@film.vn',
        role: 'EXPERT',
        status: 'ACTIVE',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.15)),
            child: child!,
          ),
          home: const ExpertNavigationScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Q&A section must be completely removed
      expect(find.text('Hỏi đáp'), findsNothing);
      expect(find.text('Câu hỏi cần chú ý'), findsNothing);
      expect(find.text('Expert Workspace'), findsOneWidget);

      // Switch to Schedule tab (index 1) and open redesigned Create Workshop modal
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Lịch trình'), findsWidgets);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('Tạo Workshop Mới'), findsOneWidget);
      expect(find.text('Thời gian tổ chức'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Switch to redesigned Expert Forum tab (index 2)
      await tester.tap(find.byIcon(Icons.forum_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Diễn đàn Chuyên gia'), findsOneWidget);
      expect(find.text('Thảo luận cộng đồng'), findsOneWidget);

      // Switch to Profile tab (index 3)
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Trang Cá Nhân'), findsOneWidget);
    },
  );

  testWidgets(
    'WorkshopDetailSheet handles very long descriptions without overflowing',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final item = ExpertWorkshop(
        id: 'ws-long',
        title: 'Workshop Tráng & Rọi Ảnh Đen Trắng Chuyên Sâu Trong Phòng Tối',
        description: List.filled(
          15,
          'Nội dung chi tiết hướng dẫn thực hành đo sáng, pha hóa chất D-76 và kiểm soát tương phản trên giấy Ilford.',
        ).join(' '),
        date: DateTime(2027, 2, 10),
        startTime: '09:00',
        endTime: '12:00',
        location: 'Saigon Analog Darkroom Studio - Quận 1, TP. Hồ Chí Minh',
        capacity: 20,
        category: 'SCHEDULED',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkshopDetailSheet(
              item: item,
              registeredCount: 8,
              rawStartsAt: DateTime.utc(2027, 2, 10, 2),
              rawEndsAt: DateTime.utc(2027, 2, 10, 5),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sắp diễn ra'), findsOneWidget);
      expect(find.text('8/20 học viên đã đăng ký'), findsOneWidget);
    },
  );

  testWidgets(
    'MainNavigationScreen (Photographer) includes Workshop navbar item without overflow on narrow screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      AuthService().currentUser = UserDTO(
        userId: '00000000-0000-0000-0000-000000000002',
        fullName: 'Lê Quang Nhiếp Ảnh Gia',
        username: 'photo_user',
        email: 'photo@film.vn',
        role: 'PHOTOGRAPHER',
        status: 'ACTIVE',
      );

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: MainNavigationScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byIcon(Icons.school_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.school_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Workshop'), findsOneWidget);
      expect(find.text('Workshop Chuyên Gia'), findsWidgets);
    },
  );
}
