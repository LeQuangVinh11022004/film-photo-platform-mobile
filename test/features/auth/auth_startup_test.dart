import 'dart:convert';
import 'package:film_photography_platform/app/main.dart';
import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/auth/models/auth_models.dart';
import 'package:film_photography_platform/features/auth/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _buildJwtWithExp(DateTime expUtc) {
  final header = base64Url.encode(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
  final payload = base64Url.encode(
    utf8.encode(
      jsonEncode({
        'sub': 'user-1',
        'exp': expUtc.toUtc().millisecondsSinceEpoch ~/ 1000,
      }),
    ),
  );
  return '${header.replaceAll('=', '')}.${payload.replaceAll('=', '')}.signature';
}

String _encodeUser({required String role}) {
  return jsonEncode(
    UserDTO(
      userId: 'user-1',
      fullName: 'Test User',
      username: 'testuser',
      email: 'test@example.com',
      role: role,
      status: 'ACTIVE',
    ).toJson(),
  );
}

void main() {
  final fixedNow = DateTime.utc(2026, 11, 30, 12, 0, 0);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService().logout();
  });

  group('AuthService startup token validation', () {
    test('returns /login when no token is stored', () async {
      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);
      expect(route, '/login');
      expect(AuthService().currentUser, isNull);
      expect(ApiClient().authToken, isNull);
    });

    test('routes directly to /home when photographer JWT is unexpired', () async {
      final validToken = _buildJwtWithExp(fixedNow.add(const Duration(hours: 2)));
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: validToken,
        AuthService.currentUserStorageKey: _encodeUser(role: 'PHOTOGRAPHER'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);

      expect(route, '/home');
      expect(AuthService().currentUser?.role, 'PHOTOGRAPHER');
      expect(ApiClient().authToken, validToken);
    });

    test('routes directly to /expert-workspace when expert JWT is unexpired', () async {
      final validToken = _buildJwtWithExp(fixedNow.add(const Duration(hours: 2)));
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: validToken,
        AuthService.currentUserStorageKey: _encodeUser(role: 'EXPERT'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);

      expect(route, '/expert-workspace');
      expect(AuthService().currentUser?.role, 'EXPERT');
      expect(ApiClient().authToken, validToken);
    });

    test('clears expired JWT token and routes to /login', () async {
      final expiredToken = _buildJwtWithExp(fixedNow.subtract(const Duration(minutes: 5)));
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: expiredToken,
        AuthService.tokenExpiresAtStorageKey:
            fixedNow.subtract(const Duration(minutes: 5)).toIso8601String(),
        AuthService.currentUserStorageKey: _encodeUser(role: 'PHOTOGRAPHER'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);
      final prefs = await SharedPreferences.getInstance();

      expect(route, '/login');
      expect(prefs.getString(AuthService.tokenStorageKey), isNull);
      expect(prefs.getString(AuthService.tokenExpiresAtStorageKey), isNull);
      expect(prefs.getString(AuthService.currentUserStorageKey), isNull);
      expect(AuthService().currentUser, isNull);
      expect(ApiClient().authToken, isNull);
    });

    test('clears token when stored expiresAtUtc is past even without Z suffix', () async {
      final futureJwt = _buildJwtWithExp(fixedNow.add(const Duration(hours: 4)));
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: futureJwt,
        AuthService.tokenExpiresAtStorageKey: '2026-11-30T11:59:00',
        AuthService.currentUserStorageKey: _encodeUser(role: 'EXPERT'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);
      final prefs = await SharedPreferences.getInstance();

      expect(route, '/login');
      expect(prefs.getString(AuthService.tokenStorageKey), isNull);
      expect(prefs.getString(AuthService.tokenExpiresAtStorageKey), isNull);
      expect(prefs.getString(AuthService.currentUserStorageKey), isNull);
    });

    test('clears malformed token without expiry and routes to /login', () async {
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: 'invalid-non-jwt-token',
        AuthService.currentUserStorageKey: _encodeUser(role: 'PHOTOGRAPHER'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);
      final prefs = await SharedPreferences.getInstance();

      expect(route, '/login');
      expect(prefs.getString(AuthService.tokenStorageKey), isNull);
      expect(prefs.getString(AuthService.currentUserStorageKey), isNull);
    });

    test('clears session for unsupported role and routes to /login', () async {
      final validToken = _buildJwtWithExp(fixedNow.add(const Duration(hours: 2)));
      SharedPreferences.setMockInitialValues({
        AuthService.tokenStorageKey: validToken,
        AuthService.currentUserStorageKey: _encodeUser(role: 'PROVIDER'),
      });

      final route = await AuthService().resolveStartupRoute(nowUtc: fixedNow);
      final prefs = await SharedPreferences.getInstance();

      expect(route, '/login');
      expect(prefs.getString(AuthService.tokenStorageKey), isNull);
      expect(prefs.getString(AuthService.currentUserStorageKey), isNull);
    });
  });

  testWidgets('FilmPhotographyApp clears expired token and opens LoginScreen', (tester) async {
    final expiredToken = _buildJwtWithExp(
      DateTime.now().toUtc().subtract(const Duration(hours: 1)),
    );
    SharedPreferences.setMockInitialValues({
      AuthService.tokenStorageKey: expiredToken,
      AuthService.currentUserStorageKey: _encodeUser(role: 'PHOTOGRAPHER'),
    });

    await tester.pumpWidget(const FilmPhotographyApp());
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AuthService.tokenStorageKey), isNull);
    expect(prefs.getString(AuthService.currentUserStorageKey), isNull);
    expect(find.text('Đăng nhập'), findsWidgets);
  });
}
