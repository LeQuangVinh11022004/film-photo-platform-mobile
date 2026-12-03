import 'package:film_photography_platform/core/services/favorite_service.dart';
import 'package:film_photography_platform/features/auth/presentation/login_screen.dart';
import 'package:film_photography_platform/features/auth/presentation/register_screen.dart';
import 'package:film_photography_platform/features/auth/presentation/forgot_password_screen.dart';
import 'package:film_photography_platform/features/auth/presentation/reset_password_screen.dart';
import 'package:film_photography_platform/features/auth/services/auth_service.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/expert/models/expert_application_state.dart';
import 'package:film_photography_platform/features/notifications/models/notification_item.dart';
import 'package:film_photography_platform/features/profile/models/photo_collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('login uses username instead of email',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên đăng nhập'), findsOneWidget);
    expect(find.text('Nhập địa chỉ Email'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'film@example.test');
    await tester.ensureVisible(find.text('Đăng nhập'));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump();
    expect(find.textContaining('Tên đăng nhập phải có 3-50 ký tự'), findsOneWidget);
  });

  testWidgets('registration supports Photographer and Expert role selection',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    expect(find.text('Tên đăng nhập'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Photographer'), findsOneWidget);
    expect(find.text('Expert (Chuyên gia)'), findsOneWidget);
  });

  testWidgets('forgot password validates email before calling API',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
    await tester.ensureVisible(find.text('Gửi liên kết khôi phục'));
    await tester.tap(find.text('Gửi liên kết khôi phục'));
    await tester.pump();
    expect(find.text('Vui lòng nhập Email'), findsOneWidget);
    expect(find.byType(ResetPasswordScreen), findsNothing);
  });

  testWidgets('unsupported Google login does not navigate home', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Google'));
    await tester.tap(find.byTooltip('Google'));
    await tester.pump();
    expect(find.text('Đăng nhập Google chưa được hỗ trợ.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  test('logout clears cross-account singleton state', () async {
    FavoriteService().add(
      BookingItem(
        id: 'sp-1',
        name: 'Studio 1',
        category: BookingCategory.studio,
        location: 'Q1',
        pricePerHour: 100000,
        rating: 4.9,
        reviewCount: 5,
        imageUrl: '',
        description: 'desc',
        amenities: const [],
        previewImages: const [],
      ),
    );
    NotificationItem.notifications.add(
      NotificationItem(
        id: 'n-1',
        title: 'Test',
        body: 'Body',
        type: NotificationType.booking,
      ),
    );
    PhotoCollection.collections.add(
      PhotoCollection(
        id: 'c-1',
        albumName: 'Album',
        coverImage: '',
        description: '',
        photos: [],
      ),
    );
    ExpertApplicationState.instance.status.value =
        ExpertApplicationStatus.approved;

    await AuthService().logout();

    expect(FavoriteService().favorites.value, isEmpty);
    expect(NotificationItem.notifications, isEmpty);
    expect(PhotoCollection.collections, isEmpty);
    expect(
      ExpertApplicationState.instance.status.value,
      ExpertApplicationStatus.notApplied,
    );
  });

  testWidgets('ResetPasswordScreen back button pops without wiping parent stack',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          '/': (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/reset-password'),
                  child: const Text('Open Reset'),
                ),
              ),
          '/login': (_) => const Scaffold(body: Text('Login Page')),
          '/reset-password': (_) => const ResetPasswordScreen(),
        },
      ),
    );

    await tester.tap(find.text('Open Reset'));
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Quay lại Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Open Reset'), findsOneWidget);
    expect(find.text('Login Page'), findsNothing);
  });
}
