import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/workshop_api_models.dart';

class PhotographerWorkshopCard extends StatelessWidget {
  final WorkshopResponseDTO workshop;
  final bool isBusy;
  final String scheduleLabel;
  final VoidCallback onTap;
  final VoidCallback onToggleRegistration;

  const PhotographerWorkshopCard({
    super.key,
    required this.workshop,
    required this.isBusy,
    required this.scheduleLabel,
    required this.onTap,
    required this.onToggleRegistration,
  });

  @override
  Widget build(BuildContext context) {
    final w = workshop;
    final isFull = w.remainingSpots != null && w.remainingSpots! <= 0;
    final upperStatus = w.status.trim().toUpperCase();
    final canModify =
        upperStatus == 'SCHEDULED' &&
        w.startsAt.toUtc().isAfter(DateTime.now().toUtc());
    final regStatus = (w.myRegistrationStatus ?? '').trim().toUpperCase();
    final avatarProvider = SafeNetworkImage.resolveAvatarProvider(
      w.expertAvatarUrl,
    );

    String badgeText;
    Color badgeColor;
    if (w.isRegistered) {
      badgeText = context.tr('Đã đăng ký', 'Registered');
      badgeColor = Colors.green;
    } else if (regStatus == 'CANCELLED') {
      badgeText = context.tr('Đã hủy đăng ký', 'Registration cancelled');
      badgeColor = Colors.orange;
    } else if (upperStatus == 'CANCELLED') {
      badgeText = context.tr('Đã hủy', 'Cancelled');
      badgeColor = Colors.redAccent;
    } else if (upperStatus == 'COMPLETED') {
      badgeText = context.tr('Đã hoàn thành', 'Completed');
      badgeColor = Colors.blueGrey;
    } else {
      badgeText = context.tr('Sắp diễn ra', 'Upcoming');
      badgeColor = AppColors.primary;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.14),
                      backgroundImage: avatarProvider,
                      child: avatarProvider == null
                          ? Text(
                              w.expertName.isNotEmpty
                                  ? w.expertName[0].toUpperCase()
                                  : 'E',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.expertName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: context.textColor,
                            ),
                          ),
                          Text(
                            context.tr('Chuyên gia hướng dẫn', 'Lead Expert'),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (w.coverImageUrl.trim().isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SafeNetworkImage(
                      url: w.coverImageUrl,
                      width: double.infinity,
                      height: 145,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        w.price <= 0
                            ? context.tr('Miễn phí', 'Free')
                            : '${w.price.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.teal,
                        ),
                      ),
                    ),
                    if (w.category != null && w.category!.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          w.category!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  w.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.textColor,
                  ),
                ),
                if (w.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    w.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecColor,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        scheduleLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        (w.spaceName != null && w.spaceName!.trim().isNotEmpty)
                            ? '${w.spaceName} • ${w.location}'
                            : w.location,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.textSecColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 15,
                      color: context.textSecColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      w.capacity != null
                          ? context.tr(
                              '${w.registeredCount}/${w.capacity} người (Còn ${w.remainingSpots ?? 0} chỗ)',
                              '${w.registeredCount}/${w.capacity} attendees (${w.remainingSpots ?? 0} spots left)',
                            )
                          : context.tr(
                              '${w.registeredCount} người đã đăng ký',
                              '${w.registeredCount} registered',
                            ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.textSecColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: w.isRegistered
                      ? OutlinedButton(
                          onPressed:
                              (isBusy || !canModify) ? null : onToggleRegistration,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: BorderSide(
                              color: canModify
                                  ? Colors.redAccent
                                  : context.borderColor,
                            ),
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  canModify
                                      ? context.tr(
                                          'Hủy Đăng Ký',
                                          'Cancel Registration',
                                        )
                                      : (upperStatus == 'COMPLETED'
                                            ? context.tr(
                                                'Đã tham gia',
                                                'Attended',
                                              )
                                            : context.tr(
                                                'Đã chốt danh sách',
                                                'Registration closed',
                                              )),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        )
                      : ElevatedButton(
                          onPressed: (isBusy || isFull || !canModify)
                              ? null
                              : onToggleRegistration,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  !canModify
                                      ? (upperStatus == 'CANCELLED'
                                            ? context.tr(
                                                'Workshop đã hủy',
                                                'Workshop cancelled',
                                              )
                                            : context.tr(
                                                'Đã đóng đăng ký',
                                                'Registration closed',
                                              ))
                                      : (isFull
                                            ? context.tr('Đã hết chỗ', 'Full')
                                            : context.tr(
                                                'Đăng Ký Tham Gia',
                                                'Register Now',
                                              )),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
