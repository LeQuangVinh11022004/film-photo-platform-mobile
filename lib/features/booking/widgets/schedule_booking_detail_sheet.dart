import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import 'schedule_formatters.dart';

Future<void> showScheduleBookingDetailSheet({
  required BuildContext context,
  required BookingResponseDTO booking,
  required String spaceImageUrl,
  required bool isCancelling,
  required VoidCallback onPayPressed,
  required VoidCallback onReviewPressed,
  required VoidCallback onContactHostPressed,
  required void Function(BuildContext sheetContext) onCancelPressed,
  VoidCallback? onOpenDisputePressed,
  VoidCallback? onReportDamagePressed,
}) {
  final shortId = booking.bookingId.length > 8
      ? booking.bookingId.substring(0, 8).toUpperCase()
      : booking.bookingId.toUpperCase();

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      sheetContext.isEnglish;
      final bottomInset = math.max(
        MediaQuery.paddingOf(sheetContext).bottom,
        MediaQuery.viewPaddingOf(sheetContext).bottom,
      );
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  sheetContext.tr('Chi Tiết Đơn', 'Booking Details'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.textColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ScheduleHelpers.statusBgColor(booking.status),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ScheduleHelpers.statusLabel(booking.status),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: ScheduleHelpers.statusTextColor(booking.status),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            sheetContext.tr('Mã đơn: #$shortId', 'Order ID: #$shortId'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: context.textSecColor,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.inputColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                SafeNetworkImage(
                  url: spaceImageUrl,
                  width: 72,
                  height: 72,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking.spaceName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: context.textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        booking.providerName,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.textSecColor,
                        ),
                      ),
                      if (booking.packageName != null &&
                          booking.packageName!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            booking.packageName!,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            sheetContext.tr('THÔNG TIN ĐẶT CHỖ', 'BOOKING INFORMATION'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.textHint,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          _DetailRow(
            label: sheetContext.tr('Ngày đặt:', 'Date:'),
            value: ScheduleHelpers.formatBookingDateDisplay(booking),
          ),
          _DetailRow(
            label: sheetContext.tr('Khung giờ:', 'Time slot:'),
            value: ScheduleHelpers.formatTimeSlot(booking),
          ),
          _DetailRow(
            label: sheetContext.tr('Photographer:', 'Photographer:'),
            value: booking.photographerName,
          ),
          _DetailRow(
            label: sheetContext.tr(
              'Tiền cọc (${booking.depositStatus}):',
              'Deposit (${booking.depositStatus}):',
            ),
            value: ScheduleHelpers.formatCurrency(booking.depositAmount),
          ),
          if (booking.status.toUpperCase() == 'AWAITING_DEPOSIT' &&
              booking.depositDueAt != null &&
              booking.depositDueAt!.trim().isNotEmpty) ...[
            Builder(
              builder: (_) {
                final parsed = TimezoneUtils.parseUtcIsoDate(
                  booking.depositDueAt,
                );
                final local = parsed == null ? null : TimezoneUtils.vietnamTime(parsed);
                final dueText = local != null
                    ? '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} '
                        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}'
                    : booking.depositDueAt!;
                return _DetailRow(
                  label: sheetContext.tr('Hạn đặt cọc:', 'Deposit due:'),
                  value: dueText,
                );
              },
            ),
          ],
          if (booking.equipment.isNotEmpty) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Thiết bị đi kèm:', 'Equipment:'),
              value: booking.equipment
                  .map((e) {
                    final sn = (e.serialNumber != null &&
                            e.serialNumber!.trim().isNotEmpty)
                        ? ' [SN: ${e.serialNumber!.trim()}]'
                        : '';
                    return '${e.name}$sn (x${e.quantity})';
                  })
                  .join(', '),
            ),
          ] else if (booking.equipmentName != null &&
              booking.equipmentName!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Thiết bị đi kèm:', 'Equipment:'),
              value: booking.equipmentName!.trim(),
            ),
          ],
          if (booking.chemicals.isNotEmpty) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Hóa chất đi kèm:', 'Chemicals:'),
              value: booking.chemicals
                  .map((c) =>
                      '${c.name} (x${c.quantity.toStringAsFixed(c.quantity % 1 == 0 ? 0 : 1)} ${c.stockUnit})')
                  .join(', '),
            ),
          ],
          if (booking.sessionStatus.isNotEmpty) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Trạng thái phiên:', 'Session status:'),
              value: booking.sessionStatus,
            ),
          ],
          if (booking.actualDurationMinutes != null &&
              booking.actualDurationMinutes! > 0) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Thời lượng thực tế:', 'Actual duration:'),
              value: sheetContext.tr(
                '${booking.actualDurationMinutes} phút',
                '${booking.actualDurationMinutes} mins',
              ),
            ),
          ],
          if (booking.segments.isNotEmpty) ...[
            const SizedBox(height: 8),
            _DetailRow(
              label: sheetContext.tr('Chặng dịch vụ gói:', 'Package segments:'),
              value: booking.segments.map((s) {
                if (s.startAt != null && s.endAt != null) {
                  final start = TimezoneUtils.vietnamTime(s.startAt!);
                  final end = TimezoneUtils.vietnamTime(s.endAt!);
                  final dateStr =
                      '${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}';
                  final startStr =
                      '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
                  final endStr =
                      '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
                  return '${s.resourceName} ($dateStr $startStr-$endStr)';
                }
                return '${s.resourceName} (${s.resourceType})';
              }).join('\n'),
            ),
          ],
          Divider(height: 24, color: context.inputColor),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sheetContext.tr('Tổng thanh toán:', 'Total amount:'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: context.textColor,
                ),
              ),
              Text(
                ScheduleHelpers.formatCurrency(booking.totalAmount),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (booking.status.toUpperCase() == 'AWAITING_DEPOSIT') ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      onPayPressed();
                    },
                    icon: const Icon(Icons.payment_rounded, size: 20),
                    label: Text(
                      sheetContext.tr('Thanh Toán', 'Pay Now'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (ScheduleHelpers.canReviewBooking(booking)) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      onReviewPressed();
                    },
                    icon: const Icon(Icons.star_rate_rounded, size: 20),
                    label: Text(
                      sheetContext.tr('Đánh Giá Không Gian', 'Review Space'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        onContactHostPressed();
                      },
                      icon: const Icon(Icons.phone_in_talk, size: 18),
                      label: Text(
                        sheetContext.tr('Liên Hệ Host', 'Contact Host'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.textColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: context.borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  if (ScheduleHelpers.canCancelBooking(booking)) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isCancelling
                            ? null
                            : () => onCancelPressed(sheetContext),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade50,
                          foregroundColor: Colors.red,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isCancelling
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                sheetContext.tr(
                                  'Hủy Lịch Đặt',
                                  'Cancel Booking',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
              if (onReportDamagePressed != null ||
                  onOpenDisputePressed != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onReportDamagePressed != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            onReportDamagePressed();
                          },
                          icon: const Icon(
                            Icons.report_problem_outlined,
                            size: 18,
                          ),
                          label: Text(
                            sheetContext.tr(
                              'Báo Hư Hỏng',
                              'Report Damage',
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange.shade800,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: Colors.orange.withValues(alpha: 0.45),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    if (onReportDamagePressed != null &&
                        onOpenDisputePressed != null)
                      const SizedBox(width: 10),
                    if (onOpenDisputePressed != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            onOpenDisputePressed();
                          },
                          icon: const Icon(Icons.gavel_rounded, size: 18),
                          label: Text(
                            sheetContext.tr('Khiếu Nại', 'Open Dispute'),
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.textSecColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: context.borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
    },
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: context.textSecColor, fontSize: 14),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: context.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
