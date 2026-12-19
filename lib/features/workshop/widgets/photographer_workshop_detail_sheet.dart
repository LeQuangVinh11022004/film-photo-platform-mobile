import 'dart:math' as math;

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/workshop_api_models.dart';

class PhotographerWorkshopDetailSheet extends StatelessWidget {
  final WorkshopResponseDTO workshop;
  final String scheduleLabel;
  final VoidCallback onToggleRegistration;

  const PhotographerWorkshopDetailSheet({
    super.key,
    required this.workshop,
    required this.scheduleLabel,
    required this.onToggleRegistration,
  });

  static Future<void> show({
    required BuildContext context,
    required WorkshopResponseDTO workshop,
    required String scheduleLabel,
    required VoidCallback onToggleRegistration,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => PhotographerWorkshopDetailSheet(
        workshop: workshop,
        scheduleLabel: scheduleLabel,
        onToggleRegistration: onToggleRegistration,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final upperStatus = workshop.status.trim().toUpperCase();
    final canModify =
        upperStatus == 'SCHEDULED' &&
        workshop.startsAt.toUtc().isAfter(DateTime.now().toUtc());
    final isFull =
        workshop.remainingSpots != null && workshop.remainingSpots! <= 0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 16, 22, 24 + safeBottom),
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
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (workshop.coverImageUrl.trim().isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SafeNetworkImage(
                  url: workshop.coverImageUrl,
                  width: double.infinity,
                  height: 170,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    workshop.price <= 0
                        ? context.tr('Miễn phí', 'Free')
                        : '${workshop.price.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.teal,
                    ),
                  ),
                ),
                if (workshop.category != null &&
                    workshop.category!.trim().isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      workshop.category!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              workshop.title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Chuyên gia: ${workshop.expertName}',
                'Expert: ${workshop.expertName}',
              ),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: context.textSecColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    scheduleLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: context.textSecColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (workshop.spaceName != null &&
                            workshop.spaceName!.trim().isNotEmpty)
                        ? '${workshop.spaceName} • ${workshop.location}'
                        : workshop.location,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.people_outline_rounded,
                  size: 16,
                  color: context.textSecColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    workshop.capacity != null
                        ? context.tr(
                            '${workshop.registeredCount}/${workshop.capacity} người (Còn ${workshop.remainingSpots ?? 0} chỗ)',
                            '${workshop.registeredCount}/${workshop.capacity} attendees (${workshop.remainingSpots ?? 0} spots left)',
                          )
                        : context.tr(
                            '${workshop.registeredCount} người đã đăng ký',
                            '${workshop.registeredCount} registered',
                          ),
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecColor,
                    ),
                  ),
                ),
              ],
            ),
            if (workshop.description.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.bgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.borderColor),
                ),
                child: Text(
                  workshop.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: context.textColor,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (canModify)
              SizedBox(
                width: double.infinity,
                child: workshop.isRegistered
                    ? OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          onToggleRegistration();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          minimumSize: const Size(double.infinity, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          context.tr('Hủy Đăng Ký', 'Cancel Registration'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      )
                    : ElevatedButton(
                        onPressed: isFull
                            ? null
                            : () {
                                Navigator.pop(context);
                                onToggleRegistration();
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          isFull
                              ? context.tr('Đã hết chỗ', 'Full')
                              : context.tr(
                                  'Đăng Ký Tham Gia',
                                  'Register Now',
                                ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
