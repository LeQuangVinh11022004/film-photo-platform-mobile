import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/services/notification_service.dart';
import '../../expert/models/expert_application_state.dart';
import '../../profile/models/photo_collection.dart';
import '../models/auth_models.dart';

/// Service xử lý Authentication sử dụng Generic ApiClient
class AuthService {
  // Singleton instance
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String tokenStorageKey = 'auth_token';
  static const String tokenExpiresAtStorageKey = 'auth_token_expires_at_utc';
  static const String currentUserStorageKey = 'current_user';

  final ApiClient _apiClient = ApiClient();
  UserDTO? currentUser;

  /// Giải mã thời điểm hết hạn (UTC) từ claim `exp` của JWT token.
  DateTime? extractJwtExpiryUtc(String token) {
    try {
      final parts = token.trim().split('.');
      if (parts.length != 3) return null;

      final normalizedPayload = base64Url.normalize(parts[1]);
      final payloadBytes = base64Url.decode(normalizedPayload);
      final payloadJson = jsonDecode(utf8.decode(payloadBytes));
      if (payloadJson is! Map<String, dynamic>) return null;

      final exp = payloadJson['exp'];
      num? expSeconds;
      if (exp is num) {
        expSeconds = exp;
      } else if (exp is String) {
        expSeconds = num.tryParse(exp);
      }
      if (expSeconds == null || expSeconds <= 0) return null;

      return DateTime.fromMillisecondsSinceEpoch(
        (expSeconds * 1000).round(),
        isUtc: true,
      );
    } catch (_) {
      return null;
    }
  }

