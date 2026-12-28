import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/booking_api_models.dart';

class BookingFlowCheckoutStep extends StatelessWidget {
  final String itemName;
  final DateTime selectedDate;
  final Map<String, dynamic>? selectedSlot;
  final double basePrice;
  final double totalPrice;
  final List<String> selectedAddons;
  final List<Map<String, dynamic>> availableAddons;
  final List<PhotographerAvailableChemicalResponseDTO> availableChemicals;
  final Map<String, int> selectedChemicalQuantities;
  final List<PhotographerPackageSubscriptionResponseDTO> matchingSubscriptions;
  final PhotographerPackageSubscriptionResponseDTO? selectedSubscription;
  final bool isHourlyMode;
  final Future<void> Function() onRefresh;
  final ValueChanged<bool> onSubscriptionToggled;

  const BookingFlowCheckoutStep({
    super.key,
    required this.itemName,
    required this.selectedDate,
    required this.selectedSlot,
    required this.basePrice,
    required this.totalPrice,
    required this.selectedAddons,
    required this.availableAddons,
    this.availableChemicals = const [],
    this.selectedChemicalQuantities = const {},
    required this.matchingSubscriptions,
    required this.selectedSubscription,
    this.isHourlyMode = false,
    required this.onRefresh,
    required this.onSubscriptionToggled,
  });

  @override
  Widget build(BuildContext context) {
    final slot = selectedSlot;
    if (slot == null) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 100),
            Center(
              child: Text(
                context.tr(
                  'Không có khung giờ trống cho ngày đã chọn',
                  'No available time slots for the selected date',
                ),
                style: TextStyle(color: context.textSecColor, fontSize: 16),
              ),
            ),
          ],
        ),
      );
    }

    final hours = slot['hours'] as int;
    final durationHours = slot['durationHours'] as double;

    final roundedTotalPrice = roundUpVndToThousand(totalPrice);
    final roundedDepositAmount = roundUpVndToThousand(roundedTotalPrice * 0.30);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            context.tr('Tổng quan Đơn đặt', 'Booking Summary'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ).animate().fadeIn(),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  itemName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year} • ${slot['slot']}',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.textSecColor,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: context.dividerColor),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.tr('Phí thuê cơ bản', 'Base rental fee'),
                      style: TextStyle(color: context.textSecColor),
                    ),
                    Text(
                      NumberFormat.currency(locale: 'vi', symbol: 'đ')
                          .format(basePrice),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                  ],
                ),
                if (selectedSubscription == null && selectedAddons.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr('Thiết bị đi kèm:', 'Add-on equipment:'),
                    style: TextStyle(color: context.textSecColor),
                  ),
                  const SizedBox(height: 8),
                  ...selectedAddons.map((addonKey) {
                    final addon = availableAddons
                        .where((a) {
                          final eqId = a['equipmentId']?.toString() ?? '';
                          final key = eqId.isNotEmpty
                              ? eqId
                              : (a['name']?.toString() ?? '');
                          return key == addonKey;
                        })
                        .firstOrNull;
                    if (addon == null) return const SizedBox.shrink();
                    final name = addon['name']?.toString() ?? addonKey;
                    final variant = addon['variant']?.toString() ?? '';
                    final displayName =
                        variant.isNotEmpty ? '$name ($variant)' : name;
                    final unitPrice = (addon['price'] as num).toDouble();
                    final isPerHour = addon['isPerHour'] == true;
                    final lineTotal =
                        isPerHour ? unitPrice * durationHours : unitPrice;
                    final durLabel =
                        slot['durationLabel']?.toString() ?? '${hours}h';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isPerHour
                                  ? '• $displayName (x$durLabel)'
                                  : '• $displayName',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textSecColor,
                              ),
                            ),
                          ),
                          Text(
                            NumberFormat.currency(locale: 'vi', symbol: 'đ')
                                .format(lineTotal),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: context.textColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (selectedSubscription == null &&
                    selectedChemicalQuantities.values.any((q) => q > 0)) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr('Hóa chất phòng tối:', 'Darkroom chemicals:'),
                    style: TextStyle(color: context.textSecColor),
                  ),
                  const SizedBox(height: 8),
                  ...availableChemicals
                      .where((c) =>
                          (selectedChemicalQuantities[c.chemicalId] ?? 0) > 0)
                      .map((chem) {
                    final qty = selectedChemicalQuantities[chem.chemicalId] ?? 0;
                    final lineTotal = chem.effectiveUnitPrice *
                        (chem.stockUnitsForMilliliters(qty) ?? 0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '• ${chem.name} ($qty ml)',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textSecColor,
                              ),
                            ),
                          ),
                          Text(
                            NumberFormat.currency(locale: 'vi', symbol: 'đ')
                                .format(lineTotal),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: context.textColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
          if (!isHourlyMode && matchingSubscriptions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(
                  alpha: context.isDark ? 0.16 : 0.08,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.card_membership_rounded,
                        color: AppColors.success,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Bạn có Gói Subscription áp dụng cho phòng này',
                            'You have a Subscription Package applicable to this space',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      Switch(
                        value: selectedSubscription != null,
                        activeThumbColor: AppColors.success,
                        activeTrackColor:
                            AppColors.success.withValues(alpha: 0.35),
                        onChanged: onSubscriptionToggled,
                      ),
                    ],
                  ),
                  if (selectedSubscription != null)
                    Text(
                      context.tr(
                        'Đang áp dụng: ${selectedSubscription!.packageName} (Còn ${selectedSubscription!.remainingUsesThisPeriod} lượt dùng • Miễn đặt cọc)',
                        'Applied: ${selectedSubscription!.packageName} (${selectedSubscription!.remainingUsesThisPeriod} uses left • No deposit required)',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.isDark
                            ? context.textSecColor
                            : AppColors.success,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        selectedSubscription != null
                            ? context.tr(
                                'Sử dụng Gói Subscription',
                                'Using Subscription Package',
                              )
                            : context.tr('Tổng giá trị đơn', 'Total amount'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          selectedSubscription != null
                              ? context.tr('0đ (-1 lượt)', '0đ (-1 use)')
                              : NumberFormat.currency(locale: 'vi', symbol: 'đ')
                                  .format(roundedTotalPrice),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (selectedSubscription == null && roundedTotalPrice > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(
                            'Đặt cọc thanh toán trước (30%)',
                            'Advance deposit (30%)',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        NumberFormat.currency(locale: 'vi', symbol: 'đ')
                            .format(roundedDepositAmount),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
        ],
      ),
    );
  }
}
