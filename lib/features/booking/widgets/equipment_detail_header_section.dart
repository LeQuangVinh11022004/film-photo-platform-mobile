import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';

class EquipmentDetailHeaderSection extends StatelessWidget {
  final BookingItem item;
  final PhotographerEquipmentResponseDTO? equipmentDetail;

  const EquipmentDetailHeaderSection({
    super.key,
    required this.item,
    this.equipmentDetail,
  });

  String _formatPrice(double price) {
    return price.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  String _formatEquipmentType(BuildContext context, String raw) {
    final normalized = raw.trim().toUpperCase();
    switch (normalized) {
      case 'CAMERA':
        return context.tr('Máy ảnh', 'Camera');
      case 'LENS':
        return context.tr('Ống kính', 'Lens');
      case 'LIGHTING':
      case 'LIGHT':
        return context.tr('Ánh sáng', 'Lighting');
      case 'TRIPOD':
        return context.tr('Chân máy', 'Tripod');
      case 'DARKROOM':
      case 'ENLARGER':
        return context.tr('Thiết bị phòng tối', 'Darkroom equipment');
      case 'ACCESSORY':
        return context.tr('Phụ kiện', 'Accessory');
      default:
        return raw.trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (equipmentDetail?.name.trim().isNotEmpty ?? false)
        ? equipmentDetail!.name.trim()
        : item.name;
    final category = equipmentDetail?.category.trim() ?? '';
    final equipmentType = equipmentDetail?.equipmentType.trim() ?? '';
    final variant = equipmentDetail?.variant?.trim() ?? '';
    final isIncludedInSpace =
        equipmentDetail?.isIncludedInSpaceRate ?? item.isIncludedInSpaceRate;
    final resolvedPrice = equipmentDetail != null
        ? equipmentDetail!.effectiveHourlyPrice
        : item.pricePerHour;

    final spaceTypeRaw =
        (equipmentDetail?.spaceType ?? item.parentSpaceType ?? '')
            .trim()
            .toUpperCase();
    final spaceTypeLabel = spaceTypeRaw == 'DARKROOM'
        ? context.tr('Phòng tối', 'Darkroom')
        : (spaceTypeRaw == 'STUDIO'
              ? context.tr('Studio', 'Studio')
              : context.tr('Không gian', 'Space'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildBadge(
              icon: Icons.camera_alt_rounded,
              label: context.tr('Trang thiết bị', 'Equipment'),
              background: AppColors.primary.withValues(alpha: 0.12),
              foreground: AppColors.primary,
            ),
            if (category.isNotEmpty)
              _buildBadge(
                icon: Icons.category_outlined,
                label: category,
                background: context.cardColor,
                foreground: context.textColor,
                borderColor: context.borderColor,
              ),
            if (equipmentType.isNotEmpty &&
                equipmentType.toLowerCase() != category.toLowerCase())
              _buildBadge(
                icon: Icons.build_outlined,
                label: _formatEquipmentType(context, equipmentType),
                background: context.cardColor,
                foreground: context.textSecColor,
                borderColor: context.borderColor,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          name,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: context.textColor,
            height: 1.25,
          ),
        ),
        if (variant.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.style_outlined,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr('Phiên bản: $variant', 'Variant: $variant'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.textSecColor,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: (isIncludedInSpace ? Colors.teal : AppColors.primary)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                isIncludedInSpace
                    ? context.tr(
                        'Đã gồm trong giá phòng',
                        'Included in space rate',
                      )
                    : (resolvedPrice > 0
                        ? '${_formatPrice(resolvedPrice)}đ'
                        : context.tr('Liên hệ', 'Contact')),
                style: TextStyle(
                  fontSize: isIncludedInSpace ? 16 : 21,
                  fontWeight: FontWeight.w900,
                  color: isIncludedInSpace ? Colors.teal : AppColors.primary,
                ),
              ),
              if (!isIncludedInSpace && resolvedPrice > 0) ...[
                const SizedBox(width: 4),
                Text(
                  context.tr('/ giờ', '/ hr'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                icon: Icons.inventory_2_outlined,
                label: context.tr('Tình trạng', 'Availability'),
                value: context.tr('Sẵn sàng cho thuê', 'Ready to rent'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                context,
                icon: spaceTypeRaw == 'DARKROOM'
                    ? Icons.science_outlined
                    : Icons.storefront_outlined,
                label: context.tr('Thuộc', 'Space type'),
                value: spaceTypeLabel,
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08);
  }

  Widget _buildBadge({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textSecColor,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.textColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
