import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/review_api_models.dart';

class SpaceReviewCard extends StatelessWidget {
  final Map<String, dynamic> review;

  const SpaceReviewCard({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final avatarProvider = SafeNetworkImage.resolveAvatarProvider(
      review['avatar']?.toString(),
    );
    final reviewerName = review['name']?.toString() ?? '';
    final comment = review['comment']?.toString().trim() ?? '';
    final providerReply = review['providerReply']?.toString().trim() ?? '';
    final providerRepliedAt =
        review['providerRepliedAt']?.toString().trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                backgroundImage: avatarProvider,
                child: avatarProvider == null
                    ? Text(
                        reviewerName.isEmpty
                            ? 'U'
                            : reviewerName[0].toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reviewerName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: context.textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        ...List.generate(
                          (review['rating'] as num).toInt().clamp(0, 5),
                          (i) => const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          review['date'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: context.textSecColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              comment,
              style: TextStyle(
                fontSize: 14,
                color: context.textColor,
                height: 1.55,
              ),
            ),
          ],
          if (providerReply.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Phản hồi từ chủ không gian',
                            'Reply from space host',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      if (providerRepliedAt.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          providerRepliedAt,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.textSecColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    providerReply,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: context.textColor,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SpaceDetailReviewsSection extends StatelessWidget {
  final String description;
  final String usagePolicies;
  final SpaceReviewPageResponseDTO? reviewPage;
  final List<Map<String, dynamic>> reviews;
  final bool isLoadingReviews;
  final bool reviewsError;
  final VoidCallback onShowAllTap;

  const SpaceDetailReviewsSection({
    super.key,
    required this.description,
    required this.usagePolicies,
    required this.reviewPage,
    required this.reviews,
    required this.isLoadingReviews,
    required this.reviewsError,
    required this.onShowAllTap,
  });

  @override
  Widget build(BuildContext context) {
    final previewReviews = reviews.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Text(
          context.tr('Về Không Gian Này', 'About This Space'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: context.textColor,
          ),
        ).animate().fadeIn(delay: 400.ms),
        const SizedBox(height: 12),
        Text(
          description,
          style: TextStyle(
            fontSize: 15,
            color: context.textSecColor,
            height: 1.65,
          ),
        ).animate().fadeIn(delay: 500.ms),
        if (usagePolicies.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            context.tr(
              'Quy định & Chính sách sử dụng',
              'Rules & Usage Policies',
            ),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ).animate().fadeIn(delay: 550.ms),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    usagePolicies,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: context.textColor,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 600.ms),
        ],
        const SizedBox(height: 32),
        Divider(color: context.borderColor),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                reviewPage != null && reviewPage!.totalReviews > 0
                    ? context.tr(
                        'Đánh giá & Nhận xét (${reviewPage!.totalReviews})',
                        'Reviews & Ratings (${reviewPage!.totalReviews})',
                      )
                    : context.tr('Đánh giá & Nhận xét', 'Reviews & Ratings'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                ),
              ),
            ),
            if (isLoadingReviews)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onShowAllTap,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('Xem tất cả', 'Show all'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 17),
                ],
              ),
            ),
          ],
        ).animate().fadeIn(delay: 600.ms),
        const SizedBox(height: 14),
        if (!isLoadingReviews && reviews.isEmpty)
          Text(
            reviewsError
                ? context.tr('Không thể tải đánh giá.', 'Unable to load reviews.')
                : context.tr('Chưa có đánh giá.', 'No reviews yet.'),
            style: TextStyle(color: context.textSecColor),
          ),
        ...previewReviews
            .map((rev) => SpaceReviewCard(review: rev))
            .toList()
            .animate()
            .fadeIn(delay: 700.ms)
            .slideY(begin: 0.1),
      ],
    );
  }
}
