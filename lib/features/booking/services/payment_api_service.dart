import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../models/booking_api_models.dart';
import 'booking_api_service.dart';

void _paymentApiLog(String message) {
  if (kDebugMode) {
    debugPrint('[PAYMENT_API] $message');
  }
}

class PaymentConfirmationResult {
  final bool isConfirmed;
  final String status;
  final String message;
  final String? transactionId;

  const PaymentConfirmationResult({
    required this.isConfirmed,
    required this.status,
    required this.message,
    this.transactionId,
  });

  factory PaymentConfirmationResult.fromJson(Map<String, dynamic> json) {
    _paymentApiLog('PaymentConfirmationResult.fromJson raw: $json');
    final rawStatus = (json['status'] ?? '').toString().trim();
    final rawMessage = (json['message'] ?? '').toString().trim();
    final rawTxId = json['transactionId']?.toString().trim();

    final normalizedStatus = rawStatus.toLowerCase();
    final confirmed = normalizedStatus == 'confirmed';

    final res = PaymentConfirmationResult(
      isConfirmed: confirmed,
      status: confirmed
          ? 'Confirmed'
          : (rawStatus.isEmpty ? 'Pending' : rawStatus),
      message: rawMessage.isNotEmpty
          ? rawMessage
          : (confirmed
              ? appTr(
                  'Thanh toán qua VNPay đã được xác nhận thành công!',
                  'VNPay payment has been confirmed successfully!',
                )
              : appTr(
                  'Giao dịch chưa được xác nhận.',
                  'Transaction has not been confirmed yet.',
                )),
      transactionId: (rawTxId != null && rawTxId.isNotEmpty) ? rawTxId : null,
    );
    _paymentApiLog(
      'PaymentConfirmationResult parsed -> isConfirmed=${res.isConfirmed}, '
      'status=${res.status}, message=${res.message}, transactionId=${res.transactionId}',
    );
    return res;
  }
}

class PaymentApiService {
  static final PaymentApiService _instance = PaymentApiService._internal();
  factory PaymentApiService() => _instance;
  PaymentApiService._internal();

  final BookingApiService _bookingApiService = BookingApiService();

  /// Khởi tạo giao dịch đặt cọc qua POST /api/photographer/bookings/{bookingId}/deposit-payment
  Future<Map<String, dynamic>> initiateDepositPayment({
    required String bookingId,
    String paymentMethod = 'VNPAY',
  }) async {
    final normalizedMethod = paymentMethod.trim().toUpperCase();
    _paymentApiLog(
      'initiateDepositPayment start | bookingId=$bookingId | paymentMethod=$normalizedMethod',
    );

    if (normalizedMethod != 'VNPAY') {
      return {
        'success': false,
        'message': appTr(
          'Hiện tại hệ thống chỉ hỗ trợ thanh toán qua VNPAY.',
          'Currently only VNPAY payment is supported.',
        ),
      };
    }

    try {
      final result = await _bookingApiService.payDeposit(
        bookingId: bookingId,
        paymentMethod: normalizedMethod,
      );
      _paymentApiLog('payDeposit raw response: $result');

      if (result['success'] != true) {
        final msg = result['message'] ??
            appTr(
              'Không thể khởi tạo thanh toán',
              'Unable to initiate payment',
            );
        _paymentApiLog('initiateDepositPayment failed: $msg');
        return {
          'success': false,
          'message': msg,
        };
      }

      final DepositPaymentResponseDTO? dto =
          result['data'] as DepositPaymentResponseDTO?;
      final paymentUrl = dto?.paymentUrl?.trim();
      _paymentApiLog(
          'initiateDepositPayment dto=$dto | paymentUrl=$paymentUrl');

      if (paymentUrl == null || paymentUrl.isEmpty) {
        _paymentApiLog(
            'initiateDepositPayment error: paymentUrl is null or empty');
        return {
          'success': false,
          'message': appTr(
            'Backend không trả về paymentUrl hợp lệ.',
            'Backend did not return a valid payment URL.',
          ),
          'data': dto,
        };
      }

      return {
        'success': true,
        'paymentUrl': paymentUrl,
        'data': dto,
      };
    } catch (e, stackTrace) {
      _paymentApiLog('initiateDepositPayment exception: $e\n$stackTrace');
      return {
        'success': false,
        'message': appTr(
          'Lỗi khi khởi tạo thanh toán: $e',
          'Error initiating payment: $e',
        ),
      };
    }
  }

