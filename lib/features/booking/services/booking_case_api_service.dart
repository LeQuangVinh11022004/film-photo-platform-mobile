import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../models/booking_case_models.dart';

/// Service gọi API Sự cố hư hỏng & Khiếu nại/Tranh chấp đơn đặt
/// (`BookingCasesController` — `/api/booking-cases/*`, `[Authorize(Roles = "PHOTOGRAPHER,PROVIDER")]`).
class BookingCaseApiService {
  static final BookingCaseApiService _instance =
      BookingCaseApiService._internal();
  factory BookingCaseApiService() => _instance;
  BookingCaseApiService._internal();

  final ApiClient _apiClient = ApiClient();

  List<dynamic> _extractList(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map<String, dynamic>) {
      final candidate = decoded['items'] ?? decoded['value'] ?? decoded['data'];
      if (candidate is List) return candidate;
    }
    return const [];
  }

  /// GET /api/booking-cases/damage-reports?status=&page=1&pageSize=20
  Future<List<DamageReportResponseDTO>?> getDamageReports({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null && status.trim().isNotEmpty)
          'status': status.trim().toUpperCase(),
      };
      final query = Uri(queryParameters: params).query;
      final response = await _apiClient.get(
        '/api/booking-cases/damage-reports?$query',
      );
      if (response.statusCode == 200) {
        if (response.body.trim().isEmpty) return const [];
        final decoded = jsonDecode(response.body);
        return _extractList(decoded)
            .whereType<Map<String, dynamic>>()
            .map(DamageReportResponseDTO.fromJson)
            .toList();
      }
      if (kDebugMode) {
        print(
          'getDamageReports failed (${response.statusCode}): ${response.body}',
        );
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getDamageReports error: $e');
      return null;
    }
  }

  /// POST /api/booking-cases/damage-reports
  Future<Map<String, dynamic>> createDamageReport(
    DamageReportCreateRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/booking-cases/damage-reports',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.bookingCases,
          DataSyncTopic.bookings,
        });
        return {
          'success': true,
          'report': DamageReportResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể gửi báo cáo hư hỏng (Mã lỗi: ${response.statusCode}).',
            'Unable to submit damage report (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createDamageReport error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi gửi báo cáo hư hỏng: $e',
          'Connection error while submitting damage report: $e',
        ),
      };
    }
  }

  /// GET /api/booking-cases/disputes?page=1&pageSize=20
  Future<List<DisputeResponseDTO>?> getDisputes({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/booking-cases/disputes?page=$page&pageSize=$pageSize',
      );
      if (response.statusCode == 200) {
        if (response.body.trim().isEmpty) return const [];
        final decoded = jsonDecode(response.body);
        return _extractList(decoded)
            .whereType<Map<String, dynamic>>()
            .map(DisputeResponseDTO.fromJson)
            .toList();
      }
      if (kDebugMode) {
        print('getDisputes failed (${response.statusCode}): ${response.body}');
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('getDisputes error: $e');
      return null;
    }
  }

  /// POST /api/booking-cases/disputes
  Future<Map<String, dynamic>> createDispute(
    DisputeCreateRequestDTO request,
  ) async {
    try {
      final response = await _apiClient.post(
        '/api/booking-cases/disputes',
        body: request.toJson(),
      );
      final json = ApiClient.tryDecodeMap(response);
      if ((response.statusCode == 201 || response.statusCode == 200) &&
          json != null) {
        AppDataSyncService().notifyChanged(const {
          DataSyncTopic.bookingCases,
          DataSyncTopic.bookings,
        });
        return {
          'success': true,
          'dispute': DisputeResponseDTO.fromJson(json),
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': ApiClient.extractErrorMessage(
          response,
          fallback: appTr(
            'Không thể gửi khiếu nại (Mã lỗi: ${response.statusCode}).',
            'Unable to open dispute (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('createDispute error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối khi gửi khiếu nại: $e',
          'Connection error while opening dispute: $e',
        ),
      };
    }
  }
}
