import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../models/review_api_models.dart';
import '../services/booking_api_service.dart';
import '../services/review_api_service.dart';
import '../widgets/equipment_detail_header_section.dart';
import '../widgets/equipment_detail_space_card.dart';
import '../widgets/equipment_detail_specs_and_desc_section.dart';
import '../widgets/space_detail_sliver_app_bar.dart';

/// Màn hình chi tiết dành riêng cho Thiết bị (BookingCategory.equipment).
/// Tải thông tin chi tiết, thông số kỹ thuật và không gian sở hữu từ API.
class EquipmentDetailScreen extends StatefulWidget {
  final BookingItem? item;

  const EquipmentDetailScreen({super.key, this.item});

  @override
  State<EquipmentDetailScreen> createState() => _EquipmentDetailScreenState();
}

class _EquipmentDetailScreenState extends State<EquipmentDetailScreen> {
  final BookingApiService _bookingApiService = BookingApiService();

  late BookingItem _item;
  bool _isInitialized = false;
  int _currentImageIndex = 0;

  bool _isLoadingApi = true;
  bool _hasApiError = false;
  PhotographerEquipmentResponseDTO? _equipmentDetail;
  List<PhotographerEquipmentResponseDTO> _siblingEquipments = [];
  BookingItem? _parentSpace;
  EquipmentUnitReviewPageResponseDTO? _unitReviewsPage;

