import 'dart:convert';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/auth/models/auth_models.dart';
import 'package:film_photography_platform/features/auth/services/auth_service.dart';
import 'package:film_photography_platform/features/workshop/models/expert_workshop.dart';
import 'package:film_photography_platform/features/workshop/models/workshop_api_models.dart';
import 'package:film_photography_platform/features/home/presentation/expert_navigation_screen.dart';
import 'package:film_photography_platform/features/workshop/widgets/expert_workshop_form_sheet.dart';
import 'package:film_photography_platform/features/workshop/widgets/photographer_workshop_card.dart';
import 'package:film_photography_platform/features/workshop/widgets/photographer_workshop_detail_sheet.dart';
import 'package:film_photography_platform/features/home/presentation/main_navigation_screen.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient().baseUrl = 'http://localhost';
    ApiClient().setToken('expert-token');
    ApiClient().client = MockClient((http.Request req) async {
      final path = req.url.path;
      final headers = {'content-type': 'application/json; charset=utf-8'};

      if (path == '/api/community/posts' || path == '/api/community/posts/mine') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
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
          })),
          200,
          headers: headers,
        );
      } else if (path == '/api/expert/workshops') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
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
          })),
          200,
          headers: headers,
        );
      } else if (path == '/api/expert/articles' || path == '/api/articles') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'totalItems': 1,
            'page': 1,
            'pageSize': 50,
            'items': [
              {
                'articleId': '00000000-0000-0000-0000-000000000301',
                'expertUserId': '00000000-0000-0000-0000-000000000001',
                'expertName': 'Chuyên gia Film',
                'expertAvatarUrl': '',
                'expertExpertise': 'Tráng rọi B&W D-76, Zone System',
                'title': 'Cẩm nang pha hóa chất D-76 chuẩn nhiệt độ 20°C',
                'summary': 'Quy trình lắc tank và kiểm soát hạt film đen trắng.',
                'content': 'Hướng dẫn chi tiết từng bước trong phòng tối.',
                'category': 'Phòng tối & Hóa chất',
                'coverImageUrl': '',
                'status': 'PUBLISHED',
                'publishedAt': '2026-12-10T03:00:00Z',
                'createdAt': '2026-12-10T02:00:00Z',
              }
            ],
          })),
          200,
          headers: headers,
        );
      } else if (path == '/api/expert/profile') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'userId': '00000000-0000-0000-0000-000000000001',
            'fullName': 'Nguyễn Minh Hoàng Chuyên Gia Film',
            'username': 'expert_film',
            'email': 'expert@film.vn',
            'phone': '0909123456',
            'avatarUrl': '',
            'bio': 'Chuyên gia phòng tối analog.',
            'location': 'TP. Hồ Chí Minh',
            'expertise': 'Tráng rọi B&W D-76, Zone System',
            'status': 'ACTIVE',
          })),
          200,
          headers: headers,
        );
      } else if (path == '/api/account/me') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'userId': '00000000-0000-0000-0000-000000000001',
            'fullName': 'Chuyên gia Film',
            'username': 'expert_film',
            'email': 'expert@film.vn',
            'role': 'EXPERT',
            'avatarUrl': '',
          })),
          200,
          headers: headers,
        );
      } else if (path == '/api/notifications/unread-count') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'unreadCount': 0})),
          200,
          headers: headers,
        );
      }
      return http.Response.bytes(
        utf8.encode(jsonEncode({'message': 'Not found'})),
        404,
        headers: headers,
      );
    });
  });

  tearDownAll(() {
    ApiClient().client = null;
    ApiClient().baseUrl = ApiClient.defaultBaseUrl;
    ApiClient().clearToken();
    AuthService().currentUser = null;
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

      // Q&A section and AI Assistant must be completely removed for Expert
      expect(find.text('Hỏi đáp'), findsNothing);
      expect(find.text('Câu hỏi cần chú ý'), findsNothing);
      expect(find.text('Trợ lý AI Nhiếp ảnh Film'), findsNothing);
      expect(find.text('Expert Workspace'), findsOneWidget);

      // Switch to Schedule tab (index 1), test All Workshops toggle & Create modal
      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Lịch trình'), findsWidgets);
      expect(find.text('Tất cả (1)'), findsOneWidget);
      await tester.tap(find.text('Tất cả (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Workshop Tráng Film Đen Trắng D-76'), findsOneWidget);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('Tạo Workshop Mới'), findsOneWidget);
      expect(find.text('Thời gian tổ chức'), findsOneWidget);
      expect(find.textContaining('Học phí'), findsNothing);
      expect(find.text('Miễn phí'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Switch to shared Community Forum tab (index 2) -> Chuyên Mục -> jump to Articles tab (index 3)
      await tester.tap(find.byIcon(Icons.forum_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Diễn Đàn Cộng Đồng Film'), findsOneWidget);
      expect(find.text('Diễn Đàn'), findsOneWidget);
      await tester.tap(find.text('Chuyên Mục'));
      await tester.pumpAndSettle();
      expect(find.text('Quản lý Bài viết Chuyên sâu của bạn'), findsOneWidget);
      await tester.tap(find.text('Quản lý'));
      await tester.pumpAndSettle();
      expect(find.text('Bài viết Chuyên sâu'), findsOneWidget);
      expect(
        find.text('Cẩm nang pha hóa chất D-76 chuẩn nhiệt độ 20°C'),
        findsWidgets,
      );

      // Switch to Profile tab (index 4) and verify expertise & 3-column Expert stats
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Trang Cá Nhân'), findsOneWidget);
      expect(find.text('Tráng rọi B&W D-76, Zone System'), findsOneWidget);
      expect(find.text('TP. Hồ Chí Minh'), findsOneWidget);
      expect(find.text('Bài chuyên sâu'), findsOneWidget);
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
      expect(find.text('Miễn phí tham dự'), findsNothing);
      expect(find.text('Miễn phí'), findsNothing);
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

  testWidgets(
    'PhotographerWorkshopCard and PhotographerWorkshopDetailSheet hide free/price badges',
    (tester) async {
      final dto = WorkshopResponseDTO(
        workshopId: '00000000-0000-0000-0000-000000000205',
        expertUserId: '00000000-0000-0000-0000-000000000001',
        expertName: 'Vinh Expert',
        title: 'Thực hành rọi ảnh B&W Silver Gelatin',
        description: 'Hướng dẫn dùng máy phóng Beseler 23C III.',
        category: 'Phòng tối B&W',
        startsAt: DateTime.utc(2027, 2, 15, 2),
        endsAt: DateTime.utc(2027, 2, 15, 5),
        location: 'Saigon Analog Darkroom',
        capacity: 10,
        registeredCount: 3,
        remainingSpots: 7,
        status: 'SCHEDULED',
        createdAt: DateTime.utc(2027, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Column(
              children: [
                PhotographerWorkshopCard(
                  workshop: dto,
                  isBusy: false,
                  scheduleLabel: '15/02/2027 • 09:00 - 12:00',
                  onTap: () {},
                  onToggleRegistration: () {},
                ),
                Expanded(
                  child: PhotographerWorkshopDetailSheet(
                    workshop: dto,
                    scheduleLabel: '15/02/2027 • 09:00 - 12:00',
                    onToggleRegistration: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Phòng tối B&W'), findsNWidgets(2));
      expect(find.text('Miễn phí'), findsNothing);
      expect(find.text('Free'), findsNothing);
    },
  );
}
