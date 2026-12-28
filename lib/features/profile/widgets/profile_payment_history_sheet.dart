import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../booking/models/booking_api_models.dart';
import '../../booking/services/payment_api_service.dart';

Future<void> showProfilePaymentHistorySheet({required BuildContext context}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _ProfilePaymentHistorySheetContent(),
  );
}

class _ProfilePaymentHistorySheetContent extends StatefulWidget {
  const _ProfilePaymentHistorySheetContent();

  @override
  State<_ProfilePaymentHistorySheetContent> createState() =>
      _ProfilePaymentHistorySheetContentState();
}

class _ProfilePaymentHistorySheetContentState
    extends State<_ProfilePaymentHistorySheetContent> {
  final PaymentApiService _paymentService = PaymentApiService();
  String? _selectedStatus;
  bool _isLoading = true;
  List<PhotographerPaymentHistoryResponseDTO> _payments = [];

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  Future<void> _loadPayments() async {
    setState(() => _isLoading = true);
    final page = await _paymentService.getMyPayments(
      status: _selectedStatus,
      page: 1,
      pageSize: 50,
    );
    if (!mounted) return;
    setState(() {
      _payments = page?.items ?? [];
      _isLoading = false;
    });
  }

  String _formatVnd(double amount) {
    final formatted = NumberFormat('#,###', 'vi_VN').format(amount.round());
    return '${formatted.replaceAll(',', '.')}đ';
  }

  String _formatTransactionType(BuildContext context, String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'DEPOSIT':
        return context.tr('Đặt cọc thuê phòng', 'Booking deposit');
      case 'PACKAGE_PURCHASE':
        return context.tr('Mua gói dịch vụ', 'Service package purchase');
      case 'REFUND':
      case 'DEPOSIT_REFUND':
        return context.tr('Hoàn tiền cọc', 'Deposit refund');
      case 'DAMAGE_FEE':
        return context.tr('Phí bồi thường hư hỏng', 'Damage compensation fee');
      default:
        return raw.trim().isNotEmpty
            ? raw.trim()
            : context.tr('Giao dịch', 'Transaction');
    }
  }

  (String label, Color color) _statusStyle(BuildContext context, String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'SUCCESS':
        return (context.tr('Thành công', 'Success'), Colors.green);
      case 'PENDING':
        return (context.tr('Đang xử lý', 'Pending'), Colors.orange);
      case 'FAILED':
        return (context.tr('Thất bại', 'Failed'), Colors.redAccent);
      case 'CANCELLED':
        return (context.tr('Đã hủy', 'Cancelled'), Colors.grey);
      default:
        return (raw, AppColors.primary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filters = <(String?, String)>[
      (null, context.tr('Tất cả', 'All')),
      ('SUCCESS', context.tr('Thành công', 'Success')),
      ('PENDING', context.tr('Đang chờ', 'Pending')),
      ('FAILED', context.tr('Thất bại', 'Failed')),
    ];

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'Lịch Sử Thanh Toán (${_payments.length})',
                    'Payment History (${_payments.length})',
                  ),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: context.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: _isLoading ? null : _loadPayments,
                icon: const Icon(Icons.refresh_rounded),
                color: AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((entry) {
                final isSelected = _selectedStatus == entry.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.$2),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : context.textColor,
                    ),
                    onSelected: (_) {
                      if (_selectedStatus == entry.$1) return;
                      setState(() => _selectedStatus = entry.$1);
                      _loadPayments();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _payments.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 54,
                              color: AppColors.textHint,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.tr(
                                'Chưa có giao dịch thanh toán nào.',
                                'No payment transactions found.',
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: context.textSecColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _payments.length,
                        itemBuilder: (context, index) {
                          final tx = _payments[index];
                          final (statusLabel, statusColor) =
                              _statusStyle(context, tx.status);
                          final displayTime = TimezoneUtils.vietnamTime(
                            tx.paidAt ?? tx.createdAt,
                          );
                          final timeText = DateFormat(
                            'dd/MM/yyyy • HH:mm',
                          ).format(displayTime);
                          final method =
                              (tx.gatewayName ?? tx.paymentMethod ?? 'VNPAY')
                                  .trim();

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: context.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _formatTransactionType(
                                          context,
                                          tx.transactionType,
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                          color: context.textColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _formatVnd(tx.amount),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    Text(
                                      '$method • $timeText',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecColor,
                                      ),
                                    ),
                                  ],
                                ),
                                if (tx.transactionCode != null &&
                                    tx.transactionCode!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    context.tr(
                                      'Mã GD: ${tx.transactionCode}',
                                      'Ref: ${tx.transactionCode}',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.textSecColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
