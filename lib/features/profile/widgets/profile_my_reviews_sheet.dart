import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../booking/models/booking_item.dart';
import '../../booking/models/review_api_models.dart';
import '../../booking/services/review_api_service.dart';

Future<void> showProfileMyReviewsSheet({
  required BuildContext context,
  required List<SpaceReviewResponseDTO> reviews,
  required Map<String, BookingItem> spacesById,
  required ValueChanged<BookingItem> onOpenSpaceDetail,
  ValueChanged<List<SpaceReviewResponseDTO>>? onReviewsUpdated,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ProfileMyReviewsSheetContent(
      initialReviews: reviews,
      spacesById: spacesById,
      onOpenSpaceDetail: onOpenSpaceDetail,
      onReviewsUpdated: onReviewsUpdated,
    ),
  );
}

class _ProfileMyReviewsSheetContent extends StatefulWidget {
  final List<SpaceReviewResponseDTO> initialReviews;
  final Map<String, BookingItem> spacesById;
  final ValueChanged<BookingItem> onOpenSpaceDetail;
  final ValueChanged<List<SpaceReviewResponseDTO>>? onReviewsUpdated;

  const _ProfileMyReviewsSheetContent({
    required this.initialReviews,
    required this.spacesById,
    required this.onOpenSpaceDetail,
    this.onReviewsUpdated,
  });

  @override
  State<_ProfileMyReviewsSheetContent> createState() =>
      _ProfileMyReviewsSheetContentState();
}

class _ProfileMyReviewsSheetContentState
    extends State<_ProfileMyReviewsSheetContent> {
  final ReviewApiService _reviewService = ReviewApiService();
  late List<SpaceReviewResponseDTO> _reviews;

  @override
  void initState() {
    super.initState();
    _reviews = List<SpaceReviewResponseDTO>.from(widget.initialReviews);
  }

  Future<void> _editReview(SpaceReviewResponseDTO review) async {
    int selectedRating = review.rating.clamp(1, 5);
    final commentCtrl = TextEditingController(text: review.comment ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: dialogCtx.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            dialogCtx.tr('Chỉnh Sửa Đánh Giá', 'Edit Review'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: dialogCtx.textColor,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    icon: Icon(
                      star <= selectedRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () =>
                        setDialogState(() => selectedRating = star),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                maxLength: 2000,
                decoration: InputDecoration(
                  hintText: dialogCtx.tr(
                    'Chia sẻ trải nghiệm của bạn...',
                    'Share your experience...',
                  ),
                  filled: true,
                  fillColor: dialogCtx.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(dialogCtx.tr('Hủy', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: Text(dialogCtx.tr('Lưu', 'Save')),
            ),
          ],
        ),
      ),
    );

    final nextComment = commentCtrl.text.trim();
    commentCtrl.dispose();

    if (saved != true || !mounted) return;
    final res = await _reviewService.updateMyReview(
      reviewId: review.reviewId,
      request: PhotographerReviewUpdateRequestDTO(
        rating: selectedRating,
        comment: nextComment.isNotEmpty ? nextComment : null,
      ),
    );
    if (!mounted) return;
    if (res['success'] == true && res['review'] is SpaceReviewResponseDTO) {
      final updated = res['review'] as SpaceReviewResponseDTO;
      setState(() {
        final idx = _reviews.indexWhere(
          (r) => r.reviewId.toLowerCase() == review.reviewId.toLowerCase(),
        );
        if (idx >= 0) {
          _reviews[idx] = updated;
        }
      });
      widget.onReviewsUpdated?.call(List<SpaceReviewResponseDTO>.from(_reviews));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Đã cập nhật đánh giá!', 'Review updated!'),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr(
                  'Không thể cập nhật đánh giá.',
                  'Unable to update review.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _deleteReview(SpaceReviewResponseDTO review) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(dialogCtx.tr('Xóa đánh giá?', 'Delete review?')),
        content: Text(
          dialogCtx.tr(
            'Bạn có chắc muốn xóa đánh giá này không?',
            'Are you sure you want to delete this review?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(dialogCtx.tr('Hủy', 'Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(dialogCtx.tr('Xóa', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final res = await _reviewService.deleteMyReview(review.reviewId);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _reviews.removeWhere(
          (r) => r.reviewId.toLowerCase() == review.reviewId.toLowerCase(),
        );
      });
      widget.onReviewsUpdated?.call(List<SpaceReviewResponseDTO>.from(_reviews));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Đã xóa đánh giá.', 'Review deleted.')),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr(
                  'Không thể xóa đánh giá.',
                  'Unable to delete review.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.68,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr(
              'Đánh Giá Của Tôi (${_reviews.length})',
              'My Reviews (${_reviews.length})',
            ),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.inputColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _reviews.isEmpty
                        ? '—'
                        : (_reviews
                                    .map((review) => review.rating)
                                    .reduce((a, b) => a + b) /
                                _reviews.length)
                            .toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: List.generate(
                          5,
                          (index) => const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr(
                          'Toàn bộ lịch sử đánh giá Studio & Phòng tối của bạn. Bạn có thể chỉnh sửa hoặc xóa đánh giá bất cứ lúc nào.',
                          'Your complete Studio & Darkroom review history. You can edit or delete your reviews anytime.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.textSecColor,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_reviews.isNotEmpty) ...[
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: _reviews.length,
                itemBuilder: (context, index) {
                  final r = _reviews[index];
                  final spaceItem = widget.spacesById[r.spaceId.toLowerCase()];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: spaceItem == null
                        ? null
                        : () {
                            Navigator.pop(context);
                            widget.onOpenSpaceDetail(spaceItem);
                          },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  spaceItem?.name ??
                                      ((r.spaceName != null &&
                                              r.spaceName!.trim().isNotEmpty)
                                          ? r.spaceName!.trim()
                                          : r.customerName),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: context.textColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${r.rating} ⭐ • ${r.spaceType}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: AppColors.primary,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                color: AppColors.primary,
                                visualDensity: VisualDensity.compact,
                                tooltip: context.tr('Chỉnh sửa', 'Edit'),
                                onPressed: () => _editReview(r),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                color: Colors.redAccent,
                                visualDensity: VisualDensity.compact,
                                tooltip: context.tr('Xóa', 'Delete'),
                                onPressed: () => _deleteReview(r),
                              ),
                            ],
                          ),
                          if (r.comment != null &&
                              r.comment!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              r.comment!,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textSecColor,
                              ),
                            ),
                          ],
                          if (r.hasProviderReply) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primary.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.primary
                                      .withValues(alpha: 0.16),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          context.tr(
                                            'Phản hồi từ chủ không gian',
                                            'Reply from space owner',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      if (r.providerRepliedAt != null) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          SpaceReviewResponseDTO.formatTimeAgo(
                                            r.providerRepliedAt!,
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.textSecColor,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    r.providerReply!.trim(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.textColor,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
