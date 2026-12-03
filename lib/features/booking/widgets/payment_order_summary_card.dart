import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';

import '../../../core/theme/app_colors.dart';

class PaymentOrderSummaryCard extends StatelessWidget {
  final String bookingId;
  final String itemName;
  final String dateString;
  final String timeSlot;
  final String formattedAmount;
  final bool? isDeposit;

  const PaymentOrderSummaryCard({
    super.key,
    required this.bookingId,
    required this.itemName,
    required this.dateString,
    required this.timeSlot,
    required this.formattedAmount,
    this.isDeposit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('TỔNG QUAN ĐƠN HÀNG', 'ORDER SUMMARY'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          if (bookingId.isNotEmpty)
            Text(
              context.tr('Mã đơn: $bookingId', 'Order ID: $bookingId'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: context.textSecColor,
              ),
            ),
          const SizedBox(height: 12),
          _SummaryRow(
            label: context.tr('Địa điểm:', 'Venue:'),
            value: itemName,
            fontWeight: FontWeight.bold,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: context.tr('Ngày đặt:', 'Date:'),
            value: dateString,
            fontWeight: FontWeight.bold,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: context.tr('Khung giờ:', 'Time slot:'),
            value: timeSlot,
            fontWeight: FontWeight.bold,
          ),
          Divider(height: 24, color: context.dividerColor),
          _SummaryRow(
            label: (isDeposit ?? bookingId.isNotEmpty)
                ? (bookingId.isEmpty
                    ? context.tr(
                        'Tiền cọc dự kiến (30%):', 'Estimated deposit (30%):')
                    : context.tr('Tiền đặt cọc (30%):', 'Deposit (30%):'))
                : context.tr('Tổng thanh toán:', 'Total payment:'),
            value: formattedAmount,
            valueColor: AppColors.primary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final double fontSize;
  final FontWeight fontWeight;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.fontSize = 13,
    this.fontWeight = FontWeight.w800,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color:
                valueColor == null ? context.textSecColor : context.textColor,
            fontSize: fontSize,
            fontWeight:
                valueColor == null ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: fontWeight,
              fontSize: fontSize,
              color: valueColor ?? context.textColor,
            ),
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
