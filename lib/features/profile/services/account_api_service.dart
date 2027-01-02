import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/utils/image_upload_converter.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../auth/services/auth_service.dart';

class AccountProfileResponseDTO {
  final String userId;
  final String fullName;
  final String username;
  final String email;
  final String role;
  final String avatarUrl;
  final DateTime? updatedAt;

  const AccountProfileResponseDTO({
    required this.userId,
    required this.fullName,
    required this.username,
    required this.email,
    required this.role,
    required this.avatarUrl,
    this.updatedAt,
  });

  factory AccountProfileResponseDTO.fromJson(Map<String, dynamic> json) {
    return AccountProfileResponseDTO(
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }
}

class PhotographerProfileResponseDTO {
  final String userId;
  final String fullName;
  final String username;
  final String email;
  final String? phone;
  final String avatarUrl;
  final String? bio;
  final String? location;
  final dynamic preferences;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PhotographerProfileResponseDTO({
    required this.userId,
    required this.fullName,
    required this.username,
    required this.email,
    this.phone,
    required this.avatarUrl,
    this.bio,
    this.location,
    this.preferences,
    this.status = '',
    this.createdAt,
    this.updatedAt,
  });

  factory PhotographerProfileResponseDTO.fromJson(Map<String, dynamic> json) {
    return PhotographerProfileResponseDTO(
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      bio: json['bio']?.toString(),
      location: json['location']?.toString(),
      preferences: json['preferences'],
      status: json['status']?.toString() ?? '',
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }

  AccountProfileResponseDTO toAccountProfile() => AccountProfileResponseDTO(
        userId: userId,
        fullName: fullName,
        username: username,
        email: email,
        role: 'PHOTOGRAPHER',
        avatarUrl: avatarUrl,
        updatedAt: updatedAt,
      );
}

class PhotographerProfileUpdateRequestDTO {
  final String fullName;
  final String username;
  final String? phone;
  final String? bio;
  final String? location;
  final dynamic preferences;

  const PhotographerProfileUpdateRequestDTO({
    required this.fullName,
    required this.username,
    this.phone,
    this.bio,
    this.location,
    this.preferences,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'fullName': fullName.trim(),
      'username': username.trim(),
    };
    if (phone != null && phone!.trim().isNotEmpty) {
      map['phone'] = phone!.trim();
    } else {
      map['phone'] = null;
    }
    if (bio != null && bio!.trim().isNotEmpty) {
      map['bio'] = bio!.trim();
    } else {
      map['bio'] = null;
    }
    if (location != null && location!.trim().isNotEmpty) {
      map['location'] = location!.trim();
    } else {
      map['location'] = null;
    }
    if (preferences != null) {
      map['preferences'] = preferences;
    }
    return map;
  }
}

class ExpertProfileResponseDTO {
  final String userId;
  final String fullName;
  final String username;
  final String email;
  final String? phone;
  final String avatarUrl;
  final String? bio;
  final String? location;
  final String? expertise;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ExpertProfileResponseDTO({
    required this.userId,
    required this.fullName,
    required this.username,
    required this.email,
    this.phone,
    required this.avatarUrl,
    this.bio,
    this.location,
    this.expertise,
    this.status = '',
    this.createdAt,
    this.updatedAt,
  });

  factory ExpertProfileResponseDTO.fromJson(Map<String, dynamic> json) {
    return ExpertProfileResponseDTO(
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      bio: json['bio']?.toString(),
      location: json['location']?.toString(),
      expertise: json['expertise']?.toString(),
      status: json['status']?.toString() ?? '',
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }

  AccountProfileResponseDTO toAccountProfile() => AccountProfileResponseDTO(
        userId: userId,
        fullName: fullName,
        username: username,
        email: email,
        role: 'EXPERT',
        avatarUrl: avatarUrl,
        updatedAt: updatedAt,
      );
}

class ExpertProfileUpdateRequestDTO {
  final String fullName;
  final String username;
  final String? phone;
  final String? bio;
  final String? location;
  final String? expertise;

  const ExpertProfileUpdateRequestDTO({
    required this.fullName,
    required this.username,
    this.phone,
    this.bio,
    this.location,
    this.expertise,
  });

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName.trim(),
      'username': username.trim(),
      'phone': (phone != null && phone!.trim().isNotEmpty)
          ? phone!.trim()
          : null,
      'bio': (bio != null && bio!.trim().isNotEmpty) ? bio!.trim() : null,
      'location': (location != null && location!.trim().isNotEmpty)
          ? location!.trim()
          : null,
      'expertise': (expertise != null && expertise!.trim().isNotEmpty)
          ? expertise!.trim()
          : null,
    };
  }
}

/// Service gọi API hồ sơ tài khoản & ảnh đại diện
/// (/api/account/me, /api/photographer/profile & /api/expert/profile)
/// Hỗ trợ cả PHOTOGRAPHER và EXPERT.
class AccountApiService {
  static final AccountApiService _instance = AccountApiService._internal();
  factory AccountApiService() => _instance;
  AccountApiService._internal();

