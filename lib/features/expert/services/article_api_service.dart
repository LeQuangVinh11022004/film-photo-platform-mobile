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
import '../models/article_api_models.dart';

/// Service gọi API Bài viết chuyên môn (Technical Articles):
/// - /api/articles (PHOTOGRAPHER, EXPERT, PROVIDER, ADMIN xem bài đã xuất bản)
/// - /api/expert/articles (EXPERT quản lý CRUD, tải ảnh bìa, đổi trạng thái)
class ArticleApiService {
  static final ArticleApiService _instance = ArticleApiService._internal();
  factory ArticleApiService() => _instance;
  ArticleApiService._internal();

  final ApiClient _apiClient = ApiClient();

  /// GET /api/articles?category=&keyword=&expertUserId=&page=1&pageSize=20
  Future<PagedResponseDTO<ArticleResponseDTO>?> getPublishedArticles({
    String? category,
    String? keyword,
    String? expertUserId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'pageSize': '$pageSize',
      };
      if (category != null && category.trim().isNotEmpty) {
        params['category'] = category.trim();
      }
      if (keyword != null && keyword.trim().isNotEmpty) {
        params['keyword'] = keyword.trim();
      }
      if (expertUserId != null && expertUserId.trim().isNotEmpty) {
        params['expertUserId'] = expertUserId.trim();
      }
      final query = Uri(queryParameters: params).query;
      final response = await _apiClient.get('/api/articles?$query');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<ArticleResponseDTO>.fromJson(
          json,
          ArticleResponseDTO.fromJson,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getPublishedArticles error: $e');
      return null;
    }
  }

  /// GET /api/articles/{articleId}
  Future<ArticleResponseDTO?> getPublishedArticleById(String articleId) async {
    try {
      final response = await _apiClient.get('/api/articles/$articleId');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        return ArticleResponseDTO.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getPublishedArticleById error: $e');
      return null;
    }
  }

  /// GET /api/expert/articles?status=&category=&page=1&pageSize=20
  Future<PagedResponseDTO<ArticleResponseDTO>?> getMyExpertArticles({
    String? status,
    String? category,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'pageSize': '$pageSize',
      };
      if (status != null && status.trim().isNotEmpty) {
        params['status'] = status.trim().toUpperCase();
      }
      if (category != null && category.trim().isNotEmpty) {
        params['category'] = category.trim();
      }
      final query = Uri(queryParameters: params).query;
      final response = await _apiClient.get('/api/expert/articles?$query');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<ArticleResponseDTO>.fromJson(
          json,
          ArticleResponseDTO.fromJson,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyExpertArticles error: $e');
      return null;
    }
  }

  /// GET /api/expert/articles/{articleId}
  Future<ArticleResponseDTO?> getMyExpertArticleById(String articleId) async {
    try {
      final response = await _apiClient.get('/api/expert/articles/$articleId');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        return ArticleResponseDTO.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyExpertArticleById error: $e');
      return null;
    }
  }

  /// POST /api/expert/articles/cover-image/upload (multipart field `file`)
  Future<Map<String, dynamic>> uploadCoverImage(XFile file) async {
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
            file.name.trim().isEmpty ? 'article_cover.jpg' : file.name.trim();
        final lower = rawName.toLowerCase();
        if (lower.endsWith('.png')) {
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
            'Ảnh bìa vượt quá giới hạn 10MB.',
            'Cover image exceeds the 10MB limit.',
          ),
        };
      }

      final baseUrl = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/expert/articles/cover-image/upload'),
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

      final streamed = await _apiClient.client
          .send(request)
          .timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      final json = ApiClient.tryDecodeMap(response);

      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null &&
          (json['coverImageUrl']?.toString().trim().isNotEmpty ?? false)) {
        return {
          'success': true,
          'coverImageUrl': json['coverImageUrl'].toString().trim(),
        };
      }

      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tải ảnh bìa bài viết (Mã lỗi: ${response.statusCode}).',
            'Could not upload article cover image (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('uploadCoverImage error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tải ảnh bìa: $e',
          'Connection error while uploading cover image: $e',
        ),
      };
    }
  }

  /// POST /api/expert/articles
  Future<Map<String, dynamic>> createArticle(
    ArticleWriteRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/expert/articles',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.articles,
          DataSyncTopic.community,
        });
        return {
          'success': true,
          'article': ArticleResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tạo bài viết chuyên môn (Mã lỗi: ${response.statusCode}).',
            'Could not create technical article (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createArticle error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tạo bài viết: $e',
          'Connection error while creating article: $e',
        ),
      };
    }
  }

  /// PUT /api/expert/articles/{articleId}
  Future<Map<String, dynamic>> updateArticle({
    required String articleId,
    required ArticleWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/expert/articles/$articleId',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.articles,
          DataSyncTopic.community,
        });
        return {
          'success': true,
          'article': ArticleResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật bài viết (Mã lỗi: ${response.statusCode}).',
            'Could not update article (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateArticle error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật bài viết: $e',
          'Connection error while updating article: $e',
        ),
      };
    }
  }

  /// PATCH /api/expert/articles/{articleId}/status
  Future<Map<String, dynamic>> updateArticleStatus({
    required String articleId,
    required String status, // DRAFT, PUBLISHED, HIDDEN
  }) async {
    try {
      final response = await _apiClient.patch(
        '/api/expert/articles/$articleId/status',
        body: {'status': status.trim().toUpperCase()},
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.articles,
          DataSyncTopic.community,
        });
        return {
          'success': true,
          'article': ArticleResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể đổi trạng thái bài viết (Mã lỗi: ${response.statusCode}).',
            'Could not update article status (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateArticleStatus error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đổi trạng thái bài viết: $e',
          'Connection error while updating article status: $e',
        ),
      };
    }
  }

  /// DELETE /api/expert/articles/{articleId}
  Future<Map<String, dynamic>> deleteArticle(String articleId) async {
    try {
      final response =
          await _apiClient.delete('/api/expert/articles/$articleId');
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.articles,
          DataSyncTopic.community,
        });
        return {'success': true};
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xóa bài viết (Mã lỗi: ${response.statusCode}).',
            'Could not delete article (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('deleteArticle error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa bài viết: $e',
          'Connection error while deleting article: $e',
        ),
      };
    }
  }
}
