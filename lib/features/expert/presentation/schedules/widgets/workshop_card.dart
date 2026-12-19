import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../models/expert_workshop.dart';

class WorkshopCard extends StatelessWidget {
  final ExpertWorkshop workshop;
  final int? registeredCount;
  final VoidCallback onTap;

  const WorkshopCard({
    super.key,
    required this.workshop,
    this.registeredCount,
    required this.onTap,
  });

  static (String, Color) _statusBadge(BuildContext context, String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'COMPLETED':
        return (context.tr('Đã hoàn thành', 'Completed'), Colors.green);
      case 'CANCELLED':
        return (context.tr('Đã hủy', 'Cancelled'), Colors.orange);
      default:
        return (
          context.tr('Sắp diễn ra', 'Upcoming'),
          const Color(0xFF7C5CFC),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (statusLabel, accent) = _statusBadge(context, workshop.category);

    return Card(
      color: context.cardColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.22)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 4,
                height: 64,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            workshop.price <= 0
                                ? context.tr('Miễn phí', 'Free')
                                : '${workshop.price.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ',
                            style: const TextStyle(
                              color: Colors.teal,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (workshop.capacity > 0 || registeredCount != null)
                          Text(
                            workshop.capacity > 0
                                ? context.tr(
                                    '${registeredCount ?? 0}/${workshop.capacity} người',
                                    '${registeredCount ?? 0}/${workshop.capacity} joined',
                                  )
                                : context.tr(
                                    '${registeredCount ?? 0} người',
                                    '${registeredCount ?? 0} joined',
                                  ),
                            style: TextStyle(
                              color: context.textSecColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      workshop.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: context.textSecColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${workshop.startTime} – ${workshop.endTime}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.textSecColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: context.textSecColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            workshop.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.textSecColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: context.textSecColor),
            ],
          ),
        ),
      ),
    );
  }
}