  final ApiClient _apiClient = ApiClient();

  bool get _isCurrentUserPhotographer {
    final role = (AuthService().currentUser?.role ?? '').trim().toUpperCase();
    return role == 'PHOTOGRAPHER';
  }

  /// GET /api/photographer/profile
  Future<PhotographerProfileResponseDTO?> getPhotographerProfile() async {
    try {
      final response = await _apiClient.get('/api/photographer/profile');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final profile = PhotographerProfileResponseDTO.fromJson(decoded);
          try {
            await AuthService().syncCurrentUserProfile(
              fullName: profile.fullName,
              username: profile.username,
              email: profile.email,
              avatarUrl: profile.avatarUrl,
            );
          } catch (_) {}
          return profile;
        }
      }
      if (kDebugMode) {
        print(
          'getPhotographerProfile failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getPhotographerProfile error: $e');
      return null;
    }
  }

  /// PUT /api/photographer/profile
  Future<Map<String, dynamic>> updatePhotographerProfile(
    PhotographerProfileUpdateRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/profile',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        final profile = PhotographerProfileResponseDTO.fromJson(json);
        await AuthService().syncCurrentUserProfile(
          fullName: profile.fullName,
          username: profile.username,
          email: profile.email,
          avatarUrl: profile.avatarUrl,
        );
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.profile,
          DataSyncTopic.community,
        });
        return {
          'success': true,
          'profile': profile,
        };
      }
      if (response.statusCode == 409) {
        return {
          'success': false,
          'conflict': true,
          'message': ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Tên đăng nhập này đã được sử dụng.',
              'This username is already taken.',
            ),
          ),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật thông tin hồ sơ (Mã lỗi: ${response.statusCode}).',
            'Unable to update profile (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updatePhotographerProfile error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật hồ sơ: $e',
          'Connection error while updating profile: $e',
        ),
      };
    }
  }

  /// PUT /api/photographer/profile/password
  Future<Map<String, dynamic>> changePhotographerPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/profile/password',
        body: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        return {'success': true};
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Mật khẩu hiện tại không đúng hoặc mật khẩu mới không hợp lệ.',
            'Current password is incorrect or new password is invalid.',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('changePhotographerPassword error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đổi mật khẩu: $e',
          'Connection error while changing password: $e',
        ),
      };
    }
  }

  /// GET /api/expert/profile
  Future<ExpertProfileResponseDTO?> getExpertProfile() async {
    try {
      final response = await _apiClient.get('/api/expert/profile');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final profile = ExpertProfileResponseDTO.fromJson(decoded);
          try {
            await AuthService().syncCurrentUserProfile(
              fullName: profile.fullName,
              username: profile.username,
              email: profile.email,
              avatarUrl: profile.avatarUrl,
            );
          } catch (_) {}
          return profile;
        }
      }
      if (kDebugMode) {
        print(
          'getExpertProfile failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getExpertProfile error: $e');
      return null;
    }
  }

  /// PUT /api/expert/profile
  Future<Map<String, dynamic>> updateExpertProfile(
    ExpertProfileUpdateRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.put(
        '/api/expert/profile',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        final profile = ExpertProfileResponseDTO.fromJson(json);
        await AuthService().syncCurrentUserProfile(
          fullName: profile.fullName,
          username: profile.username,
          email: profile.email,
          avatarUrl: profile.avatarUrl,
        );
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.profile,
          DataSyncTopic.community,
          DataSyncTopic.articles,
        });
        return {
          'success': true,
          'profile': profile,
        };
      }
      if (response.statusCode == 409) {
        return {
          'success': false,
          'conflict': true,
          'message': ApiClient.extractErrorMessage(
            response,
            fallback: appTr(
              'Tên đăng nhập này đã được sử dụng.',
              'This username is already taken.',
            ),
          ),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật hồ sơ Chuyên gia (Mã lỗi: ${response.statusCode}).',
            'Unable to update Expert profile (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateExpertProfile error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật hồ sơ: $e',
          'Connection error while updating profile: $e',
        ),
      };
    }
  }

  /// PUT /api/expert/profile/password
  Future<Map<String, dynamic>> changeExpertPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/expert/profile/password',
        body: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        return {'success': true};
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Mật khẩu hiện tại không đúng hoặc mật khẩu mới không hợp lệ.',
            'Current password is incorrect or new password is invalid.',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('changeExpertPassword error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đổi mật khẩu: $e',
          'Connection error while changing password: $e',
        ),
      };
    }
  }

  /// GET /api/account/me
  Future<AccountProfileResponseDTO?> getMyProfile() async {
    try {
      final response = await _apiClient.get('/api/account/me');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final profile = AccountProfileResponseDTO.fromJson(decoded);
          await AuthService().syncCurrentUserProfile(
            fullName: profile.fullName,
            email: profile.email,
            avatarUrl: profile.avatarUrl,
          );
          return profile;
        }
      }
      if (kDebugMode) {
        print('getMyProfile failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyProfile error: $e');
      return null;
    }
  }

  /// POST /api/photographer/profile/avatar (cho PHOTOGRAPHER)
  /// hoặc POST /api/account/me/avatar (cho EXPERT / chung)
  Future<Map<String, dynamic>> uploadAvatar(
    XFile file, {
    bool? usePhotographerEndpoint,
  }) async {
    try {
      Uint8List uploadBytes;
      String uploadFilename;
      MediaType? uploadMediaType;

      try {
        final prepared = await ImageUploadConverter.prepareForUpload(file);
        uploadBytes = prepared.bytes;
        uploadFilename = prepared.filename;
        uploadMediaType = MediaType.parse(prepared.mimeType);
      } on FormatException {
        uploadBytes = await file.readAsBytes();
        final rawName =
            file.name.trim().isEmpty ? 'avatar.jpg' : file.name.trim();
        final lower = rawName.toLowerCase();
        if (lower.endsWith('.jpeg')) {
          uploadFilename =
              ImageUploadConverter.normalizeFilename(rawName, '.jpg');
          uploadMediaType = MediaType('image', 'jpeg');
        } else if (lower.endsWith('.png')) {
          uploadFilename = rawName;
          uploadMediaType = MediaType('image', 'png');
        } else if (lower.endsWith('.webp')) {
          uploadFilename = rawName;
          uploadMediaType = MediaType('image', 'webp');
        } else {
          uploadFilename = rawName;
          uploadMediaType = MediaType('image', 'jpeg');
        }
      }

      if (uploadBytes.length > 10 * 1024 * 1024) {
        return {
          'success': false,
          'message': appTr(
            'Ảnh đại diện vượt quá giới hạn 10MB. Vui lòng chọn ảnh nhỏ hơn.',
            'Avatar exceeds the 10MB limit. Please choose a smaller image.',
          ),
        };
      }

      final isPhotographer =
          usePhotographerEndpoint ?? _isCurrentUserPhotographer;
      final endpointPath = isPhotographer
          ? '/api/photographer/profile/avatar'
          : '/api/account/me/avatar';
      final baseUrl = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl$endpointPath'),
      )..files.add(
          http.MultipartFile.fromBytes(
            'file',
            uploadBytes,
            filename: uploadFilename,
            contentType: uploadMediaType,
          ),
        );

      final token = _apiClient.authToken;
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      final streamed = await _apiClient.client.send(request).timeout(
            const Duration(seconds: 60),
          );
      final response = await http.Response.fromStream(streamed);
      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) json = decoded;
        } catch (_) {}
      }

      if (response.statusCode == 200 && json.isNotEmpty) {
        final photographerProfile = isPhotographer
            ? PhotographerProfileResponseDTO.fromJson(json)
            : null;
        final profile = photographerProfile != null
            ? photographerProfile.toAccountProfile()
            : AccountProfileResponseDTO.fromJson(json);
        await AuthService().syncCurrentUserProfile(
          fullName: profile.fullName,
          username: profile.username,
          email: profile.email,
          avatarUrl: profile.avatarUrl,
        );
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.profile,
          DataSyncTopic.community,
        });
        return {
          'success': true,
          'profile': profile,
          'photographerProfile': photographerProfile,
        };
      }

      return {
        'success': false,
        'message': json['message']?.toString() ??
            appTr(
              'Không thể tải ảnh đại diện (Mã lỗi: ${response.statusCode}).',
              'Unable to upload avatar (Status: ${response.statusCode}).',
            ),
      };
    } catch (e) {
      if (kDebugMode) print('uploadAvatar error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tải ảnh đại diện: $e',
          'Connection error while uploading avatar: $e',
        ),
      };
    }
  }

  /// DELETE /api/photographer/profile/avatar (cho PHOTOGRAPHER)
  /// hoặc DELETE /api/account/me/avatar (cho EXPERT / chung)
  Future<Map<String, dynamic>> deleteAvatar({
    bool? usePhotographerEndpoint,
  }) async {
    try {
      final isPhotographer =
          usePhotographerEndpoint ?? _isCurrentUserPhotographer;
      final endpointPath = isPhotographer
          ? '/api/photographer/profile/avatar'
          : '/api/account/me/avatar';
      final response = await _apiClient.delete(endpointPath);
      if (response.statusCode == 204 || response.statusCode == 200) {
        await AuthService().syncCurrentUserProfile(avatarUrl: '');
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.profile,
          DataSyncTopic.community,
        });
        return {'success': true};
      }
      String message = appTr(
        'Không thể xóa ảnh đại diện (Mã lỗi: ${response.statusCode}).',
        'Unable to remove avatar (Status: ${response.statusCode}).',
      );
      if (response.body.isNotEmpty) {
        try {
          final json = jsonDecode(response.body);
          if (json is Map<String, dynamic> && json['message'] != null) {
            message = json['message'].toString();
          }
        } catch (_) {}
      }
      return {'success': false, 'message': message};
    } catch (e) {
      if (kDebugMode) print('deleteAvatar error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa ảnh đại diện: $e',
          'Connection error while removing avatar: $e',
        ),
      };
    }
  }
}