  /// Kiểm tra trạng thái giao dịch do backend xác thực; VNPay gửi IPN riêng.
  Future<PaymentConfirmationResult?> verifyReturnEndpoint(Uri returnUri) async {
    _paymentApiLog('verifyReturnEndpoint start: $returnUri');
    try {
      final backend = Uri.parse(ApiClient().baseUrl);
      if ((!returnUri.isScheme('https') && !returnUri.isScheme('http')) ||
          returnUri.origin != backend.origin ||
          returnUri.path != '/api/payments/vnpay/return' ||
          returnUri.query.isEmpty) {
        _paymentApiLog('Invalid VNPay return URI.');
        return null;
      }

      final response = await ApiClient().get(
        '/api/payments/vnpay/return?${returnUri.query}',
      );
      _paymentApiLog(
        'verifyReturnEndpoint response | statusCode=${response.statusCode} | '
        'body=${response.body}',
      );
      if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return PaymentConfirmationResult.fromJson(decoded);
        }
      }
    } catch (e, stackTrace) {
      _paymentApiLog('verifyReturnEndpoint error: $e\n$stackTrace');
    }
    return null;
  }

  /// Kiểm tra lại trạng thái booking từ GET /api/photographer/bookings/{bookingId}
  Future<BookingResponseDTO?> refreshBookingStatus(String bookingId) async {
    _paymentApiLog('refreshBookingStatus start | bookingId=$bookingId');
    try {
      final dto = await _bookingApiService.getBookingDetail(bookingId);
      _paymentApiLog(
        'refreshBookingStatus result | bookingId=${dto?.bookingId} | status=${dto?.status} | '
        'depositStatus=${dto?.depositStatus}',
      );
      return dto;
    } catch (e, stackTrace) {
      _paymentApiLog('refreshBookingStatus error: $e\n$stackTrace');
      rethrow;
    }
  }

  /// Khởi tạo giao dịch mua Gói Dịch Vụ qua POST /api/photographer/service-packages/{packageId}/purchase
  Future<Map<String, dynamic>> initiatePackagePurchasePayment({
    required String packageId,
  }) async {
    _paymentApiLog(
        'initiatePackagePurchasePayment start | packageId=$packageId');
    try {
      final result = await _bookingApiService.purchaseServicePackage(packageId);
      _paymentApiLog('purchaseServicePackage raw response: $result');

      if (result['success'] != true) {
        final msg = result['message'] ??
            appTr(
              'Không thể khởi tạo thanh toán gói dịch vụ.',
              'Unable to initiate service package payment.',
            );
        return {
          'success': false,
          'message': msg,
        };
      }

      final PackagePurchasePaymentResponseDTO? dto =
          result['data'] as PackagePurchasePaymentResponseDTO?;
      final paymentUrl = dto?.paymentUrl.trim();

      if (paymentUrl == null || paymentUrl.isEmpty) {
        return {
          'success': false,
          'message': appTr(
            'Backend không trả về paymentUrl hợp lệ cho gói dịch vụ.',
            'Backend did not return a valid payment URL for the service package.',
          ),
          'data': dto,
        };
      }

      return {
        'success': true,
        'paymentUrl': paymentUrl,
        'data': dto,
      };
    } catch (e, stackTrace) {
      _paymentApiLog(
          'initiatePackagePurchasePayment exception: $e\n$stackTrace');
      return {
        'success': false,
        'message': appTr(
          'Lỗi khi khởi tạo mua gói dịch vụ: $e',
          'Error initiating service package purchase: $e',
        ),
      };
    }
  }

  /// Kiểm tra lại trạng thái gói đăng ký sau khi thanh toán VNPay
  Future<PhotographerPackageSubscriptionResponseDTO?>
      refreshPackageSubscriptionStatus(String purchaseOrderId) async {
    _paymentApiLog(
        'refreshPackageSubscriptionStatus start | purchaseOrderId=$purchaseOrderId');
    if (purchaseOrderId.trim().isEmpty) return null;
    try {
      final subs = await _bookingApiService.getPackageSubscriptions();
      for (final sub in subs) {
        if (sub.purchaseOrderId.toLowerCase() == purchaseOrderId.toLowerCase() &&
            sub.status.toUpperCase() == 'ACTIVE') {
          return sub;
        }
      }
      return null;
    } catch (e, stackTrace) {
      _paymentApiLog('refreshPackageSubscriptionStatus error: $e\n$stackTrace');
      return null;
    }
  }

  /// GET /api/photographer/payments?status=&transactionType=&bookingId=&page=1&pageSize=20
  /// Lấy lịch sử thanh toán (đặt cọc, mua gói, hoàn tiền...) của Photographer hiện tại
  Future<PagedResponseDTO<PhotographerPaymentHistoryResponseDTO>?>
      getMyPayments({
    String? status,
    String? transactionType,
    String? bookingId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': page.toString(),
        'pageSize': pageSize.toString(),
      };
      if (status != null && status.trim().isNotEmpty) {
        params['status'] = status.trim().toUpperCase();
      }
      if (transactionType != null && transactionType.trim().isNotEmpty) {
        params['transactionType'] = transactionType.trim().toUpperCase();
      }
      if (bookingId != null && bookingId.trim().isNotEmpty) {
        params['bookingId'] = bookingId.trim();
      }
      final queryString = Uri(queryParameters: params).query;
      final response = await ApiClient().get(
        '/api/photographer/payments?$queryString',
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return PagedResponseDTO<PhotographerPaymentHistoryResponseDTO>.fromJson(
          json,
          PhotographerPaymentHistoryResponseDTO.fromJson,
        );
      }
      _paymentApiLog(
        'getMyPayments failed (${response.statusCode}): ${response.body}',
      );
      return null;
    } catch (e, stackTrace) {
      _paymentApiLog('getMyPayments error: $e\n$stackTrace');
      return null;
    }
  }
}
