import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/booking_api_models.dart';

class SpaceDetailRentalsSection extends StatelessWidget {
  final String resolvedSpaceType;
  final List<PhotographerEquipmentResponseDTO> spaceEquipment;
  final List<DarkroomChemicalResponseDTO> darkroomChemicals;
  final ValueChanged<PhotographerEquipmentResponseDTO>? onEquipmentTap;

  const SpaceDetailRentalsSection({
    super.key,
    required this.resolvedSpaceType,
    required this.spaceEquipment,
    required this.darkroomChemicals,
    this.onEquipmentTap,
  });

  String _formatAmount(int amount) {
    return amount.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  String? _formatChemicalExpiry(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      final d = parsed.day.toString().padLeft(2, '0');
      final m = parsed.month.toString().padLeft(2, '0');
      return '$d/$m/${parsed.year}';
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (spaceEquipment.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Thiết bị cho thuê tại không gian (${spaceEquipment.length})',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ).animate().fadeIn(delay: 340.ms),
          const SizedBox(height: 12),
          ...spaceEquipment.map((eq) {
            final price = eq.effectiveHourlyPrice.round();
            final priceFormatted = _formatAmount(price);
            final hasImage =
                eq.imageUrl != null && eq.imageUrl!.trim().isNotEmpty;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: onEquipmentTap != null
                      ? () => onEquipmentTap!(eq)
                      : null,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        if (hasImage)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SafeNetworkImage(
                              url: eq.imageUrl!.trim(),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                eq.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: context.textColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${eq.category}${eq.variant != null && eq.variant!.trim().isNotEmpty ? " • ${eq.variant!.trim()}" : ""}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (eq.isIncludedInSpaceRate)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  context.tr(
                                    'Gồm trong giá phòng',
                                    'Included',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                    color: Colors.teal,
                                  ),
                                ),
                              )
                            else if (price > 0)
                              Text(
                                '+$priceFormattedđ/h',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppColors.primary,
                                ),
                              ),
                            if (onEquipmentTap != null) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: context.textSecColor,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
        if (resolvedSpaceType == 'DARKROOM' && darkroomChemicals.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Hóa chất cho thuê tại không gian (${darkroomChemicals.length})',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ).animate().fadeIn(delay: 360.ms),
          const SizedBox(height: 12),
          ...darkroomChemicals.map((chem) {
            final price = chem.effectiveUnitPrice.round();
            final priceFormatted = _formatAmount(price);
            final unit = chem.stockUnit.trim();
            final qtyText = chem.stockQuantity % 1 == 0
                ? chem.stockQuantity.toInt().toString()
                : chem.stockQuantity.toString();
            final brandAndType = <String>[
              if (chem.brand.trim().isNotEmpty) chem.brand.trim(),
              if (chem.chemicalType.trim().isNotEmpty) chem.chemicalType.trim(),
            ];
            final hasStock = chem.stockQuantity > 0 || unit.isNotEmpty;
            final stockText = unit.isNotEmpty ? '$qtyText $unit' : qtyText;
            final expiryDisplay = _formatChemicalExpiry(chem.expiresOn);
            final hasImage =
                chem.imageUrl != null && chem.imageUrl!.trim().isNotEmpty;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SafeNetworkImage(
                        url: chem.imageUrl!.trim(),
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.science_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chem.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: context.textColor,
                          ),
                        ),
                        if (brandAndType.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            brandAndType.join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                        if (hasStock) ...[
                          const SizedBox(height: 2),
                          Text(
                            context.tr('Tồn: $stockText', 'Stock: $stockText'),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                        if (expiryDisplay != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            context.tr(
                              'HSD: $expiryDisplay',
                              'Exp: $expiryDisplay',
                            ),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (chem.isIncludedInSpaceRate) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        context.tr('Gồm trong giá phòng', 'Included'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                          color: Colors.teal,
                        ),
                      ),
                    ),
                  ] else if (price > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      unit.isNotEmpty
                          ? '$priceFormattedđ/$unit'
                          : '$priceFormattedđ',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
