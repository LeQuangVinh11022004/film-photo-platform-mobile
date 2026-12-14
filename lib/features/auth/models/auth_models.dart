import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

String? validateUsername(String? value) {
  final username = value?.trim() ?? '';
  if (!RegExp(r'^[A-Za-z0-9._-]{3,50}$').hasMatch(username)) {
    return appTr(
      'Tên đăng nhập phải có 3-50 ký tự: chữ, số, dấu chấm, gạch dưới hoặc gạch ngang',
      'Username must be 3-50 characters: letters, numbers, dots, underscores, or hyphens',
    );
  }
  return null;
}

String? validateEmailAddress(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) {
    return appTr('Vui lòng nhập Email', 'Please enter your email');
  }
  if (email.length < 3 ||
      email.length > 255 ||
      !RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,24}$').hasMatch(email)) {
    return appTr('Email không hợp lệ', 'Invalid email address');
  }
  return null;
}

/// Trích xuất mã OTP 6 chữ số từ chuỗi người dùng nhập.
String extractPasswordResetOtp(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final digitsOnly = RegExp(r'\b(\d{6})\b').firstMatch(trimmed);
  if (digitsOnly != null && digitsOnly.group(1) != null) {
    return digitsOnly.group(1)!;
  }
  return trimmed;
}

String? validatePasswordResetOtp(String? value) {
  final otp = (value ?? '').trim();
  if (otp.isEmpty) {
    return appTr('Vui lòng nhập mã OTP', 'Please enter the OTP code');
  }
  if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
    return appTr(
      'Mã OTP phải gồm đúng 6 chữ số',
      'OTP code must be exactly 6 digits',
    );
  }
  return null;
}

class LoginRequest {
  final String username;
  final String password;

  LoginRequest({required this.username, required this.password});

  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
      };
}

class GoogleLoginRequest {
  final String idToken;

  const GoogleLoginRequest({required this.idToken});

  Map<String, dynamic> toJson() => {'idToken': idToken};
}

class ForgotPasswordRequest {
  final String email;

  const ForgotPasswordRequest({required this.email});

  Map<String, dynamic> toJson() => {'email': email};
}

class ResetPasswordRequest {
  final String email;
  final String otp;
  final String newPassword;

  const ResetPasswordRequest({
    required this.email,
    required this.otp,
    required this.newPassword,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'otp': otp,
        'newPassword': newPassword,
      };
}

class UserDTO {
  final String userId;
  final String fullName;
  final String username;
  final String email;
  final String role;
  final String status;
  final String avatarUrl;
  final String? providerApprovalStatus;
  final DateTime? createdAt;

  UserDTO({
    required this.userId,
    required this.fullName,
    this.username = '',
    required this.email,
    required this.role,
    required this.status,
    this.avatarUrl = '',
    this.providerApprovalStatus,
    this.createdAt,
  });

  factory UserDTO.fromJson(Map<String, dynamic> json) {
    return UserDTO(
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      providerApprovalStatus: json['providerApprovalStatus']?.toString(),
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'fullName': fullName,
        'username': username,
        'email': email,
        'role': role,
        'status': status,
        'avatarUrl': avatarUrl,
        'providerApprovalStatus': providerApprovalStatus,
        'createdAt': createdAt?.toIso8601String(),
      };
}

class LoginResponse {
  final bool success;
  final String message;
  final String? token;
  final DateTime? expiresAtUtc;
  final UserDTO? user;

  LoginResponse({
    required this.success,
    required this.message,
    this.token,
    this.expiresAtUtc,
    this.user,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    return LoginResponse(
      success: json['success'] == true,
      message: json['message']?.toString() ??
          appTr('Đăng nhập thành công', 'Signed in successfully'),
      token: json['token']?.toString(),
      expiresAtUtc:
          TimezoneUtils.parseUtcIsoDate(json['expiresAtUtc']?.toString()),
      user: rawUser is Map<String, dynamic>
          ? UserDTO.fromJson(rawUser)
          : null,
    );
  }
}

class RegisterRequest {
  final String fullName;
  final String username;
  final String email;
  final String password;

  RegisterRequest({
    required this.fullName,
    required this.username,
    required this.email,
    required this.password,
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'username': username,
        'email': email,
        'password': password,
      };
}

class RegisterResponse {
  final bool success;
  final String message;
  final UserDTO? user;

  RegisterResponse({
    required this.success,
    required this.message,
    this.user,
  });
}
