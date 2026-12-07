import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/services/auth_service.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../models/review_api_models.dart';
import '../services/booking_api_service.dart';
import '../services/nominatim_geocoding_service.dart';
import '../services/review_api_service.dart';
import '../widgets/schedule_formatters.dart';
import '../widgets/space_detail_bottom_bar.dart';
import '../widgets/space_detail_rentals_section.dart';
import '../widgets/space_detail_reviews_section.dart';
import '../widgets/space_detail_sliver_app_bar.dart';
import '../widgets/space_detail_specs_section.dart';
import '../widgets/space_detail_write_review_sheet.dart';
import 'booking_flow_screen.dart';

class SpaceDetailScreen extends StatefulWidget {
  const SpaceDetailScreen({super.key});

  @override
  State<SpaceDetailScreen> createState() => _SpaceDetailScreenState();
}

class _SpaceDetailScreenState extends State<SpaceDetailScreen> {
  late BookingItem _item;
  bool _isInitialized = false;
  int _currentImageIndex = 0;

  final ReviewApiService _reviewApiService = ReviewApiService();
  final BookingApiService _bookingApiService = BookingApiService();

  SpaceReviewPageResponseDTO? _reviewPage;
  List<SpaceReviewResponseDTO> _apiReviews = [];
  List<BookingResponseDTO> _mySpaceBookings = [];
  List<PhotographerEquipmentResponseDTO> _spaceEquipment = [];
  List<DarkroomChemicalResponseDTO> _darkroomChemicals = [];
  bool _isLoadingReviews = false;
  bool _reviewsError = false;

  Set<String> get _reviewedBookingIds => _apiReviews
      .map((r) => r.bookingId.trim().toLowerCase())
      .where((id) => id.isNotEmpty)
      .toSet();

  BookingResponseDTO? get _unreviewedEligibleBooking {
    final reviewed = _reviewedBookingIds;
    for (final b in _mySpaceBookings) {
      if (!reviewed.contains(b.bookingId.trim().toLowerCase())) {
        return b;
      }
    }
    return null;
  }

  bool get _hasCurrentUserReviewed {
    final currentUserId =
        AuthService().currentUser?.userId.trim().toLowerCase() ?? '';
    if (currentUserId.isEmpty) return false;
    final hasAnyReviewByMe = _apiReviews.any(
      (r) => r.customerUserId.trim().toLowerCase() == currentUserId,
    );
    return hasAnyReviewByMe && _unreviewedEligibleBooking == null;
  }

  String get _resolvedSpaceType {
    if (_item.category == BookingCategory.equipment) {
      return (_item.parentSpaceType?.toUpperCase() == 'DARKROOM')
          ? 'DARKROOM'
          : 'STUDIO';
    }
    return _item.category == BookingCategory.darkroom ? 'DARKROOM' : 'STUDIO';
  }

  String get _resolvedSpaceId {
    if (_item.category == BookingCategory.equipment) {
      return (_item.parentSpaceId ?? '').trim();
    }
    return _item.id.trim();
  }

