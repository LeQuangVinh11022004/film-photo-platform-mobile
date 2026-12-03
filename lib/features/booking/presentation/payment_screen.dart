import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../services/booking_api_service.dart';
import '../services/payment_api_service.dart';
import '../widgets/payment_method_card.dart';
import '../widgets/payment_order_summary_card.dart';
import '../widgets/payment_success_dialog.dart';
import '../widgets/payment_webview_page.dart';

void _paymentLog(String message) {
  if (kDebugMode) {
    debugPrint('[PAYMENT_DEBUG] $message');
  }
}

class PaymentScreen extends StatefulWidget {
  final String? bookingId;
  final String? packageId;
  final String? customItemName;
  final BookingItem? item;
  final double? totalAmount;
  final DateTime? bookingDate;
  final String? timeSlot;
  final String? depositDueAt;
  final BookingCreateRequestDTO? bookingRequest;
  final BookingApiService? bookingApiService;
  final PaymentApiService? paymentApiService;

  /// Mặc định mở trong WebView nội bộ để bắt kết quả và tự đóng về app.
  final bool openInAppWebView;

  const PaymentScreen({
    super.key,
    this.bookingId,
    this.packageId,
    this.customItemName,
    this.item,
    this.totalAmount,
    this.bookingDate,
    this.timeSlot,
    this.depositDueAt,
    this.bookingRequest,
    this.bookingApiService,
    this.paymentApiService,
    this.openInAppWebView = true,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  // Hiện tại Backend chỉ hỗ trợ VNPAY (index 0)
  int _selectedPaymentMethod = 0;
  bool _isProcessing = false;
  bool _awaitingExternalReturn = false;
  bool _hasHandledConfirmation = false;
  bool _isCreatingBooking = false;
  bool _bookingCreationUncertain = false;
  String? _bookingCreationError;

  String? _transactionId;
  String? _purchaseOrderId;
  String? _confirmationMessage;

  late double _amount;
  String? _depositDueAt;
  String get _itemName =>
      widget.customItemName ??
      widget.item?.name ??
      appTr('Đơn đặt chỗ không gian nhiếp ảnh', 'Photography space booking');
  late String _bookingId;
  late final String _packageId;
  late final bool _isPackagePurchase;
  late final String _timeSlot;
  late final String _dateString;

  late final PaymentApiService _paymentService;
  late final BookingApiService _bookingService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _paymentService = widget.paymentApiService ?? PaymentApiService();
    _bookingService = widget.bookingApiService ?? BookingApiService();

    _amount = widget.totalAmount ?? 0.0;
    _bookingId = widget.bookingId ?? '';
    _depositDueAt = widget.depositDueAt;
    _packageId = widget.packageId ?? '';
    _isPackagePurchase = _packageId.isNotEmpty && _bookingId.isEmpty;
    _timeSlot =
        widget.timeSlot ?? appTr('Theo lịch đã chọn', 'Selected schedule');
    _dateString = widget.bookingDate != null
        ? DateFormat('dd/MM/yyyy').format(widget.bookingDate!)
        : DateFormat('dd/MM/yyyy')
            .format(TimezoneUtils.vietnamNow().add(const Duration(days: 1)));

    _paymentLog(
      'PaymentScreen.initState | bookingId=$_bookingId | packageId=$_packageId | '
      'isPackagePurchase=$_isPackagePurchase | amount=$_amount | '
      'itemName=$_itemName | date=$_dateString | timeSlot=$_timeSlot | '
      'openInAppWebView=${widget.openInAppWebView}',
    );
  }

  @override
  void dispose() {
    _paymentLog('PaymentScreen.dispose | bookingId=$_bookingId');
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _paymentLog(
      'didChangeAppLifecycleState | state=$state | '
      'awaitingExternalReturn=$_awaitingExternalReturn | '
      'hasHandledConfirmation=$_hasHandledConfirmation',
    );
    if (state == AppLifecycleState.resumed &&
        _awaitingExternalReturn &&
        !_hasHandledConfirmation) {
      _handleResumeFromExternalBrowser();
    }
  }

  String? _resolveBackendPaymentMethod(int index) {
    switch (index) {
      case 0:
        return 'VNPAY';
      default:
        return null;
    }
  }

  Future<void> _handlePayment() async {
    _paymentLog('Start Of Payment Process=============================');
    if (_hasHandledConfirmation || _isProcessing) return;

    if (_bookingCreationUncertain) {
      _showErrorToast(
        context.tr(
          'Không xác định được kết quả tạo đơn. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
          'The booking result is unknown. Please check your bookings before trying again.',
        ),
      );
      return;
    }

    if (!_isPackagePurchase &&
        _bookingId.isEmpty &&
        widget.bookingRequest == null) {
      _paymentLog('_handlePayment error: _bookingId and _packageId are empty');
      _showErrorToast(
        context.tr(
          'Thiếu mã booking hoặc mã gói dịch vụ hợp lệ để thực hiện thanh toán.',
          'Missing a valid booking ID or package ID to proceed with payment.',
        ),
      );
      return;
    }

    if (widget.bookingRequest != null &&
        _bookingId.isNotEmpty &&
        _amount <= 0) {
      _showErrorToast(context.tr(
        'Tiền đặt cọc không hợp lệ. Vui lòng kiểm tra đơn trong Lịch đặt.',
        'The deposit amount is invalid. Please check the booking in Schedule.',
      ));
      return;
    }

    final methodCode = _resolveBackendPaymentMethod(_selectedPaymentMethod);
    if (methodCode == null) {
      _showErrorToast(
        context.tr(
          'Hiện tại chỉ hỗ trợ thanh toán qua VNPay.',
          'Currently only VNPay payment is supported.',
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      if (!_isPackagePurchase && _bookingId.isEmpty) {
        setState(() {
          _isCreatingBooking = true;
          _bookingCreationError = null;
        });
        final result = await _bookingService.createBooking(
          widget.bookingRequest!,
        );
        if (!mounted) return;
        setState(() => _isCreatingBooking = false);
        if (result['success'] != true) {
          final uncertain = result['outcomeUnknown'] == true;
          final message = uncertain
                ? context.tr(
                    'Không xác định được kết quả tạo đơn. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
                    'The booking result is unknown. Please check your bookings before trying again.',
                  )
                : (result['message']?.toString() ??
                    context.tr(
                      'Không thể tạo đơn đặt chỗ.',
                      'Unable to create booking.',
                    ));
          setState(() {
            _isProcessing = false;
            _bookingCreationUncertain = uncertain;
            _bookingCreationError = message;
          });
          _showErrorToast(message);
          return;
        }
        final booking = result['booking'];
        if (booking is! BookingResponseDTO ||
            booking.bookingId.trim().isEmpty) {
          setState(() {
            _isProcessing = false;
            _bookingCreationUncertain = true;
            _bookingCreationError = context.tr(
              'Máy chủ không trả về mã đơn hợp lệ. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
              'The server did not return a valid booking ID. Please check your bookings before trying again.',
            );
          });
          _showErrorToast(
            context.tr(
              'Máy chủ không trả về mã đơn hợp lệ. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
              'The server did not return a valid booking ID. Please check your bookings before trying again.',
            ),
          );
          return;
        }
        final oldAmount = _amount;
        setState(() {
          _bookingId = booking.bookingId;
          _depositDueAt = booking.depositDueAt;
          _amount = booking.depositAmount;
        });
        if (_amount <= 0) {
          setState(() => _isProcessing = false);
          _showErrorToast(
            context.tr(
              'Tiền đặt cọc không hợp lệ. Vui lòng kiểm tra đơn trong Lịch đặt.',
              'The deposit amount is invalid. Please check the booking in Schedule.',
            ),
          );
          return;
        }
        if ((oldAmount - _amount).abs() >= 0.01) {
          setState(() => _isProcessing = false);
          _showErrorToast(
            context.tr(
              'Tiền đặt cọc đã thay đổi. Vui lòng kiểm tra số tiền mới trước khi thanh toán.',
              'The deposit has changed. Please review the updated amount before paying.',
            ),
          );
          return;
        }
      }
      final Map<String, dynamic> initResult;
      if (_isPackagePurchase) {
        initResult = await _paymentService.initiatePackagePurchasePayment(
          packageId: _packageId,
        );
        _paymentLog('initiatePackagePurchasePayment result: $initResult');
      } else {
        initResult = await _paymentService.initiateDepositPayment(
          bookingId: _bookingId,
          paymentMethod: methodCode,
        );
        _paymentLog('initiateDepositPayment result: $initResult');
      }

      if (!mounted) return;

      if (initResult['success'] != true) {
        setState(() => _isProcessing = false);
        final errMsg = initResult['message'] ??
            context.tr(
              'Khởi tạo thanh toán thất bại.',
              'Failed to initiate payment.',
            );
        _showErrorToast(errMsg);
        return;
      }

      if (_isPackagePurchase) {
        final data = initResult['data'] as PackagePurchasePaymentResponseDTO?;
        if (data == null || data.orderId.isEmpty) {
          setState(() => _isProcessing = false);
          _showErrorToast(
            context.tr(
              'Backend không trả về mã đơn mua gói hợp lệ.',
              'Backend did not return a valid package order ID.',
            ),
          );
          return;
        }
        _purchaseOrderId = data.orderId;
      }

      final String paymentUrl = initResult['paymentUrl'] as String;
      final uri = Uri.tryParse(paymentUrl);

      if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
        setState(() => _isProcessing = false);
        _showErrorToast(
          context.tr(
            'URL thanh toán từ Backend không hợp lệ: $paymentUrl',
            'Invalid payment URL from backend: $paymentUrl',
          ),
        );
        return;
      }

      if (widget.openInAppWebView) {
        await _openWithWebView(uri);
      } else {
        await _openWithExternalLauncher(uri);
      }
    } catch (e, stackTrace) {
      _paymentLog('_handlePayment exception: $e\n$stackTrace');
      if (!mounted) return;
      setState(() {
        if (_isCreatingBooking) {
          _bookingCreationUncertain = true;
          _bookingCreationError = context.tr(
            'Không xác định được kết quả tạo đơn. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
            'The booking result is unknown. Please check your bookings before trying again.',
          );
        }
        _isCreatingBooking = false;
        _isProcessing = false;
      });
      _showErrorToast(
        _bookingCreationUncertain
            ? context.tr(
                'Không xác định được kết quả tạo đơn. Vui lòng kiểm tra Lịch đặt trước khi thử lại.',
                'The booking result is unknown. Please check your bookings before trying again.',
              )
            : context.tr(
                'Đã xảy ra lỗi trong quá trình thanh toán: $e',
                'An error occurred during payment: $e',
              ),
      );
    }
  }

  Future<void> _openWithWebView(Uri paymentUri) async {
    final PaymentConfirmationResult? result =
        await Navigator.push<PaymentConfirmationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentWebViewPage(
          initialUri: paymentUri,
          paymentService: _paymentService,
        ),
      ),
    );

    if (!mounted) return;

    _paymentLog('VNPay return status: ${result?.status ?? "dismissed"}');

    if (result?.status == 'ExternalBrowser') {
      await _openWithExternalLauncher(paymentUri);
      return;
    }

    if (result?.status.toLowerCase() == 'failed') {
      setState(() => _isProcessing = false);
      _showErrorToast(result!.message);
      return;
    }

    if (result == null) {
      setState(() => _isProcessing = false);
      await _checkBookingFallback(showPendingToastIfNotPaid: false);
      return;
    }

    try {
      // VNPay IPN chạy bất đồng bộ nên poll tối đa 5 lần (mỗi lần 1.2s) khi cổng báo thành công
      for (int attempt = 0; attempt < 5; attempt++) {
        await _checkBookingFallback(
          showPendingToastIfNotPaid: attempt == 4,
          fallbackTransactionId: result.transactionId,
        );
        if (!mounted || _hasHandledConfirmation) break;
        if (attempt < 4) {
          await Future.delayed(const Duration(milliseconds: 1200));
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _openWithExternalLauncher(Uri paymentUri) async {
    final launched = await launchUrl(
      paymentUri,
      mode: LaunchMode.externalApplication,
    );

    if (!mounted) return;

    if (!launched) {
      setState(() => _isProcessing = false);
      _showErrorToast(
        context.tr(
          'Không thể mở liên kết thanh toán.',
          'Unable to open payment link.',
        ),
      );
      return;
    }

    _awaitingExternalReturn = true;
    setState(() => _isProcessing = false);
  }

  Future<void> _handleResumeFromExternalBrowser() async {
    _awaitingExternalReturn = false;
    if (!mounted || _hasHandledConfirmation) return;

    setState(() => _isProcessing = true);

    try {
      await _checkBookingFallback(showPendingToastIfNotPaid: true);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _checkBookingFallback({
    bool showPendingToastIfNotPaid = false,
    String? fallbackTransactionId,
  }) async {
    if (_hasHandledConfirmation) return;

    if (_isPackagePurchase) {
      if (_purchaseOrderId == null || _purchaseOrderId!.isEmpty) return;
      final activeSub = await _paymentService.refreshPackageSubscriptionStatus(
        _purchaseOrderId!,
      );
      if (!mounted || _hasHandledConfirmation) return;
      if (activeSub != null) {
        _onPaymentConfirmed(
          PaymentConfirmationResult(
            isConfirmed: true,
            status: activeSub.status,
            message: context.tr(
              'Đăng ký gói dịch vụ "${activeSub.packageName}" thành công!',
              'Subscribed to package "${activeSub.packageName}" successfully!',
            ),
            transactionId: activeSub.subscriptionId,
          ),
        );
      } else if (showPendingToastIfNotPaid) {
        toastification.show(
          context: context,
          type: ToastificationType.info,
          style: ToastificationStyle.flatColored,
          title: Text(
            context.tr(
              'Đang chờ xác nhận thanh toán gói',
              'Awaiting package payment confirmation',
            ),
          ),
          description: Text(
            context.tr(
              'Nếu bạn đã hoàn tất trên cổng thanh toán VNPay, vui lòng kiểm tra lại trong tab Gói Đã Đăng Ký.',
              'If you completed payment on VNPay, please check the My Subscriptions tab.',
            ),
          ),
          alignment: Alignment.topCenter,
          autoCloseDuration: const Duration(seconds: 4),
          showProgressBar: false,
        );
      }
      return;
    }

    if (_bookingId.isEmpty) return;

    final updatedBooking = await _paymentService.refreshBookingStatus(
      _bookingId,
    );
    if (!mounted || _hasHandledConfirmation) return;

    final depositStatus = updatedBooking?.depositStatus.toUpperCase() ?? '';
    final bookingStatus = updatedBooking?.status.toUpperCase() ?? '';
    final isPaid = depositStatus == 'SUCCESS' &&
        (bookingStatus == 'CONFIRMED' || bookingStatus == 'COMPLETED');

    if (isPaid) {
      _onPaymentConfirmed(
        PaymentConfirmationResult(
          isConfirmed: true,
          status: depositStatus.isNotEmpty ? depositStatus : bookingStatus,
          message: context.tr(
            'Thanh toán đặt cọc đã được xác nhận.',
            'Deposit payment has been confirmed.',
          ),
          transactionId: fallbackTransactionId,
        ),
      );
    } else if (showPendingToastIfNotPaid) {
      toastification.show(
        context: context,
        type: ToastificationType.info,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr(
            'Đang chờ xác nhận thanh toán',
            'Awaiting payment confirmation',
          ),
        ),
        description: Text(
          context.tr(
            'Nếu bạn đã hoàn tất trên cổng thanh toán, vui lòng kiểm tra lại trạng thái đơn trong mục Lịch đặt.',
            'If you completed payment on the gateway, please check your booking status in Schedule.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
    }
  }

  void _onPaymentConfirmed(PaymentConfirmationResult result) {
    if (_hasHandledConfirmation) return;
    _hasHandledConfirmation = true;

    AppDataSyncService().notifyChanged(const {
      DataSyncTopic.bookings,
      DataSyncTopic.packages,
      DataSyncTopic.spaces,
      DataSyncTopic.profile,
    });

    final formattedAmount = NumberFormat.currency(
      locale: 'vi',
      symbol: 'đ',
    ).format(_amount);
    final txText = result.transactionId != null
        ? context.tr(
            ' (Mã GD: ${result.transactionId})',
            ' (Tx ID: ${result.transactionId})',
          )
        : '';

    setState(() {
      _transactionId = result.transactionId;
      _confirmationMessage = result.message;
    });

    NotificationService().triggerLocalNotification(
      context: context,
      title: context.tr('Thanh Toán Thành Công! 🎉', 'Payment Successful! 🎉'),
      body: context.tr(
        '${result.message} Đơn $_itemName ($formattedAmount)$txText',
        '${result.message} Order $_itemName ($formattedAmount)$txText',
      ),
      route: '/home',
    );

    _showSuccessDialog(
      message: result.message,
      transactionId: result.transactionId,
    );
  }

  void _showErrorToast(String message) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      style: ToastificationStyle.flatColored,
      title: Text(context.tr('Thanh toán chưa hoàn tất', 'Payment incomplete')),
      description: Text(message),
      alignment: Alignment.topCenter,
      autoCloseDuration: const Duration(seconds: 4),
      showProgressBar: false,
    );
  }

  void _showSuccessDialog({String? message, String? transactionId}) {
    final displayMessage = (message != null && message.isNotEmpty)
        ? message
        : (_confirmationMessage ??
            context.tr(
              'Đơn đặt lịch $_bookingId đã được xác nhận.',
              'Booking $_bookingId has been confirmed.',
            ));
    final displayTxId = transactionId ?? _transactionId;

    showPaymentSuccessDialog(
      context: context,
      displayMessage: displayMessage,
      transactionId: displayTxId,
      amount: _amount,
      isPackagePurchase: _isPackagePurchase,
      onConfirm: () {
        if (_isPackagePurchase) {
          Navigator.pop(context, true);
        } else {
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final formattedAmount = NumberFormat.currency(
      locale: 'vi',
      symbol: 'đ',
    ).format(_amount);

    final displayItemName = widget.customItemName ??
        widget.item?.name ??
        context.tr(
          'Đơn đặt chỗ không gian nhiếp ảnh',
          'Photography space booking',
        );
    final displayTimeSlot =
        widget.timeSlot ?? context.tr('Theo lịch đã chọn', 'Selected schedule');
    final dueAt = TimezoneUtils.parseUtcIsoDate(_depositDueAt);
    final localDueAt = dueAt == null ? null : TimezoneUtils.vietnamTime(dueAt);

    return PopScope(
      canPop: !_isCreatingBooking,
      child: Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(
          backgroundColor: context.bgColor,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: context.textColor),
            onPressed: _isCreatingBooking
                ? null
                : () => Navigator.of(context).maybePop(),
          ),
          title: Text(context.tr('Thanh Toán Đặt Chỗ', 'Booking Payment')),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PaymentOrderSummaryCard(
                  bookingId: _bookingId,
                  itemName: displayItemName,
                  dateString: _dateString,
                  timeSlot: displayTimeSlot,
                  formattedAmount: formattedAmount,
                  isDeposit: !_isPackagePurchase,
                ),
                if (widget.bookingRequest != null && _bookingId.isEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'Khung giờ chưa được giữ. Đơn chỉ được tạo khi bạn xác nhận thanh toán.',
                      'This time slot is not reserved yet. Your booking is created when you confirm payment.',
                    ),
                    style: TextStyle(color: context.textSecColor, fontSize: 13),
                  ),
                ],
                if (_bookingCreationError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _bookingCreationError!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                if (!_isPackagePurchase && localDueAt != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'Đơn chờ đặt cọc đến ${DateFormat('dd/MM/yyyy HH:mm').format(localDueAt)} (giờ Việt Nam). Nếu chưa thanh toán khi hết hạn, lịch sẽ tự hủy.',
                      'The deposit is due by ${DateFormat('dd/MM/yyyy HH:mm').format(localDueAt)} (Vietnam time). The booking will be cancelled if the deposit is not paid by then.',
                    ),
                    style: TextStyle(color: context.textSecColor, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 28),
                Text(
                  context.tr('CHỌN CỔNG THANH TOÁN', 'SELECT PAYMENT GATEWAY'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 12),
                PaymentMethodCard(
                  name: context.tr('Cổng thanh toán VNPay', 'VNPay Gateway'),
                  subtitle: context.tr(
                    'Thanh toán đặt cọc qua cổng VNPay Sandbox',
                    'Pay deposit via VNPay Sandbox gateway',
                  ),
                  icon: Icons.account_balance_rounded,
                  color: AppColors.info,
                  isSelected: _selectedPaymentMethod == 0,
                  onTap: () => setState(() => _selectedPaymentMethod = 0),
                ),
                const SizedBox(height: 32),
                PrimaryButton(
                  text: context.tr('XÁC NHẬN THANH TOÁN', 'CONFIRM PAYMENT'),
                  isLoading: _isProcessing,
                  onPressed: _handlePayment,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