  @override
  void initState() {
    super.initState();
    if (widget.item != null) {
      _item = widget.item!;
      _isInitialized = true;
      _loadEquipmentApiData();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is BookingItem) {
        _item = args;
        _isInitialized = true;
        _loadEquipmentApiData();
      }
    }
  }

  String get _resolvedSpaceType {
    final fromDto = _equipmentDetail?.spaceType.trim() ?? '';
    if (fromDto.isNotEmpty) return fromDto;
    return (_item.parentSpaceType ?? '').trim();
  }

  Future<void> _loadEquipmentApiData() async {
    final equipmentId = _item.id.trim();
    final spaceId = (_item.parentSpaceId ?? '').trim();
    final spaceType = (_item.parentSpaceType ?? '').trim();

    if (mounted) {
      setState(() {
        _isLoadingApi = true;
        _hasApiError = false;
      });
    }

    try {
      final detailFuture = spaceId.isNotEmpty
          ? _bookingApiService.getEquipmentDetailForSpace(
              spaceId: spaceId,
              equipmentId: equipmentId,
            )
          : Future.value((
              detail: null as PhotographerEquipmentResponseDTO?,
              siblings: <PhotographerEquipmentResponseDTO>[],
            ));

      final parentSpaceFuture = spaceId.isNotEmpty
          ? _bookingApiService.getSpaceById(
              spaceId: spaceId,
              spaceType: spaceType,
            )
          : Future.value(null as BookingItem?);

      final results = await Future.wait([
        detailFuture,
        parentSpaceFuture,
      ]);

      if (!mounted) return;

      final detailResult = results[0]
          as ({
            PhotographerEquipmentResponseDTO? detail,
            List<PhotographerEquipmentResponseDTO> siblings,
          });
      final parentSpace = results[1] as BookingItem?;

      final fetchedDetail = detailResult.detail;
      final resolvedSpaceName = parentSpace?.name ?? _item.parentSpaceName ?? '';

      BookingItem updatedItem = _item;
      if (fetchedDetail != null) {
        updatedItem = BookingItem.fromEquipmentDto(
          fetchedDetail,
          spaceName: resolvedSpaceName,
        );
      }

      final resolvedUnitId =
          (fetchedDetail?.equipmentUnitId?.trim().isNotEmpty == true)
              ? fetchedDetail!.equipmentUnitId!.trim()
              : (_item.equipmentUnitId?.trim() ?? '');
      EquipmentUnitReviewPageResponseDTO? loadedUnitReviews;
      if (resolvedUnitId.isNotEmpty) {
        loadedUnitReviews = await ReviewApiService()
            .getEquipmentUnitReviews(
              equipmentUnitId: resolvedUnitId,
              page: 1,
              pageSize: 10,
            )
            .catchError((_) => null);
      }
      if (!mounted) return;

      setState(() {
        _equipmentDetail = fetchedDetail;
        _siblingEquipments = detailResult.siblings;
        _parentSpace = parentSpace;
        _unitReviewsPage = loadedUnitReviews;
        _item = updatedItem;
        _isLoadingApi = false;
        _hasApiError = false;
      });
    } catch (e) {
      debugPrint('Không thể tải chi tiết thiết bị: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingApi = false;
        _hasApiError = true;
      });
    }
  }

  void _openParentSpace() {
    if (_parentSpace == null) return;
    Navigator.pushNamed(context, '/detail', arguments: _parentSpace);
  }

  void _openSiblingEquipment(PhotographerEquipmentResponseDTO sibling) {
    final spaceName = _parentSpace?.name ?? _item.parentSpaceName ?? '';
    final siblingItem = BookingItem.fromEquipmentDto(
      sibling,
      spaceName: spaceName,
    );
    Navigator.pushNamed(
      context,
      '/equipment-detail',
      arguments: siblingItem,
    );
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    if (!_isInitialized) {
      return Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(
          title: Text(context.tr('Chi tiết thiết bị', 'Equipment Details')),
        ),
        body: Center(
          child: Text(
            context.tr(
              'Không tìm thấy thông tin thiết bị.',
              'Equipment information not found.',
            ),
          ),
        ),
      );
    }

    final dtoImages = _equipmentDetail?.allImageUrls ?? const <String>[];
    final primaryImage = dtoImages.isNotEmpty
        ? dtoImages.first
        : _item.imageUrl.trim();
    final allImages = <String>[
      primaryImage,
      ...dtoImages.where((img) => img.isNotEmpty && img != primaryImage),
      ..._item.previewImages
          .map((img) => img.trim())
          .where(
            (img) =>
                img.isNotEmpty &&
                img != primaryImage &&
                !dtoImages.contains(img),
          ),
    ];

    final effectiveDescription =
        (_equipmentDetail?.description?.trim().isNotEmpty ?? false)
            ? _equipmentDetail!.description!.trim()
            : _item.description;

    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Scaffold(
      backgroundColor: context.bgColor,
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: context.cardColor,
        edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
        onRefresh: _loadEquipmentApiData,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SpaceDetailSliverAppBar(
              item: _item,
              allImages: allImages,
              currentImageIndex: _currentImageIndex,
              onImageIndexChanged: (index) {
                setState(() => _currentImageIndex = index);
              },
              onFavoriteToggled: (nowFav) {
                setState(() => _item.isFavorite = nowFav);
              },
            ),
            SliverToBoxAdapter(
              child: ColoredBox(
                color: context.bgColor,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 36 + bottomInset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isLoadingApi)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            color: AppColors.primary,
                            backgroundColor: Colors.transparent,
                          ),
                        ),
                      if (_hasApiError) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 18),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.wifi_off_rounded,
                                color: AppColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'Không thể tải đầy đủ dữ liệu từ máy chủ.',
                                    'Unable to load full data from the server.',
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.textColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadEquipmentApiData,
                                child: Text(context.tr('Thử lại', 'Retry')),
                              ),
                            ],
                          ),
                        ),
                      ],
                      EquipmentDetailHeaderSection(
                        item: _item,
                        equipmentDetail: _equipmentDetail,
                      ),
                      EquipmentDetailSpecsAndDescSection(
                        description: effectiveDescription,
                        specificationsJson: _equipmentDetail?.specificationsJson,
                      ),
                      if (_unitReviewsPage != null &&
                          _unitReviewsPage!.items.isNotEmpty)
                        _EquipmentExpertReviewsSection(
                          reviewsPage: _unitReviewsPage!,
                        ),
                      EquipmentDetailSpaceCard(
                        parentSpace: _parentSpace,
                        fallbackSpaceName: _item.parentSpaceName ?? '',
                        fallbackSpaceType: _resolvedSpaceType,
                        siblingEquipments: _siblingEquipments,
                        onOpenParentSpace: _openParentSpace,
                        onOpenSiblingEquipment: _openSiblingEquipment,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentExpertReviewsSection extends StatelessWidget {
  final EquipmentUnitReviewPageResponseDTO reviewsPage;

  const _EquipmentExpertReviewsSection({required this.reviewsPage});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'Đánh giá từ Chuyên gia Film',
                    'Expert Equipment Reviews',
                  ),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${reviewsPage.averageRating.toStringAsFixed(1)} (${reviewsPage.totalReviews})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...reviewsPage.items.map((rev) {
            final localDate = TimezoneUtils.vietnamTime(rev.createdAt);
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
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
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: Color(0xFF7C5CFC),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          rev.reviewerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      Text(
                        DateFormat('dd/MM/yyyy').format(localDate),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.textSecColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < rev.rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 15,
                        color: Colors.amber,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rev.comment,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: context.textColor,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
