import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../models/booking_api_models.dart';
import '../models/review_api_models.dart';

class ReviewApiService {
  static final ReviewApiService _instance = ReviewApiService._internal();
  factory ReviewApiService() => _instance;
  ReviewApiService._internal();

  final ApiClient _apiClient = ApiClient();

  /// GET /api/photographer/studios/{studioId}/reviews
  /// Lấy danh sách đánh giá của một Studio (dành cho PHOTOGRAPHER)
  Future<SpaceReviewPageResponseDTO?> getStudioReviews({
    required String studioId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/studios/$studioId/reviews?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return SpaceReviewPageResponseDTO.fromJson(json);
      }
      if (kDebugMode) {
        print(
          'getStudioReviews failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getStudioReviews error: $e');
      return null;
    }
  }

  /// GET /api/photographer/darkrooms/{darkroomId}/reviews
  /// Lấy danh sách đánh giá của một Phòng tối (dành cho PHOTOGRAPHER)
  Future<SpaceReviewPageResponseDTO?> getDarkroomReviews({
    required String darkroomId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/darkrooms/$darkroomId/reviews?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return SpaceReviewPageResponseDTO.fromJson(json);
      }
      if (kDebugMode) {
        print(
          'getDarkroomReviews failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getDarkroomReviews error: $e');
      return null;
    }
  }

  /// Helper tự động chọn Studio hoặc Darkroom review endpoint
  Future<SpaceReviewPageResponseDTO?> getSpaceReviews({
    required String spaceType,
    required String spaceId,
    int page = 1,
    int pageSize = 20,
  }) {
    if (spaceType.trim().toUpperCase() == 'DARKROOM') {
      return getDarkroomReviews(
        darkroomId: spaceId,
        page: page,
        pageSize: pageSize,
      );
    }
    return getStudioReviews(
      studioId: spaceId,
      page: page,
      pageSize: pageSize,
    );
  }

