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

/// Service gọi API hồ sơ tài khoản & ảnh đại diện (/api/account/me)
/// Hỗ trợ cả PHOTOGRAPHER và EXPERT.
class AccountApiService {
  static final AccountApiService _instance = AccountApiService._internal();
  factory AccountApiService() => _instance;
  AccountApiService._internal();

  final ApiClient _apiClient = ApiClient();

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

  /// POST /api/account/me/avatar (multipart/form-data, field "file")
  Future<Map<String, dynamic>> uploadAvatar(XFile file) async {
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

      final baseUrl = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/account/me/avatar'),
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
        final profile = AccountProfileResponseDTO.fromJson(json);
        await AuthService().syncCurrentUserProfile(
          fullName: profile.fullName,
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

  /// DELETE /api/account/me/avatar
  Future<Map<String, dynamic>> deleteAvatar() async {
    try {
      final response = await _apiClient.delete('/api/account/me/avatar');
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
