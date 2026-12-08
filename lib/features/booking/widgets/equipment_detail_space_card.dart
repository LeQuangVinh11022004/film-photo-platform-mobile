import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';

class EquipmentDetailSpaceCard extends StatelessWidget {
  final BookingItem? parentSpace;
  final String fallbackSpaceName;
  final String? fallbackSpaceType;
  final List<PhotographerEquipmentResponseDTO> siblingEquipments;
  final VoidCallback? onOpenParentSpace;
  final ValueChanged<PhotographerEquipmentResponseDTO>? onOpenSiblingEquipment;

  const EquipmentDetailSpaceCard({
    super.key,
    required this.parentSpace,
    required this.fallbackSpaceName,
    this.fallbackSpaceType,
    required this.siblingEquipments,
    this.onOpenParentSpace,
    this.onOpenSiblingEquipment,
  });

  String _formatPrice(double price) {
    return price.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    final spaceName = (parentSpace?.name.trim().isNotEmpty ?? false)
        ? parentSpace!.name.trim()
        : fallbackSpaceName.trim();
    final isDarkroom = parentSpace != null
        ? parentSpace!.category == BookingCategory.darkroom
        : (fallbackSpaceType ?? '').trim().toUpperCase() == 'DARKROOM';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (spaceName.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(
            context.tr('Không gian sở hữu thiết bị', 'Host Space'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: parentSpace != null ? onOpenParentSpace : null,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (parentSpace != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SafeNetworkImage(
                        url: parentSpace!.imageUrl,
                        width: 74,
                        height: 74,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isDarkroom
                            ? Icons.science_rounded
                            : Icons.photo_camera_rounded,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isDarkroom
                                    ? context.tr('Phòng tối', 'Darkroom')
                                    : context.tr('Studio', 'Studio'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            if (parentSpace != null &&
                                parentSpace!.rating > 0) ...[
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.star_rounded,
                                size: 15,
                                color: Colors.amber,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                parentSpace!.ratingLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: context.textColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          spaceName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textColor,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (parentSpace != null &&
                            parentSpace!.location.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: context.textSecColor,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  parentSpace!.location,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecColor,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (parentSpace != null &&
                            parentSpace!.providerName.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.storefront_outlined,
                                size: 14,
                                color: context.textSecColor,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  parentSpace!.providerName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: context.textSecColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (parentSpace != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                context.tr(
                                  'Xem chi tiết không gian',
                                  'View space details',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 12,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (siblingEquipments.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(
            context.tr(
              'Thiết bị khác tại không gian (${siblingEquipments.length})',
              'Other Equipment in This Space (${siblingEquipments.length})',
            ),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 12),
          ...siblingEquipments.take(5).map((eq) {
            final price = (eq.priceForSelectedSlot ?? eq.rentalPrice ?? 0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: onOpenSiblingEquipment != null
                    ? () => onOpenSiblingEquipment!(eq)
                    : null,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: eq.imageUrl != null && eq.imageUrl!.trim().isNotEmpty
                            ? SafeNetworkImage(
                                url: eq.imageUrl!.trim(),
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 48,
                                height: 48,
                                color: AppColors.primary.withValues(alpha: 0.1),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: AppColors.primary,
                                  size: 22,
                                ),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.tr(
                                '${eq.category}${eq.variant != null && eq.variant!.isNotEmpty ? ' • ${eq.variant}' : ''} • SL: ${eq.quantityTotal}',
                                '${eq.category}${eq.variant != null && eq.variant!.isNotEmpty ? ' • ${eq.variant}' : ''} • Qty: ${eq.quantityTotal}',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (price > 0)
                            Text(
                              '${_formatPrice(price)}đ',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppColors.primary,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: context.textSecColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    ).animate().fadeIn(delay: 280.ms, duration: 350.ms);
  }
}
