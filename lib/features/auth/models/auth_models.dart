import '../../../core/utils/timezone_utils.dart';

String? validateUsername(String? value) {
  final username = value?.trim() ?? '';
  if (!RegExp(r'^[A-Za-z0-9._-]{3,50}$').hasMatch(username)) {
    return 'Tên đăng nhập phải có 3-50 ký tự: chữ, số, dấu chấm, gạch dưới hoặc gạch ngang';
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
      message: json['message']?.toString() ?? 'Đăng nhập thành công',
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
