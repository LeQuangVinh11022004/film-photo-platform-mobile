import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../models/review_api_models.dart';
import '../widgets/space_detail_reviews_section.dart';

enum SpaceReviewSortOption {
  newest,
  oldest,
  ratingDesc,
  ratingAsc,
}

extension _SpaceReviewSortOptionLabel on SpaceReviewSortOption {
  String label(BuildContext context) {
    switch (this) {
      case SpaceReviewSortOption.newest:
        return context.tr('Mới nhất', 'Newest');
      case SpaceReviewSortOption.oldest:
        return context.tr('Cũ nhất', 'Oldest');
      case SpaceReviewSortOption.ratingDesc:
        return context.tr('Đánh giá: Cao → Thấp', 'Rating: High → Low');
      case SpaceReviewSortOption.ratingAsc:
        return context.tr('Đánh giá: Thấp → Cao', 'Rating: Low → High');
    }
  }

  IconData get icon {
    switch (this) {
      case SpaceReviewSortOption.newest:
        return Icons.schedule_rounded;
      case SpaceReviewSortOption.oldest:
        return Icons.history_rounded;
      case SpaceReviewSortOption.ratingDesc:
        return Icons.star_rounded;
      case SpaceReviewSortOption.ratingAsc:
        return Icons.star_outline_rounded;
    }
  }
}

class SpaceReviewsListScreen extends StatefulWidget {
  final String spaceName;
  final double averageRating;
  final List<SpaceReviewResponseDTO> reviews;

  const SpaceReviewsListScreen({
    super.key,
    required this.spaceName,
    required this.averageRating,
    required this.reviews,
  });

  @override
  State<SpaceReviewsListScreen> createState() => _SpaceReviewsListScreenState();
}

class _SpaceReviewsListScreenState extends State<SpaceReviewsListScreen> {
  int? _selectedStars; // null = all, 1..5
  SpaceReviewSortOption _sortOption = SpaceReviewSortOption.newest;

  int _countForStar(int star) =>
      widget.reviews.where((r) => r.rating == star).length;

  List<SpaceReviewResponseDTO> get _filteredAndSortedReviews {
    var list = List<SpaceReviewResponseDTO>.from(widget.reviews);

    if (_selectedStars != null) {
      list = list.where((r) => r.rating == _selectedStars).toList();
    }

    switch (_sortOption) {
      case SpaceReviewSortOption.newest:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case SpaceReviewSortOption.oldest:
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case SpaceReviewSortOption.ratingDesc:
        list.sort((a, b) {
          final cmp = b.rating.compareTo(a.rating);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
        break;
      case SpaceReviewSortOption.ratingAsc:
        list.sort((a, b) {
          final cmp = a.rating.compareTo(b.rating);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
        break;
    }

    return list;
  }

  Future<void> _openSortSheet() async {
    final picked = await showModalBottomSheet<SpaceReviewSortOption>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final bottomInset = math.max(
          MediaQuery.paddingOf(sheetCtx).bottom,
          MediaQuery.viewPaddingOf(sheetCtx).bottom,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetCtx.borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr('Sắp xếp đánh giá', 'Sort reviews'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: sheetCtx.textColor,
                ),
              ),
              const SizedBox(height: 10),
              ...SpaceReviewSortOption.values.map((option) {
                final isSelected = option == _sortOption;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(sheetCtx, option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              option.icon,
                              size: 20,
                              color: isSelected
                                  ? AppColors.primary
                                  : sheetCtx.textSecColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option.label(sheetCtx),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.primary
                                      : sheetCtx.textColor,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 20,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _sortOption = picked);
    }
  }

  Widget _buildStarFilterChip({
    required int? stars,
    required String label,
  }) {
    final isSelected = _selectedStars == stars;
    return Material(
      color: isSelected ? AppColors.primary : context.inputColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selectedStars = stars),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : context.borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (stars != null) ...[
                Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: isSelected ? Colors.white : Colors.amber,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : context.textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleReviews = _filteredAndSortedReviews;
    final total = widget.reviews.length;
    final computedAvg = widget.averageRating > 0
        ? widget.averageRating
        : (total > 0
            ? widget.reviews.fold<int>(0, (sum, r) => sum + r.rating) / total
            : 0.0);
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.bgColor,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(
                'Đánh giá & Nhận xét ($total)',
                'Reviews & Ratings ($total)',
              ),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
            if (widget.spaceName.trim().isNotEmpty)
              Text(
                widget.spaceName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecColor,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Sắp xếp', 'Sort'),
            onPressed: _openSortSheet,
            icon: Icon(
              Icons.swap_vert_rounded,
              color: _sortOption != SpaceReviewSortOption.newest
                  ? AppColors.primary
                  : context.textColor,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary + Filter & Sort bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: context.cardColor,
              border: Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            computedAvg > 0
                                ? computedAvg.toStringAsFixed(1)
                                : '—',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: context.textColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '/ 5',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Material(
                      color: context.inputColor,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _openSortSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.swap_vert_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _sortOption.label(context),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildStarFilterChip(
                        stars: null,
                        label: context.tr('Tất cả ($total)', 'All ($total)'),
                      ),
                      for (var star = 5; star >= 1; star--) ...[
                        const SizedBox(width: 8),
                        _buildStarFilterChip(
                          stars: star,
                          label: '$star (${_countForStar(star)})',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Reviews List
          Expanded(
            child: visibleReviews.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.rate_review_outlined,
                            size: 48,
                            color: context.textSecColor.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _selectedStars != null
                                ? context.tr(
                                    'Chưa có đánh giá $_selectedStars sao nào.',
                                    'No $_selectedStars-star reviews yet.',
                                  )
                                : context.tr(
                                    'Chưa có đánh giá nào.',
                                    'No reviews yet.',
                                  ),
                            style: TextStyle(
                              fontSize: 14.5,
                              color: context.textSecColor,
                            ),
                          ),
                          if (_selectedStars != null) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _selectedStars = null),
                              child: Text(
                                context.tr('Xem tất cả đánh giá', 'Show all'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + bottomInset),
                    itemCount: visibleReviews.length,
                    itemBuilder: (context, index) {
                      final r = visibleReviews[index];
                      return SpaceReviewCard(
                        review: {
                          'name': r.customerName.isNotEmpty
                              ? r.customerName
                              : context.tr('Nhiếp ảnh gia', 'Photographer'),
                          'avatar':
                              'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=100&auto=format&fit=crop&q=80',
                          'rating': r.rating.toDouble(),
                          'date':
                              SpaceReviewResponseDTO.formatTimeAgo(r.createdAt),
                          'comment': (r.comment?.trim().isNotEmpty ?? false)
                              ? r.comment!.trim()
                              : '',
                          'providerReply': r.hasProviderReply
                              ? r.providerReply!.trim()
                              : null,
                          'providerRepliedAt': r.providerRepliedAt != null
                              ? SpaceReviewResponseDTO.formatTimeAgo(
                                  r.providerRepliedAt!,
                                )
                              : null,
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
