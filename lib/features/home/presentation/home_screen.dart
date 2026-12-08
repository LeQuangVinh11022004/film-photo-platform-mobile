import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/device_location_service.dart';
import '../../../core/services/favorite_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pagination_bar.dart';
import '../../booking/models/booking_api_models.dart';
import '../../booking/models/booking_item.dart';
import '../../booking/services/booking_api_service.dart';
import '../../notifications/models/notification_item.dart';
import '../widgets/home_banner_slider.dart';
import '../widgets/home_category_chips.dart';
import '../widgets/home_filter_sheet.dart';
import '../widgets/home_location_picker_sheet.dart';
import '../widgets/home_near_item_card.dart';
import '../widgets/home_popular_item_card.dart';
import '../widgets/home_top_header.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _currentLocation = 'Hồ Chí Minh, Việt Nam';
  bool _isUsingDeviceLocation = false;
  int _selectedCategoryIndex = 0;
  int _currentBannerIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // API Data state
  static const int _popularPageSize = 5;
  final BookingApiService _bookingApiService = BookingApiService();
  final DeviceLocationService _deviceLocationService = DeviceLocationService();
  List<BookingItem> _apiItems = [];
  Map<String, String> _spaceAddressById = {};
  bool _isLoadingItems = true;
  bool _hasLoadError = false;
  int _popularPage = 1;

  // Quick Banners Slider Data
  List<Map<String, dynamic>> _buildQuickBanners(BuildContext context) => [
        {
          'title': context.tr('Trợ Lý AI Film 24/7', '24/7 Film AI Assistant'),
          'subtitle': context.tr(
            'Hỏi đáp kỹ thuật chọn film, tráng rửa & phơi sáng',
            'Q&A on film selection, developing & exposure',
          ),
          'icon': Icons.auto_awesome_rounded,
          'gradient': AppColors.aiGradient,
          'route': '/ai-assistant',
          'badge': 'HOT AI',
        },
        {
          'title': context.tr('Gói Combo Bundle', 'Combo Bundle Packages'),
          'subtitle': context.tr(
            'Tiết kiệm tới 30% khi đặt trọn gói Studio & Máy',
            'Save up to 30% when booking Studio & Camera bundles',
          ),
          'icon': Icons.card_giftcard_rounded,
          'gradient': AppColors.primaryGradient,
          'route': '/service-packages',
          'badge': 'PROMO',
        },
        {
          'title': context.tr('Workshop Chuyên Gia', 'Expert Workshops'),
          'subtitle': context.tr(
            'Đăng ký lớp thực hành tráng rọi & chụp film cùng Expert',
            'Join hands-on darkroom & film shooting classes with Experts',
          ),
          'icon': Icons.school_rounded,
          'gradient': AppColors.goldGradient,
          'route': '/workshops',
          'badge': 'WORKSHOP',
        },
        {
          'title': context.tr('So Sánh Studio & Lab', 'Compare Studios & Labs'),
          'subtitle': context.tr(
            'Đối chiếu thông số phòng, thiết bị & mức giá',
            'Compare room specs, equipment & pricing side by side',
          ),
          'icon': Icons.compare_arrows_rounded,
          'gradient': const LinearGradient(
            colors: [Color(0xFF2C3E50), Color(0xFF4CA1AF)],
          ),
          'route': '/studio-comparison',
          'badge': 'COMPARE',
        },
      ];

  // Filter Modal State
  static const double _minPriceFilter = 100000;
  static const double _maxPriceLimit = 5000000;
  double _maxPriceFilter = _maxPriceLimit;
  double _minRatingFilter = 0.0;
  String _sortBy = 'default';

  final List<String> _locations = List<String>.from(
    DeviceLocationService.vietnamMergedLocations,
  );

  List<String> _buildCategories(BuildContext context) => [
        context.tr('Tất cả', 'All'),
        context.tr('📸 Studio', '📸 Studio'),
        context.tr('🎞️ Phòng tối', '🎞️ Darkroom'),
        context.tr('🎥 Thiết bị', '🎥 Equipment'),
        context.tr('❤️ Yêu thích', '❤️ Favorites'),
      ];

  final FavoriteService _favoriteService = FavoriteService();
  final NotificationService _notificationService = NotificationService();

  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [
    DataSyncTopic.spaces,
    DataSyncTopic.bookings,
    DataSyncTopic.reviews,
  ];

  @override
  void initState() {
    super.initState();
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSyncChanged);
    _favoriteService.favoriteSpaceIds.addListener(_onFavoritesChanged);
    _fetchApiResources();
    _detectDeviceLocation(silent: true);
  }

  Future<bool> _detectDeviceLocation({bool silent = false}) async {
    final result = await _deviceLocationService.detectCurrentCity();
    if (!mounted) return false;

    if (result.isSuccess) {
      final detected = result.locationLabel!;
      setState(() {
        _currentLocation = detected;
        _isUsingDeviceLocation = true;
        if (!_locations.contains(detected)) {
          _locations.insert(0, detected);
        }
      });
      return true;
    }

    if (mounted && _isUsingDeviceLocation) {
      setState(() => _isUsingDeviceLocation = false);
    }

    if (!silent) {
      String message;
      switch (result.status) {
        case DeviceLocationStatus.serviceDisabled:
          message = context.tr(
            'Vui lòng bật dịch vụ định vị (GPS) trên thiết bị.',
            'Please enable location services (GPS) on your device.',
          );
          break;
        case DeviceLocationStatus.permissionDenied:
          message = context.tr(
            'Bạn chưa cấp quyền truy cập vị trí cho ứng dụng.',
            'Location permission was denied.',
          );
          break;
        case DeviceLocationStatus.permissionDeniedForever:
          message = context.tr(
            'Quyền vị trí bị từ chối vĩnh viễn. Hãy mở Cài đặt để cấp quyền.',
            'Location permission is permanently denied. Please enable it in Settings.',
          );
          break;
        default:
          message = context.tr(
            'Không thể xác định tỉnh/thành phố hiện tại. Vui lòng thử lại.',
            'Unable to determine your current city/province. Please try again.',
          );
      }
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Không lấy được vị trí', 'Location unavailable')),
        description: Text(message),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
    return false;
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSyncChanged);
    _favoriteService.favoriteSpaceIds.removeListener(_onFavoritesChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onDataSyncChanged() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _fetchApiResources(silent: true);
    }
  }

  String _itemsSignature(List<BookingItem> items) => items
      .map((i) =>
          '${i.id}|${i.rating.toStringAsFixed(2)}|${i.reviewCount}|${i.bookingCount}|${i.pricePerHour}')
      .join(';');

  Future<void> _fetchApiResources({bool silent = false}) async {
    if (mounted && !silent) {
      setState(() {
        _isLoadingItems = true;
        _hasLoadError = false;
      });
    }
    try {
      final results = await Future.wait<List<ResourceItemResponseDTO>>([
        _bookingApiService.getStudios(),
        _bookingApiService.getDarkrooms(),
      ]);

      final rawStudios = results[0].map((e) => e.toBookingItem()).toList();
      final rawDarkrooms = results[1].map((e) => e.toBookingItem()).toList();
      final rawSpaces = [...rawStudios, ...rawDarkrooms];

      final enrichedResults = await Future.wait([
        _bookingApiService.enrichSpaceRatings(rawSpaces),
        _bookingApiService.getAllEquipmentItems(rawSpaces),
        _bookingApiService
            .getMyBookings(page: 1, pageSize: 50)
            .catchError((_) => null),
        _favoriteService
            .syncAllFavoriteSpaceIds(forceRefresh: !silent)
            .catchError((_) => <String>{}),
        _notificationService.fetchUnreadCount().catchError((_) => 0),
      ]);
      final rawRatedSpaces = enrichedResults[0] as List<BookingItem>;
      final equipment = enrichedResults[1] as List<BookingItem>;
      final bookingsPage =
          enrichedResults[2] as PagedResponseDTO<BookingResponseDTO>?;

      final bookingCounts = <String, int>{};
      for (final b in (bookingsPage?.items ?? const <BookingResponseDTO>[])) {
        final status = b.status.toUpperCase();
        if (status == 'CANCELLED' ||
            status == 'EXPIRED' ||
            status == 'NO_SHOW') {
          continue;
        }
        final key = b.spaceId.trim().toLowerCase();
        if (key.isEmpty) continue;
        bookingCounts[key] = (bookingCounts[key] ?? 0) + 1;
      }

      final spaces = rawRatedSpaces.map((item) {
        final count = bookingCounts[item.id.trim().toLowerCase()] ?? 0;
        return count > item.bookingCount
            ? item.copyWith(bookingCount: count)
            : item;
      }).toList();
      final spaceAddresses = <String, String>{
        for (final s in spaces) s.id.trim().toLowerCase(): s.location,
      };
      final List<BookingItem> combined = [...spaces, ...equipment];

      if (mounted) {
        final changed = !silent ||
            _itemsSignature(combined) != _itemsSignature(_apiItems);
        if (changed) {
          setState(() {
            _apiItems = combined;
            _spaceAddressById = spaceAddresses;
            _isLoadingItems = false;
            _hasLoadError = false;
          });
        }
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() {
          _isLoadingItems = false;
          _hasLoadError = true;
        });
      }
    }
  }

  /// Danh sách "Phổ biến & Được yêu thích": ưu tiên sắp theo lượt đánh giá, lượt đặt và điểm đánh giá
  List<BookingItem> get _popularItems {
    final list = List<BookingItem>.from(_filteredItems);
    if (_sortBy == 'default') {
      list.sort((a, b) {
        final scoreCmp = b.popularityScore.compareTo(a.popularityScore);
        if (scoreCmp != 0) return scoreCmp;
        final revCmp = b.reviewCount.compareTo(a.reviewCount);
        if (revCmp != 0) return revCmp;
        final bookCmp = b.bookingCount.compareTo(a.bookingCount);
        if (bookCmp != 0) return bookCmp;
        return b.rating.compareTo(a.rating);
      });
    }
    return list;
  }

  List<BookingItem> get _filteredItems {
    List<BookingItem> list = List.from(_apiItems);

    if (_selectedCategoryIndex == 1) {
      list = list.where((e) => e.category == BookingCategory.studio).toList();
    } else if (_selectedCategoryIndex == 2) {
      list = list.where((e) => e.category == BookingCategory.darkroom).toList();
    } else if (_selectedCategoryIndex == 3) {
      list =
          list.where((e) => e.category == BookingCategory.equipment).toList();
    } else if (_selectedCategoryIndex == 4) {
      list = list
          .where(
            (e) => _favoriteService.isFavorite(e.id, category: e.category),
          )
          .toList();
    }

    if (_maxPriceFilter < _maxPriceLimit) {
      list = list.where((e) => e.pricePerHour <= _maxPriceFilter).toList();
    }
    if (_minRatingFilter > 0) {
      list = list.where((e) => e.rating >= _minRatingFilter).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where((e) =>
              e.name.toLowerCase().contains(q) ||
              e.location.toLowerCase().contains(q))
          .toList();
    }

    if (_sortBy == 'price_asc') {
      list.sort((a, b) => a.pricePerHour.compareTo(b.pricePerHour));
    } else if (_sortBy == 'price_desc') {
      list.sort((a, b) => b.pricePerHour.compareTo(a.pricePerHour));
    } else if (_sortBy == 'rating_desc') {
      list.sort((a, b) => b.rating.compareTo(a.rating));
    }

    return list;
  }

  String _resolveAddressForItem(BookingItem item) {
    if (item.category == BookingCategory.equipment) {
      final parentKey = (item.parentSpaceId ?? '').trim().toLowerCase();
      final parentAddr = _spaceAddressById[parentKey];
      if (parentAddr != null && parentAddr.isNotEmpty) {
        return parentAddr;
      }
    }
    return item.location;
  }

  /// Các mục có địa chỉ trùng với tỉnh/thành phố hiện tại của người dùng.
  List<BookingItem> get _nearItems {
    return _filteredItems
        .where(
          (item) => DeviceLocationService.matchesLocation(
            _resolveAddressForItem(item),
            _currentLocation,
          ),
        )
        .toList();
  }

  void _showFilterModal() {
    showHomeFilterSheet(
      context: context,
      minPriceLimit: _minPriceFilter,
      maxPriceLimit: _maxPriceLimit,
      initialMaxPrice: _maxPriceFilter,
      initialMinRating: _minRatingFilter,
      initialSortBy: _sortBy,
      getResultCount: () => _filteredItems.length,
      onMaxPriceChanged: (val) => setState(() => _maxPriceFilter = val),
      onMinRatingChanged: (val) => setState(() => _minRatingFilter = val),
      onSortByChanged: (val) => setState(() => _sortBy = val),
      onReset: () {
        setState(() {
          _maxPriceFilter = _maxPriceLimit;
          _minRatingFilter = 0.0;
          _sortBy = 'default';
        });
      },
    );
  }

  void _showLocationPicker() {
    showHomeLocationPickerSheet(
      context: context,
      locations: _locations,
      currentLocation: _currentLocation,
      onLocationSelected: (loc) => setState(() => _currentLocation = loc),
      onUseCurrentLocation: () => _detectDeviceLocation(silent: false),
    );
  }

  void _openItemList() {
    BookingCategory? initialCategory;
    if (_selectedCategoryIndex == 1) {
      initialCategory = BookingCategory.studio;
    } else if (_selectedCategoryIndex == 2) {
      initialCategory = BookingCategory.darkroom;
    } else if (_selectedCategoryIndex == 3) {
      initialCategory = BookingCategory.equipment;
    }
    Navigator.pushNamed(
      context,
      '/item-list',
      arguments: initialCategory,
    );
  }

  @override
  Widget build(BuildContext context) {
    final nearItems = _nearItems;
    final popularItems = _popularItems;

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchApiResources,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: ValueListenableBuilder<int>(
                  valueListenable: _notificationService.unreadCount,
                  builder: (context, apiUnread, _) {
                    final localUnread = NotificationItem.notifications
                        .where((n) => !n.isRead)
                        .length;
                    final unreadNotifs =
                        apiUnread > localUnread ? apiUnread : localUnread;
                    return HomeTopHeader(
                      currentLocation: _currentLocation,
                      unreadNotifs: unreadNotifs,
                      isUsingDeviceLocation: _isUsingDeviceLocation,
                      onLocationTap:
                          _isUsingDeviceLocation ? null : _showLocationPicker,
                      onNotificationTap: () async {
                        await Navigator.pushNamed(context, '/notifications');
                        if (mounted) {
                          _notificationService.fetchUnreadCount();
                        }
                      },
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: HomeSearchBar(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  onFilterTap: _showFilterModal,
                ),
              ),
              SliverToBoxAdapter(
                child: HomeBannerSlider(
                  banners: _buildQuickBanners(context),
                  currentIndex: _currentBannerIndex,
                  onPageChanged: (index) {
                    setState(() => _currentBannerIndex = index);
                  },
                  onBannerTap: (route) => Navigator.pushNamed(context, route),
                ),
              ),
              SliverToBoxAdapter(
                child: HomeCategoryChips(
                  categories: _buildCategories(context),
                  selectedIndex: _selectedCategoryIndex,
                  onCategorySelected: (index) {
                    setState(() {
                      _selectedCategoryIndex = index;
                      _popularPage = 1;
                    });
                    if (index == 4) {
                      _favoriteService.syncAllFavoriteSpaceIds(
                        forceRefresh: true,
                      );
                    }
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 14.0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(
                            'Gần vị trí của bạn (${nearItems.length})',
                            'Near your location (${nearItems.length})',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedCategoryIndex = 0;
                            _searchController.clear();
                            _searchQuery = '';
                            _maxPriceFilter = _maxPriceLimit;
                            _minRatingFilter = 0.0;
                            _sortBy = 'default';
                          });
                        },
                        child: Text(
                          context.tr('Xóa bộ lọc', 'Clear filters'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _isLoadingItems
                    ? const SizedBox(
                        height: 180,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : _hasLoadError
                        ? Container(
                            height: 120,
                            alignment: Alignment.center,
                            child: TextButton.icon(
                              onPressed: _fetchApiResources,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(
                                context.tr(
                                  'Không thể tải dữ liệu. Nhấn để thử lại',
                                  'Unable to load data. Tap to retry',
                                ),
                              ),
                            ),
                          )
                        : nearItems.isEmpty
                            ? Container(
                                height: 100,
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Text(
                                  _selectedCategoryIndex == 4
                                      ? context.tr(
                                          'Chưa có không gian yêu thích nào tại ${localizeHomeLocation(context, _currentLocation)}',
                                          'No favorite spaces in ${localizeHomeLocation(context, _currentLocation)} yet',
                                        )
                                      : context.tr(
                                          'Không có không gian nào tại ${localizeHomeLocation(context, _currentLocation)}',
                                          'No spaces found in ${localizeHomeLocation(context, _currentLocation)}',
                                        ),
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : SizedBox(
                                height: 260,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 4,
                                  ),
                                  itemCount: nearItems.length,
                                  itemBuilder: (context, index) {
                                    final item = nearItems[index];
                                    return HomeNearItemCard(
                                      item: item,
                                      onTap: () => Navigator.pushNamed(
                                        context,
                                        item.detailRoute,
                                        arguments: item,
                                      ),
                                      onFavoriteChanged: () => setState(() {}),
                                    );
                                  },
                                ),
                              ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 14.0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(
                            'Phổ biến & Được yêu thích',
                            'Popular & Most Loved',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _openItemList,
                        child: Text(
                          context.tr('Tất cả', 'See all'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20.0, vertical: 4.0),
                sliver: Builder(
                  builder: (context) {
                    if (popularItems.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox());
                    }
                    final totalPages = (popularItems.length / _popularPageSize)
                        .ceil()
                        .clamp(1, 9999);
                    final safePage = _popularPage.clamp(1, totalPages);
                    final pageItems = popularItems
                        .skip((safePage - 1) * _popularPageSize)
                        .take(_popularPageSize)
                        .toList();

                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (index == pageItems.length) {
                            return PaginationBar(
                              currentPage: safePage,
                              totalPages: totalPages,
                              totalItems: popularItems.length,
                              pageSize: _popularPageSize,
                              itemLabel: context.tr('mục', 'items'),
                              onPageChanged: (page) {
                                setState(() => _popularPage = page);
                              },
                            );
                          }
                          final item = pageItems[index];
                          return HomePopularItemCard(
                            item: item,
                            onTap: () => Navigator.pushNamed(
                              context,
                              item.detailRoute,
                              arguments: item,
                            ),
                          );
                        },
                        childCount: pageItems.length + 1,
                      ),
                    );
                  },
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}
