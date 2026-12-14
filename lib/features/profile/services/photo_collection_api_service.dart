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
import '../models/photo_collection.dart';

class PhotoCollectionApiService {
  static final PhotoCollectionApiService _instance =
      PhotoCollectionApiService._internal();
  factory PhotoCollectionApiService() => _instance;
  PhotoCollectionApiService._internal();

  final ApiClient _apiClient = ApiClient();

  /// GET /api/photographer/photo-collections?page=1&pageSize=20
  Future<PagedResponseDTO<PhotoCollectionResponseDTO>?> getMyCollections({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/photo-collections?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<PhotoCollectionResponseDTO>.fromJson(
          json,
          PhotoCollectionResponseDTO.fromJson,
        );
      }
      if (kDebugMode) {
        print(
          'getMyCollections failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyCollections error: $e');
      return null;
    }
  }

  /// GET /api/photographer/photo-collections/{collectionId}
  Future<PhotoCollectionDetailResponseDTO?> getCollectionDetail(
    String collectionId,
  ) async {
    final id = collectionId.trim();
    if (id.isEmpty) return null;
    try {
      final response = await _apiClient.get(
        '/api/photographer/photo-collections/$id',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PhotoCollectionDetailResponseDTO.fromJson(json);
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getCollectionDetail error: $e');
      return null;
    }
  }

  /// POST /api/photographer/photo-collections
  Future<Map<String, dynamic>> createCollection(
    PhotoCollectionWriteRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/photo-collections',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {
          'success': true,
          'collection': PhotoCollectionResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tạo album mới (Mã lỗi: ${response.statusCode}).',
            'Unable to create album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createCollection error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tạo album: $e',
          'Connection error while creating album: $e',
        ),
      };
    }
  }

  /// PUT /api/photographer/photo-collections/{collectionId}
  Future<Map<String, dynamic>> updateCollection({
    required String collectionId,
    required PhotoCollectionWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/photo-collections/${collectionId.trim()}',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {
          'success': true,
          'collection': PhotoCollectionDetailResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật album (Mã lỗi: ${response.statusCode}).',
            'Unable to update album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateCollection error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật album: $e',
          'Connection error while updating album: $e',
        ),
      };
    }
  }

  /// DELETE /api/photographer/photo-collections/{collectionId}
  Future<Map<String, dynamic>> deleteCollection(String collectionId) async {
    try {
      final response = await _apiClient.delete(
        '/api/photographer/photo-collections/${collectionId.trim()}',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {'success': true};
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xóa album (Mã lỗi: ${response.statusCode}).',
            'Unable to delete album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('deleteCollection error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa album: $e',
          'Connection error while deleting album: $e',
        ),
      };
    }
  }

  /// POST /api/photographer/photo-collections/{collectionId}/photos
  Future<Map<String, dynamic>> addPhoto({
    required String collectionId,
    required PhotoAddRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/photo-collections/${collectionId.trim()}/photos',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {
          'success': true,
          'photo': PhotoResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể thêm ảnh vào album (Mã lỗi: ${response.statusCode}).',
            'Unable to add photo to album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('addPhoto error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi thêm ảnh: $e',
          'Connection error while adding photo: $e',
        ),
      };
    }
  }

  /// POST /api/photographer/photo-collections/{collectionId}/photos/upload (multipart/form-data)
  Future<Map<String, dynamic>> uploadPhoto({
    required String collectionId,
    required XFile file,
    String? title,
    String? description,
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
            file.name.trim().isEmpty ? 'film_photo.jpg' : file.name.trim();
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
            'Ảnh vượt quá giới hạn 10MB. Vui lòng chọn ảnh nhỏ hơn.',
            'Photo exceeds the 10MB limit. Please choose a smaller image.',
          ),
        };
      }

      final baseUrl = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(
          '$baseUrl/api/photographer/photo-collections/${collectionId.trim()}/photos/upload',
        ),
      )..files.add(
          http.MultipartFile.fromBytes(
            'file',
            uploadBytes,
            filename: uploadFilename,
            contentType: uploadMediaType,
          ),
        );

      if (title != null && title.trim().isNotEmpty) {
        request.fields['title'] = title.trim();
      }
      if (description != null && description.trim().isNotEmpty) {
        request.fields['description'] = description.trim();
      }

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
          json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {
          'success': true,
          'photo': PhotoResponseDTO.fromJson(json),
        };
      }

      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tải ảnh lên album (Mã lỗi: ${response.statusCode}).',
            'Unable to upload photo to album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('uploadPhoto error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tải ảnh lên album: $e',
          'Connection error while uploading photo: $e',
        ),
      };
    }
  }

  /// PUT /api/photographer/photo-collections/{collectionId}/photos/{photoId}
  Future<Map<String, dynamic>> updatePhoto({
    required String collectionId,
    required String photoId,
    required PhotoUpdateRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/photo-collections/${collectionId.trim()}/photos/${photoId.trim()}',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {
          'success': true,
          'photo': PhotoResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật thông tin ảnh (Mã lỗi: ${response.statusCode}).',
            'Unable to update photo details (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updatePhoto error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật ảnh: $e',
          'Connection error while updating photo: $e',
        ),
      };
    }
  }

  /// DELETE /api/photographer/photo-collections/{collectionId}/photos/{photoId}
  Future<Map<String, dynamic>> deletePhoto({
    required String collectionId,
    required String photoId,
  }) async {
    try {
      final response = await _apiClient.delete(
        '/api/photographer/photo-collections/${collectionId.trim()}/photos/${photoId.trim()}',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        return {'success': true};
      }
      return {
        'success': false,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xóa ảnh khỏi album (Mã lỗi: ${response.statusCode}).',
            'Unable to delete photo from album (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('deletePhoto error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa ảnh: $e',
          'Connection error while deleting photo: $e',
        ),
      };
    }
  }
}
