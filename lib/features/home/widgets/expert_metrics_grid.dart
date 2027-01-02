import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class ExpertSectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const ExpertSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: context.textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: context.textSecColor),
        ),
      ],
    );
  }
}

class ExpertMetricsGrid extends StatelessWidget {
  final int? articleCount;
  final int? publishedArticleCount;
  final int? workshopCount;
  final int? interactionCount;
  final int? forumPostCount;
  final int? attendeeCount;
  final VoidCallback onArticlesTap;
  final VoidCallback onWorkshopsTap;
  final VoidCallback? onEngagementTap;

  const ExpertMetricsGrid({
    super.key,
    required this.articleCount,
    this.publishedArticleCount,
    required this.workshopCount,
    required this.interactionCount,
    this.forumPostCount,
    required this.attendeeCount,
    required this.onArticlesTap,
    required this.onWorkshopsTap,
    this.onEngagementTap,
  });

  @override
  Widget build(BuildContext context) {
    final articleSubtitle = publishedArticleCount != null
        ? context.tr(
            '$publishedArticleCount đã xuất bản',
            '$publishedArticleCount published',
          )
        : context.tr('Bài chuyên sâu', 'Technical guides');
    final engagementSubtitle = forumPostCount != null
        ? context.tr(
            'Trên $forumPostCount bài diễn đàn',
            'Across $forumPostCount forum posts',
          )
        : context.tr('Thích & bình luận', 'Likes & comments');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpertSectionHeader(
          title: context.tr('Tổng quan hoạt động', 'Activity Overview'),
          subtitle: context.tr(
            'Số liệu thực tế từ bài chuyên sâu, workshop & diễn đàn',
            'Live metrics from your articles, workshops & forum posts',
          ),
        ),
        const SizedBox(height: 14),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 122,
          ),
          children: [
            _ExpertMetricCard(
              title: context.tr('Bài chuyên sâu', 'Articles'),
              value: articleCount?.toString() ?? '—',
              subtitle: articleSubtitle,
              icon: Icons.article_outlined,
              onTap: onArticlesTap,
            ),
            _ExpertMetricCard(
              title: context.tr('Workshop', 'Workshops'),
              value: workshopCount?.toString() ?? '—',
              subtitle: context.tr('Đang lên lịch', 'Scheduled'),
              icon: Icons.calendar_month_outlined,
              onTap: onWorkshopsTap,
            ),
            _ExpertMetricCard(
              title: context.tr('Tương tác', 'Engagement'),
              value: interactionCount?.toString() ?? '—',
              subtitle: engagementSubtitle,
              icon: Icons.favorite_border_rounded,
              onTap: onEngagementTap ?? onArticlesTap,
            ),
            _ExpertMetricCard(
              title: context.tr('Học viên', 'Attendees'),
              value: attendeeCount?.toString() ?? '—',
              subtitle: context.tr(
                'Đã đăng ký workshop',
                'Registered for workshops',
              ),
              icon: Icons.groups_2_outlined,
              onTap: onWorkshopsTap,
            ),
          ],
        ),
      ],
    );
  }
}

class _ExpertMetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  const _ExpertMetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: AppColors.expertPrimary, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    color: context.textColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.textSecColor, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