  /// Parse chuỗi thời gian UTC an toàn (kể cả khi backend không kèm hậu tố 'Z').
  DateTime? parseUtcDateTime(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;

    final hasExplicitTimezone =
        value.endsWith('Z') ||
        value.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(value);
    if (hasExplicitTimezone) {
      return parsed.toUtc();
    }
    return DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    );
  }

  /// Kiểm tra token có hết hạn hoặc không hợp lệ hay không.
  bool isTokenExpired(
    String token, {
    DateTime? expiresAtUtc,
    DateTime? nowUtc,
  }) {
    final trimmed = token.trim();
    if (trimmed.isEmpty || trimmed.startsWith('mock_jwt_token_')) {
      return true;
    }

    final jwtExpiryUtc = extractJwtExpiryUtc(trimmed);
    final storedExpiryUtc = expiresAtUtc?.toUtc();

    DateTime? effectiveExpiryUtc;
    if (jwtExpiryUtc != null && storedExpiryUtc != null) {
      effectiveExpiryUtc = jwtExpiryUtc.isBefore(storedExpiryUtc)
          ? jwtExpiryUtc
          : storedExpiryUtc;
    } else {
      effectiveExpiryUtc = jwtExpiryUtc ?? storedExpiryUtc;
    }

    // Không xác định được thời gian hết hạn hợp lệ -> coi như hết hạn/không hợp lệ
    if (effectiveExpiryUtc == null) {
      return true;
    }

    final currentUtc = (nowUtc ?? DateTime.now()).toUtc();
    return !currentUtc.isBefore(effectiveExpiryUtc);
  }

  /// Xác định route màn hình Home tương ứng với vai trò người dùng.
  String? homeRouteForRole(String? rawRole) {
    final role = (rawRole ?? '').trim().toUpperCase();
    if (role == 'EXPERT' ||
        role.contains('EXPERT') ||
        role.contains('CHUYÊN GIA')) {
      return '/expert-workspace';
    }
    if (role == 'PHOTOGRAPHER') {
      return '/home';
    }
    return null;
  }

  /// Thử tự động đăng nhập khi mở ứng dụng từ Token lưu trong SharedPreferences.
  /// Nếu token đã hết hạn hoặc dữ liệu phiên không hợp lệ sẽ xoá sạch token cũ.
  Future<bool> tryAutoLogin({DateTime? nowUtc}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(tokenStorageKey)?.trim();
      final userJsonStr = prefs.getString(currentUserStorageKey);
      final expiresAtRaw = prefs.getString(tokenExpiresAtStorageKey);

      final hasAnyStoredSession =
          (token != null && token.isNotEmpty) ||
          (userJsonStr != null && userJsonStr.isNotEmpty) ||
          (expiresAtRaw != null && expiresAtRaw.isNotEmpty);

      if (!hasAnyStoredSession) {
        _apiClient.clearToken();
        currentUser = null;
        return false;
      }

      final storedExpiresAtUtc = parseUtcDateTime(expiresAtRaw);

      if (token == null ||
          token.isEmpty ||
          userJsonStr == null ||
          userJsonStr.isEmpty ||
          isTokenExpired(
            token,
            expiresAtUtc: storedExpiresAtUtc,
            nowUtc: nowUtc,
          )) {
        await logout();
        return false;
      }

      final decoded = jsonDecode(userJsonStr);
      if (decoded is! Map<String, dynamic>) {
        await logout();
        return false;
      }

      final user = UserDTO.fromJson(decoded);
      if (homeRouteForRole(user.role) == null) {
        await logout();
        return false;
      }

      currentUser = user;
      _apiClient.setToken(token);
      return true;
    } catch (e) {
      if (kDebugMode) print('Auto login error: $e');
      await logout();
      return false;
    }
  }

  /// Xác định màn hình khởi chạy:
  /// - Token còn hạn -> vào thẳng Home screen theo role (`/home` hoặc `/expert-workspace`)
  /// - Không có token / token hết hạn -> xoá token cũ và về `/login`
  Future<String> resolveStartupRoute({DateTime? nowUtc}) async {
    final isLoggedIn = await tryAutoLogin(nowUtc: nowUtc);
    if (isLoggedIn) {
      final targetRoute = homeRouteForRole(currentUser?.role);
      if (targetRoute != null) {
        return targetRoute;
      }
      await logout();
    }
    return '/login';
  }

  Future<LoginResponse> _handleAuthenticatedLoginJson(
    Map<String, dynamic>? json,
  ) async {
    if (json == null) {
      return LoginResponse(
        success: false,
        message: appTr(
          'Máy chủ không trả về dữ liệu đăng nhập hợp lệ.',
          'Server did not return valid login data.',
        ),
      );
    }
    final loginResponse = LoginResponse.fromJson(json);
    if (loginResponse.success) {
      if (loginResponse.user == null ||
          loginResponse.token == null ||
          loginResponse.token!.isEmpty) {
        return LoginResponse(
          success: false,
          message: appTr(
            'Máy chủ không trả về thông tin đăng nhập hợp lệ.',
            'Server did not return valid login credentials.',
          ),
        );
      }
      if (homeRouteForRole(loginResponse.user?.role) == null) {
        await logout();
        return LoginResponse(
          success: false,
          message: appTr(
            'Ứng dụng di động chỉ hỗ trợ tài khoản Photographer và Expert.',
            'The mobile app only supports Photographer and Expert accounts.',
          ),
        );
      }
      final token = loginResponse.token!.trim();
      _apiClient.setToken(token);
      currentUser = loginResponse.user;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(tokenStorageKey, token);
      await prefs.setString(
        currentUserStorageKey,
        jsonEncode(loginResponse.user!.toJson()),
      );

      final rawExpiresAt = json['expiresAtUtc']?.toString();
      final expiryToStore =
          parseUtcDateTime(rawExpiresAt) ?? extractJwtExpiryUtc(token);
      if (expiryToStore != null) {
        await prefs.setString(
          tokenExpiresAtStorageKey,
          expiryToStore.toIso8601String(),
        );
      } else {
        await prefs.remove(tokenExpiresAtStorageKey);
      }
    }
    return loginResponse;
  }

  /// Gọi API thực tế: POST /api/auth/login
  Future<LoginResponse> login(String username, String password) async {
    final requestDto = LoginRequest(username: username.trim(), password: password);

    try {
      final response = await _apiClient.post(
        '/api/auth/login',
        body: requestDto.toJson(),
      );

      final json = ApiClient.tryDecodeMap(response);

      if (response.statusCode == 200) {
        return await _handleAuthenticatedLoginJson(json);
      } else {
        return LoginResponse(
          success: false,
          message: ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Tên đăng nhập hoặc mật khẩu không chính xác.',
              'Incorrect username or password.',
            ),
          ),
        );
      }
    } catch (e) {
      if (kDebugMode) print('Login API Error: $e');

      return LoginResponse(
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ API. Vui lòng kiểm tra Server C#.',
          'Unable to connect to the API server. Please check the C# server.',
        ),
      );
    }
  }

  /// Gọi API: POST /api/auth/google
  Future<LoginResponse> loginWithGoogle(String idToken) async {
    final trimmedToken = idToken.trim();
    if (trimmedToken.length < 20) {
      return LoginResponse(
        success: false,
        message: appTr(
          'Google ID token không hợp lệ.',
          'Invalid Google ID token.',
        ),
      );
    }
    final requestDto = GoogleLoginRequest(idToken: trimmedToken);
    try {
      final response = await _apiClient.post(
        '/api/auth/google',
        body: requestDto.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200) {
        return await _handleAuthenticatedLoginJson(json);
      }
      if (response.statusCode == 503) {
        return LoginResponse(
          success: false,
          message: ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Đăng nhập Google hiện chưa được cấu hình hoặc tạm thời không khả dụng.',
              'Google authentication is not configured or temporarily unavailable.',
            ),
          ),
        );
      }
      return LoginResponse(
        success: false,
        message: ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xác thực tài khoản Google.',
            'Unable to authenticate Google account.',
          ),
        ),
      );
    } catch (e) {
      if (kDebugMode) print('GoogleLogin API Error: $e');
      return LoginResponse(
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ API. Vui lòng thử lại sau.',
          'Unable to connect to the API server. Please try again later.',
        ),
      );
    }
  }

  /// Gọi API: POST /api/auth/forgot-password
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final requestDto = ForgotPasswordRequest(email: email.trim());
    try {
      final response = await _apiClient.post(
        '/api/auth/forgot-password',
        body: requestDto.toJson(),
      );
      if (response.statusCode == 200) {
        final json = ApiClient.tryDecodeMap(response);
        return {
          'success': true,
          'message': json?['message']?.toString() ??
              appTr(
                'Nếu email tồn tại trong hệ thống, mã OTP đặt lại mật khẩu đã được gửi.',
                'If an account exists for this email, a password reset code will be sent.',
              ),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể gửi yêu cầu khôi phục mật khẩu.',
            'Unable to send password recovery request.',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('ForgotPassword API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Không thể kết nối tới máy chủ API. Vui lòng thử lại sau.',
          'Unable to connect to the API server. Please try again later.',
        ),
      };
    }
  }

  /// Gọi API: POST /api/auth/reset-password
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final trimmedEmail = email.trim();
    final extractedOtp = extractPasswordResetOtp(otp);
    if (validateEmailAddress(trimmedEmail) != null) {
      return {
        'success': false,
        'message': appTr(
          'Vui lòng nhập địa chỉ Email hợp lệ.',
          'Please enter a valid email address.',
        ),
      };
    }
    final otpError = validatePasswordResetOtp(extractedOtp);
    if (otpError != null) {
      return {
        'success': false,
        'message': otpError,
      };
    }
    final requestDto = ResetPasswordRequest(
      email: trimmedEmail,
      otp: extractedOtp,
      newPassword: newPassword,
    );
    try {
      final response = await _apiClient.post(
        '/api/auth/reset-password',
        body: requestDto.toJson(),
      );
      if (response.statusCode == 200) {
        final json = ApiClient.tryDecodeMap(response);
        return {
          'success': true,
          'message': json?['message']?.toString() ??
              appTr(
                'Đặt lại mật khẩu thành công. Bạn có thể đăng nhập bằng mật khẩu mới.',
                'Password reset successful. You can now sign in with your new password.',
              ),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Mã OTP không hợp lệ, đã hết hạn hoặc đã được sử dụng.',
            'The OTP is invalid, expired, or has already been used.',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('ResetPassword API Error: $e');
      return {
        'success': false,
        'message': appTr(
          'Không thể kết nối tới máy chủ API. Vui lòng thử lại sau.',
          'Unable to connect to the API server. Please try again later.',
        ),
      };
    }
  }

  /// Gọi API thực tế: POST /api/auth/register/photographer hoặc POST /api/auth/register/expert
  Future<RegisterResponse> register({
    required String name,
    required String username,
    required String email,
    required String password,
    String role = 'PHOTOGRAPHER',
  }) async {
    final normalizedRole = role.trim().toUpperCase();
    final isExpert = normalizedRole == 'EXPERT';
    final endpoint = isExpert
        ? '/api/auth/register/expert'
        : '/api/auth/register/photographer';
    final requestDto = RegisterRequest(
      fullName: name,
      username: username,
      email: email,
      password: password,
    );

    try {
      final response = await _apiClient.post(
        endpoint,
        body: requestDto.toJson(),
      );

      if (response.statusCode == 201) {
        final json = ApiClient.tryDecodeMap(response);
        final user = json != null ? UserDTO.fromJson(json) : null;
        return RegisterResponse(
          success: true,
          message: isExpert
              ? appTr(
                  'Đăng ký tài khoản Expert thành công!',
                  'Expert account registered successfully!',
                )
              : appTr(
                  'Đăng ký tài khoản Photographer thành công!',
                  'Photographer account registered successfully!',
                ),
          user: user,
        );
      } else if (response.statusCode == 409) {
        return RegisterResponse(
          success: false,
          message: ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Email hoặc tên đăng nhập đã tồn tại.',
              'Email or username already exists.',
            ),
          ),
        );
      } else {
        return RegisterResponse(
          success: false,
          message: ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Đăng ký thất bại. Vui lòng kiểm tra lại thông tin.',
              'Registration failed. Please check your information.',
            ),
          ),
        );
      }
    } catch (e) {
      if (kDebugMode) print('Register API Error: $e');

      return RegisterResponse(
        success: false,
        message: appTr(
          'Không thể kết nối tới máy chủ API. Vui lòng thử lại sau.',
          'Unable to connect to the API server. Please try again later.',
        ),
      );
    }
  }

  /// Gọi API thực tế: POST /api/auth/register/expert
  Future<RegisterResponse> registerExpert({
    required String name,
    required String username,
    required String email,
    required String password,
  }) {
    return register(
      name: name,
      username: username,
      email: email,
      password: password,
      role: 'EXPERT',
    );
  }

  /// Đồng bộ lại thông tin hồ sơ người dùng hiện tại (tên, username, email, avatar) vào bộ nhớ phiên & SharedPreferences.
  Future<void> syncCurrentUserProfile({
    String? fullName,
    String? username,
    String? email,
    String? avatarUrl,
  }) async {
    final existing = currentUser;
    if (existing == null) return;
    final updated = UserDTO(
      userId: existing.userId,
      fullName: (fullName != null && fullName.trim().isNotEmpty)
          ? fullName.trim()
          : existing.fullName,
      username: (username != null && username.trim().isNotEmpty)
          ? username.trim()
          : existing.username,
      email: (email != null && email.trim().isNotEmpty)
          ? email.trim()
          : existing.email,
      role: existing.role,
      status: existing.status,
      avatarUrl: avatarUrl != null ? avatarUrl.trim() : existing.avatarUrl,
      providerApprovalStatus: existing.providerApprovalStatus,
      createdAt: existing.createdAt,
    );
    currentUser = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        currentUserStorageKey,
        jsonEncode(updated.toJson()),
      );
    } catch (_) {}
  }

  /// Đăng xuất (Xóa token, trạng thái phiên & dữ liệu tạm giữa các tài khoản)
  Future<void> logout() async {
    _apiClient.clearToken();
    currentUser = null;
    FavoriteService().clear();
    PhotoCollection.clear();
    ExpertApplicationState.instance.reset();
    AppDataSyncService().reset();
    await NotificationService().clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(tokenStorageKey);
      await prefs.remove(tokenExpiresAtStorageKey);
      await prefs.remove(currentUserStorageKey);
    } catch (_) {}
  }
}

