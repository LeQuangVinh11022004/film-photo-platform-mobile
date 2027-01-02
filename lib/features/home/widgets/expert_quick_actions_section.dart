import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'expert_metrics_grid.dart';

class ExpertQuickActionsSection extends StatelessWidget {
  final VoidCallback onScheduleTap;
  final VoidCallback onForumTap;
  final VoidCallback? onArticlesTap;
  final VoidCallback? onEquipmentReviewsTap;

  const ExpertQuickActionsSection({
    super.key,
    required this.onScheduleTap,
    required this.onForumTap,
    this.onArticlesTap,
    this.onEquipmentReviewsTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpertSectionHeader(
          title: context.tr('Truy cập nhanh', 'Quick Access'),
          subtitle: context.tr(
            'Công cụ làm việc dành cho Chuyên gia',
            'Workspace tools for Experts',
          ),
        ),
        const SizedBox(height: 14),
        _ExpertQuickActionCard(
          icon: Icons.calendar_month_rounded,
          title: context.tr(
            'Quản lý & Tạo Workshop',
            'Manage & Create Workshops',
          ),
          subtitle: context.tr(
            'Lên lịch buổi hướng dẫn, chỉnh sửa thông tin và xem học viên đăng ký',
            'Schedule sessions, edit details, and view registered attendees',
          ),
          onTap: onScheduleTap,
        ),
        if (onArticlesTap != null) ...[
          const SizedBox(height: 10),
          _ExpertQuickActionCard(
            icon: Icons.article_rounded,
            title: context.tr(
              'Bài viết Chuyên sâu (Articles)',
              'In-Depth Technical Articles',
            ),
            subtitle: context.tr(
              'Soạn cẩm nang đo sáng, tráng rọi và quản lý bản nháp / xuất bản',
              'Author metering & darkroom guides, manage drafts and publishing',
            ),
            onTap: onArticlesTap!,
          ),
        ],
        const SizedBox(height: 10),
        _ExpertQuickActionCard(
          icon: Icons.forum_rounded,
          title: context.tr(
            'Diễn đàn Cộng đồng Film',
            'Film Community Forum',
          ),
          subtitle: context.tr(
            'Chia sẻ kinh nghiệm chụp film và trao đổi trực tiếp cùng cộng đồng',
            'Share film photography tips and engage directly with the community',
          ),
          onTap: onForumTap,
        ),
        if (onEquipmentReviewsTap != null) ...[
          const SizedBox(height: 10),
          _ExpertQuickActionCard(
            icon: Icons.rate_review_rounded,
            title: context.tr(
              'Đánh giá Thiết bị Film',
              'Film Equipment Reviews',
            ),
            subtitle: context.tr(
              'Chấm điểm & nhận xét chuyên môn các máy film, ống kính cho thuê',
              'Rate and review rental film cameras, lenses, and darkroom gear',
            ),
            onTap: onEquipmentReviewsTap!,
          ),
        ],
      ],
    );
  }
}

class _ExpertQuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ExpertQuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.expertPrimary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.expertPrimary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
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
