import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class ExpertWelcomeCard extends StatelessWidget {
  final String? expertName;

  const ExpertWelcomeCard({super.key, this.expertName});

  @override
  Widget build(BuildContext context) {
    final trimmed = expertName?.trim() ?? '';
    final greetingName =
        trimmed.isNotEmpty ? trimmed : context.tr('Chuyên gia', 'Expert');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.expertGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.expertPrimary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_rounded, color: Colors.white, size: 16),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'VERIFIED EXPERT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('Xin chào, $greetingName!', 'Hello, $greetingName!'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Chia sẻ kiến thức chuyên sâu, tổ chức workshop và đồng hành cùng cộng đồng nhiếp ảnh film.',
              'Share in-depth knowledge, host workshops, and support the film photography community.',
            ),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