  /// POST /api/photographer/bookings/{bookingId}/review
  /// Gửi đánh giá sau khi đơn đã thanh toán và kết thúc.
  Future<Map<String, dynamic>> createBookingReview({
    required String bookingId,
    required SpaceReviewWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/bookings/$bookingId/review',
        body: request.toJson(),
      );

      Map<String, dynamic> json = {};
      if (response.body.isNotEmpty) {
        try {
          json = jsonDecode(response.body) as Map<String, dynamic>;
        } catch (_) {}
      }

      if (response.statusCode == 201 || response.statusCode == 200) {
        if (json['reviewId'] == null || json['reviewId'].toString().isEmpty) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ không trả về thông tin đánh giá hợp lệ.',
              'Server did not return valid review information.',
            ),
          };
        }
        final created = SpaceReviewResponseDTO.fromJson(json);
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.reviews,
          DataSyncTopic.spaces,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'review': created,
        };
      }

      String message = json['message']?.toString() ??
          appTr(
            'Không thể gửi đánh giá (Mã lỗi: ${response.statusCode})',
            'Unable to submit review (Error code: ${response.statusCode})',
          );

      if (response.statusCode == 409) {
        final rawMsg = message.toLowerCase();
        if (rawMsg.contains('already has a review')) {
          message = appTr(
            'Đơn đặt chỗ này đã được đánh giá trước đó.',
            'This booking has already been reviewed.',
          );
        } else if (rawMsg.contains('only after a paid booking has ended')) {
          message = appTr(
            'Chỉ có thể gửi đánh giá sau khi đơn đặt chỗ đã thanh toán và kết thúc khung giờ thuê.',
            'Reviews can only be submitted after a paid booking has ended.',
          );
        } else if (rawMsg.contains('not part of this booking')) {
          message = appTr(
            'Không gian đã chọn không thuộc đơn đặt chỗ này.',
            'The selected space is not part of this booking.',
          );
        }
      } else if (response.statusCode == 404) {
        message = appTr(
          'Không tìm thấy đơn đặt chỗ hoặc không gian cần đánh giá.',
          'Booking or space to review not found.',
        );
      } else if (response.statusCode == 401) {
        message = appTr(
          'Vui lòng đăng nhập bằng tài khoản Photographer để đánh giá.',
          'Please sign in with a Photographer account to leave a review.',
        );
      }

      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': message,
      };
    } catch (e) {
      if (kDebugMode) print('createBookingReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi gửi đánh giá: $e',
          'Connection error while submitting review: $e',
        ),
      };
    }
  }

  /// GET /api/photographer/reviews?page=1&pageSize=20
  /// Lấy toàn bộ lịch sử đánh giá của Photographer hiện tại
  Future<PagedResponseDTO<SpaceReviewResponseDTO>?> getMyReviews({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/reviews?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<SpaceReviewResponseDTO>.fromJson(
          json,
          SpaceReviewResponseDTO.fromJson,
        );
      }
      if (kDebugMode) {
        print('getMyReviews failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyReviews error: $e');
      return null;
    }
  }

  /// PUT /api/photographer/reviews/{reviewId}
  /// Cập nhật đánh giá của Photographer hiện tại
  Future<Map<String, dynamic>> updateMyReview({
    required String reviewId,
    required PhotographerReviewUpdateRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/photographer/reviews/$reviewId',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        final updated = SpaceReviewResponseDTO.fromJson(json);
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.reviews,
          DataSyncTopic.spaces,
          DataSyncTopic.profile,
        });
        return {
          'success': true,
          'review': updated,
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật đánh giá (Mã lỗi: ${response.statusCode}).',
            'Unable to update review (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateMyReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật đánh giá: $e',
          'Connection error while updating review: $e',
        ),
      };
    }
  }

  /// DELETE /api/photographer/reviews/{reviewId}
  /// Xóa đánh giá của Photographer hiện tại
  Future<Map<String, dynamic>> deleteMyReview(String reviewId) async {
    try {
      final response = await _apiClient.delete(
        '/api/photographer/reviews/$reviewId',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.reviews,
          DataSyncTopic.spaces,
          DataSyncTopic.profile,
        });
        return {'success': true};
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xóa đánh giá (Mã lỗi: ${response.statusCode}).',
            'Unable to delete review (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('deleteMyReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa đánh giá: $e',
          'Connection error while deleting review: $e',
        ),
      };
    }
  }

  // ==================== EXPERT EQUIPMENT REVIEWS ====================

  /// GET /api/expert/equipment-reviews?page=1&pageSize=20
  Future<PagedResponseDTO<ExpertEquipmentReviewResponseDTO>?>
      getMyExpertEquipmentReviews({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/expert/equipment-reviews?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<ExpertEquipmentReviewResponseDTO>.fromJson(
          json,
          ExpertEquipmentReviewResponseDTO.fromJson,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyExpertEquipmentReviews error: $e');
      return null;
    }
  }

  /// GET /api/expert/equipment-reviews/units/{equipmentUnitId}?expertOnly=&page=1&pageSize=20
  /// Cho phép PHOTOGRAPHER, EXPERT, PROVIDER, ADMIN xem đánh giá thiết bị.
  Future<EquipmentUnitReviewPageResponseDTO?> getEquipmentUnitReviews({
    required String equipmentUnitId,
    bool? expertOnly,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'pageSize': '$pageSize',
        if (expertOnly != null) 'expertOnly': '$expertOnly',
      };
      final query = Uri(queryParameters: params).query;
      final response = await _apiClient.get(
        '/api/expert/equipment-reviews/units/$equipmentUnitId?$query',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return EquipmentUnitReviewPageResponseDTO.fromJson(json);
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getEquipmentUnitReviews error: $e');
      return null;
    }
  }

  /// POST /api/expert/equipment-reviews
  Future<Map<String, dynamic>> createExpertEquipmentReview(
    ExpertEquipmentReviewWriteRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/expert/equipment-reviews',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.reviews});
        return {
          'success': true,
          'review': ExpertEquipmentReviewResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể tạo đánh giá thiết bị (Mã lỗi: ${response.statusCode}).',
            'Unable to create equipment review (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createExpertEquipmentReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi gửi đánh giá thiết bị: $e',
          'Connection error while submitting equipment review: $e',
        ),
      };
    }
  }

  /// PUT /api/expert/equipment-reviews/{reviewId}
  Future<Map<String, dynamic>> updateExpertEquipmentReview({
    required String reviewId,
    required ExpertEquipmentReviewUpdateRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/expert/equipment-reviews/$reviewId',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if (response.statusCode == 200 && json != null) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.reviews});
        return {
          'success': true,
          'review': ExpertEquipmentReviewResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể cập nhật đánh giá thiết bị (Mã lỗi: ${response.statusCode}).',
            'Unable to update equipment review (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateExpertEquipmentReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật đánh giá thiết bị: $e',
          'Connection error while updating equipment review: $e',
        ),
      };
    }
  }

  /// DELETE /api/expert/equipment-reviews/{reviewId}
  Future<Map<String, dynamic>> deleteExpertEquipmentReview(
    String reviewId,
  ) async {
    try {
      final response = await _apiClient.delete(
        '/api/expert/equipment-reviews/$reviewId',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.reviews});
        return {'success': true};
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể xóa đánh giá thiết bị (Mã lỗi: ${response.statusCode}).',
            'Unable to delete equipment review (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('deleteExpertEquipmentReview error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi xóa đánh giá thiết bị: $e',
          'Connection error while deleting equipment review: $e',
        ),
      };
    }
  }
}
