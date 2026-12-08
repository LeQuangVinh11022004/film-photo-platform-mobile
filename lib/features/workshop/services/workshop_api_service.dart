import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../booking/models/booking_api_models.dart';
import '../models/workshop_api_models.dart';

/// Service gọi toàn bộ API Workshop cho cả 2 role:
/// - EXPERT: /api/expert/workshops (CRUD, đổi trạng thái, xem danh sách đăng ký)
/// - PHOTOGRAPHER: /api/photographer/workshops (xem workshop sắp tới, đăng ký, hủy đăng ký, xem lịch đã đăng ký)
class WorkshopApiService {
  static final WorkshopApiService _instance = WorkshopApiService._internal();
  factory WorkshopApiService() => _instance;
  WorkshopApiService._internal();

  final ApiClient _apiClient = ApiClient();

  String _extractError(String body, int statusCode, String fallback) {
    if (body.isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final msg = decoded['message'] ?? decoded['detail'] ?? decoded['title'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
      } catch (_) {}
    }
    return appTr(
      '$fallback (Mã lỗi: $statusCode)',
      '$fallback (Error code: $statusCode)',
    );
  }

  // ==================== EXPERT ENDPOINTS ====================

  /// GET /api/expert/workshops
  Future<PagedResponseDTO<WorkshopResponseDTO>?> getExpertWorkshops({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      String query = '?page=$page&pageSize=$pageSize';
      if (status != null && status.trim().isNotEmpty) {
        query += '&status=${Uri.encodeQueryComponent(status.trim())}';
      }
      final response = await _apiClient.get('/api/expert/workshops$query');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<WorkshopResponseDTO>.fromJson(
          json,
          (item) => WorkshopResponseDTO.fromJson(item),
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getExpertWorkshops error: $e');
      return null;
    }
  }

  /// GET /api/expert/workshops/{workshopId}
  Future<WorkshopResponseDTO?> getExpertWorkshopById(String workshopId) async {
    try {
      final response = await _apiClient.get('/api/expert/workshops/$workshopId');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        return WorkshopResponseDTO.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getExpertWorkshopById error: $e');
      return null;
    }
  }

  /// POST /api/expert/workshops
  Future<Map<String, dynamic>> createWorkshop(
    WorkshopWriteRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/expert/workshops',
        body: request.toJson(),
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        return {
          'success': true,
          'workshop': WorkshopResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': _extractError(
          response.body,
          response.statusCode,
          appTr('Không thể tạo workshop', 'Could not create workshop'),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createWorkshop error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi tạo workshop: $e',
          'Connection error while creating workshop: $e',
        ),
      };
    }
  }

  /// PUT /api/expert/workshops/{workshopId}
  Future<Map<String, dynamic>> updateWorkshop({
    required String workshopId,
    required WorkshopWriteRequestDTO request,
  }) async {
    try {
      final response = await _apiClient.put(
        '/api/expert/workshops/$workshopId',
        body: request.toJson(),
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        return {
          'success': true,
          'workshop': WorkshopResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': _extractError(
          response.body,
          response.statusCode,
          appTr('Không thể cập nhật workshop', 'Could not update workshop'),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateWorkshop error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi cập nhật workshop: $e',
          'Connection error while updating workshop: $e',
        ),
      };
    }
  }

  /// PATCH /api/expert/workshops/{workshopId}/status
  Future<Map<String, dynamic>> updateWorkshopStatus({
    required String workshopId,
    required String status, // SCHEDULED, CANCELLED, COMPLETED
  }) async {
    try {
      final response = await _apiClient.patch(
        '/api/expert/workshops/$workshopId/status',
        body: {'status': status.trim().toUpperCase()},
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        return {
          'success': true,
          'workshop': WorkshopResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'message': _extractError(
          response.body,
          response.statusCode,
          appTr(
            'Không thể đổi trạng thái workshop',
            'Could not update workshop status',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('updateWorkshopStatus error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đổi trạng thái workshop: $e',
          'Connection error while updating workshop status: $e',
        ),
      };
    }
  }

  /// GET /api/expert/workshops/{workshopId}/registrations
  Future<List<WorkshopRegistrationResponseDTO>?> getWorkshopRegistrations(
    String workshopId,
  ) async {
    try {
      final response = await _apiClient.get(
        '/api/expert/workshops/$workshopId/registrations',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(WorkshopRegistrationResponseDTO.fromJson)
              .toList();
        }
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getWorkshopRegistrations error: $e');
      return null;
    }
  }

  // ==================== PHOTOGRAPHER ENDPOINTS ====================

  /// GET /api/photographer/workshops
  Future<PagedResponseDTO<WorkshopResponseDTO>?> getUpcomingWorkshops({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/workshops?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<WorkshopResponseDTO>.fromJson(
          json,
          (item) => WorkshopResponseDTO.fromJson(item),
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getUpcomingWorkshops error: $e');
      return null;
    }
  }

  /// GET /api/photographer/workshops/mine
  Future<PagedResponseDTO<WorkshopRegistrationResponseDTO>?>
      getMyWorkshopRegistrations({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/photographer/workshops/mine?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<WorkshopRegistrationResponseDTO>.fromJson(
          json,
          (item) => WorkshopRegistrationResponseDTO.fromJson(item),
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getMyWorkshopRegistrations error: $e');
      return null;
    }
  }

  /// GET /api/photographer/workshops/{workshopId}
  Future<WorkshopResponseDTO?> getPhotographerWorkshopById(
    String workshopId,
  ) async {
    try {
      final response =
          await _apiClient.get('/api/photographer/workshops/$workshopId');
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        return WorkshopResponseDTO.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getPhotographerWorkshopById error: $e');
      return null;
    }
  }

  /// POST /api/photographer/workshops/{workshopId}/registrations
  Future<Map<String, dynamic>> registerWorkshop(String workshopId) async {
    try {
      final response = await _apiClient.post(
        '/api/photographer/workshops/$workshopId/registrations',
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        return {'success': true, 'status': 'REGISTERED'};
      }
      return {
        'success': false,
        'message': _extractError(
          response.body,
          response.statusCode,
          appTr('Không thể đăng ký workshop', 'Could not register for workshop'),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('registerWorkshop error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi đăng ký workshop: $e',
          'Connection error while registering for workshop: $e',
        ),
      };
    }
  }

  /// DELETE /api/photographer/workshops/{workshopId}/registrations
  Future<Map<String, dynamic>> cancelWorkshopRegistration(
    String workshopId,
  ) async {
    try {
      final response = await _apiClient.delete(
        '/api/photographer/workshops/$workshopId/registrations',
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        return {'success': true};
      }
      return {
        'success': false,
        'message': _extractError(
          response.body,
          response.statusCode,
          appTr(
            'Không thể hủy đăng ký workshop',
            'Could not cancel workshop registration',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('cancelWorkshopRegistration error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi hủy đăng ký workshop: $e',
          'Connection error while cancelling workshop registration: $e',
        ),
      };
    }
  }
}