  List<Map<String, dynamic>> get _reviews {
    return _apiReviews
        .map((r) => <String, dynamic>{
              'name': r.customerName.isNotEmpty
                  ? r.customerName
                  : appTr('Nhiếp ảnh gia', 'Photographer'),
              'avatar':
                  'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=100&auto=format&fit=crop&q=80',
              'rating': r.rating.toDouble(),
              'date': SpaceReviewResponseDTO.formatTimeAgo(r.createdAt),
              'comment': (r.comment != null && r.comment!.trim().isNotEmpty)
                  ? r.comment!.trim()
                  : '',
              'providerReply': r.hasProviderReply
                  ? r.providerReply!.trim()
                  : null,
              'providerRepliedAt': r.providerRepliedAt != null
                  ? SpaceReviewResponseDTO.formatTimeAgo(r.providerRepliedAt!)
                  : null,
              'isApi': true,
            })
        .toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is BookingItem) {
        _item = args;
        _isInitialized = true;
        if (_item.category == BookingCategory.studio) {
          FavoriteService().syncFavoriteStudioIds();
        } else if (_item.category == BookingCategory.darkroom) {
          FavoriteService().syncFavoriteDarkroomIds();
        }
        _loadSpaceReviewsAndBookings();
      }
    }
  }

  /// Gọi GET /api/photographer/studios/{studioId}/reviews
  /// hoặc GET /api/photographer/darkrooms/{darkroomId}/reviews
  Future<void> _loadSpaceReviewsAndBookings() async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) return;

    setState(() => _isLoadingReviews = true);
    try {
      final Future<SpaceReviewPageResponseDTO?> reviewFuture =
          _resolvedSpaceType == 'DARKROOM'
              ? _reviewApiService.getDarkroomReviews(
                  darkroomId: spaceId,
                  page: 1,
                  pageSize: 100,
                )
              : _reviewApiService.getStudioReviews(
                  studioId: spaceId,
                  page: 1,
                  pageSize: 100,
                );

      final Future<List<DarkroomChemicalResponseDTO>> chemicalsFuture =
          _resolvedSpaceType == 'DARKROOM'
              ? _bookingApiService.getDarkroomChemicals(spaceId)
              : Future.value(<DarkroomChemicalResponseDTO>[]);

      final results = await Future.wait([
        reviewFuture,
        _bookingApiService.getMyBookings(page: 1, pageSize: 50),
        _bookingApiService.getEquipmentForSpace(
          spaceId: spaceId,
          page: 1,
          pageSize: 20,
        ),
        chemicalsFuture,
      ]);

      if (!mounted) return;

      final page = results[0] as SpaceReviewPageResponseDTO?;
      final bookingsPage = results[1] as PagedResponseDTO<BookingResponseDTO>?;
      final equipPage =
          results[2] as PagedResponseDTO<PhotographerEquipmentResponseDTO>?;
      final chemicals = results[3] as List<DarkroomChemicalResponseDTO>;

      final matchingBookings = (bookingsPage?.items ?? []).where((b) {
        if (!ScheduleHelpers.canReviewBooking(b)) return false;
        if (b.spaceId.toLowerCase() == spaceId.toLowerCase()) return true;
        return b.segments.any(
          (seg) =>
              seg.resourceId.toLowerCase() == spaceId.toLowerCase() &&
              seg.status.toUpperCase() != 'CANCELLED' &&
              seg.status.toUpperCase() != 'NO_SHOW',
        );
      }).toList();

      setState(() {
        _reviewPage = page;
        _reviewsError = page == null;
        _apiReviews = page?.items ?? [];
        _mySpaceBookings = matchingBookings;
        _spaceEquipment = equipPage?.items ?? [];
        _darkroomChemicals = chemicals;
        if (page != null && page.totalReviews > 0 && page.averageRating > 0) {
          _bookingApiService.updateCachedSpaceRating(
            spaceId,
            page.averageRating,
            reviewCount: page.totalReviews,
          );
          _item = _item.copyWith(
            rating: page.averageRating,
            reviewCount: page.totalReviews,
          );
        }
        _isLoadingReviews = false;
      });
    } catch (e) {
      debugPrint('Không thể tải đánh giá: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingReviews = false;
        _reviewsError = true;
      });
    }
  }

  Future<void> _handleRefresh() async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) return;

    Future<void> refreshSpaceInfo() async {
      try {
        if (_item.category == BookingCategory.studio) {
          final studios = await _bookingApiService.getStudios();
          final matched = studios.where(
            (s) => s.resourceId.toLowerCase() == spaceId.toLowerCase(),
          );
          if (matched.isNotEmpty && mounted) {
            final updated = matched.first.toBookingItem();
            updated.isFavorite = FavoriteService().isFavorite(
              updated.id,
              category: BookingCategory.studio,
            );
            setState(() {
              _item = updated.copyWith(
                rating: _item.rating,
                reviewCount: _item.reviewCount,
              );
            });
          }
        } else if (_item.category == BookingCategory.darkroom) {
          final darkrooms = await _bookingApiService.getDarkrooms();
          final matched = darkrooms.where(
            (d) => d.resourceId.toLowerCase() == spaceId.toLowerCase(),
          );
          if (matched.isNotEmpty && mounted) {
            final updated = matched.first.toBookingItem();
            updated.isFavorite = FavoriteService().isFavorite(
              updated.id,
              category: BookingCategory.darkroom,
            );
            setState(() {
              _item = updated.copyWith(
                rating: _item.rating,
                reviewCount: _item.reviewCount,
              );
            });
          }
        }
      } catch (e) {
        debugPrint('Không thể làm mới thông tin không gian: $e');
      }
    }

    await Future.wait([
      refreshSpaceInfo(),
      _loadSpaceReviewsAndBookings(),
    ]);
  }

  void _showBookingDialog() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => BookingFlowScreen(item: _item)),
    );
  }

  Future<void> _openLocationInMaps() async {
    final launched = await NominatimGeocodingService.openAddressInMapsApp(
      _item.location,
    );
    if (!launched && mounted) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Không thể mở bản đồ', 'Could not open Maps'),
        ),
        description: Text(
          context.tr(
            'Không tìm thấy ứng dụng bản đồ phù hợp trên thiết bị.',
            'No compatible maps application was found on this device.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  void _openEquipmentDetail(PhotographerEquipmentResponseDTO equipment) {
    final equipmentItem = BookingItem.fromEquipmentDto(
      equipment,
      spaceName: _item.name,
    );
    Navigator.pushNamed(
      context,
      '/equipment-detail',
      arguments: equipmentItem,
    );
  }

  /// POST /api/photographer/bookings/{bookingId}/review
  /// Tự động kiểm tra khách hàng đã có đơn đặt chỗ CONFIRMED (hoặc COMPLETED) tại không gian này chưa
  /// mà không bắt khách hàng phải tự chọn đơn đặt chỗ.
  Future<void> _showWriteReviewModal(BuildContext context) async {
    if (_hasCurrentUserReviewed) {
      toastification.show(
        context: context,
        type: ToastificationType.info,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Bạn đã đánh giá rồi', 'You have already reviewed'),
        ),
        description: Text(
          context.tr(
            'Mỗi tài khoản chỉ được gửi 1 đánh giá cho "${_item.name}".',
            'Each account can only submit 1 review for "${_item.name}".',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
      return;
    }

    final BookingResponseDTO? confirmedBooking = _unreviewedEligibleBooking;

    if (confirmedBooking == null && _resolvedSpaceId.length >= 32) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Chưa đủ điều kiện đánh giá', 'Not eligible to review'),
        ),
        description: Text(
          context.tr(
            'Bạn cần có đơn đặt chỗ hợp lệ tại "${_item.name}" để gửi đánh giá. '
            'Đơn phải được thanh toán hoặc sử dụng lượt gói, lịch đã kết thúc và chưa được đánh giá.',
            'You need an eligible booking at "${_item.name}" to submit a review. '
            'The booking must be paid or redeemed via a package, ended, and not yet reviewed.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
      return;
    }

    final submitted = await showSpaceDetailWriteReviewSheet(
      context: context,
      itemName: _item.name,
      resolvedSpaceType: _resolvedSpaceType,
      resolvedSpaceId: _resolvedSpaceId,
      confirmedBooking: confirmedBooking,
      reviewApiService: _reviewApiService,
    );

    if (submitted == true && mounted) {
      await _loadSpaceReviewsAndBookings();
      if (!mounted) return;
      toastification.show(
        context: this.context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(this.context.tr('Cảm ơn bạn!', 'Thank you!')),
        description: Text(
          this.context.tr(
            'Đánh giá của bạn đã được lưu lên hệ thống.',
            'Your review has been saved.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        icon: const Icon(Icons.star_rounded),
        showProgressBar: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    if (!_isInitialized) {
      return Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(title: Text(context.tr('Chi tiết', 'Details'))),
        body: Center(
          child: Text(
            context.tr(
              'Không tìm thấy thông tin dịch vụ.',
              'Service information not found.',
            ),
          ),
        ),
      );
    }

    final primaryImage = _item.imageUrl.trim();
    final List<String> allImages = [
      primaryImage,
      ..._item.previewImages
          .map((img) => img.trim())
          .where((img) => img.isNotEmpty && img != primaryImage),
    ];
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Scaffold(
      backgroundColor: context.bgColor,
      extendBody: true,
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: context.cardColor,
        edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
        onRefresh: _handleRefresh,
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
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 124 + bottomInset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SpaceDetailSpecsSection(
                        item: _item,
                        onLocationTap: _openLocationInMaps,
                      ),
                      SpaceDetailRentalsSection(
                        resolvedSpaceType: _resolvedSpaceType,
                        spaceEquipment: _spaceEquipment,
                        darkroomChemicals: _darkroomChemicals,
                        onEquipmentTap: _openEquipmentDetail,
                      ),
                      SpaceDetailReviewsSection(
                        description: _item.description,
                        usagePolicies: _item.usagePolicies,
                        reviewPage: _reviewPage,
                        reviews: _reviews,
                        isLoadingReviews: _isLoadingReviews,
                        reviewsError: _reviewsError,
                        hasCurrentUserReviewed: _hasCurrentUserReviewed,
                        onWriteReviewTap: () => _showWriteReviewModal(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SpaceDetailBottomBar(
        pricePerHour: _item.pricePerHour,
        onBookPressed: _showBookingDialog,
      ),
    );
  }
}
