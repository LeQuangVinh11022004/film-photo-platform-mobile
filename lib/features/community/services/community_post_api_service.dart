import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/utils/image_upload_converter.dart';
import '../../booking/models/booking_api_models.dart';
import '../models/community_post_api_models.dart';

class CommunityPostApiService {
  static final CommunityPostApiService _instance =
      CommunityPostApiService._internal();
  factory CommunityPostApiService() => _instance;
  CommunityPostApiService._internal();

  final ApiClient _apiClient = ApiClient();

  /// POST /api/community/posts/images/upload
  /// Tự động đảm bảo ảnh ở định dạng JPG, PNG hoặc WEBP trước khi tải lên storage.
  Future<Map<String, dynamic>> uploadPostImage(XFile file) async {
    try {
      final prepared = await ImageUploadConverter.prepareForUpload(file);
      final baseUrl = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/community/posts/images/upload'),
      )..files.add(
          http.MultipartFile.fromBytes(
            'file',
            prepared.bytes,
            filename: prepared.filename,
            contentType: MediaType.parse(prepared.mimeType),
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
      final json = ApiClient.tryDecodeMap(response) ?? <String, dynamic>{};

      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json['imageUrl'] is String &&
          (json['imageUrl'] as String).trim().isNotEmpty) {
        return {
          'success': true,
          'imageUrl': (json['imageUrl'] as String).trim(),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tải ảnh lên (Mã lỗi: ${response.statusCode}).',
            'Could not upload image (Error code: ${response.statusCode}).',
          ),
        ),
      };
    } on FormatException catch (e) {
      return {'success': false, 'message': e.message};
    } catch (e) {
      if (kDebugMode) print('uploadPostImage error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi khi tải ảnh lên: $e',
          'Error uploading image: $e',
        ),
      };
    }
  }

  /// GET /api/community/posts
  /// Lấy danh sách bài đăng cộng đồng (dành cho PHOTOGRAPHER và EXPERT)
  Future<PagedResponseDTO<CommunityPostResponseDTO>?> getFeed({
    String? category,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String query = '?page=$page&pageSize=$pageSize';
      if (category != null && category.trim().isNotEmpty) {
        query += '&category=${Uri.encodeQueryComponent(category.trim())}';
      }

      final response = await _apiClient.get('/api/community/posts$query');
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<CommunityPostResponseDTO>.fromJson(
          json,
          (item) => CommunityPostResponseDTO.fromJson(item),
        );
      }
      if (kDebugMode) {
        print('getFeed failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getFeed error: $e');
      return null;
    }
  }

  /// GET /api/community/posts/mine
  /// Lấy danh sách bài đăng cộng đồng của chính user hiện tại
  Future<PagedResponseDTO<CommunityPostResponseDTO>?> getMyPosts({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/community/posts/mine?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<CommunityPostResponseDTO>.fromJson(
          json,
          (item) => CommunityPostResponseDTO.fromJson(item),
        );
      }
      if (kDebugMode) {
        print('getMyPosts failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyPosts error: $e');
      return null;
    }
  }

  /// GET /api/community/posts/{postId}
  /// Xem chi tiết một bài đăng cộng đồng
  Future<CommunityPostResponseDTO?> getPostDetail(String postId) async {
    try {
      final response = await _apiClient.get('/api/community/posts/$postId');
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return CommunityPostResponseDTO.fromJson(json);
      }
      if (kDebugMode) {
        print('getPostDetail failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getPostDetail error: $e');
      return null;
    }
  }

  /// POST /api/community/posts
  /// Tạo bài đăng cộng đồng mới (dành cho PHOTOGRAPHER và EXPERT)
  Future<Map<String, dynamic>> createPost(
    CommunityPostWriteRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/community/posts',
        body: request.toJson(),
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        if (json['postId'] == null || json['postId'].toString().isEmpty) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ không trả về thông tin bài đăng hợp lệ.',
              'Server did not return valid post data.',
            ),
          };
        }
        final created = CommunityPostResponseDTO.fromJson(json);
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.community,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'post': created,
        };
      }
      return {
        'success': false,
        'message': json['message']?.toString() ??
            json['detail']?.toString() ??
            json['title']?.toString() ??
            appTr(
              'Không thể đăng bài viết cộng đồng (Mã lỗi: ${response.statusCode})',
              'Could not publish community post (Error code: ${response.statusCode})',
            ),
      };
    } catch (e) {
      if (kDebugMode) print('createPost error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đăng bài viết: $e',
          'Connection error while publishing post: $e',
        ),
      };
    }
  }

  /// PUT /api/community/posts/{postId}
  /// Cập nhật bài đăng cộng đồng của chính mình
  Future<Map<String, dynamic>> updatePost({
    required String postId,
    required CommunityPostWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/community/posts/$postId',
        body: request.toJson(),
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 200) {
        if (json['postId'] == null || json['postId'].toString().isEmpty) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ không trả về thông tin bài đăng hợp lệ.',
              'Server did not return valid post data.',
            ),
          };
        }
        final updated = CommunityPostResponseDTO.fromJson(json);
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.community,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'post': updated,
        };
      }
      return {
        'success': false,
        'message': json['message']?.toString() ??
            json['detail']?.toString() ??
            json['title']?.toString() ??
            appTr(
              'Không thể cập nhật bài đăng (Mã lỗi: ${response.statusCode})',
              'Could not update post (Error code: ${response.statusCode})',
            ),
      };
    } catch (e) {
      if (kDebugMode) print('updatePost error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật bài đăng: $e',
          'Connection error while updating post: $e',
        ),
      };
    }
  }

  /// DELETE /api/community/posts/{postId}
  /// Xóa bài đăng cộng đồng của chính mình
  Future<bool> deletePost(String postId) async {
    try {
      final response = await _apiClient.delete('/api/community/posts/$postId');
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.community,
          DataSyncTopic.profile,
        });
        return true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) print('deletePost error: $e');
      return false;
    }
  }

  /// PUT /api/community/posts/{postId}/like
  /// Thích bài đăng cộng đồng
  Future<bool> likePost(String postId) async {
    try {
      final response =
          await _apiClient.put('/api/community/posts/$postId/like');
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('likePost error: $e');
      return false;
    }
  }

  /// DELETE /api/community/posts/{postId}/like
  /// Bỏ thích bài đăng cộng đồng
  Future<bool> unlikePost(String postId) async {
    try {
      final response =
          await _apiClient.delete('/api/community/posts/$postId/like');
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('unlikePost error: $e');
      return false;
    }
  }

  /// GET /api/community/posts/{postId}/comments
  /// Lấy danh sách bình luận của một bài đăng cộng đồng
  Future<PagedResponseDTO<CommunityCommentResponseDTO>?> getComments({
    required String postId,
    int page = 1,
    int pageSize = 50,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/community/posts/$postId/comments?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<CommunityCommentResponseDTO>.fromJson(
          json,
          (item) => CommunityCommentResponseDTO.fromJson(item),
        );
      }
      if (kDebugMode) {
        print('getComments failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getComments error: $e');
      return null;
    }
  }

  /// POST /api/community/posts/{postId}/comments
  /// Tạo bình luận mới cho bài đăng cộng đồng
  Future<Map<String, dynamic>> createComment({
    required String postId,
    required CommunityCommentWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/community/posts/$postId/comments',
        body: request.toJson(),
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        return {
          'success': true,
          'comment': json.isNotEmpty
              ? CommunityCommentResponseDTO.fromJson(json)
              : null,
        };
      }
      return {
        'success': false,
        'message': json['message'] ??
            appTr(
              'Không thể gửi bình luận (Mã lỗi: ${response.statusCode})',
              'Could not post comment (Error code: ${response.statusCode})',
            ),
      };
    } catch (e) {
      if (kDebugMode) print('createComment error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi gửi bình luận: $e',
          'Connection error while posting comment: $e',
        ),
      };
    }
  }

  /// PUT /api/community/posts/{postId}/comments/{commentId}
  /// Cập nhật nội dung bình luận của chính mình
  Future<Map<String, dynamic>> updateComment({
    required String postId,
    required String commentId,
    required String content,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/community/posts/$postId/comments/$commentId',
        body: {'content': content.trim()},
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 200) {
        return {
          'success': true,
          'comment': json.isNotEmpty
              ? CommunityCommentResponseDTO.fromJson(json)
              : null,
        };
      }
      return {
        'success': false,
        'message': json['message'] ??
            appTr(
              'Không thể sửa bình luận (Mã lỗi: ${response.statusCode})',
              'Could not update comment (Error code: ${response.statusCode})',
            ),
      };
    } catch (e) {
      if (kDebugMode) print('updateComment error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi sửa bình luận: $e',
          'Connection error while updating comment: $e',
        ),
      };
    }
  }

  /// DELETE /api/community/posts/{postId}/comments/{commentId}
  /// Xóa bình luận của chính mình
  Future<bool> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    try {
      final response = await _apiClient.delete(
        '/api/community/posts/$postId/comments/$commentId',
      );
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('deleteComment error: $e');
      return false;
    }
  }
}
