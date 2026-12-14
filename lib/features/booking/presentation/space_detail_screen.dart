import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/timezone_utils.dart';
import '../models/booking_api_models.dart';
import '../models/booking_item.dart';
import '../models/review_api_models.dart';
import '../services/booking_api_service.dart';
import '../services/nominatim_geocoding_service.dart';
import '../services/review_api_service.dart';
import '../widgets/space_detail_bottom_bar.dart';
import '../widgets/space_detail_rentals_section.dart';
import '../widgets/space_detail_reviews_section.dart';
import '../widgets/space_detail_sliver_app_bar.dart';
import '../widgets/space_detail_specs_section.dart';
import 'booking_flow_screen.dart';
import 'space_reviews_list_screen.dart';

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
  List<PhotographerEquipmentResponseDTO> _spaceEquipment = [];
  List<DarkroomChemicalResponseDTO> _darkroomChemicals = [];
  bool _isLoadingReviews = false;
  bool _reviewsError = false;
  bool _hasUpcomingAvailability = true;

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
          _refreshSpaceDetailSilently();
        } else if (_item.category == BookingCategory.darkroom) {
          FavoriteService().syncFavoriteDarkroomIds();
          _refreshSpaceDetailSilently();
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

      final nowVn = TimezoneUtils.vietnamNow();
      final fromDate = DateFormat('yyyy-MM-dd').format(nowVn);
      final toDate = DateFormat('yyyy-MM-dd')
          .format(nowVn.add(const Duration(days: 60)));

      final results = await Future.wait([
        reviewFuture,
        _bookingApiService.getEquipmentForSpace(
          spaceId: spaceId,
          page: 1,
          pageSize: 20,
        ),
        chemicalsFuture,
        _bookingApiService.getAvailableSlots(
          spaceId: spaceId,
          fromDate: fromDate,
          toDate: toDate,
        ),
      ]);

      if (!mounted) return;

      final page = results[0] as SpaceReviewPageResponseDTO?;
      final equipPage =
          results[1] as PagedResponseDTO<PhotographerEquipmentResponseDTO>?;
      final chemicals = results[2] as List<DarkroomChemicalResponseDTO>;
      final upcomingSlots =
          results[3] as List<ProviderSpaceAvailabilityResponseDTO>;

      final nowUtc = DateTime.now().toUtc();
      final hasUpcoming = upcomingSlots.any((slot) {
        final range = slot.utcTimeRange;
        if (range == null) return true;
        return range.start.isAfter(nowUtc);
      });

      setState(() {
        _reviewPage = page;
        _reviewsError = page == null;
        _apiReviews = page?.items ?? [];
        _spaceEquipment = equipPage?.items ?? [];
        _darkroomChemicals = chemicals;
        _hasUpcomingAvailability = hasUpcoming;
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

  Future<void> _refreshSpaceDetailSilently() async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) return;
    try {
      final detail = _item.category == BookingCategory.darkroom
          ? await _bookingApiService.getDarkroomDetail(spaceId)
          : await _bookingApiService.getStudioDetail(spaceId);
      if (detail != null && mounted) {
        final updated = detail.toBookingItem();
        updated.isFavorite =
            detail.isFavorited ||
            FavoriteService().isFavorite(
              updated.id,
              category: _item.category,
            );
        setState(() {
          _item = updated.copyWith(
            rating: detail.reviewCount > 0 ? detail.averageRating : _item.rating,
            reviewCount: detail.reviewCount > 0
                ? detail.reviewCount
                : _item.reviewCount,
          );
        });
      }
    } catch (_) {}
  }

  Future<void> _handleRefresh() async {
    final spaceId = _resolvedSpaceId;
    if (spaceId.length < 32) return;

    Future<void> refreshSpaceInfo() async {
      try {
        if (_item.category == BookingCategory.studio) {
          final detail = await _bookingApiService.getStudioDetail(spaceId);
          if (detail != null && mounted) {
            final updated = detail.toBookingItem();
            updated.isFavorite =
                detail.isFavorited ||
                FavoriteService().isFavorite(
                  updated.id,
                  category: BookingCategory.studio,
                );
            setState(() {
              _item = updated.copyWith(
                rating: detail.reviewCount > 0
                    ? detail.averageRating
                    : _item.rating,
                reviewCount: detail.reviewCount > 0
                    ? detail.reviewCount
                    : _item.reviewCount,
              );
            });
            return;
          }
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
          final detail = await _bookingApiService.getDarkroomDetail(spaceId);
          if (detail != null && mounted) {
            final updated = detail.toBookingItem();
            updated.isFavorite =
                detail.isFavorited ||
                FavoriteService().isFavorite(
                  updated.id,
                  category: BookingCategory.darkroom,
                );
            setState(() {
              _item = updated.copyWith(
                rating: detail.reviewCount > 0
                    ? detail.averageRating
                    : _item.rating,
                reviewCount: detail.reviewCount > 0
                    ? detail.reviewCount
                    : _item.reviewCount,
              );
            });
            return;
          }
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

  void _showNoAvailabilityNotice() {
    toastification.show(
      context: context,
      type: ToastificationType.warning,
      style: ToastificationStyle.flatColored,
      title: Text(
        context.tr(
          'Chưa có lịch trống sắp tới',
          'No upcoming availability',
        ),
      ),
      description: Text(
        context.tr(
          'Không gian này hiện chưa có khung giờ trống trong những ngày tới. Vui lòng quay lại sau.',
          'This space has no available time slots in the coming days. Please check back later.',
        ),
      ),
      alignment: Alignment.topCenter,
      autoCloseDuration: const Duration(seconds: 3),
      showProgressBar: false,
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

  void _openAllReviewsScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SpaceReviewsListScreen(
          spaceName: _item.name,
          averageRating: _reviewPage?.averageRating ?? _item.rating,
          reviews: _apiReviews,
        ),
      ),
    );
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
                        onShowAllTap: _openAllReviewsScreen,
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
        isBookEnabled: _hasUpcomingAvailability,
        onBookPressed: _showBookingDialog,
        onDisabledBookPressed: _showNoAvailabilityNotice,
      ),
    );
  }
}
