import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/booking_api_models.dart';
import 'service_subscription_card.dart';

Future<void> showServiceSubscriptionDetailSheet({
  required BuildContext context,
  required PhotographerPackageSubscriptionResponseDTO detailed,
  required String Function(DateTime) formatDate,
  required VoidCallback onRedeemPressed,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final bottomInset = math.max(
        MediaQuery.paddingOf(ctx).bottom,
        MediaQuery.viewPaddingOf(ctx).bottom,
      );
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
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
                      detailed.packageName,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ServicePackageStatusChip(status: detailed.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ctx.tr(
                  'Nhà cung cấp: ${detailed.providerName}',
                  'Provider: ${detailed.providerName}',
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecColor,
                ),
              ),
              Divider(height: 24, color: context.dividerColor),
              ServicePackageInfoRow(
                label: ctx.tr('Mã Subscription:', 'Subscription ID:'),
                value: detailed.subscriptionId,
              ),
              ServicePackageInfoRow(
                label: ctx.tr('Hiệu lực:', 'Valid period:'),
                value:
                    '${formatDate(detailed.startsAt)} - ${formatDate(detailed.endsAt)}',
              ),
              ServicePackageInfoRow(
                label: ctx.tr('Kỳ hiện tại:', 'Current period:'),
                value:
                    '${formatDate(detailed.usagePeriodStart)} - ${formatDate(detailed.usagePeriodEnd)}',
              ),
              ServicePackageInfoRow(
                label: ctx.tr('Số lượt sử dụng/tháng:', 'Uses per month:'),
                value: ctx.tr(
                  '${detailed.usesPerMonth} lượt',
                  '${detailed.usesPerMonth} uses',
                ),
              ),
              ServicePackageInfoRow(
                label: ctx.tr('Đã dùng / Đang giữ chỗ:', 'Used / Reserved:'),
                value: ctx.tr(
                  '${detailed.usedThisPeriod} / ${detailed.reservedThisPeriod} lượt',
                  '${detailed.usedThisPeriod} / ${detailed.reservedThisPeriod} uses',
                ),
              ),
              ServicePackageInfoRow(
                label: ctx.tr(
                  'Số lượt còn lại kỳ này:',
                  'Remaining uses this period:',
                ),
                value: ctx.tr(
                  '${detailed.remainingUsesThisPeriod} lượt',
                  '${detailed.remainingUsesThisPeriod} uses',
                ),
                highlight: true,
              ),
              if (detailed.items.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  ctx.tr('Chi tiết các bước trong Gói:', 'Package step details:'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                ...detailed.items.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.inputColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            '${item.stepOrder}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '[${item.componentType}] ${item.resourceName}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: context.textColor,
                                ),
                              ),
                              if (item.includedDurationMinutes != null)
                                Text(
                                  ctx.tr(
                                    'Thời lượng: ${item.includedDurationMinutes} phút • SL: ${item.quantity}',
                                    'Duration: ${item.includedDurationMinutes} min • Qty: ${item.quantity}',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecColor,
                                  ),
                                ),
                              if (item.includedChemicalQuantity != null)
                                Text(
                                  ctx.tr(
                                    'Định lượng hóa chất: ${item.includedChemicalQuantity} • SL: ${item.quantity}',
                                    'Chemical quantity: ${item.includedChemicalQuantity} • Qty: ${item.quantity}',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecColor,
                                  ),
                                ),
                              if (item.availableResources != null &&
                                  item.availableResources!.length > 1)
                                Text(
                                  ctx.tr(
                                    'Phòng áp dụng: ${item.availableResources!.map((r) => r.name).join(', ')}',
                                    'Available rooms: ${item.availableResources!.map((r) => r.name).join(', ')}',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (detailed.status.toUpperCase() == 'ACTIVE' &&
                  detailed.remainingUsesThisPeriod > 0)
                PrimaryButton(
                  text: ctx.tr(
                    'ĐẶT LỊCH SỬ DỤNG GÓI NGAY',
                    'BOOK WITH PACKAGE',
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onRedeemPressed();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}
