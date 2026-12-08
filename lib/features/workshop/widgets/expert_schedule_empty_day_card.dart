import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ExpertScheduleEmptyDayCard extends StatelessWidget {
  final VoidCallback onCreateTap;

  const ExpertScheduleEmptyDayCard({
    super.key,
    required this.onCreateTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_available_rounded,
            size: 42,
            color: context.textSecColor,
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('Chưa có lịch nào', 'No sessions scheduled'),
            style: TextStyle(
              color: context.textColor,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            context.tr(
              'Tạo workshop hoặc thêm lịch tư vấn cho ngày này.',
              'Create a workshop or add a session for this day.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textSecColor),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onCreateTap,
            icon: const Icon(Icons.add),
            label: Text(context.tr('Tạo lịch mới', 'Create new session')),
          ),
        ],
      ),
    );
  }
}
