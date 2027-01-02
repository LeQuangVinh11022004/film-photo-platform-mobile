import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../workshop/models/workshop_api_models.dart';
import 'expert_metrics_grid.dart';

class ExpertUpcomingWorkshopsSection extends StatelessWidget {
  final List<WorkshopResponseDTO> upcomingWorkshops;
  final VoidCallback onViewSchedule;
  final ValueChanged<WorkshopResponseDTO>? onWorkshopTap;

  const ExpertUpcomingWorkshopsSection({
    super.key,
    required this.upcomingWorkshops,
    required this.onViewSchedule,
    this.onWorkshopTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ExpertSectionHeader(
                title: context.tr(
                  'Workshop sắp diễn ra',
                  'Upcoming Workshops',
                ),
                subtitle: context.tr(
                  'Các buổi hướng dẫn chuyên môn gần nhất của bạn',
                  'Your nearest upcoming hands-on sessions',
                ),
              ),
            ),
            TextButton(
              onPressed: onViewSchedule,
              child: Text(
                context.tr('Xem lịch', 'View schedule'),
                style: const TextStyle(
                  color: AppColors.expertPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (upcomingWorkshops.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 38,
                  color: AppColors.expertPrimary.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                    'Chưa có workshop nào sắp tới',
                    'No upcoming workshops',
                  ),
                  style: TextStyle(
                    color: context.textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Mở mục Lịch trình để tạo buổi chia sẻ nhiếp ảnh film mới cho cộng đồng.',
                    'Open Schedule to create a new film photography workshop for the community.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.textSecColor,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onViewSchedule,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expertPrimary,
                    side: const BorderSide(color: AppColors.expertPrimary),
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    context.tr('Tạo workshop ngay', 'Create workshop now'),
                  ),
                ),
              ],
            ),
          )
        else
          ...upcomingWorkshops.map(
            (ws) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _UpcomingWorkshopTile(
                workshop: ws,
                onTap: () {
                  if (onWorkshopTap != null) {
                    onWorkshopTap!(ws);
                  } else {
                    onViewSchedule();
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _UpcomingWorkshopTile extends StatelessWidget {
  final WorkshopResponseDTO workshop;
  final VoidCallback onTap;

  const _UpcomingWorkshopTile({required this.workshop, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final start = TimezoneUtils.vietnamTime(workshop.startsAt);
    final end = TimezoneUtils.vietnamTime(workshop.endsAt);
    final scheduleText =
        '${DateFormat('dd/MM/yyyy').format(start)} • ${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}';

    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.expertPrimary.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.expertPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: AppColors.expertPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workshop.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scheduleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workshop.capacity != null
                          ? context.tr(
                              '${workshop.registeredCount}/${workshop.capacity} học viên • ${workshop.location}',
                              '${workshop.registeredCount}/${workshop.capacity} attendees • ${workshop.location}',
                            )
                          : context.tr(
                              '${workshop.registeredCount} học viên • ${workshop.location}',
                              '${workshop.registeredCount} attendees • ${workshop.location}',
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.expertPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.textSecColor),
            ],
          ),
        ),
      ),
    );
  }
}
