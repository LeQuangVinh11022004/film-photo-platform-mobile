import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../services/payment_api_service.dart';

class PaymentWebViewPage extends StatefulWidget {
  final Uri initialUri;
  final PaymentApiService paymentService;

  const PaymentWebViewPage({
    super.key,
    required this.initialUri,
    required this.paymentService,
  });

  @override
  State<PaymentWebViewPage> createState() => _PaymentWebViewPageState();
}

class _PaymentWebViewPageState extends State<PaymentWebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _isResolvingReturn = false;
  bool _hasPopped = false;
  bool _hasWebError = false;
  String? _webErrorMessage;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isReturnUrl(request.url)) {
              _tryResolveFromCurrentPage(request.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageStarted: (url) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _hasWebError = false;
              });
            }
            if (_isReturnUrl(url)) {
              _scheduleReturnCheck(url);
            }
          },
          onUrlChange: (change) {
            final url = change.url;
            if (url != null && _isReturnUrl(url)) {
              _scheduleReturnCheck(url);
            }
          },
          onPageFinished: (url) async {
            if (mounted) setState(() => _isLoading = false);
            await _tryResolveFromCurrentPage(url);
          },
          onWebResourceError: (error) async {
            final failingUrl = error.url ?? '';
            if (_isReturnUrl(failingUrl)) {
              await _tryResolveFromCurrentPage(failingUrl);
              return;
            }
            if (error.errorCode == -202 ||
                error.description.toLowerCase().contains('cert') ||
                error.description.toLowerCase().contains('ssl') ||
                error.errorCode < 0) {
              if (mounted && !_hasPopped) {
                setState(() {
                  _hasWebError = true;
                  _webErrorMessage = appTr(
                    'Lỗi SSL (${error.errorCode}: ${error.description})',
                    'SSL Error (${error.errorCode}: ${error.description})',
                  );
                });
              }
            }
          },
        ),
      )
      ..loadRequest(widget.initialUri);
  }

  bool _isReturnUrl(String url) {
    final uri = Uri.tryParse(url);
    final backend = Uri.tryParse(ApiClient().baseUrl);
    return uri != null &&
        backend != null &&
        (uri.isScheme('http') || uri.isScheme('https')) &&
        uri.origin == backend.origin &&
        uri.path == '/api/payments/vnpay/return';
  }

  void _scheduleReturnCheck(String url) {
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted && !_hasPopped) {
        _tryResolveFromCurrentPage(url);
      }
    });
  }

  Future<void> _tryResolveFromCurrentPage(String url) async {
    if (_isResolvingReturn || _hasPopped || !mounted) return;
    _isResolvingReturn = true;

    try {
      if (_isReturnUrl(url)) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          final qp = uri.queryParameters;
          if (qp['vnp_ResponseCode'] != null &&
              qp['vnp_ResponseCode'] != '00') {
            final code = qp['vnp_ResponseCode'];
            _popWithResult(
              PaymentConfirmationResult(
                isConfirmed: false,
                status: 'Failed',
                message: code == '24'
                    ? context.tr(
                        'Bạn đã hủy giao dịch thanh toán VNPay.',
                        'You cancelled the VNPay transaction.',
                      )
                    : context.tr(
                        'Giao dịch VNPay không thành công (Mã: $code).',
                        'VNPay transaction failed (Code: $code).',
                      ),
              ),
            );
            return;
          }
          final verified =
              await widget.paymentService.verifyReturnEndpoint(uri);
          if (verified != null) {
            _popWithResult(verified);
            return;
          }
          if (qp['vnp_ResponseCode'] == '00') {
            if (!mounted) return;
            _popWithResult(
              PaymentConfirmationResult(
                isConfirmed: false,
                status: 'Pending',
                message: context.tr(
                  'Đã nhận phản hồi từ VNPay, đang đối soát giao dịch.',
                  'Received VNPay response, verifying transaction.',
                ),
              ),
            );
            return;
          }
        }
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '[PAYMENT_DEBUG] _tryResolveFromCurrentPage error: $e\n$stackTrace',
        );
      }
    } finally {
      _isResolvingReturn = false;
    }
  }

  void _popWithResult(PaymentConfirmationResult result) {
    if (_hasPopped || !mounted) return;
    _hasPopped = true;
    Navigator.pop(context, result);
  }

  Future<void> _openInExternalBrowser(Uri uri) async {
    _popWithResult(
      PaymentConfirmationResult(
        isConfirmed: false,
        status: 'ExternalBrowser',
        message: context.tr(
          'Chuyển sang trình duyệt ngoài.',
          'Switched to external browser.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('Cổng Thanh Toán', 'Payment Gateway')),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: context.tr(
              'Mở trên trình duyệt ngoài',
              'Open in external browser',
            ),
            onPressed: () => _openInExternalBrowser(widget.initialUri),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          if (_hasWebError)
            Container(
              color: AppColors.textPrimary.withValues(alpha: 0.9),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      color: AppColors.warning,
                      size: 52,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr(
                        'Lỗi chứng chỉ SSL / Kết nối',
                        'SSL Certificate / Connection Error',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _webErrorMessage ??
                          context.tr(
                            'Máy chủ đang sử dụng chứng chỉ SSL tự ký hoặc chưa được tin tưởng.',
                            'The server is using a self-signed or untrusted SSL certificate.',
                          ),
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () =>
                          _openInExternalBrowser(widget.initialUri),
                      icon: const Icon(Icons.open_in_browser),
                      label: Text(
                        context.tr(
                          'Mở trên Trình duyệt (Chrome)',
                          'Open in Browser (Chrome)',
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
