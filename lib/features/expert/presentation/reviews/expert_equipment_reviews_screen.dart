import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/timezone_utils.dart';
import '../../../booking/models/review_api_models.dart';
import '../../../booking/services/review_api_service.dart';

class ExpertEquipmentReviewsScreen extends StatefulWidget {
  const ExpertEquipmentReviewsScreen({super.key});

  @override
  State<ExpertEquipmentReviewsScreen> createState() =>
      _ExpertEquipmentReviewsScreenState();
}

class _ExpertEquipmentReviewsScreenState
    extends State<ExpertEquipmentReviewsScreen> {
  static const Color _accent = Color(0xFF7C5CFC);
  final ReviewApiService _reviewApi = ReviewApiService();

  bool _isLoading = true;
  bool _hasError = false;
  List<ExpertEquipmentReviewResponseDTO> _reviews = [];

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }
    final page = await _reviewApi.getMyExpertEquipmentReviews(
      page: 1,
      pageSize: 50,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (page == null) {
        _hasError = true;
      } else {
        _reviews = page.items;
      }
    });
  }

  Future<void> _openWriteSheet({
    ExpertEquipmentReviewResponseDTO? existing,
  }) async {
    final unitCtrl = TextEditingController(
      text: existing?.equipmentUnitId ?? '',
    );
    final commentCtrl = TextEditingController(text: existing?.comment ?? '');
    int rating = existing?.rating ?? 5;
    bool isSaving = false;
    String? errText;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
          final safeBottom = math.max(
            MediaQuery.paddingOf(sheetCtx).bottom,
            MediaQuery.viewPaddingOf(sheetCtx).bottom,
          );
          final isEdit = existing != null;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              22 + math.max(bottomInset, safeBottom),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit
                        ? sheetCtx.tr(
                            'Chỉnh Sửa Đánh Giá Thiết Bị',
                            'Edit Equipment Review',
                          )
                        : sheetCtx.tr(
                            'Đánh Giá Thiết Bị Film Mới',
                            'New Film Equipment Review',
                          ),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: sheetCtx.textColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (errText != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        errText!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (!isEdit) ...[
                    TextField(
                      controller: unitCtrl,
                      decoration: InputDecoration(
                        labelText: sheetCtx.tr(
                          'Mã đơn vị thiết bị (Equipment Unit ID)',
                          'Equipment Unit ID',
                        ),
                        hintText:
                            'VD: 41000000-0000-0000-0000-000000000001',
                        filled: true,
                        fillColor: sheetCtx.bgColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    Text(
                      existing.equipmentName,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: sheetCtx.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    sheetCtx.tr(
                      'Chấm điểm kỹ thuật ($rating/5)',
                      'Technical rating ($rating/5)',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: sheetCtx.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(5, (idx) {
                      final star = idx + 1;
                      return IconButton(
                        onPressed: () => setSheetState(() => rating = star),
                        icon: Icon(
                          star <= rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: Colors.amber,
                          size: 32,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commentCtrl,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: sheetCtx.tr(
                        'Nhận xét chuyên môn (thấu kính, màn trập, đo sáng...)',
                        'Expert review (optics, shutter accuracy, metering...)',
                      ),
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: sheetCtx.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final unitId = unitCtrl.text.trim();
                              final comment = commentCtrl.text.trim();
                              if (!isEdit && unitId.isEmpty) {
                                setSheetState(() {
                                  errText = sheetCtx.tr(
                                    'Vui lòng nhập mã Equipment Unit ID.',
                                    'Please enter Equipment Unit ID.',
                                  );
                                });
                                return;
                              }
                              if (comment.isEmpty) {
                                setSheetState(() {
                                  errText = sheetCtx.tr(
                                    'Vui lòng nhập nhận xét chuyên môn.',
                                    'Please enter your expert review.',
                                  );
                                });
                                return;
                              }
                              setSheetState(() {
                                isSaving = true;
                                errText = null;
                              });
                              final res = isEdit
                                  ? await _reviewApi
                                      .updateExpertEquipmentReview(
                                      reviewId: existing.reviewId,
                                      request:
                                          ExpertEquipmentReviewUpdateRequestDTO(
                                        rating: rating,
                                        comment: comment,
                                      ),
                                    )
                                  : await _reviewApi
                                      .createExpertEquipmentReview(
                                      ExpertEquipmentReviewWriteRequestDTO(
                                        equipmentUnitId: unitId,
                                        rating: rating,
                                        comment: comment,
                                      ),
                                    );
                              if (!sheetCtx.mounted) return;
                              if (res['success'] == true) {
                                Navigator.pop(sheetCtx, true);
                              } else {
                                setSheetState(() {
                                  isSaving = false;
                                  errText = res['message']?.toString();
                                });
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isEdit
                            ? sheetCtx.tr('Cập nhật đánh giá', 'Update Review')
                            : sheetCtx.tr('Gửi đánh giá chuyên gia', 'Submit Review'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    unitCtrl.dispose();
    commentCtrl.dispose();
    if (saved == true && mounted) {
      await _loadReviews();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã lưu đánh giá thiết bị!',
              'Equipment review saved!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _deleteReview(ExpertEquipmentReviewResponseDTO item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ctx.tr('Xóa đánh giá thiết bị?', 'Delete equipment review?'),
        ),
        content: Text(
          ctx.tr(
            'Bạn có chắc muốn xóa đánh giá cho "${item.equipmentName}"?',
            'Are you sure you want to delete your review for "${item.equipmentName}"?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('Hủy', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text(ctx.tr('Xóa', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final res = await _reviewApi.deleteExpertEquipmentReview(item.reviewId);
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadReviews();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã xóa đánh giá thiết bị.',
              'Equipment review deleted.',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr('Không thể xóa đánh giá.', 'Could not delete review.'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          context.tr('Đánh giá Thiết bị Film', 'Equipment Reviews'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'expert_eq_review_fab',
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        onPressed: () => _openWriteSheet(),
        icon: const Icon(Icons.rate_review_outlined),
        label: Text(context.tr('Đánh giá thiết bị', 'Write Review')),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _accent))
          : _hasError
              ? Center(
                  child: TextButton.icon(
                    onPressed: _loadReviews,
                    icon: const Icon(Icons.refresh_rounded, color: _accent),
                    label: Text(
                      context.tr(
                        'Không thể tải đánh giá thiết bị. Nhấn để thử lại.',
                        'Could not load equipment reviews. Tap to retry.',
                      ),
                    ),
                  ),
                )
              : _reviews.isEmpty
                  ? RefreshIndicator(
                      color: _accent,
                      onRefresh: _loadReviews,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(32, 80, 32, 120),
                        children: [
                          Icon(
                            Icons.camera_enhance_outlined,
                            size: 56,
                            color: context.textSecColor.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            context.tr(
                              'Chưa có đánh giá thiết bị nào',
                              'No equipment reviews yet',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: context.textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'Đánh giá chất lượng thân máy film, ống kính và máy rọi phòng tối để Photographer dễ dàng chọn thuê.',
                              'Review film bodies, lenses, and darkroom enlargers to help Photographers choose reliable gear.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: _accent,
                      onRefresh: _loadReviews,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                        itemCount: _reviews.length,
                        itemBuilder: (ctx, i) {
                          final item = _reviews[i];
                          final localTime =
                              TimezoneUtils.vietnamTime(item.createdAt);
                          return Card(
                            color: context.cardColor,
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(color: context.borderColor),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.equipmentName.isNotEmpty
                                              ? item.equipmentName
                                              : item.equipmentUnitId,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: context.textColor,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: context.tr('Sửa', 'Edit'),
                                        onPressed: () =>
                                            _openWriteSheet(existing: item),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 19,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: context.tr('Xóa', 'Delete'),
                                        onPressed: () => _deleteReview(item),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Colors.redAccent,
                                          size: 19,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      ...List.generate(
                                        5,
                                        (s) => Icon(
                                          s < item.rating
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 17,
                                          color: Colors.amber,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        DateFormat('dd/MM/yyyy')
                                            .format(localTime),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: context.textSecColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.comment,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: context.textColor,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
